package com.wasalli.repo;

import java.util.Collection;
import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Closure;
import com.wasalli.domain.Enums.ClosureStatus;

public interface ClosureRepository extends JpaRepository<Closure, Long> {
    List<Closure> findByRestaurantIdOrderByStartDatetimeDesc(Long restaurantId);
    List<Closure> findByRestaurantIdAndStatusNot(Long restaurantId, ClosureStatus status);
    List<Closure> findByStatusIn(Collection<ClosureStatus> statuses);
    List<Closure> findAllByOrderByStartDatetimeDesc();
}
