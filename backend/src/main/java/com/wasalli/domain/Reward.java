package com.wasalli.domain;

import java.math.BigDecimal;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

import com.wasalli.domain.Enums.RewardType;

@Getter @Setter @Entity @Table(name = "rewards")
public class Reward {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false) private String name;
    private int pointsCost;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private RewardType type;
    @Column(name = "reward_value", nullable = false, precision = 12, scale = 3) private BigDecimal value = BigDecimal.ZERO;
    private boolean active = true;
}
