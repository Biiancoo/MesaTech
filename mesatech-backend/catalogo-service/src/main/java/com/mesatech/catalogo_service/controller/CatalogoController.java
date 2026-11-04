package com.mesatech.catalogo_service.controller;

import com.mesatech.catalogo_service.exception.PublicacionRabbitMQException;
import com.mesatech.catalogo_service.model.Categoria;
import com.mesatech.catalogo_service.service.CategoriaService;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/v1/catalogo")
public class CatalogoController {

    private final CategoriaService service;

    public CatalogoController(CategoriaService service) {
        this.service = service;
    }

    @GetMapping("/categorias")
    public List<Categoria> obtenerCategorias() {
        return service.obtenerTodas();
    }

    @PostMapping("/categorias")
    public ResponseEntity<Categoria> crearCategoria(@RequestBody Categoria categoria) {
        Categoria creada = service.crear(categoria);
        return ResponseEntity.status(HttpStatus.CREATED).body(creada);
    }

    @PutMapping("/categorias/{id}")
    public ResponseEntity<Categoria> actualizarCategoria(@PathVariable Long id, @RequestBody Categoria categoria) {
        return service.actualizar(id, categoria)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @DeleteMapping("/categorias/{id}")
    public ResponseEntity<Void> eliminarCategoria(@PathVariable Long id) {
        return service.eliminar(id)
                ? ResponseEntity.noContent().build()
                : ResponseEntity.notFound().build();
    }

    @ExceptionHandler(PublicacionRabbitMQException.class)
    public ResponseEntity<Map<String, Object>> manejarFalloRabbitMQ(PublicacionRabbitMQException ex) {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(Map.of(
                "error", ex.getMessage(),
                "categoriaId", ex.getCategoriaId(),
                "advertencia", "La categoría fue guardada en RDS Catálogo, pero la publicación en RabbitMQ no pudo ser confirmada."
        ));
    }
}
