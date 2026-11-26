package com.wasalli.repo;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.DeliveryTracking;

public interface DeliveryTrackingRepository extends JpaRepository<DeliveryTracking, Long> {
    Optional<DeliveryTracking> findFirstByDeliveryIdOrderByRecordedAtDesc(Long deliveryId);
}
