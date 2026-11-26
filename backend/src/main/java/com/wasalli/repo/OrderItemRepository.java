package com.wasalli.repo;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.OrderItem;

public interface OrderItemRepository extends JpaRepository<OrderItem, Long> {
}
