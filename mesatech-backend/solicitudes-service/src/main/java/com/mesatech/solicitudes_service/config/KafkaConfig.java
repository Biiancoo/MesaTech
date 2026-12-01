package com.mesatech.solicitudes_service.config;

import org.apache.kafka.common.TopicPartition;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.kafka.annotation.KafkaListenerConfigurer;
import org.springframework.kafka.config.KafkaListenerEndpointRegistrar;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.listener.DeadLetterPublishingRecoverer;
import org.springframework.kafka.listener.DefaultErrorHandler;
import org.springframework.kafka.support.KafkaUtils;
import org.springframework.kafka.support.converter.RecordMessageConverter;
import org.springframework.kafka.support.converter.StringJacksonJsonMessageConverter;
import org.springframework.messaging.handler.annotation.support.MethodArgumentNotValidException;
import org.springframework.util.backoff.FixedBackOff;
import org.springframework.validation.beanvalidation.LocalValidatorFactoryBean;

import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * Configuracion Kafka del servicio (EP3). Hace 3 cosas:
 *  1. Conversion: el value llega como String JSON (StringDeserializer, igual que el profesor)
 *     y se convierte al DTO tipado que recibe cada @KafkaListener.
 *  2. Validacion: activa @Valid en los listeners (Bean Validation sobre el DTO).
 *  3. Errores: reintenta 2 veces los fallos transitorios (ej. RDS caido) y envia los
 *     eventos que no se pueden procesar al topico auxiliar de rechazos, dejando en el log
 *     el campo y el motivo.
 */
@Configuration
public class KafkaConfig implements KafkaListenerConfigurer {

    private static final Logger log = LoggerFactory.getLogger(KafkaConfig.class);

    @Value("${spring.application.name}")
    private String servicio;

    @Value("${app.kafka.topicos.rechazos}")
    private String topicoRechazos;

    private final LocalValidatorFactoryBean validador;

    public KafkaConfig(LocalValidatorFactoryBean validador) {
        this.validador = validador;
    }

    // (1) JSON (String) -> DTO del listener
    @Bean
    public RecordMessageConverter conversorJson() {
        return new StringJacksonJsonMessageConverter();
    }

    // (2) Activa las anotaciones @NotNull, @Pattern, etc. cuando el listener usa @Valid
    @Override
    public void configureKafkaListeners(KafkaListenerEndpointRegistrar registrar) {
        registrar.setValidator(validador);
    }

    // (3) Manejo de errores: reintento acotado + destino de rechazo
    @Bean
    public DefaultErrorHandler manejadorErrores(KafkaTemplate<String, String> kafkaTemplate) {
        // Publica el evento original en "mesatech.eventos-rechazados", en la misma particion
        DeadLetterPublishingRecoverer enviarARechazos = new DeadLetterPublishingRecoverer(kafkaTemplate,
                (registro, error) -> new TopicPartition(topicoRechazos, registro.partition()));

        DefaultErrorHandler manejador = new DefaultErrorHandler((registro, error) -> {
            log.warn("KAFKA_RECHAZO servicio={} grupo={} topico={} particion={} offset={} key={} eventId={} resultado=RECHAZADO {} destino={}",
                    servicio, KafkaUtils.getConsumerGroupId(), registro.topic(), registro.partition(),
                    registro.offset(), registro.key(), extraerEventId(registro.value()),
                    describirError(error), topicoRechazos);
            enviarARechazos.accept(registro, error);
        }, new FixedBackOff(1000L, 2)); // 1 intento + 2 reintentos, separados por 1 segundo

        // Se registra cada intento fallido (los datos invalidos NO se reintentan: van directo a rechazo)
        manejador.setRetryListeners((registro, error, intento) ->
                log.warn("KAFKA_FALLO servicio={} topico={} particion={} offset={} key={} intento={} {}",
                        servicio, registro.topic(), registro.partition(), registro.offset(), registro.key(),
                        intento, describirError(error)));
        return manejador;
    }

    // Devuelve "campo=... motivo=..." para que produccion sepa por que se rechazo
    private String describirError(Exception error) {
        Throwable causa = error;
        while (causa != null) {
            if (causa instanceof MethodArgumentNotValidException invalido && invalido.getBindingResult() != null) {
                return invalido.getBindingResult().getFieldErrors().stream()
                        .map(e -> "campo=" + e.getField() + " motivo=\"" + e.getDefaultMessage() + "\"")
                        .collect(Collectors.joining(" "));
            }
            causa = causa.getCause();
        }
        Throwable raiz = NestedExceptionUtils.getMostSpecificCause(error);
        return "campo=(no aplica) motivo=\"" + raiz.getClass().getSimpleName() + ": " + raiz.getMessage() + "\"";
    }

    // Busca "eventId" en el JSON original (aunque el evento sea invalido)
    private String extraerEventId(Object valor) {
        Matcher m = Pattern.compile("\"eventId\"\\s*:\\s*\"([^\"]*)\"").matcher(String.valueOf(valor));
        return m.find() ? m.group(1) : "-";
    }
}
