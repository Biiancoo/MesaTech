package com.mesatech.solicitudes_service.kafka;

import com.mesatech.solicitudes_service.dto.EstadoCambiadoEvento;
import com.mesatech.solicitudes_service.service.SeguimientoService;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.messaging.handler.annotation.Header;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.stereotype.Service;

/**
 * Consumidor del topico "solicitudes.estado-cambiado".
 */
@Service
public class EstadoCambiadoConsumer {

    private static final Logger log = LoggerFactory.getLogger(EstadoCambiadoConsumer.class);

    private final SeguimientoService seguimientoService;

    public EstadoCambiadoConsumer(SeguimientoService seguimientoService) {
        this.seguimientoService = seguimientoService;
    }

    @KafkaListener(topics = "${app.kafka.topicos.estado-cambiado}",
                   groupId = "${app.kafka.grupos.seguimiento}",
                   concurrency = "${app.kafka.concurrencia}")
    public void listen(
            @Valid @Payload EstadoCambiadoEvento evento,
            @Header(KafkaHeaders.RECEIVED_TOPIC) String topico,
            @Header(KafkaHeaders.RECEIVED_PARTITION) int partition,
            @Header(KafkaHeaders.OFFSET) long offset,
            @Header(value = KafkaHeaders.RECEIVED_KEY, required = false) String key,
            @Header(value = KafkaHeaders.GROUP_ID, required = false) String grupo) {

        String resultado = seguimientoService.registrarCambioEstado(evento, partition, offset);

        log.info("KAFKA_CONSUMO servicio=solicitudes-service grupo={} topico={} particion={} offset={} key={} eventId={} resultado={}",
                grupo, topico, partition, offset, key, evento.getEventId(), resultado);
    }
}
