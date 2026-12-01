package com.mesatech.catalogo_service.service;

import com.mesatech.catalogo_service.dto.PrioridadCambiadaEvento;
import com.mesatech.catalogo_service.model.RevisionPrioridad;
import com.mesatech.catalogo_service.repository.RevisionPrioridadRepository;
import org.springframework.stereotype.Service;

import java.time.Instant;

/**
 * Regla 3: si el nombre cambia solo en mayusculas o espacios -> CORRECCION_FORMATO.
 *          si cambia mas que eso (ej. ALTA -> MEDIA)       -> REQUIERE_REVISION.
 */
@Service
public class RevisionPrioridadService {

    private final RevisionPrioridadRepository repository;

    public RevisionPrioridadService(RevisionPrioridadRepository repository) {
        this.repository = repository;
    }

    public String registrarCambio(PrioridadCambiadaEvento evento, int particion, long offset) {
        if (repository.existsByEventId(evento.getEventId())) {
            return "DUPLICADO_IGNORADO";
        }

        boolean soloFormato = normalizar(evento.getPrioridadAnterior())
                .equals(normalizar(evento.getPrioridadNueva()));
        String resultado = soloFormato ? "CORRECCION_FORMATO" : "REQUIERE_REVISION";

        RevisionPrioridad revision = new RevisionPrioridad();
        revision.setEventId(evento.getEventId());
        revision.setCategoriaId(evento.getCategoriaId());
        revision.setPrioridadAnterior(evento.getPrioridadAnterior());
        revision.setPrioridadNueva(evento.getPrioridadNueva());
        revision.setResultado(resultado);
        revision.setFechaEvento(evento.getFechaEvento());
        revision.setFechaRegistro(Instant.now());
        revision.setParticion(particion);
        revision.setOffsetKafka(offset);
        repository.save(revision);

        return "GUARDADO decision=" + resultado;
    }

    // Quita todos los espacios y pasa a minusculas: " Alta " y "ALTA" quedan iguales ("alta")
    private String normalizar(String nombre) {
        return nombre.replaceAll("\\s+", "").toLowerCase();
    }
}
