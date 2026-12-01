package com.mesatech.catalogo_service.service;

import com.mesatech.catalogo_service.dto.CategoriaEventoDto;
import com.mesatech.catalogo_service.exception.PublicacionRabbitMQException;
import com.mesatech.catalogo_service.kafka.PrioridadEventoProducer;
import com.mesatech.catalogo_service.model.Categoria;
import com.mesatech.catalogo_service.publisher.CategoriaPublisher;
import com.mesatech.catalogo_service.repository.CategoriaRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.AmqpException;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class CategoriaService {

    private static final Logger log = LoggerFactory.getLogger(CategoriaService.class);

    private final CategoriaRepository repository;
    private final CategoriaPublisher publisher;
    private final PrioridadEventoProducer prioridadProducer;

    public CategoriaService(CategoriaRepository repository, CategoriaPublisher publisher,
                            PrioridadEventoProducer prioridadProducer) {
        this.repository = repository;
        this.publisher = publisher;
        this.prioridadProducer = prioridadProducer;
    }

    public List<Categoria> obtenerTodas() {
        return repository.findAll();
    }

    public Categoria crear(Categoria categoria) {
        // 1. Persistencia obligatoria en RDS Catálogo
        Categoria guardada = repository.save(categoria);
        log.info("Categoría persistida en RDS Catálogo con id={}", guardada.getId());

        // 2. Construcción del evento según contrato MesaTech
        CategoriaEventoDto evento = CategoriaEventoDto.builder()
                .eventId(UUID.randomUUID().toString())
                .tipoEvento("CATEGORIA_CREADA")
                .fechaEvento(LocalDateTime.now().format(DateTimeFormatter.ISO_LOCAL_DATE_TIME))
                .categoriaId(guardada.getId())
                .nombre(guardada.getNombre())
                .descripcion(guardada.getDescripcion())
                .prioridad(guardada.getPrioridad())
                .build();

        // 3. Publicación hacia RabbitMQ con confirmación
        try {
            publisher.publicarCategoria(evento);
        } catch (AmqpException ex) {
            log.error("Fallo de publicación en RabbitMQ para categoría id={}: {}", guardada.getId(), ex.getMessage());
            throw new PublicacionRabbitMQException(
                    "Error al publicar evento en RabbitMQ: " + ex.getMessage(),
                    guardada.getId(),
                    ex
            );
        }

        return guardada;
    }

    public Optional<Categoria> actualizar(Long id, Categoria datos) {
        return repository.findById(id).map(categoria -> {
            String prioridadAnterior = categoria.getPrioridad(); // EP3: se guarda antes de cambiarla
            categoria.setNombre(datos.getNombre());
            categoria.setDescripcion(datos.getDescripcion());
            categoria.setPrioridad(datos.getPrioridad());
            Categoria guardada = repository.save(categoria);

            // EP3: si cambio el nombre de la prioridad, la operacion real origina el evento Kafka
            if (prioridadAnterior != null && guardada.getPrioridad() != null
                    && !prioridadAnterior.equals(guardada.getPrioridad())) {
                prioridadProducer.publicarPrioridadCambiada(guardada, prioridadAnterior);
            }
            return guardada;
        });
    }

    public boolean eliminar(Long id) {
        if (!repository.existsById(id)) {
            return false;
        }
        repository.deleteById(id);
        return true;
    }
}
