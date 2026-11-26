package com.wasalli.repo;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.ProductOptionValue;

public interface ProductOptionValueRepository extends JpaRepository<ProductOptionValue, Long> {
}
