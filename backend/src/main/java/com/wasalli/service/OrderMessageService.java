package com.wasalli.service;

import java.util.List;
import java.util.Set;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Delivery;
import com.wasalli.domain.OrderMessage;
import com.wasalli.dto.Dtos.MessageRequest;
import com.wasalli.dto.Dtos.OrderMessageDto;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.repo.DeliveryRepository;
import com.wasalli.repo.OrderMessageRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.web.ApiException;

@Service
public class OrderMessageService {
    private static final Set<OrderStatus> ACTIVE = Set.of(
            OrderStatus.ASSIGNED, OrderStatus.PICKED_UP, OrderStatus.ON_DELIVERY);

    private final OrderRepository orders;
    private final DeliveryRepository deliveries;
    private final OrderMessageRepository messages;
    private final NotificationService notifications;
    private final OpeningService opening;

    public OrderMessageService(OrderRepository orders, DeliveryRepository deliveries, OrderMessageRepository messages,
                               NotificationService notifications, OpeningService opening) {
        this.orders = orders;
        this.deliveries = deliveries;
        this.messages = messages;
        this.notifications = notifications;
        this.opening = opening;
    }

    @Transactional(readOnly = true)
    public List<OrderMessageDto> clientMessages(Long clientId, Long orderId) {
        CustomerOrder order = clientOrder(clientId, orderId);
        assignedDelivery(orderId);
        return messages.findByOrderIdOrderBySentAtAscIdAsc(orderId).stream().map(this::dto).toList();
    }

    @Transactional
    public OrderMessageDto sendFromClient(Long clientId, Long orderId, MessageRequest request) {
        CustomerOrder order = clientOrder(clientId, orderId);
        Delivery delivery = activeDelivery(orderId);
        return save(order, order.getClient(), delivery.getDriver(), request);
    }

    @Transactional(readOnly = true)
    public List<OrderMessageDto> driverMessages(Long driverId, Long orderId) {
        assignedDelivery(driverId, orderId);
        return messages.findByOrderIdOrderBySentAtAscIdAsc(orderId).stream().map(this::dto).toList();
    }

    @Transactional
    public OrderMessageDto sendFromDriver(Long driverId, Long orderId, MessageRequest request) {
        Delivery delivery = activeDelivery(driverId, orderId);
        return save(delivery.getOrder(), delivery.getDriver(), delivery.getOrder().getClient(), request);
    }

    private OrderMessageDto save(CustomerOrder order, com.wasalli.domain.User sender, com.wasalli.domain.User recipient,
                                MessageRequest request) {
        OrderMessage message = new OrderMessage();
        message.setOrder(order);
        message.setSender(sender);
        message.setBody(request.body().trim());
        message.setSentAt(opening.now());
        message = messages.save(message);
        notifications.notify(recipient, "Nouveau message", "Nouveau message pour la commande #" + order.getId());
        return dto(message);
    }

    private CustomerOrder clientOrder(Long clientId, Long orderId) {
        return orders.findById(orderId).filter(order -> order.getClient().getId().equals(clientId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
    }

    private Delivery assignedDelivery(Long orderId) {
        return deliveries.findByOrderId(orderId).orElseThrow(() -> ApiException.conflict("Aucun livreur n'est affecté à cette commande"));
    }

    private Delivery activeDelivery(Long orderId) {
        Delivery delivery = assignedDelivery(orderId);
        if (!ACTIVE.contains(delivery.getOrder().getStatus())) {
            throw ApiException.conflict("La conversation est disponible pendant la livraison");
        }
        return delivery;
    }

    private Delivery assignedDelivery(Long driverId, Long orderId) {
        return deliveries.findByOrderId(orderId).filter(delivery -> delivery.getDriver().getId().equals(driverId))
                .orElseThrow(() -> ApiException.notFound("Livraison"));
    }

    private Delivery activeDelivery(Long driverId, Long orderId) {
        Delivery delivery = assignedDelivery(driverId, orderId);
        if (!ACTIVE.contains(delivery.getOrder().getStatus())) {
            throw ApiException.conflict("La conversation est disponible pendant la livraison");
        }
        return delivery;
    }

    private OrderMessageDto dto(OrderMessage message) {
        return new OrderMessageDto(message.getId(), message.getOrder().getId(), message.getSender().getId(),
                message.getSender().getFullName(), message.getBody(), message.getSentAt());
    }
}
