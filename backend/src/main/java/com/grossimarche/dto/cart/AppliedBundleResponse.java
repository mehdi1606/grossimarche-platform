package com.grossimarche.dto.cart;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * A basket offer the cart has earned, named so the customer can see which one.
 *
 * Without this the saving arrives as one anonymous number and a shopper who assembled two
 * offers cannot tell what they are being given. The offer is still not a line of the cart -
 * its products are, and they are priced individually; this only says which rule fired and
 * what it was worth.
 *
 * @param sets     how many complete sets of the offer the cart holds
 * @param discount what those sets take off, already rounded to money
 */
public record AppliedBundleResponse(
        UUID bundleId,
        String name,
        int sets,
        BigDecimal discount
) {
}
