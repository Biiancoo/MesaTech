package com.mesatech.catalogo_service.model;

import jakarta.persistence.*;
import lombok.Data;

import java.time.Instant;

/**
 * Resultado de la regla "Cambia el nombre de una prioridad" (tabla en el RDS de Catalogo).
 */
@Entity
@Table(name = "revisiones_prioridad")
@Data
public class RevisionPrioridad {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    // unique = true: un evento repetido no se registra dos veces (idempotencia)
    @Column(nullable = false, unique = true, length = 36)
    private String eventId;

    private Long categoriaId;
    private String prioridadAnterior;
    private String prioridadNueva;
    private String resultado; // REQUIERE_REVISION o CORRECCION_FORMATO

    private Instant fechaEvento;
    private Instant fechaRegistro;
    private Integer particion;
    private Long offsetKafka;
}
