-- An order line outlives the product it sold.
--
-- The line already carries everything it needs to be read: product_name_snapshot,
-- unit_snapshot, unit_price and line_total are all copied at checkout, precisely so an
-- invoice reads the same in five years whatever happened to the shelf. The entity says so
-- ("the product FK is kept only for..."), and the mobile app already treats the product id as
-- nullable ("Null only for a product deleted since").
--
-- Only this column disagreed. NOT NULL meant a product that had ever been sold could never be
-- removed from the catalogue - not hidden, removed - and the back office had to refuse it. The
-- shop was stuck with every test product and every discontinued line for ever.
--
-- With ON DELETE SET NULL the two concerns separate properly: deleting a product takes it out
-- of the catalogue, and every order it ever appeared in keeps its line, its price and its
-- total untouched. Nothing about the accounting changes; the line simply stops pointing at a
-- shelf that no longer exists.
DO
$$
    DECLARE
        fk_name TEXT;
    BEGIN
        -- V1 declared the key inline, so its name is whatever PostgreSQL chose. Look it up
        -- rather than guessing: a wrong guess here fails the migration on a live database.
        SELECT con.conname
        INTO fk_name
        FROM pg_constraint con
                 JOIN pg_class rel ON rel.oid = con.conrelid
                 JOIN pg_attribute att ON att.attrelid = rel.oid AND att.attnum = ANY (con.conkey)
        WHERE rel.relname = 'order_items'
          AND con.contype = 'f'
          AND att.attname = 'product_id'
        LIMIT 1;

        IF fk_name IS NOT NULL THEN
            EXECUTE format('ALTER TABLE order_items DROP CONSTRAINT %I', fk_name);
        END IF;
    END
$$;

ALTER TABLE order_items
    ALTER COLUMN product_id DROP NOT NULL;

ALTER TABLE order_items
    ADD CONSTRAINT fk_order_items_product
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE SET NULL;

COMMENT ON COLUMN order_items.product_id IS
    'The product sold, or NULL if it has since been deleted from the catalogue. What was '
        'bought is in product_name_snapshot / unit_snapshot / unit_price, which never change.';
