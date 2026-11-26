package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Tip;

public interface TipRepository extends JpaRepository<Tip, Long> {
    Optional<Tip> findByOrderId(Long orderId);
    List<Tip> findByDriverId(Long driverId);
}
