package com.mesatech.solicitudes_service.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Entity
@Table(name = "categorias_locales")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CategoriaLocal {

    @Id
    @Column(name = "categoria_id", nullable = false)
    private Long categoriaId;

    @Column(nullable = false)
    private String nombre;

    private String descripcion;

    private String prioridad;

    @Column(name = "fecha_sincronizacion")
    private LocalDateTime fechaSincronizacion;
}
