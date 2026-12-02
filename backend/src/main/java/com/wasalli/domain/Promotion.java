package com.wasalli.domain;

import java.math.BigDecimal;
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
import jakarta.persistence.UniqueConstraint;
import lombok.Getter;
import lombok.Setter;

import com.wasalli.domain.Enums.PromotionType;

@Getter @Setter @Entity
@Table(name = "promotions", uniqueConstraints = @UniqueConstraint(
        name = "uk_promotions_restaurant_code", columnNames = {"restaurant_id", "code"}))
public class Promotion {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "restaurant_id") private Restaurant restaurant;
    @Column(nullable = false, length = 32) private String code;
    @Column(length = 120) private String description;
    @Enumerated(EnumType.STRING) @Column(name = "promotion_type", nullable = false, length = 16) private PromotionType type;
    @Column(name = "discount_value", nullable = false, precision = 12, scale = 3) private BigDecimal value;
    @Column(nullable = false) private LocalDateTime expiresAt;
    @Column(nullable = false) private boolean active = true;
    @Column(nullable = false) private LocalDateTime createdAt;
}
