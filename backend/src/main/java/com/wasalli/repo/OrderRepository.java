package com.wasalli.repo;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Enums.OrderStatus;

public interface OrderRepository extends JpaRepository<CustomerOrder, Long> {
    List<CustomerOrder> findByClientIdOrderByCreatedAtDesc(Long clientId);
    List<CustomerOrder> findByRestaurantIdOrderByCreatedAtDesc(Long restaurantId);
    long countByRestaurantIdAndStatusIn(Long restaurantId, Collection<OrderStatus> statuses);
    List<CustomerOrder> findByRestaurantIdAndStatusIn(Long restaurantId, Collection<OrderStatus> statuses);
    List<CustomerOrder> findByStatusOrderByCreatedAtAsc(OrderStatus status);
    List<CustomerOrder> findByRestaurantIdAndCreatedAtGreaterThanEqual(Long restaurantId, LocalDateTime from);
    List<CustomerOrder> findAllByOrderByCreatedAtDesc();
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select o from CustomerOrder o where o.id = :id")
    Optional<CustomerOrder> lockById(@Param("id") Long id);

    long countByCreatedAtGreaterThanEqual(LocalDateTime from);
    long countByStatusIn(Collection<OrderStatus> statuses);

    @Query("select coalesce(sum(o.subtotal), 0) from CustomerOrder o where o.status = com.wasalli.domain.Enums.OrderStatus.DELIVERED and o.createdAt >= :from")
    BigDecimal deliveredRevenueSince(@Param("from") LocalDateTime from);
}
