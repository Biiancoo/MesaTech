package com.mesatech.catalogo_service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.time.Instant;

/**
 * Contrato del topico "catalogo.prioridad-cambiada".
 * Se origina al cambiar la prioridad de una categoria (PUT /v1/catalogo/categorias/{id}).
 */
@Data
public class PrioridadCambiadaEvento {

    @NotBlank(message = "es obligatorio")
    @Pattern(regexp = "^[0-9a-fA-F-]{36}$", message = "debe ser un UUID de 36 caracteres")
    private String eventId;

    // Entidad afectada
    @NotNull(message = "es obligatorio")
    @Positive(message = "debe ser mayor a 0")
    private Long categoriaId;

    // Nombres de prioridad: solo letras y espacios (los espacios importan para la regla de formato)
    @NotBlank(message = "es obligatorio")
    @Size(max = 30, message = "admite maximo 30 caracteres")
    @Pattern(regexp = "^[\\p{L} ]+$", message = "solo admite letras y espacios")
    private String prioridadAnterior;

    @NotBlank(message = "es obligatorio")
    @Size(max = 30, message = "admite maximo 30 caracteres")
    @Pattern(regexp = "^[\\p{L} ]+$", message = "solo admite letras y espacios")
    private String prioridadNueva;

    @NotNull(message = "es obligatorio")
    private Instant fechaEvento;
}
