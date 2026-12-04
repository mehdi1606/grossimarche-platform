package com.grossimarche.service;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/**
 * Published when a product is announced to customers, the way a bundle is.
 *
 * It carries a price per trade rather than one price for everybody, because a product does not
 * have one price: the grid gives each trade its own, and the quantity rungs differ with it.
 * A single number in the message would be right for one segment and a lie to the rest, so the
 * listener sends one message per trade.
 *
 * @param audience the trades named, for the log and the back-office confirmation
 */
public record ProductAnnouncedEvent(
        UUID productId,
        String name,
        /** The Arabic name the shop wrote, or null. A phone set to Arabic is told this one. */
        String nameAr,
        String slug,
        /** The photo, as stored. Resolved to an absolute URL before it is sent. */
        String imageUrl,
        /** How it is sold - "sac de 5 kg" - so a price has something to hang on. */
        String unit,
        List<Segment> segments,
        String audience
) {

    /**
     * One trade, and what this product costs it.
     *
     * @param entryPrice what one unit costs at the first rung - the price a customer sees
     *                   before they have chosen a quantity
     * @param bestFrom   the quantity at which the deepest rung starts, or 0 when the grid has
     *                   only one rung and there is no discount to announce
     * @param bestPrice  the unit price at that rung, or null when there is none
     */
    public record Segment(
            UUID clientTypeId,
            BigDecimal entryPrice,
            int bestFrom,
            BigDecimal bestPrice
    ) {

        /** Whether this trade has a quantity discount worth putting in the message. */
        public boolean hasDiscount() {
            return bestPrice != null && bestFrom > 1
                    && entryPrice != null && bestPrice.compareTo(entryPrice) < 0;
        }
    }
}
