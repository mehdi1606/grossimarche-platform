package com.grossimarche.service;

import com.grossimarche.config.AsyncConfig;
import com.grossimarche.entity.enums.OrderStatus;
import com.grossimarche.integration.push.PushSender;
import com.grossimarche.integration.storage.PublicMedia;
import com.grossimarche.repository.DeviceTokenRepository;
import com.grossimarche.repository.UserRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * Turns the same domain events the mail layer listens to into notifications on a phone.
 *
 * A second listener rather than a branch inside the first: the two channels fail
 * independently, reach different people and are configured separately, and a push that cannot
 * be delivered must never stop an e-mail that can.
 *
 * Everything fires {@code AFTER_COMMIT}, so nothing is announced for a transaction that rolled
 * back, and every send is asynchronous - a customer must not wait on Google's servers to see
 * their order confirmed.
 *
 * <h2>Language</h2>
 * The message is written here, on the server, so the server has to choose the language. It
 * cannot ask the account: the shop is bilingual and the choice is made per phone, in the app.
 * So each device carries the language it registered with, and a send is split into one batch
 * per language. A device that has never said - one registered by an older build - is written
 * to in the shop's default.
 */
@Component
public class PushNotificationListener {

    private static final Logger log = LoggerFactory.getLogger(PushNotificationListener.class);

    /** What a device gets when it has never said which language it reads. */
    private static final String DEFAULT_LANGUAGE = "fr";

    /** One message, in one language. */
    private record Copy(String title, String body) {
    }

    /**
     * What each status means to the person waiting for the delivery - the same wording as the
     * e-mail, because a customer who gets both must not read two different stories. PENDING is
     * absent: the order-received screen is already that confirmation.
     */
    private static final Map<String, Map<OrderStatus, Copy>> STATUS_COPY = Map.of(
            "fr", Map.of(
                    OrderStatus.CONFIRMED, new Copy("Commande confirmée",
                            "Votre commande est validée. Nous la préparons."),
                    OrderStatus.PREPARING, new Copy("Commande en préparation",
                            "Vos articles sont en cours de préparation."),
                    OrderStatus.OUT_FOR_DELIVERY, new Copy("Commande en route",
                            "Notre livreur vous contactera à l'arrivée."),
                    OrderStatus.DELIVERED, new Copy("Commande livrée",
                            "Merci de votre confiance !"),
                    OrderStatus.CANCELLED, new Copy("Commande annulée",
                            "Contactez-nous si vous n'êtes pas à l'origine de cette annulation.")),
            "ar", Map.of(
                    OrderStatus.CONFIRMED, new Copy("تم تأكيد الطلب",
                            "طلبك مؤكد، ونحن نحضّره الآن."),
                    OrderStatus.PREPARING, new Copy("الطلب قيد التحضير",
                            "جاري تحضير منتجاتك."),
                    OrderStatus.OUT_FOR_DELIVERY, new Copy("الطلب في الطريق",
                            "سيتصل بك الموصّل عند الوصول."),
                    OrderStatus.DELIVERED, new Copy("تم تسليم الطلب",
                            "شكرًا على ثقتكم!"),
                    OrderStatus.CANCELLED, new Copy("تم إلغاء الطلب",
                            "تواصل معنا إذا لم تكن أنت من ألغى هذا الطلب.")));

    /** The basket announcement, where the saving is the whole message. */
    private static final Map<String, String> OFFER_PLAIN = Map.of(
            "fr", "Un nouveau panier est disponible pour votre activité.",
            "ar", "سلة جديدة متاحة لنشاطك.");

    private final PushSender pushSender;
    private final DeviceTokenRepository deviceRepository;
    private final UserRepository userRepository;
    private final DeviceService deviceService;
    private final PublicMedia media;

    public PushNotificationListener(PushSender pushSender, DeviceTokenRepository deviceRepository,
                                    UserRepository userRepository, DeviceService deviceService,
                                    PublicMedia media) {
        this.pushSender = pushSender;
        this.deviceRepository = deviceRepository;
        this.userRepository = userRepository;
        this.deviceService = deviceService;
        this.media = media;
    }

    /** Tell the customer, on their phone, that their order moved. */
    @Async(AsyncConfig.PUSH_EXECUTOR)
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW, readOnly = true)
    public void onOrderStatusChanged(OrderStatusChangedEvent event) {
        if (!STATUS_COPY.get(DEFAULT_LANGUAGE).containsKey(event.status())) {
            return;
        }
        // The order id travels with the message so a tap opens that order rather than the home
        // screen - the whole reason to send it.
        Map<String, String> data = Map.of(
                "type", "order", "orderId", String.valueOf(event.orderId()));

        byLanguage(deviceRepository.findAllByUserId(event.userId())).forEach((language, tokens) -> {
            Copy copy = copy(language, event.status());
            send(tokens, copy.title(), copy.body(), data, null);
        });
    }

    /**
     * Announce a new basket to the customers of the trades it is priced for.
     *
     * Same audience as the e-mail, resolved the same way: a bundle carries a price per trade,
     * and telling anyone else about an offer they cannot buy is worse than silence.
     */
    @Async(AsyncConfig.PUSH_EXECUTOR)
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW, readOnly = true)
    public void onBundleAnnounced(BundleAnnouncedEvent event) {
        List<UUID> recipients =
                userRepository.findActiveClientIdsByClientTypes(event.clientTypeIds());
        if (recipients.isEmpty()) {
            return;
        }
        Map<String, List<String>> devices =
                byLanguage(deviceRepository.findAllByUserIdIn(recipients));
        if (devices.isEmpty()) {
            log.info("Offer '{}' announced, but no customer of {} has the app installed.",
                    event.name(), event.audience());
            return;
        }
        Map<String, String> data = Map.of(
                "type", "offer", "slug", String.valueOf(event.slug()));
        // Absolute, because Android fetches it from the phone - see PushSender.
        String image = media.url(event.imageUrl());

        devices.forEach((language, tokens) -> {
            String title = "ar".equals(language) && hasText(event.nameAr())
                    ? event.nameAr()
                    : event.name();
            send(tokens, title, offerBody(language, event), data, image);
        });
    }

    /**
     * Announce a product, one message per trade.
     *
     * A product has no single price - the grid gives each trade its own, with its own quantity
     * rungs - so the audience is split by trade before it is split by language. A grocer is
     * told what a grocer pays.
     */
    @Async(AsyncConfig.PUSH_EXECUTOR)
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW, readOnly = true)
    public void onProductAnnounced(ProductAnnouncedEvent event) {
        Map<String, String> data = Map.of(
                "type", "product", "slug", String.valueOf(event.slug()));
        String image = media.url(event.imageUrl());
        int reached = 0;

        for (ProductAnnouncedEvent.Segment segment : event.segments()) {
            List<UUID> recipients = userRepository.findActiveClientIdsByClientTypes(
                    List.of(segment.clientTypeId()));
            if (recipients.isEmpty()) {
                continue;
            }
            Map<String, List<String>> devices =
                    byLanguage(deviceRepository.findAllByUserIdIn(recipients));
            for (Map.Entry<String, List<String>> batch : devices.entrySet()) {
                String language = batch.getKey();
                String title = "ar".equals(language) && hasText(event.nameAr())
                        ? event.nameAr()
                        : event.name();
                send(batch.getValue(), title, productBody(language, event, segment), data, image);
                reached += batch.getValue().size();
            }
        }
        if (reached == 0) {
            log.info("Product '{}' announced, but no customer of {} has the app installed.",
                    event.name(), event.audience());
        }
    }

    /**
     * What the product costs this trade, and what buying more earns.
     *
     * The rung is the point: a wholesale customer decides how much to order, and "dès 50" is
     * what turns a notification into a bigger basket.
     */
    private String productBody(String language, ProductAnnouncedEvent event,
                               ProductAnnouncedEvent.Segment segment) {
        String unit = hasText(event.unit()) ? event.unit() : null;
        boolean arabic = "ar".equals(language);
        StringBuilder body = new StringBuilder(money(segment.entryPrice()));
        if (unit != null) {
            body.append(arabic ? " / " : " / ").append(unit);
        }
        if (segment.hasDiscount()) {
            body.append(arabic
                    ? " — ابتداءً من " + segment.bestFrom() + ": " + money(segment.bestPrice())
                    : " — dès " + segment.bestFrom() + " : " + money(segment.bestPrice()));
        }
        return body.toString();
    }

    /**
     * What the basket is worth, said as a saving when there is one.
     *
     * A price on its own is a number; a price next to what the same goods cost separately is a
     * reason to open the app, which is the only thing a notification is for.
     */
    private String offerBody(String language, BundleAnnouncedEvent event) {
        BigDecimal savings = event.savings();
        BigDecimal price = event.price();
        if (savings == null || savings.signum() <= 0 || price == null) {
            return OFFER_PLAIN.getOrDefault(language, OFFER_PLAIN.get(DEFAULT_LANGUAGE));
        }
        BigDecimal separately = price.add(savings);
        return "ar".equals(language)
                ? money(price) + " بدل " + money(separately) + " — وفّر " + money(savings)
                : money(price) + " au lieu de " + money(separately)
                        + " — économisez " + money(savings);
    }

    /**
     * Devices grouped by the language to write to them in.
     *
     * One batch per language rather than one message per device: a shop with four hundred
     * customers is two calls to Firebase, not four hundred.
     */
    private Map<String, List<String>> byLanguage(
            List<DeviceTokenRepository.Addressee> devices) {
        return devices.stream().collect(Collectors.groupingBy(
                device -> hasText(device.getLanguage())
                        ? device.getLanguage().toLowerCase(Locale.ROOT)
                        : DEFAULT_LANGUAGE,
                Collectors.mapping(DeviceTokenRepository.Addressee::getToken,
                        Collectors.toCollection(ArrayList::new))));
    }

    /** The wording for a language, falling back rather than sending nothing. */
    private Copy copy(String language, OrderStatus status) {
        return STATUS_COPY.getOrDefault(language, STATUS_COPY.get(DEFAULT_LANGUAGE))
                .getOrDefault(status, STATUS_COPY.get(DEFAULT_LANGUAGE).get(status));
    }

    /**
     * The shop's money, as both languages write it: western digits, a comma, and the symbol
     * after - "273,00 DH". Moroccan invoices, prices and phone numbers all use western digits,
     * so an Arabic notification that switched to ٢٧٣ would be the odd one out.
     */
    private static String money(BigDecimal amount) {
        return String.format(Locale.FRANCE, "%,.2f DH", amount);
    }

    private static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    /**
     * One send, and the cleanup that follows it.
     *
     * A token the service refuses as unregistered is deleted here rather than left to fail
     * again at every announcement: an app uninstalled a year ago would otherwise be written to
     * for as long as the shop exists.
     */
    private void send(List<String> tokens, String title, String body, Map<String, String> data,
                      String imageUrl) {
        if (tokens.isEmpty()) {
            return;
        }
        try {
            deviceService.dropStale(pushSender.send(tokens, title, body, data, imageUrl));
        } catch (Exception e) {
            // A notification is a nicety; the order and the offer are already committed.
            log.error("Push '{}' could not be sent", title, e);
        }
    }
}
