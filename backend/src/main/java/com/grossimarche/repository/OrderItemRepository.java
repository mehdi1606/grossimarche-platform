package com.grossimarche.repository;

import com.grossimarche.dto.dashboard.BestSellerResponse;
import com.grossimarche.entity.OrderItem;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.UUID;

public interface OrderItemRepository extends JpaRepository<OrderItem, UUID> {

    List<OrderItem> findByOrderId(UUID orderId);

    /**
     * How many order lines a product appears in - what stands between it and deletion.
     *
     * An order line is a record of a sale: what was bought, at the price agreed that day. It
     * outlives the product on purpose, and {@code order_items.product_id} has no ON DELETE for
     * the same reason. Counting is what lets the back office say "7 commandes" instead of
     * handing the shopkeeper a constraint violation.
     */
    long countByProductId(UUID productId);

    /** Best-selling products by quantity, from frozen order lines (cancelled orders excluded). */
    @Query("select new com.grossimarche.dto.dashboard.BestSellerResponse("
            + "oi.product.id, oi.productNameSnapshot, sum(oi.quantity), sum(oi.lineTotal)) "
            + "from OrderItem oi "
            + "where oi.order.status <> com.grossimarche.entity.enums.OrderStatus.CANCELLED "
            + "and oi.order.user.status <> com.grossimarche.entity.enums.UserStatus.DELETED "
            + "group by oi.product.id, oi.productNameSnapshot "
            + "order by sum(oi.quantity) desc")
    List<BestSellerResponse> bestSellers(Pageable pageable);
}
