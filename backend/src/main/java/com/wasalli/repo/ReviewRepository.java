package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.wasalli.domain.Review;

public interface ReviewRepository extends JpaRepository<Review, Long> {
    Optional<Review> findByOrderId(Long orderId);
    List<Review> findByRestaurantId(Long restaurantId);
    List<Review> findByRestaurantIdOrderByCreatedAtDesc(Long restaurantId);
    List<Review> findByClientIdOrderByCreatedAtDesc(Long clientId);
    List<Review> findByDriverId(Long driverId);
    List<Review> findByDriverIdOrderByCreatedAtDesc(Long driverId);
    @Query("select r.restaurant.id, avg(r.restaurantRating), count(r) from Review r group by r.restaurant.id")
    List<Object[]> restaurantRatings();
    @Query("select avg(r.driverRating) from Review r where r.driver.id = :driverId and r.driverRating is not null")
    Double averageDriverRating(@Param("driverId") Long driverId);
}
