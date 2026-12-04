package com.grossimarche.repository;

import com.grossimarche.entity.Order;
import com.grossimarche.entity.enums.UserStatus;
import com.grossimarche.entity.enums.OrderStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface OrderRepository extends JpaRepository<Order, UUID> {

    Page<Order> findByUserId(UUID userId, Pageable pageable);

    /**
     * The orders the back office lists: everyone's, except those of accounts that have been
     * retired from the customer list.
     *
     * The rows are still there - the sale happened, the invoice exists, and the revenue
     * figures still count it. This only keeps the list readable: a retired account is one the
     * shop has finished with, and its orders are not work waiting to be done.
     */
    Page<Order> findByUserStatusNot(UserStatus status, Pageable pageable);

    // The dashboard counts the same orders its lists show. Without these three, retiring a
    // customer emptied the list but left their orders in every total - the admin read "5
    // commandes" over a table of three.
    long countByUserStatusNot(UserStatus status);

    long countByStatusAndUserStatusNot(OrderStatus status, UserStatus userStatus);

    long countByCreatedAtGreaterThanEqualAndUserStatusNot(Instant since, UserStatus status);

    Optional<Order> findByIdAndUserId(UUID id, UUID userId);

    Optional<Order> findByIdempotencyKey(String idempotencyKey);

    Optional<Order> findByOrderNumber(String orderNumber);

    boolean existsByIdempotencyKey(String idempotencyKey);

    // ---- Dashboard / customer aggregates ----------------------------------------------

    long countByStatus(OrderStatus status);

    long countByCreatedAtGreaterThanEqual(Instant since);

    long countByUserId(UUID userId);

    /**
     * One row per status for a customer's orders. Used by the account dashboard counters,
     * which would otherwise need one COUNT round-trip per status.
     */
    @Query("select o.status as status, count(o) as count from Order o "
            + "where o.user.id = :userId group by o.status")
    List<StatusCount> countByUserGroupedByStatus(UUID userId);

    /** Revenue (excluding cancelled orders) placed at or after {@code since}. */
    @Query("select coalesce(sum(o.total), 0) from Order o "
            + "where o.status <> com.grossimarche.entity.enums.OrderStatus.CANCELLED "
            + "and o.user.status <> com.grossimarche.entity.enums.UserStatus.DELETED "
            + "and o.createdAt >= :since")
    BigDecimal revenueSince(Instant since);

    /** Total a customer has spent (excluding cancelled orders). */
    @Query("select coalesce(sum(o.total), 0) from Order o "
            + "where o.user.id = :userId "
            + "and o.status <> com.grossimarche.entity.enums.OrderStatus.CANCELLED")
    BigDecimal totalSpentByUser(UUID userId);

    /** Lightweight (createdAt, total) rows for building the daily sales series in one query. */
    @Query("select o.createdAt as createdAt, o.total as total from Order o "
            + "where o.status <> com.grossimarche.entity.enums.OrderStatus.CANCELLED "
            + "and o.user.status <> com.grossimarche.entity.enums.UserStatus.DELETED "
            + "and o.createdAt >= :since")
    List<RevenueRow> revenueRowsSince(Instant since);

    /** JPQL projection for the per-status customer counters. */
    interface StatusCount {
        OrderStatus getStatus();

        long getCount();
    }

    /** JPQL projection for the sales series. */
    interface RevenueRow {
        Instant getCreatedAt();

        BigDecimal getTotal();
    }

    /**
     * Deliveries per city, busiest first.
     *
     * Native, because the city lives inside the order's address snapshot: the delivery address
     * is frozen as JSON at checkout so a later edit of the customer's address cannot rewrite
     * where an order actually went. Cancelled orders are excluded - nothing was delivered.
     */
    @Query(value = """
            select coalesce(nullif(trim(o.address_snapshot ->> 'city'), ''), 'Non précisée') as label,
                   count(*) as total
            from orders o
                     join users u on u.id = o.user_id
            where o.status <> 'CANCELLED'
              and u.status <> 'DELETED'
            group by 1
            order by total desc, label asc
            """, nativeQuery = true)
    List<LabelCount> countDeliveriesByCity();

    /** Projection for the dashboard breakdowns. */
    interface LabelCount {
        String getLabel();

        long getTotal();
    }
}
