package com.mesatech.solicitudes_service.listener;

import com.mesatech.solicitudes_service.dto.CategoriaEventoDto;
import com.mesatech.solicitudes_service.model.CategoriaLocal;
import com.mesatech.solicitudes_service.repository.CategoriaLocalRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;

@Component
public class CategoriaListener {

    private static final Logger log = LoggerFactory.getLogger(CategoriaListener.class);

    private final CategoriaLocalRepository categoriaLocalRepository;

    public CategoriaListener(CategoriaLocalRepository categoriaLocalRepository) {
        this.categoriaLocalRepository = categoriaLocalRepository;
    }

    @RabbitListener(queues = "${app.rabbitmq.queue:solicitudes.catalogo.queue}")
    public void consumirCategoria(CategoriaEventoDto evento) {
        log.info(" [RabbitMQ Consumidor] Mensaje recibido desde cola: eventId={}, tipo={}, categoriaId={}, nombre={}",
                evento.getEventId(), evento.getTipoEvento(), evento.getCategoriaId(), evento.getNombre());

        CategoriaLocal categoriaLocal = CategoriaLocal.builder()
                .categoriaId(evento.getCategoriaId())
                .nombre(evento.getNombre())
                .descripcion(evento.getDescripcion())
                .prioridad(evento.getPrioridad())
                .fechaSincronizacion(LocalDateTime.now())
                .build();

        categoriaLocalRepository.save(categoriaLocal);

        log.info(" [RDS Solicitudes] Categoría persistida en tabla 'categorias_locales': categoriaId={}, nombre={}",
                categoriaLocal.getCategoriaId(), categoriaLocal.getNombre());
    }
}
