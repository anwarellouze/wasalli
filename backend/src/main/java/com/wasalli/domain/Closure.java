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

import com.wasalli.domain.Enums.ClosureReason;
import com.wasalli.domain.Enums.ClosureStatus;

@Getter @Setter @Entity @Table(name = "restaurant_closures")
public class Closure {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "restaurant_id") private Restaurant restaurant;
    @Column(nullable = false) private LocalDateTime startDatetime;
    @Column(nullable = false) private LocalDateTime endDatetime;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private ClosureReason reason;
    @Column(length = 1000) private String description;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private ClosureStatus status = ClosureStatus.ACTIVE;
    @Column(nullable = false) private LocalDateTime createdAt = LocalDateTime.now();
}
