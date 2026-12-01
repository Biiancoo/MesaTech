package com.mesatech.solicitudes_service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import lombok.Data;

import java.time.Instant;

/**
 * Contrato del topico "solicitudes.estado-cambiado".
 * Lleva el estado anterior y el nuevo para que el historial los muestre.
 */
@Data
public class EstadoCambiadoEvento {

    private static final String ESTADOS = "CREADA|ASIGNADA|EN_PROCESO|RESUELTA|CERRADA|CANCELADA";

    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = "^[0-9a-fA-F-]{36}$", message = "debe ser un UUID de 36 caracteres")
    private String eventId;

    @NotNull(message = "es obligatorio")
    @Positive(message = "debe ser mayor a 0")
    private Long solicitudId;

    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = ESTADOS, message = "debe ser un estado valido de MesaTech")
    private String estadoAnterior;

    // Dato para la regla: RESUELTA o CERRADA -> SALIO_DE_ATENCION, el resto -> EN_SEGUIMIENTO
    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = ESTADOS, message = "debe ser un estado valido de MesaTech")
    private String estadoNuevo;

    @NotNull(message = "es obligatorio")
    private Instant fechaEvento;
}
