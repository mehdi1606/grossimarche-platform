package com.grossimarche.repository;

import com.grossimarche.entity.CartItem;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface CartItemRepository extends JpaRepository<CartItem, UUID> {

    List<CartItem> findByCartId(UUID cartId);

    Optional<CartItem> findByCartIdAndProductId(UUID cartId, UUID productId);

    void deleteByCartId(UUID cartId);

    /**
     * Take a product out of every basket it is sitting in.
     *
     * Unlike an order line, a cart line is not a record of anything: it is an intention, and a
     * product being removed from the shop should leave those baskets anyway. Clearing them is
     * what lets a delete go through instead of being blocked by somebody who never checked out.
     */
    void deleteByProductId(UUID productId);
}
