package com.wasalli.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.DriverWithdrawal;

public interface DriverWithdrawalRepository extends JpaRepository<DriverWithdrawal, Long> {
    List<DriverWithdrawal> findByDriverIdOrderByCreatedAtDesc(Long driverId);
}
