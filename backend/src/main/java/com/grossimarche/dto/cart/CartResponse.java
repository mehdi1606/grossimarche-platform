package com.grossimarche.dto.cart;

import java.math.BigDecimal;
import java.util.List;

/**
 * The current cart with server-computed totals. All amounts come from PricingService.
 *
 * {@code discountTotal} is everything taken off the goods: the quantity tiers, which are
 * already inside {@code subtotal}, plus the basket offers in {@code bundles}, which are not.
 * {@code total} is the number the customer will be charged, and it is computed the same way
 * CheckoutService computes it - the two disagreeing is the one failure this cart cannot have.
 */
public record CartResponse(
        List<CartItemResponse> items,
        BigDecimal subtotal,
        BigDecimal discountTotal,
        BigDecimal deliveryFee,
        BigDecimal total,
        List<AppliedBundleResponse> bundles
) {
}
