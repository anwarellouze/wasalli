package com.wasalli.repo;

import java.util.List;
import java.util.Set;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.wasalli.domain.Product;

public interface ProductRepository extends JpaRepository<Product, Long> {
    List<Product> findByRestaurantId(Long restaurantId);
    @Query("select distinct p.restaurant.id from Product p left join p.category c where p.available = true and (lower(p.name) like lower(concat('%', :q, '%')) or lower(c.name) like lower(concat('%', :q, '%')))")
    Set<Long> findRestaurantIdsByFood(@Param("q") String q);
}
