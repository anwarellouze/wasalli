package com.wasalli.domain;

import java.time.LocalDateTime;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;

@Getter @Setter @Entity @Table(name = "password_reset_codes")
public class PasswordResetCode {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false) private String email;
    @Column(nullable = false, length = 10) private String code;
    @Column(nullable = false) private LocalDateTime expiresAt;
    @Column(nullable = false) private boolean verified = false;
    @Column(nullable = false) private LocalDateTime createdAt = LocalDateTime.now();
}
