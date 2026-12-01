package com.mesatech.catalogo_service.kafka;

import com.mesatech.catalogo_service.dto.PrioridadCambiadaEvento;
import com.mesatech.catalogo_service.service.RevisionPrioridadService;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.messaging.handler.annotation.Header;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.stereotype.Service;

/**
 * Consumidor del topico "catalogo.prioridad-cambiada".
 */
@Service
public class PrioridadCambiadaConsumer {

    private static final Logger log = LoggerFactory.getLogger(PrioridadCambiadaConsumer.class);

    private final RevisionPrioridadService revisionService;

    public PrioridadCambiadaConsumer(RevisionPrioridadService revisionService) {
        this.revisionService = revisionService;
    }

    @KafkaListener(topics = "${app.kafka.topicos.prioridad-cambiada}",
                   groupId = "${app.kafka.grupos.revision}",
                   concurrency = "${app.kafka.concurrencia}")
    public void listen(
            @Valid @Payload PrioridadCambiadaEvento evento,
            @Header(KafkaHeaders.RECEIVED_TOPIC) String topico,
            @Header(KafkaHeaders.RECEIVED_PARTITION) int partition,
            @Header(KafkaHeaders.OFFSET) long offset,
            @Header(value = KafkaHeaders.RECEIVED_KEY, required = false) String key,
            @Header(value = KafkaHeaders.GROUP_ID, required = false) String grupo) {

        String resultado = revisionService.registrarCambio(evento, partition, offset);

        log.info("KAFKA_CONSUMO servicio=catalogo-service grupo={} topico={} particion={} offset={} key={} eventId={} resultado={}",
                grupo, topico, partition, offset, key, evento.getEventId(), resultado);
    }
}
