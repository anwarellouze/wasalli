package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Enums.RestaurantStatus;
import com.wasalli.domain.Restaurant;

public interface RestaurantRepository extends JpaRepository<Restaurant, Long> {
    List<Restaurant> findByStatus(RestaurantStatus status);
    Optional<Restaurant> findByOwnerId(Long ownerId);
}
