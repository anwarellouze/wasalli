package com.wasalli.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Address;
import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Delivery;
import com.wasalli.domain.Enums.OpeningStatus;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.PaymentMethod;
import com.wasalli.domain.Enums.PaymentStatus;
import com.wasalli.domain.Enums.PromotionType;
import com.wasalli.domain.Enums.RestaurantStatus;
import com.wasalli.domain.Enums.RewardType;
import com.wasalli.domain.Enums.SubscriptionStatus;
import com.wasalli.domain.OrderItem;
import com.wasalli.domain.Payment;
import com.wasalli.domain.Promotion;
import com.wasalli.domain.Product;
import com.wasalli.domain.ProductOption;
import com.wasalli.domain.ProductOptionValue;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.Reward;
import com.wasalli.domain.RewardRedemption;
import com.wasalli.domain.Tip;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.OrderDto;
import com.wasalli.dto.Dtos.OrderItemDto;
import com.wasalli.dto.Dtos.OrderItemRequest;
import com.wasalli.dto.Dtos.OrderRequest;
import com.wasalli.dto.Dtos.QuoteRequest;
import com.wasalli.dto.Dtos.QuoteResponse;
import com.wasalli.repo.AddressRepository;
import com.wasalli.repo.DeliveryRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.repo.PaymentRepository;
import com.wasalli.repo.ProductOptionRepository;
import com.wasalli.repo.ProductRepository;
import com.wasalli.repo.RestaurantRepository;
import com.wasalli.repo.RewardRedemptionRepository;
import com.wasalli.repo.SubscriptionRepository;
import com.wasalli.repo.TipRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.service.OpeningService.OpeningInfo;
import com.wasalli.web.ApiException;

/** Devis, création et cycle de vie des commandes (sections 15, 16, 21, 22). */
@Service
public class OrderService {
    /** Transitions autorisées pour le restaurant (section 16). */
    private static final Map<OrderStatus, Set<OrderStatus>> RESTAURANT_FLOW = Map.of(
            OrderStatus.PENDING, Set.of(OrderStatus.ACCEPTED, OrderStatus.REJECTED),
            OrderStatus.ACCEPTED, Set.of(OrderStatus.PREPARING),
            OrderStatus.PREPARING, Set.of(OrderStatus.READY));

    private final OrderRepository orders;
    private final RestaurantRepository restaurants;
    private final ProductRepository products;
    private final ProductOptionRepository optionRepo;
    private final AddressRepository addresses;
    private final UserRepository users;
    private final PaymentRepository payments;
    private final DeliveryRepository deliveries;
    private final TipRepository tips;
    private final SubscriptionRepository subscriptions;
    private final RewardRedemptionRepository redemptions;
    private final PromotionService promotions;
    private final OpeningService opening;
    private final NotificationService notifications;

    public OrderService(OrderRepository orders, RestaurantRepository restaurants, ProductRepository products,
                        ProductOptionRepository optionRepo, AddressRepository addresses, UserRepository users,
                        PaymentRepository payments, DeliveryRepository deliveries, TipRepository tips,
                        SubscriptionRepository subscriptions, RewardRedemptionRepository redemptions,
                        PromotionService promotions, OpeningService opening, NotificationService notifications) {
        this.orders = orders;
        this.restaurants = restaurants;
        this.products = products;
        this.optionRepo = optionRepo;
        this.addresses = addresses;
        this.users = users;
        this.payments = payments;
        this.deliveries = deliveries;
        this.tips = tips;
        this.subscriptions = subscriptions;
        this.redemptions = redemptions;
        this.promotions = promotions;
        this.opening = opening;
        this.notifications = notifications;
    }

    // ------------------------------------------------------------------ client

    private record Priced(List<OrderItem> items, BigDecimal subtotal, BigDecimal fee, BigDecimal discount,
                          RewardRedemption redemption, Promotion promotion) {
        BigDecimal total() { return subtotal.add(fee).subtract(discount); }
    }

    private record Availability(boolean ok, String message) {}

    @Transactional(readOnly = true)
    public QuoteResponse quote(Long clientId, QuoteRequest req) {
        Restaurant r = restaurants.findById(req.restaurantId()).orElseThrow(() -> ApiException.notFound("Restaurant"));
        Priced p = price(r, req.items(), req.redemptionId(), req.promotionCode(), clientId);
        Availability a = availability(r);
        return new QuoteResponse(p.subtotal(), p.fee(), p.discount(), p.total(),
                p.promotion() == null ? null : p.promotion().getCode(), a.ok(), a.message());
    }

    @Transactional
    public OrderDto create(Long clientId, OrderRequest req) {
        if (req.paymentMethod() == PaymentMethod.CARD) {
            throw ApiException.badRequest("Le paiement par carte n'est pas encore disponible");
        }
        Restaurant r = restaurants.findById(req.restaurantId()).orElseThrow(() -> ApiException.notFound("Restaurant"));
        Availability a = availability(r);
        if (!a.ok()) throw ApiException.conflict(a.message());

        User client = users.getReferenceById(clientId);
        String line;
        Double lat;
        Double lng;
        if (req.addressId() != null) {
            Address ad = addresses.findById(req.addressId()).filter(x -> x.getUser().getId().equals(clientId))
                    .orElseThrow(() -> ApiException.notFound("Adresse"));
            line = ad.getLine() + (ad.getCity() == null ? "" : ", " + ad.getCity());
            lat = ad.getLatitude();
            lng = ad.getLongitude();
        } else if (req.address() != null && !req.address().isBlank()) {
            line = req.address().trim();
            lat = req.latitude();
            lng = req.longitude();
        } else {
            throw ApiException.badRequest("Une adresse de livraison est requise");
        }

        Priced p = price(r, req.items(), req.redemptionId(), req.promotionCode(), clientId);
        CustomerOrder o = new CustomerOrder();
        o.setClient(client);
        o.setRestaurant(r);
        o.setDeliveryAddress(line);
        o.setDeliveryLat(lat);
        o.setDeliveryLng(lng);
        o.setPaymentMethod(req.paymentMethod());
        o.setSubtotal(p.subtotal());
        o.setDeliveryFee(p.fee());
        o.setDiscount(p.discount());
        o.setPromotionCode(p.promotion() == null ? null : p.promotion().getCode());
        o.setTotal(p.total());
        o.setNote(req.note());
        LocalDateTime now = opening.now();
        o.setCreatedAt(now);
        o.setUpdatedAt(now);
        for (OrderItem it : p.items()) {
            it.setOrder(o);
            o.getItems().add(it);
        }
        if (p.redemption() != null) {
            p.redemption().setUsed(true);
            o.setRedemptionId(p.redemption().getId());
        }
        o = orders.save(o);

        Payment pay = new Payment();
        pay.setOrder(o);
        pay.setMethod(req.paymentMethod());
        pay.setAmount(o.getTotal());
        if (req.paymentMethod() == PaymentMethod.CARD) {
            pay.setStatus(PaymentStatus.PAID);
            pay.setConfirmedAt(now);
        }
        payments.save(pay);

        notifications.notify(r.getOwner(), "Nouvelle commande #" + o.getId(),
                o.getItems().size() + " article(s) - total " + o.getTotal() + " DT");
        return dto(o);
    }

    @Transactional(readOnly = true)
    public List<OrderDto> clientOrders(Long clientId) {
        return orders.findByClientIdOrderByCreatedAtDesc(clientId).stream().map(this::dto).toList();
    }

    @Transactional(readOnly = true)
    public OrderDto clientOrder(Long clientId, Long orderId) {
        return dto(ownedByClient(clientId, orderId));
    }

    @Transactional
    public OrderDto cancel(Long clientId, Long orderId) {
        CustomerOrder o = orders.lockById(orderId).filter(x -> x.getClient().getId().equals(clientId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
        if (o.getStatus() != OrderStatus.PENDING) {
            throw ApiException.conflict("Seule une commande en attente peut être annulée");
        }
        close(o, OrderStatus.CANCELLED, null);
        notifications.notify(o.getRestaurant().getOwner(), "Commande #" + o.getId() + " annulée", "Annulée par le client");
        return dto(o);
    }

    @Transactional
    public OrderDto addTip(Long clientId, Long orderId, BigDecimal amount) {
        CustomerOrder o = ownedByClient(clientId, orderId);
        if (o.getStatus() != OrderStatus.DELIVERED) throw ApiException.conflict("Le pourboire se donne après la livraison");
        if (tips.findByOrderId(orderId).isPresent()) throw ApiException.conflict("Un pourboire a déjà été donné pour cette commande");
        Delivery d = deliveries.findByOrderId(orderId).orElseThrow(() -> ApiException.notFound("Livraison"));
        Tip t = new Tip();
        t.setOrder(o);
        t.setDriver(d.getDriver());
        t.setAmount(amount.setScale(3, RoundingMode.HALF_UP));
        tips.save(t);
        o.setTip(t.getAmount());
        o.setTotal(o.getTotal().add(t.getAmount()));
        o.setUpdatedAt(opening.now());
        payments.findByOrderId(orderId).ifPresent(p -> p.setAmount(o.getTotal()));
        notifications.notify(d.getDriver(), "Pourboire reçu", t.getAmount() + " DT pour la commande #" + orderId);
        return dto(o);
    }

    // ------------------------------------------------------------------ restaurant

    @Transactional(readOnly = true)
    public List<OrderDto> restaurantOrders(Long restaurantId, OrderStatus status) {
        return orders.findByRestaurantIdOrderByCreatedAtDesc(restaurantId).stream()
                .filter(o -> status == null || o.getStatus() == status).map(this::dto).toList();
    }

    @Transactional
    public OrderDto restaurantTransition(Long restaurantId, Long orderId, OrderStatus target, String reason) {
        CustomerOrder o = orders.lockById(orderId).filter(x -> x.getRestaurant().getId().equals(restaurantId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
        if (!RESTAURANT_FLOW.getOrDefault(o.getStatus(), Set.of()).contains(target)) {
            throw ApiException.conflict("Transition impossible : " + o.getStatus() + " -> " + target);
        }
        if (target == OrderStatus.REJECTED) {
            close(o, OrderStatus.REJECTED, reason);
        } else {
            o.setStatus(target);
            o.setUpdatedAt(opening.now());
        }
        String msg = switch (target) {
            case ACCEPTED -> "Le restaurant a accepté votre commande";
            case PREPARING -> "Votre commande est en préparation";
            case READY -> "Votre commande est prête, un livreur va la récupérer";
            case REJECTED -> "Commande refusée par le restaurant" + (reason == null ? "" : " : " + reason);
            default -> "Statut mis à jour";
        };
        notifications.notify(o.getClient(), "Commande #" + o.getId(), msg);
        return dto(o);
    }

    // ------------------------------------------------------------------ communs

    /** Clôture une commande non livrée : remboursement carte et restitution de la récompense utilisée. */
    private void close(CustomerOrder o, OrderStatus status, String reason) {
        o.setStatus(status);
        o.setRejectionReason(reason);
        o.setUpdatedAt(opening.now());
        payments.findByOrderId(o.getId()).ifPresent(p -> {
            if (p.getStatus() == PaymentStatus.PAID) p.setStatus(PaymentStatus.REFUNDED);
            else p.setStatus(PaymentStatus.FAILED);
        });
        if (o.getRedemptionId() != null) {
            redemptions.findById(o.getRedemptionId()).ifPresent(r -> r.setUsed(false));
        }
    }

    CustomerOrder ownedByClient(Long clientId, Long orderId) {
        return orders.findById(orderId).filter(o -> o.getClient().getId().equals(clientId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
    }

    private Availability availability(Restaurant r) {
        if (r.getStatus() != RestaurantStatus.ACTIVE) return new Availability(false, "Restaurant indisponible");
        OpeningInfo info = opening.info(r);
        if (!info.canOrder()) {
            String base = info.status() == OpeningStatus.TEMPORARILY_CLOSED ? "Restaurant temporairement fermé" : "Restaurant fermé actuellement";
            return new Availability(false, base + (info.reopensAt() == null ? "" : ". Réouverture prévue " + formatReopen(info.reopensAt())));
        }
        LocalDate today = opening.now().toLocalDate();
        boolean subscribed = subscriptions.existsByRestaurantIdAndStatusAndStartDateLessThanEqualAndEndDateGreaterThanEqual(
                r.getId(), SubscriptionStatus.ACTIVE, today, today);
        if (!subscribed) return new Availability(false, "Ce restaurant n'accepte pas de commandes pour le moment");
        return new Availability(true, null);
    }

    private String formatReopen(LocalDateTime t) {
        return t.toLocalDate().equals(opening.now().toLocalDate())
                ? "à " + t.format(DateTimeFormatter.ofPattern("HH:mm"))
                : "le " + t.format(DateTimeFormatter.ofPattern("dd/MM 'à' HH:mm"));
    }

    private Priced price(Restaurant r, List<OrderItemRequest> reqs, Long redemptionId,
                         String promotionCode, Long clientId) {
        List<OrderItem> items = new ArrayList<>();
        BigDecimal subtotal = BigDecimal.ZERO;
        for (OrderItemRequest ir : reqs) {
            Product p = products.findById(ir.productId()).filter(x -> x.getRestaurant().getId().equals(r.getId()))
                    .orElseThrow(() -> ApiException.badRequest("Produit inconnu pour ce restaurant : " + ir.productId()));
            if (!p.isAvailable()) throw ApiException.conflict("Produit indisponible : " + p.getName());

            List<ProductOption> groups = optionRepo.findByProductId(p.getId());
            Map<Long, ProductOptionValue> byValueId = new HashMap<>();
            Map<Long, ProductOption> groupOfValue = new HashMap<>();
            for (ProductOption g : groups) for (ProductOptionValue v : g.getValues()) {
                byValueId.put(v.getId(), v);
                groupOfValue.put(v.getId(), g);
            }
            Set<Long> chosen = new LinkedHashSet<>(ir.optionValueIds() == null ? List.of() : ir.optionValueIds());
            Map<Long, Integer> perGroup = new HashMap<>();
            BigDecimal extras = BigDecimal.ZERO;
            List<String> labels = new ArrayList<>();
            for (Long vid : chosen) {
                ProductOptionValue v = byValueId.get(vid);
                if (v == null) throw ApiException.badRequest("Option invalide pour " + p.getName());
                ProductOption g = groupOfValue.get(vid);
                perGroup.merge(g.getId(), 1, Integer::sum);
                extras = extras.add(v.getExtraPrice());
                labels.add(g.getName() + " : " + v.getName());
            }
            for (ProductOption g : groups) {
                int n = perGroup.getOrDefault(g.getId(), 0);
                if (g.isRequired() && n == 0) throw ApiException.badRequest("Choix requis : " + g.getName() + " (" + p.getName() + ")");
                if (!g.isMultiple() && n > 1) throw ApiException.badRequest("Un seul choix possible : " + g.getName());
            }
            BigDecimal unit = p.getPrice().add(extras);
            BigDecimal line = unit.multiply(BigDecimal.valueOf(ir.quantity()));
            OrderItem it = new OrderItem();
            it.setProduct(p);
            it.setProductName(p.getName());
            it.setQuantity(ir.quantity());
            it.setUnitPrice(unit);
            it.setOptions(labels.isEmpty() ? null : String.join(" ; ", labels));
            it.setLineTotal(line);
            items.add(it);
            subtotal = subtotal.add(line);
        }
        BigDecimal fee = r.getDeliveryFee();
        Promotion promotion = promotions.forOrder(r.getId(), promotionCode);
        BigDecimal promotionDiscount = promotion == null
                ? BigDecimal.ZERO : promotionDiscount(promotion, subtotal);
        BigDecimal discount = promotionDiscount;
        RewardRedemption redemption = null;
        if (redemptionId != null) {
            redemption = redemptions.findByIdAndUserId(redemptionId, clientId)
                    .orElseThrow(() -> ApiException.notFound("Récompense"));
            if (redemption.isUsed()) throw ApiException.conflict("Cette récompense a déjà été utilisée");
            Reward rw = redemption.getReward();
            BigDecimal remainingSubtotal = subtotal.subtract(promotionDiscount).max(BigDecimal.ZERO);
            BigDecimal rewardDiscount = rw.getType() == RewardType.FREE_DELIVERY
                    ? fee : rw.getValue().min(remainingSubtotal);
            discount = discount.add(rewardDiscount);
        }
        return new Priced(items, subtotal, fee, discount, redemption, promotion);
    }

    private BigDecimal promotionDiscount(Promotion promotion, BigDecimal subtotal) {
        if (promotion.getType() == PromotionType.FIXED) return promotion.getValue().min(subtotal);
        return subtotal.multiply(promotion.getValue())
                .divide(BigDecimal.valueOf(100), 3, RoundingMode.HALF_UP);
    }

    public OrderDto dto(CustomerOrder o) {
        Payment pay = payments.findByOrderId(o.getId()).orElse(null);
        Delivery d = deliveries.findByOrderId(o.getId()).orElse(null);
        List<OrderItemDto> items = o.getItems().stream()
                .map(i -> new OrderItemDto(i.getProduct().getId(), i.getProductName(), i.getQuantity(), i.getUnitPrice(), i.getOptions(), i.getLineTotal()))
                .collect(Collectors.toList());
        return new OrderDto(o.getId(), o.getClient().getId(), o.getClient().getFullName(), o.getRestaurant().getId(),
                o.getRestaurant().getName(), o.getStatus(), o.getPaymentMethod(), pay == null ? null : pay.getStatus(),
                o.getDeliveryAddress(), o.getSubtotal(), o.getDeliveryFee(), o.getDiscount(), o.getTip(), o.getTotal(),
                o.getNote(), o.getPromotionCode(), items, d == null ? null : d.getDriver().getId(), d == null ? null : d.getDriver().getFullName(),
                o.getCreatedAt(), o.getUpdatedAt());
    }
}
