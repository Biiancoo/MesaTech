package com.mesatech.solicitudes_service.kafka;

import com.mesatech.solicitudes_service.dto.EstadoCambiadoEvento;
import com.mesatech.solicitudes_service.dto.SolicitudCreadaEvento;
import com.mesatech.solicitudes_service.model.Solicitud;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

import java.time.Instant;
import java.util.UUID;

/**
 * Productor Kafka de Solicitudes. Lo llama SolicitudService despues de guardar en RDS.
 * Igual que el profesor: kafkaTemplate.send(topico, key, mensaje), con key y value String.
 */
@Component
public class SolicitudEventoProducer {

    private static final Logger log = LoggerFactory.getLogger(SolicitudEventoProducer.class);

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final JsonMapper jsonMapper;

    @Value("${app.kafka.topicos.solicitud-creada}")
    private String topicoSolicitudCreada;

    @Value("${app.kafka.topicos.estado-cambiado}")
    private String topicoEstadoCambiado;

    public SolicitudEventoProducer(KafkaTemplate<String, String> kafkaTemplate, JsonMapper jsonMapper) {
        this.kafkaTemplate = kafkaTemplate;
        this.jsonMapper = jsonMapper;
    }

    public void publicarSolicitudCreada(Solicitud solicitud) {
        SolicitudCreadaEvento evento = new SolicitudCreadaEvento();
        evento.setEventId(UUID.randomUUID().toString());
        evento.setSolicitudId(solicitud.getId());
        evento.setPrioridad(solicitud.getPrioridad());
        evento.setCategoriaId(solicitud.getCategoriaId());
        evento.setFechaEvento(Instant.now());

        enviar(topicoSolicitudCreada, "solicitud-" + solicitud.getId(), evento.getEventId(), evento);
    }

    public void publicarEstadoCambiado(Solicitud solicitud, String estadoAnterior) {
        EstadoCambiadoEvento evento = new EstadoCambiadoEvento();
        evento.setEventId(UUID.randomUUID().toString());
        evento.setSolicitudId(solicitud.getId());
        evento.setEstadoAnterior(estadoAnterior);
        evento.setEstadoNuevo(solicitud.getEstado());
        evento.setFechaEvento(Instant.now());

        // Misma key "solicitud-{id}" que la creacion: todos los cambios de una solicitud
        // caen en la misma particion y se procesan en orden.
        enviar(topicoEstadoCambiado, "solicitud-" + solicitud.getId(), evento.getEventId(), evento);
    }

    // Convierte el DTO a JSON, lo envia y registra la confirmacion del broker (particion/offset) o el fallo
    private void enviar(String topico, String key, String eventId, Object evento) {
        try {
            String json = jsonMapper.writeValueAsString(evento);
            kafkaTemplate.send(topico, key, json).whenComplete((resultado, error) -> {
                if (error == null) {
                    log.info("KAFKA_ENVIO servicio=solicitudes-service topico={} particion={} offset={} key={} eventId={} resultado=CONFIRMADO",
                            topico, resultado.getRecordMetadata().partition(), resultado.getRecordMetadata().offset(), key, eventId);
                } else {
                    log.error("KAFKA_ENVIO servicio=solicitudes-service topico={} key={} eventId={} resultado=FALLIDO motivo=\"{}\"",
                            topico, key, eventId, error.getMessage());
                }
            });
        } catch (Exception error) {
            // La operacion de negocio ya quedo guardada en RDS; el fallo de Kafka solo se registra
            log.error("KAFKA_ENVIO servicio=solicitudes-service topico={} key={} eventId={} resultado=FALLIDO motivo=\"{}\"",
                    topico, key, eventId, error.getMessage());
        }
    }
}
