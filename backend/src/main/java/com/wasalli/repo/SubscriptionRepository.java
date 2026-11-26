package com.wasalli.repo;

import java.time.LocalDate;
import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Enums.SubscriptionStatus;
import com.wasalli.domain.RestaurantSubscription;

public interface SubscriptionRepository extends JpaRepository<RestaurantSubscription, Long> {
    List<RestaurantSubscription> findByRestaurantIdOrderByEndDateDesc(Long restaurantId);
    boolean existsByRestaurantIdAndStatusAndStartDateLessThanEqualAndEndDateGreaterThanEqual(
            Long restaurantId, SubscriptionStatus status, LocalDate from, LocalDate to);
    List<RestaurantSubscription> findAllByOrderByEndDateDesc();
    List<RestaurantSubscription> findByStatusAndEndDateBefore(SubscriptionStatus status, LocalDate date);
}
