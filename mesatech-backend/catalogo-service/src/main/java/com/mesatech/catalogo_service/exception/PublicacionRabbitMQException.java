package com.mesatech.catalogo_service.exception;

public class PublicacionRabbitMQException extends RuntimeException {
    private final Long categoriaId;

    public PublicacionRabbitMQException(String mensaje, Long categoriaId, Throwable cause) {
        super(mensaje, cause);
        this.categoriaId = categoriaId;
    }

    public Long getCategoriaId() {
        return categoriaId;
    }
}
