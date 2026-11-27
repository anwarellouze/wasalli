package com.wasalli.repo;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Enums.SocialProvider;
import com.wasalli.domain.SocialIdentity;

public interface SocialIdentityRepository extends JpaRepository<SocialIdentity, Long> {
    Optional<SocialIdentity> findByProviderAndSubject(SocialProvider provider, String subject);
}
