package com.mesatech.catalogo_service.publisher;

import com.mesatech.catalogo_service.dto.CategoriaEventoDto;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.AmqpException;
import org.springframework.amqp.core.MessageDeliveryMode;
import org.springframework.amqp.rabbit.connection.CorrelationData;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

@Component
public class CategoriaPublisher {

    private static final Logger log = LoggerFactory.getLogger(CategoriaPublisher.class);

    private final RabbitTemplate rabbitTemplate;

    @Value("${app.rabbitmq.exchange:catalogo.exchange}")
    private String exchange;

    @Value("${app.rabbitmq.routing-key:categoria.creada}")
    private String routingKey;

    public CategoriaPublisher(RabbitTemplate rabbitTemplate) {
        this.rabbitTemplate = rabbitTemplate;
    }

    public void publicarCategoria(CategoriaEventoDto evento) {
        CorrelationData correlationData = new CorrelationData(evento.getEventId());

        log.info("Publicando categoría en RabbitMQ: exchange={}, routingKey={}, eventId={}, categoriaId={}",
                exchange, routingKey, evento.getEventId(), evento.getCategoriaId());

        rabbitTemplate.convertAndSend(
                exchange,
                routingKey,
                evento,
                message -> {
                    message.getMessageProperties().setDeliveryMode(MessageDeliveryMode.PERSISTENT);
                    message.getMessageProperties().setMessageId(correlationData.getId());
                    return message;
                },
                correlationData
        );

        try {
            CorrelationData.Confirm confirm = correlationData.getFuture().get(10, TimeUnit.SECONDS);

            if (!confirm.ack()) {
                throw new AmqpException("RabbitMQ no confirmó la publicación: " + confirm.reason());
            }

            if (correlationData.getReturned() != null) {
                throw new AmqpException("RabbitMQ no pudo dirigir el mensaje a ninguna cola");
            }

            log.info("Confirmación ACK recibida de RabbitMQ para eventId={}", evento.getEventId());

        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AmqpException("Se interrumpió la espera de confirmación de RabbitMQ", e);
        } catch (ExecutionException | TimeoutException e) {
            throw new AmqpException("No se pudo confirmar la publicación en RabbitMQ (timeout o error)", e);
        }
    }
}
