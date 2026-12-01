package com.mesatech.catalogo_service.repository;

import com.mesatech.catalogo_service.model.RevisionPrioridad;
import org.springframework.data.jpa.repository.JpaRepository;

public interface RevisionPrioridadRepository extends JpaRepository<RevisionPrioridad, Long> {
    boolean existsByEventId(String eventId);
}
