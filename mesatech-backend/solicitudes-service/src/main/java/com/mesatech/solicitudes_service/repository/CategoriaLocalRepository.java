package com.mesatech.solicitudes_service.repository;

import com.mesatech.solicitudes_service.model.CategoriaLocal;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface CategoriaLocalRepository extends JpaRepository<CategoriaLocal, Long> {
}
