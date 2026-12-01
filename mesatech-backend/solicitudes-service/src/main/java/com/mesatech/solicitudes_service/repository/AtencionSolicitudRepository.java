package com.mesatech.solicitudes_service.repository;

import com.mesatech.solicitudes_service.model.AtencionSolicitud;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtencionSolicitudRepository extends JpaRepository<AtencionSolicitud, Long> {
    boolean existsByEventId(String eventId);
}
