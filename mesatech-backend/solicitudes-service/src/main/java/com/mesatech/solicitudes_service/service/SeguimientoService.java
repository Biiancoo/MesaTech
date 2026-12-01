package com.mesatech.solicitudes_service.service;

import com.mesatech.solicitudes_service.dto.EstadoCambiadoEvento;
import com.mesatech.solicitudes_service.dto.SolicitudCreadaEvento;
import com.mesatech.solicitudes_service.model.AtencionSolicitud;
import com.mesatech.solicitudes_service.model.HistorialEstado;
import com.mesatech.solicitudes_service.repository.AtencionSolicitudRepository;
import com.mesatech.solicitudes_service.repository.HistorialEstadoRepository;
import org.springframework.stereotype.Service;

import java.time.Instant;

/**
 * Reglas de negocio de los eventos Kafka de Solicitudes.
 * Cada metodo aplica la regla, guarda en el RDS de Solicitudes y devuelve la decision para el log.
 */
@Service
public class SeguimientoService {

    private final AtencionSolicitudRepository atencionRepository;
    private final HistorialEstadoRepository historialRepository;

    public SeguimientoService(AtencionSolicitudRepository atencionRepository,
                              HistorialEstadoRepository historialRepository) {
        this.atencionRepository = atencionRepository;
        this.historialRepository = historialRepository;
    }

    // Regla 1: prioridad ALTA -> atencion PREFERENTE; MEDIA o BAJA -> NORMAL
    public String registrarAtencion(SolicitudCreadaEvento evento, int particion, long offset) {
        if (atencionRepository.existsByEventId(evento.getEventId())) {
            return "DUPLICADO_IGNORADO"; // ya se proceso este evento
        }

        String tipoAtencion = "ALTA".equals(evento.getPrioridad()) ? "PREFERENTE" : "NORMAL";

        AtencionSolicitud atencion = new AtencionSolicitud();
        atencion.setEventId(evento.getEventId());
        atencion.setSolicitudId(evento.getSolicitudId());
        atencion.setPrioridad(evento.getPrioridad());
        atencion.setTipoAtencion(tipoAtencion);
        atencion.setFechaEvento(evento.getFechaEvento());
        atencion.setFechaRegistro(Instant.now());
        atencion.setParticion(particion);
        atencion.setOffsetKafka(offset);
        atencionRepository.save(atencion);

        return "GUARDADO decision=" + tipoAtencion;
    }

    // Regla 2: pasa a RESUELTA o CERRADA -> SALIO_DE_ATENCION; cualquier otro cambio -> EN_SEGUIMIENTO
    public String registrarCambioEstado(EstadoCambiadoEvento evento, int particion, long offset) {
        if (historialRepository.existsByEventId(evento.getEventId())) {
            return "DUPLICADO_IGNORADO";
        }

        boolean salioDeAtencion = "RESUELTA".equals(evento.getEstadoNuevo())
                || "CERRADA".equals(evento.getEstadoNuevo());
        String resultado = salioDeAtencion ? "SALIO_DE_ATENCION" : "EN_SEGUIMIENTO";

        HistorialEstado historial = new HistorialEstado();
        historial.setEventId(evento.getEventId());
        historial.setSolicitudId(evento.getSolicitudId());
        historial.setEstadoAnterior(evento.getEstadoAnterior());
        historial.setEstadoNuevo(evento.getEstadoNuevo());
        historial.setResultado(resultado);
        historial.setFechaEvento(evento.getFechaEvento());
        historial.setFechaRegistro(Instant.now());
        historial.setParticion(particion);
        historial.setOffsetKafka(offset);
        historialRepository.save(historial);

        return "GUARDADO decision=" + resultado;
    }
}
