package com.wasalli.domain;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.HashSet;
import java.util.Set;

import jakarta.persistence.Column;
import jakarta.persistence.CollectionTable;
import jakarta.persistence.ElementCollection;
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

import com.wasalli.domain.Enums.RestaurantStatus;

@Getter @Setter @Entity @Table(name = "restaurants")
public class Restaurant {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "owner_id") private User owner;
    @Column(nullable = false) private String name;
    @Column(length = 2000) private String description;
    private String address;
    private String phone;
    private String imageUrl;
    private Double latitude;
    private Double longitude;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private RestaurantStatus status = RestaurantStatus.ACTIVE;
    @Column(nullable = false, precision = 12, scale = 3) private BigDecimal deliveryFee = new BigDecimal("3.000");
    @Column(nullable = false) private int prepMinutes = 20;
    @Column(nullable = false) private LocalDateTime createdAt = LocalDateTime.now();

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "restaurant_types", joinColumns = @JoinColumn(name = "restaurant_id"))
    @Column(name = "type_name") private Set<String> types = new HashSet<>();

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "restaurant_cuisines", joinColumns = @JoinColumn(name = "restaurant_id"))
    @Column(name = "cuisine_name") private Set<String> cuisines = new HashSet<>();

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "restaurant_specialties", joinColumns = @JoinColumn(name = "restaurant_id"))
    @Column(name = "specialty_name") private Set<String> specialties = new HashSet<>();
}
