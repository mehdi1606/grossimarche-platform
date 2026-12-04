package com.grossimarche.repository;

import com.grossimarche.entity.DeviceToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DeviceTokenRepository extends JpaRepository<DeviceToken, UUID> {

    Optional<DeviceToken> findByToken(String token);

    void deleteByToken(String token);

    /**
     * A device to write to: where to send, and which language to send in.
     *
     * The language travels with the token because the message is composed before it is sent,
     * and one customer's two phones may want two different languages.
     */
    interface Addressee {
        String getToken();

        /** "fr", "ar", or null for a device registered before the app sent one. */
        String getLanguage();
    }

    /**
     * Every device of a set of customers, in one query - what an announcement needs, where
     * asking per customer would be one round trip a recipient.
     */
    List<Addressee> findAllByUserIdIn(Collection<UUID> userIds);

    /** The devices of one customer: an order of theirs moved, nobody else is told. */
    List<Addressee> findAllByUserId(UUID userId);

    /** Drops tokens Firebase has refused as unregistered. */
    void deleteByTokenIn(Collection<String> tokens);

    /** Every device of one account - on erasure, where the user row itself survives anonymised. */
    void deleteByUserId(UUID userId);
}
