package com.wasalli.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.User;

public interface UserRepository extends JpaRepository<User, Long> {
    Optional<User> findByEmailIgnoreCase(String email);
    boolean existsByEmailIgnoreCase(String email);
    List<User> findByRole(Role role);
    List<User> findByRoleAndAccountStatus(Role role, AccountStatus status);
    long countByRole(Role role);
    long countByRoleAndAccountStatus(Role role, AccountStatus status);
}
