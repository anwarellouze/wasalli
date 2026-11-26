package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.RewardRedemption;

public interface RewardRedemptionRepository extends JpaRepository<RewardRedemption, Long> {
    List<RewardRedemption> findByUserIdAndUsedFalse(Long userId);
    Optional<RewardRedemption> findByIdAndUserId(Long id, Long userId);
}
