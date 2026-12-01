package com.mesatech.solicitudes_service.repository;

import com.mesatech.solicitudes_service.model.HistorialEstado;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HistorialEstadoRepository extends JpaRepository<HistorialEstado, Long> {
    boolean existsByEventId(String eventId);
}
