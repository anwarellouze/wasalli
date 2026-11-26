package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.BlockedDriver;

public interface BlockedDriverRepository extends JpaRepository<BlockedDriver, Long> {
    boolean existsByClientIdAndDriverId(Long clientId, Long driverId);
    Optional<BlockedDriver> findByClientIdAndDriverId(Long clientId, Long driverId);
    List<BlockedDriver> findByClientId(Long clientId);
}
