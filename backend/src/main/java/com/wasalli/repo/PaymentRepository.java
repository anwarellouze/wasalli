package com.wasalli.repo;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Payment;

public interface PaymentRepository extends JpaRepository<Payment, Long> {
    Optional<Payment> findByOrderId(Long orderId);
}
