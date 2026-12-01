package com.mesatech.solicitudes_service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import lombok.Data;

import java.time.Instant;

/**
 * Contrato del topico "solicitudes.creadas".
 * No incluye titulo, descripcion ni usuario: solo lo necesario para decidir (sin datos personales).
 */
@Data
public class SolicitudCreadaEvento {

    // Identificador unico del evento (UUID de 36 caracteres)
    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = "^[0-9a-fA-F-]{36}$", message = "debe ser un UUID de 36 caracteres")
    private String eventId;

    // Entidad afectada
    @NotNull(message = "es obligatorio")
    @Positive(message = "debe ser mayor a 0")
    private Long solicitudId;

    // Dato para la regla: ALTA -> atencion PREFERENTE, el resto -> NORMAL
    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = "ALTA|MEDIA|BAJA", message = "debe ser ALTA, MEDIA o BAJA")
    private String prioridad;

    // Opcional (una solicitud puede no tener categoria), pero si viene debe ser valida
    @Positive(message = "debe ser mayor a 0")
    private Long categoriaId;

    // Momento de la operacion (UTC)
    @NotNull(message = "es obligatorio")
    private Instant fechaEvento;
}
