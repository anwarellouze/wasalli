package com.wasalli.repo;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.wasalli.domain.ProductOption;

public interface ProductOptionRepository extends JpaRepository<ProductOption, Long> {
    List<ProductOption> findByProductId(Long productId);
}
