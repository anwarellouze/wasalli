package com.wasalli.domain;

import java.time.LocalDateTime;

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
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

import com.wasalli.domain.Enums.DelayReason;

@Getter @Setter @Entity @Table(name = "delivery_incidents")
public class DeliveryIncident {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "delivery_id") private Delivery delivery;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private DelayReason reason;
    @Column(length = 1000) private String description;
    private Integer delayMinutes;
    @Column(nullable = false) private LocalDateTime createdAt = LocalDateTime.now();
}
