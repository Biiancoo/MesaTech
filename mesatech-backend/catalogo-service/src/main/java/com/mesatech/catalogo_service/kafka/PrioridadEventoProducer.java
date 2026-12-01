package com.mesatech.catalogo_service.kafka;

import com.mesatech.catalogo_service.dto.PrioridadCambiadaEvento;
import com.mesatech.catalogo_service.model.Categoria;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

import java.time.Instant;
import java.util.UUID;

/**
 * Productor Kafka de Catalogo. Lo llama CategoriaService.actualizar cuando cambia la prioridad.
 */
@Component
public class PrioridadEventoProducer {

    private static final Logger log = LoggerFactory.getLogger(PrioridadEventoProducer.class);

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final JsonMapper jsonMapper;

    @Value("${app.kafka.topicos.prioridad-cambiada}")
    private String topico;

    public PrioridadEventoProducer(KafkaTemplate<String, String> kafkaTemplate, JsonMapper jsonMapper) {
        this.kafkaTemplate = kafkaTemplate;
        this.jsonMapper = jsonMapper;
    }

    public void publicarPrioridadCambiada(Categoria categoria, String prioridadAnterior) {
        PrioridadCambiadaEvento evento = new PrioridadCambiadaEvento();
        evento.setEventId(UUID.randomUUID().toString());
        evento.setCategoriaId(categoria.getId());
        evento.setPrioridadAnterior(prioridadAnterior);
        evento.setPrioridadNueva(categoria.getPrioridad());
        evento.setFechaEvento(Instant.now());

        // Key "categoria-{id}": todos los cambios de la misma categoria van a la misma particion
        String key = "categoria-" + categoria.getId();

        try {
            String json = jsonMapper.writeValueAsString(evento);
            kafkaTemplate.send(topico, key, json).whenComplete((resultado, error) -> {
                if (error == null) {
                    log.info("KAFKA_ENVIO servicio=catalogo-service topico={} particion={} offset={} key={} eventId={} resultado=CONFIRMADO",
                            topico, resultado.getRecordMetadata().partition(), resultado.getRecordMetadata().offset(), key, evento.getEventId());
                } else {
                    log.error("KAFKA_ENVIO servicio=catalogo-service topico={} key={} eventId={} resultado=FALLIDO motivo=\"{}\"",
                            topico, key, evento.getEventId(), error.getMessage());
                }
            });
        } catch (Exception error) {
            // La categoria ya quedo guardada en RDS; el fallo de Kafka solo se registra
            log.error("KAFKA_ENVIO servicio=catalogo-service topico={} key={} eventId={} resultado=FALLIDO motivo=\"{}\"",
                    topico, key, evento.getEventId(), error.getMessage());
        }
    }
}
