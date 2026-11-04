package com.mesatech.solicitudes_service.config;

import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.support.converter.JacksonJsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class RabbitMQConfig {

    @Value("${app.rabbitmq.exchange:catalogo.exchange}")
    private String exchangeName;

    @Value("${app.rabbitmq.queue:solicitudes.catalogo.queue}")
    private String queueName;

    @Value("${app.rabbitmq.routing-key:categoria.creada}")
    private String routingKey;

    @Bean
    public DirectExchange catalogoExchange() {
        return new DirectExchange(exchangeName, true, false);
    }

    @Bean
    public Queue solicitudesQueue() {
        return QueueBuilder.durable(queueName).build();
    }

    @Bean
    public Binding bindingSolicitudes(Queue solicitudesQueue, DirectExchange catalogoExchange) {
        return BindingBuilder.bind(solicitudesQueue)
                .to(catalogoExchange)
                .with(routingKey);
    }

    @Bean
    public MessageConverter jsonMessageConverter() {
        return new JacksonJsonMessageConverter();
    }
}
