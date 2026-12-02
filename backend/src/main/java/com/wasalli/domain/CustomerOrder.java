package com.wasalli.domain;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.PaymentMethod;

@Getter @Setter @Entity @Table(name = "orders")
public class CustomerOrder {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "client_id") private User client;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "restaurant_id") private Restaurant restaurant;
    @Column(nullable = false) private String deliveryAddress;
    private Double deliveryLat;
    private Double deliveryLng;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private OrderStatus status = OrderStatus.PENDING;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private PaymentMethod paymentMethod;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal subtotal = BigDecimal.ZERO;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal deliveryFee = BigDecimal.ZERO;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal discount = BigDecimal.ZERO;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal tip = BigDecimal.ZERO;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal total = BigDecimal.ZERO;
    @Column(length = 500) private String note;
    private Long redemptionId;
    @Column(length = 32) private String promotionCode;
    @Column(length = 255) private String rejectionReason;
    private LocalDateTime deliveredAt;
    @Column(nullable = false) private LocalDateTime createdAt = LocalDateTime.now();
    @Column(nullable = false) private LocalDateTime updatedAt = LocalDateTime.now();
    @OneToMany(mappedBy = "order", cascade = CascadeType.ALL, orphanRemoval = true) private List<OrderItem> items = new ArrayList<>();
}
