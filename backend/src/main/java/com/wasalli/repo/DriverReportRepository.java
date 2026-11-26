package com.wasalli.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.DriverReport;

public interface DriverReportRepository extends JpaRepository<DriverReport, Long> {
    List<DriverReport> findAllByOrderByCreatedAtDesc();
    long countByDriverId(Long driverId);
}
