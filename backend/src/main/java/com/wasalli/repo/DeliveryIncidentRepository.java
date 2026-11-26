package com.wasalli.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.DeliveryIncident;

public interface DeliveryIncidentRepository extends JpaRepository<DeliveryIncident, Long> {
    List<DeliveryIncident> findAllByOrderByCreatedAtDesc();
}
