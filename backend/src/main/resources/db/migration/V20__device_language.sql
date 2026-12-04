-- The language a device expects to be written to in.
--
-- A notification is composed on the server, so the server has to know which language to write
-- it in. The account cannot answer that: the shop is bilingual and the choice is made per
-- phone, in the app, by whoever is holding it - a customer may read Arabic on their own phone
-- and French on the shop's tablet. So it belongs to the device row, beside the token.
--
-- Nullable on purpose. Rows written by an app that predates this column keep answering null,
-- and a null is read as the shop's default rather than blocking the send: a notification in
-- the wrong language is a far smaller failure than no notification at all.
ALTER TABLE device_tokens
    ADD COLUMN language VARCHAR(5);

COMMENT ON COLUMN device_tokens.language IS
    'The app language this device last registered with - "fr" or "ar". Null = shop default.';
