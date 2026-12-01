package com.mesatech.solicitudes_service.model;

import jakarta.persistence.*;
import lombok.Data;

import java.time.Instant;

/**
 * Resultado de la regla "Una solicitud cambia de estado" (tabla en el RDS de Solicitudes).
 */
@Entity
@Table(name = "historial_estados")
@Data
public class HistorialEstado {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 36)
    private String eventId;

    private Long solicitudId;
    private String estadoAnterior;
    private String estadoNuevo;
    private String resultado; // SALIO_DE_ATENCION o EN_SEGUIMIENTO

    private Instant fechaEvento;
    private Instant fechaRegistro;
    private Integer particion;
    private Long offsetKafka;
}
