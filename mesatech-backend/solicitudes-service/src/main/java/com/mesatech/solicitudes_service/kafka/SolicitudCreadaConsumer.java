package com.mesatech.solicitudes_service.kafka;

import com.mesatech.solicitudes_service.dto.SolicitudCreadaEvento;
import com.mesatech.solicitudes_service.service.SeguimientoService;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.messaging.handler.annotation.Header;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.stereotype.Service;

/**
 * Consumidor del topico "solicitudes.creadas" (mismo patron que VentaConsumer del profesor).
 * @Valid: si el DTO no cumple el contrato, no se llama al service y el evento va a rechazos.
 * concurrency: 3 hilos = uno por particion (configurable para la prueba de lag).
 */
@Service
public class SolicitudCreadaConsumer {

    private static final Logger log = LoggerFactory.getLogger(SolicitudCreadaConsumer.class);

    private final SeguimientoService seguimientoService;

    // Retardo artificial (ms) solo para reproducir consumer lag. Por defecto 0.
    @Value("${app.kafka.retardo-ms}")
    private long retardoMs;

    public SolicitudCreadaConsumer(SeguimientoService seguimientoService) {
        this.seguimientoService = seguimientoService;
    }

    @KafkaListener(topics = "${app.kafka.topicos.solicitud-creada}",
                   groupId = "${app.kafka.grupos.atencion}",
                   concurrency = "${app.kafka.concurrencia}")
    public void listen(
            @Valid @Payload SolicitudCreadaEvento evento,
            @Header(KafkaHeaders.RECEIVED_TOPIC) String topico,
            @Header(KafkaHeaders.RECEIVED_PARTITION) int partition,
            @Header(KafkaHeaders.OFFSET) long offset,
            @Header(value = KafkaHeaders.RECEIVED_KEY, required = false) String key,
            @Header(value = KafkaHeaders.GROUP_ID, required = false) String grupo) throws InterruptedException {

        if (retardoMs > 0) {
            Thread.sleep(retardoMs); // simula procesamiento lento (guia 3.3.2)
        }

        // aplicando la regla de negocio y guardando en RDS
        String resultado = seguimientoService.registrarAtencion(evento, partition, offset);

        log.info("KAFKA_CONSUMO servicio=solicitudes-service grupo={} topico={} particion={} offset={} key={} eventId={} resultado={}",
                grupo, topico, partition, offset, key, evento.getEventId(), resultado);
    }
}
