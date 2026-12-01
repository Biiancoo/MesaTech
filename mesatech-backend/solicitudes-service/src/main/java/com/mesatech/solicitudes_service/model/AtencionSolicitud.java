package com.mesatech.solicitudes_service.model;

import jakarta.persistence.*;
import lombok.Data;

import java.time.Instant;

/**
 * Resultado de la regla "Se crea una solicitud" (tabla en el RDS de Solicitudes).
 * Guarda tambien particion y offset para relacionar la fila con el log y con Kafka.
 */
@Entity
@Table(name = "atencion_solicitudes")
@Data
public class AtencionSolicitud {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    // unique = true: si Kafka entrega el mismo evento dos veces, no se duplica (idempotencia)
    @Column(nullable = false, unique = true, length = 36)
    private String eventId;

    private Long solicitudId;
    private String prioridad;
    private String tipoAtencion; // PREFERENTE o NORMAL

    private Instant fechaEvento;
    private Instant fechaRegistro;
    private Integer particion;
    private Long offsetKafka;
}
