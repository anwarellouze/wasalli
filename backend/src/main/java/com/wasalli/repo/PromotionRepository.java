package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Promotion;

public interface PromotionRepository extends JpaRepository<Promotion, Long> {
    List<Promotion> findByRestaurantIdOrderByCreatedAtDesc(Long restaurantId);
    Optional<Promotion> findByRestaurantIdAndCode(Long restaurantId, String code);
    Optional<Promotion> findByIdAndRestaurantId(Long id, Long restaurantId);
    boolean existsByRestaurantIdAndCode(Long restaurantId, String code);
}
