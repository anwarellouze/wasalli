package com.wasalli.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.OpeningHour;

public interface OpeningHourRepository extends JpaRepository<OpeningHour, Long> {
    List<OpeningHour> findByRestaurantId(Long restaurantId);
    void deleteByRestaurantId(Long restaurantId);
}
