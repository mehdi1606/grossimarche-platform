package com.grossimarche.repository;

import com.grossimarche.entity.User;
import com.grossimarche.entity.enums.Role;
import com.grossimarche.entity.enums.UserStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {

    Optional<User> findByPhone(String phone);

    Optional<User> findByEmail(String email);

    /** Sign-in lookup: an e-mail address is not case-sensitive, so neither is the login. */
    Optional<User> findByEmailIgnoreCase(String email);

    /** The validation queue: applications waiting, oldest first. */
    List<User> findByRoleAndStatusOrderByCreatedAtAsc(Role role, UserStatus status);

    /** Badge count for the back-office, without loading the queue itself. */
    long countByRoleAndStatus(Role role, UserStatus status);

    boolean existsByPhone(String phone);

    boolean existsByEmail(String email);

    // ---- Admin customers / staff / dashboard ------------------------------------------

    long countByRole(Role role);

    /** Customers the shop still has - what the dashboard tile and the customer list both show. */
    long countByRoleAndStatusNot(Role role, UserStatus status);

    long countByRoleAndCreatedAtGreaterThanEqual(Role role, Instant since);

    Page<User> findByRoleInOrderByCreatedAtDesc(Collection<Role> roles, Pageable pageable);

    /**
     * Reachable e-mail addresses for a set of roles - the recipients of an offer announcement
     * or of a back-office alert. Blocked accounts and accounts without an e-mail are excluded
     * at the query, so no caller has to remember to filter them.
     */
    @Query("""
            select u.email from User u
            where u.role in :roles
              and u.status = com.grossimarche.entity.enums.UserStatus.ACTIVE
              and u.email is not null and u.email <> ''
            """)
    List<String> findActiveEmailsByRoles(Collection<Role> roles);

    /**
     * Reachable customer e-mail addresses inside a set of trades - the recipients of an offer
     * that is only priced for those trades.
     *
     * A customer whose trade has not been set yet is excluded, and so is every other trade: a
     * bundle carries no price outside the segment it was written for, so anyone else would be
     * invited to an offer that is not on sale to them.
     */
    @Query("""
            select u.email from User u
            where u.role = com.grossimarche.entity.enums.Role.CLIENT
              and u.status = com.grossimarche.entity.enums.UserStatus.ACTIVE
              and u.clientType.id in :clientTypeIds
              and u.email is not null and u.email <> ''
            """)
    List<String> findActiveClientEmailsByClientTypes(Collection<UUID> clientTypeIds);

    /**
     * The same customers, by id rather than by address - what the push layer needs, since a
     * notification is addressed to a device and a customer may have no e-mail at all.
     */
    @Query("""
            select u.id from User u
            where u.role = com.grossimarche.entity.enums.Role.CLIENT
              and u.status = com.grossimarche.entity.enums.UserStatus.ACTIVE
              and u.clientType.id in :clientTypeIds
            """)
    List<UUID> findActiveClientIdsByClientTypes(Collection<UUID> clientTypeIds);

    /**
     * Customers filtered by role, optionally matching a free-text query on name/phone/email.
     * {@code q} is always a non-null string ("" = no filter); a null bind would be typed as
     * bytea by PostgreSQL and blow up {@code lower(...)}.
     */
    // The client type is shown on every row of the admin list; an entity graph loads it with
    // the page instead of one lazy select per customer. An @EntityGraph rather than a fetch
    // join because this query is paginated, and a fetch join would need its own count query.
    @EntityGraph(attributePaths = "clientType")
    @Query("select u from User u where u.role = :role "
            + "and u.status <> com.grossimarche.entity.enums.UserStatus.DELETED and ("
            + ":q = '' or lower(u.fullName) like lower(concat('%', :q, '%')) "
            + "or u.phone like concat('%', :q, '%') "
            + "or lower(u.email) like lower(concat('%', :q, '%')))")
    Page<User> searchByRole(Role role, String q, Pageable pageable);

    /**
     * The other half of that list: the accounts the shop has retired.
     *
     * Two queries rather than one with a flag, because the two are read at different moments
     * and the JPQL for "either exclude this status or show only it" is harder to read than
     * both written out. This is what makes a retirement reversible from the back office - a
     * customer retired by mistake is otherwise reachable only through SQL.
     */
    @EntityGraph(attributePaths = "clientType")
    @Query("select u from User u where u.role = :role "
            + "and u.status = com.grossimarche.entity.enums.UserStatus.DELETED and ("
            + ":q = '' or lower(u.fullName) like lower(concat('%', :q, '%')) "
            + "or u.phone like concat('%', :q, '%') "
            + "or lower(u.email) like lower(concat('%', :q, '%')))")
    Page<User> searchRetiredByRole(Role role, String q, Pageable pageable);

    /**
     * How many customers each trade segment holds, biggest first. Customers with no segment
     * yet - registered before segments, or still awaiting approval - are counted together
     * rather than dropped, so the chart's total matches the customer list.
     */
    @Query("select coalesce(ct.name, 'Non défini') as label, count(u) as total "
            + "from User u left join u.clientType ct "
            + "where u.role = com.grossimarche.entity.enums.Role.CLIENT "
            + "and u.status <> com.grossimarche.entity.enums.UserStatus.DELETED "
            + "group by ct.name order by count(u) desc")
    List<Object[]> countCustomersByClientType();
}
