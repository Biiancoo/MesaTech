package com.mesatech.solicitudes_service.service;

import com.mesatech.solicitudes_service.model.CategoriaLocal;
import com.mesatech.solicitudes_service.model.Solicitud;
import com.mesatech.solicitudes_service.repository.CategoriaLocalRepository;
import com.mesatech.solicitudes_service.repository.SolicitudRepository;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

@Service
public class SolicitudService {

    private static final Map<String, Set<String>> TRANSICIONES_VALIDAS = Map.of(
            "CREADA", Set.of("ASIGNADA", "CANCELADA"),
            "ASIGNADA", Set.of("EN_PROCESO", "CANCELADA"),
            "EN_PROCESO", Set.of("RESUELTA", "CANCELADA"),
            "RESUELTA", Set.of("CERRADA"),
            "CERRADA", Set.of(),
            "CANCELADA", Set.of()
    );

    private final SolicitudRepository repository;
    private final CategoriaLocalRepository categoriaLocalRepository;

    public SolicitudService(SolicitudRepository repository, CategoriaLocalRepository categoriaLocalRepository) {
        this.repository = repository;
        this.categoriaLocalRepository = categoriaLocalRepository;
    }

    public List<Solicitud> obtenerTodas() {
        return repository.findAll();
    }

    public List<Solicitud> obtenerPorUsuario(String usuarioId) {
        return repository.findByUsuarioId(usuarioId);
    }

    public List<CategoriaLocal> obtenerCategoriasLocales() {
        return categoriaLocalRepository.findAll();
    }

    public Solicitud crear(Solicitud solicitud) {
        if (solicitud.getCategoriaId() != null) {
            if (!categoriaLocalRepository.existsById(solicitud.getCategoriaId())) {
                throw new CategoriaNoSincronizadaException(
                        "La categoría ID " + solicitud.getCategoriaId() + " no está disponible en la réplica local de Solicitudes");
            }
        }
        solicitud.setEstado("CREADA");
        return repository.save(solicitud);
    }

    public Optional<Solicitud> cambiarEstado(Long id, String nuevoEstado) {
        return repository.findById(id).map(solicitud -> {
            validarTransicion(solicitud.getEstado(), nuevoEstado);
            solicitud.setEstado(nuevoEstado);
            return repository.save(solicitud);
        });
    }

    private void validarTransicion(String estadoActual, String nuevoEstado) {
        Set<String> permitidos = TRANSICIONES_VALIDAS.get(estadoActual);
        if (permitidos == null || !permitidos.contains(nuevoEstado)) {
            throw new EstadoInvalidoException(
                    "No se puede pasar de " + estadoActual + " a " + nuevoEstado);
        }
    }

    public static class EstadoInvalidoException extends RuntimeException {
        public EstadoInvalidoException(String mensaje) {
            super(mensaje);
        }
    }

    public static class CategoriaNoSincronizadaException extends RuntimeException {
        public CategoriaNoSincronizadaException(String mensaje) {
            super(mensaje);
        }
    }
}
