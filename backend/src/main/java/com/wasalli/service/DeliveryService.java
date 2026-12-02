package com.wasalli.service;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Delivery;
import com.wasalli.domain.DeliveryIncident;
import com.wasalli.domain.DeliveryTracking;
import com.wasalli.domain.DriverWithdrawal;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.PaymentStatus;
import com.wasalli.domain.Payment;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.Tip;
import com.wasalli.dto.Dtos.AvailableDeliveryDto;
import com.wasalli.dto.Dtos.DeliveryDto;
import com.wasalli.dto.Dtos.EarningsDto;
import com.wasalli.dto.Dtos.IncidentRequest;
import com.wasalli.dto.Dtos.LocationRequest;
import com.wasalli.dto.Dtos.TrackingDto;
import com.wasalli.dto.Dtos.WithdrawRequest;
import com.wasalli.dto.Dtos.WithdrawalDto;
import com.wasalli.repo.BlockedDriverRepository;
import com.wasalli.repo.DeliveryIncidentRepository;
import com.wasalli.repo.DeliveryRepository;
import com.wasalli.repo.DeliveryTrackingRepository;
import com.wasalli.repo.DriverWithdrawalRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.repo.PaymentRepository;
import com.wasalli.repo.TipRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.web.ApiException;

/** Livraisons côté livreur, suivi GPS côté client/admin, retards et incidents (sections 18 à 22, 31). */
@Service
public class DeliveryService {
    private static final double AVERAGE_SPEED_KMH = 25.0;
    private static final int MAX_ACTIVE_DELIVERIES = 3;
    private static final List<String> STEPS = List.of("Commande confirmée", "Restaurant accepte", "Préparation",
            "Commande prête", "Livreur affecté", "Livreur récupère", "Livreur en route", "Arrivée", "Commande livrée");
    private static final Set<OrderStatus> ACTIVE = Set.of(OrderStatus.ASSIGNED, OrderStatus.PICKED_UP, OrderStatus.ON_DELIVERY);
    private static final Map<OrderStatus, OrderStatus> DRIVER_FLOW = Map.of(
            OrderStatus.ASSIGNED, OrderStatus.PICKED_UP,
            OrderStatus.PICKED_UP, OrderStatus.ON_DELIVERY,
            OrderStatus.ON_DELIVERY, OrderStatus.DELIVERED);

    private final OrderRepository orders;
    private final DeliveryRepository deliveries;
    private final DeliveryTrackingRepository tracking;
    private final DeliveryIncidentRepository incidents;
    private final DriverWithdrawalRepository withdrawals;
    private final PaymentRepository payments;
    private final TipRepository tips;
    private final BlockedDriverRepository blocked;
    private final UserRepository users;
    private final LoyaltyService loyalty;
    private final NotificationService notifications;
    private final OpeningService opening;

    public DeliveryService(OrderRepository orders, DeliveryRepository deliveries, DeliveryTrackingRepository tracking,
                           DeliveryIncidentRepository incidents, DriverWithdrawalRepository withdrawals,
                           PaymentRepository payments, TipRepository tips,
                           BlockedDriverRepository blocked, UserRepository users, LoyaltyService loyalty,
                           NotificationService notifications, OpeningService opening) {
        this.orders = orders;
        this.deliveries = deliveries;
        this.tracking = tracking;
        this.incidents = incidents;
        this.withdrawals = withdrawals;
        this.payments = payments;
        this.tips = tips;
        this.blocked = blocked;
        this.users = users;
        this.loyalty = loyalty;
        this.notifications = notifications;
        this.opening = opening;
    }

    // ------------------------------------------------------------------ livreur

    /** Commandes prêtes à récupérer. Les clients qui ont bloqué ce livreur n'apparaissent pas (section 27). */
    @Transactional(readOnly = true)
    public List<AvailableDeliveryDto> available(Long driverId, Double lat, Double lng) {
        List<AvailableDeliveryDto> list = new ArrayList<>();
        for (CustomerOrder o : orders.findByStatusOrderByCreatedAtAsc(OrderStatus.READY)) {
            if (blocked.existsByClientIdAndDriverId(o.getClient().getId(), driverId)) continue;
            Restaurant r = o.getRestaurant();
            Double dist = (lat != null && lng != null && r.getLatitude() != null && r.getLongitude() != null)
                    ? Geo.distanceKm(lat, lng, r.getLatitude(), r.getLongitude()) : null;
            list.add(new AvailableDeliveryDto(o.getId(), r.getName(), r.getAddress(), o.getDeliveryAddress(),
                    o.getDeliveryFee(), o.getTotal(), o.getPaymentMethod(), dist));
        }
        list.sort(Comparator.comparing(a -> a.distanceToRestaurantKm() == null ? Double.MAX_VALUE : a.distanceToRestaurantKm()));
        return list;
    }

    @Transactional
    public DeliveryDto accept(Long driverId, Long orderId) {
        CustomerOrder o = orders.lockById(orderId).orElseThrow(() -> ApiException.notFound("Commande"));
        if (o.getStatus() != OrderStatus.READY) throw ApiException.conflict("Cette livraison n'est plus disponible");
        if (blocked.existsByClientIdAndDriverId(o.getClient().getId(), driverId)) {
            throw ApiException.forbidden("Cette livraison ne peut pas vous être affectée");
        }
        long active = deliveries.findByDriverIdOrderByAssignedAtDesc(driverId).stream()
                .filter(d -> ACTIVE.contains(d.getOrder().getStatus())).count();
        if (active >= MAX_ACTIVE_DELIVERIES) {
            throw ApiException.conflict("Maximum " + MAX_ACTIVE_DELIVERIES + " livraisons simultanées");
        }
        Delivery d = new Delivery();
        d.setOrder(o);
        d.setDriver(users.getReferenceById(driverId));
        d.setAssignedAt(opening.now());
        d = deliveries.save(d);
        o.setStatus(OrderStatus.ASSIGNED);
        o.setUpdatedAt(opening.now());
        notifications.notify(o.getClient(), "Commande #" + o.getId(), "Un livreur a été affecté à votre commande");
        notifications.notify(o.getRestaurant().getOwner(), "Commande #" + o.getId(), "Livreur en route vers le restaurant");
        return dto(d);
    }

    /** ASSIGNED -> PICKED_UP -> ON_DELIVERY -> DELIVERED. La livraison confirme aussi l'encaissement en espèces. */
    @Transactional
    public DeliveryDto progress(Long driverId, Long orderId, OrderStatus target) {
        Delivery d = ownedDelivery(driverId, orderId);
        CustomerOrder o = orders.lockById(orderId).orElseThrow(() -> ApiException.notFound("Commande"));
        if (DRIVER_FLOW.get(o.getStatus()) != target) {
            throw ApiException.conflict("Transition impossible : " + o.getStatus() + " -> " + target);
        }
        var now = opening.now();
        o.setStatus(target);
        o.setUpdatedAt(now);
        String msg;
        switch (target) {
            case PICKED_UP -> { d.setPickedUpAt(now); msg = "Le livreur a récupéré votre commande"; }
            case ON_DELIVERY -> msg = "Votre livreur est en route";
            default -> {
                d.setDeliveredAt(now);
                o.setDeliveredAt(now);
                payments.findByOrderId(orderId).ifPresent(p -> {
                    if (p.getStatus() == PaymentStatus.PENDING) {
                        p.setStatus(PaymentStatus.PAID); // espèces encaissées par le livreur
                        p.setConfirmedAt(now);
                    }
                });
                loyalty.earn(o);
                msg = "Commande livrée. Pensez à évaluer et à donner un pourboire";
            }
        }
        notifications.notify(o.getClient(), "Commande #" + o.getId(), msg);
        return dto(d);
    }

    @Transactional
    public void updateLocation(Long driverId, Long orderId, LocationRequest loc) {
        Delivery d = ownedDelivery(driverId, orderId);
        if (!ACTIVE.contains(d.getOrder().getStatus())) throw ApiException.conflict("Livraison non active : position non enregistrée");
        DeliveryTracking t = new DeliveryTracking();
        t.setDelivery(d);
        t.setLatitude(loc.latitude());
        t.setLongitude(loc.longitude());
        t.setRecordedAt(opening.now());
        tracking.save(t);
    }

    /** Signale un retard ou un incident et prévient le client (section 20). */
    @Transactional
    public void reportIncident(Long driverId, Long orderId, IncidentRequest req) {
        Delivery d = ownedDelivery(driverId, orderId);
        if (!ACTIVE.contains(d.getOrder().getStatus())) throw ApiException.conflict("Livraison non active");
        DeliveryIncident inc = new DeliveryIncident();
        inc.setDelivery(d);
        inc.setReason(req.reason());
        inc.setDescription(req.description());
        inc.setDelayMinutes(req.delayMinutes() == null ? 0 : req.delayMinutes());
        incidents.save(inc);
        int delay = inc.getDelayMinutes();
        if (delay > 0) {
            d.setDelayMinutes(delay);
            d.setDelayReason(req.reason());
        }
        String why = switch (req.reason()) {
            case TRAFFIC -> "une circulation importante";
            case ACCIDENT -> "un accident";
            case ROAD_BLOCKED -> "une route bloquée";
            case VEHICLE_ISSUE -> "un problème de véhicule";
            case RESTAURANT_WAIT -> "l'attente au restaurant";
            case ADDRESS_ISSUE -> "un problème d'adresse";
            case OTHER -> "un imprévu";
        };
        notifications.notify(d.getOrder().getClient(), "Retard de livraison",
                delay > 0 ? "⚠️ Votre livraison risque d'avoir " + delay + " minutes de retard en raison de " + why + "."
                          : "⚠️ Un incident est survenu pendant votre livraison : " + why + ".");
        notifications.notifyAdmins("Incident livraison #" + orderId, d.getDriver().getFullName() + " : " + req.reason());
    }

    @Transactional(readOnly = true)
    public List<DeliveryDto> history(Long driverId) {
        return deliveries.findByDriverIdOrderByAssignedAtDesc(driverId).stream().map(this::dto).toList();
    }

    @Transactional(readOnly = true)
    public EarningsDto earnings(Long driverId) {
        int count = 0;
        BigDecimal fees = BigDecimal.ZERO;
        for (Delivery d : deliveries.findByDriverIdOrderByAssignedAtDesc(driverId)) {
            if (d.getOrder().getStatus() == OrderStatus.DELIVERED) {
                count++;
                fees = fees.add(d.getOrder().getDeliveryFee());
            }
        }
        BigDecimal tipTotal = tips.findByDriverId(driverId).stream().map(Tip::getAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal total = fees.add(tipTotal);
        BigDecimal withdrawn = withdrawals.findByDriverIdOrderByCreatedAtDesc(driverId).stream()
                .map(DriverWithdrawal::getAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal available = total.subtract(withdrawn).max(BigDecimal.ZERO);
        return new EarningsDto(count, fees, tipTotal, total, withdrawn, available);
    }

    @Transactional(readOnly = true)
    public List<WithdrawalDto> withdrawalHistory(Long driverId) {
        return withdrawals.findByDriverIdOrderByCreatedAtDesc(driverId).stream()
                .map(w -> new WithdrawalDto(w.getId(), w.getAmount(), w.getDestination(), w.getCreatedAt())).toList();
    }

    @Transactional
    public WithdrawalDto requestWithdrawal(Long driverId, WithdrawRequest req) {
        EarningsDto e = earnings(driverId);
        if (req.amount().compareTo(e.availableBalance()) > 0) {
            throw ApiException.conflict("Solde disponible insuffisant pour ce retrait.");
        }
        DriverWithdrawal w = new DriverWithdrawal();
        w.setDriver(users.getReferenceById(driverId));
        w.setAmount(req.amount());
        w.setDestination(req.destination() == null || req.destination().isBlank()
                ? "Compte bancaire / Carte" : req.destination().trim());
        w.setCreatedAt(opening.now());
        w = withdrawals.save(w);
        notifications.notify(w.getDriver(), "Retrait effectué",
                "Votre retrait de " + w.getAmount() + " DT a été enregistré (" + w.getDestination() + ").");
        return new WithdrawalDto(w.getId(), w.getAmount(), w.getDestination(), w.getCreatedAt());
    }

    // ------------------------------------------------------------------ suivi (client / admin)

    @Transactional(readOnly = true)
    public TrackingDto trackingForClient(Long clientId, Long orderId) {
        CustomerOrder o = orders.findById(orderId).filter(x -> x.getClient().getId().equals(clientId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
        return tracking(o);
    }

    @Transactional(readOnly = true)
    public TrackingDto trackingForAdmin(Long orderId) {
        return tracking(orders.findById(orderId).orElseThrow(() -> ApiException.notFound("Commande")));
    }

    private TrackingDto tracking(CustomerOrder o) {
        Delivery d = deliveries.findByOrderId(o.getId()).orElse(null);
        Double lat = null, lng = null, dist = null;
        Integer eta = null;
        java.time.LocalDateTime lastUpdatedAt = null;
        // La position n'est exposée que pendant la livraison active (contrôle d'accès GPS, section 41).
        if (d != null && ACTIVE.contains(o.getStatus())) {
            DeliveryTracking last = tracking.findFirstByDeliveryIdOrderByRecordedAtDesc(d.getId()).orElse(null);
            if (last != null) {
                lat = last.getLatitude();
                lng = last.getLongitude();
                lastUpdatedAt = last.getRecordedAt();
                if (o.getDeliveryLat() != null && o.getDeliveryLng() != null) {
                    dist = Geo.distanceKm(lat, lng, o.getDeliveryLat(), o.getDeliveryLng());
                    eta = (int) Math.ceil(dist / AVERAGE_SPEED_KMH * 60) + d.getDelayMinutes();
                }
            }
        }
        return new TrackingDto(o.getStatus(), lat, lng, dist, eta, d == null ? 0 : d.getDelayMinutes(),
                d == null ? null : d.getDelayReason(), d == null ? null : d.getDriver().getFullName(),
                d == null ? null : d.getDriver().getPhone(),
                lastUpdatedAt, timeline(o.getStatus()));
    }

    static List<String> timeline(OrderStatus s) {
        if (s == OrderStatus.CANCELLED) return List.of("✗ Commande annulée");
        if (s == OrderStatus.REJECTED) return List.of("✗ Commande refusée par le restaurant");
        int done = switch (s) {
            case PENDING -> 1;
            case ACCEPTED -> 2;
            case PREPARING -> 3;
            case READY -> 4;
            case ASSIGNED -> 5;
            case PICKED_UP -> 5;
            case ON_DELIVERY -> 6;
            default -> STEPS.size();
        };
        List<String> out = new ArrayList<>();
        for (int i = 0; i < STEPS.size(); i++) {
            String mark = i < done ? "✓" : (i == done ? "●" : "○");
            out.add(mark + " " + STEPS.get(i));
        }
        return out;
    }

    // ------------------------------------------------------------------ utilitaires

    private Delivery ownedDelivery(Long driverId, Long orderId) {
        return deliveries.findByOrderId(orderId).filter(d -> d.getDriver().getId().equals(driverId))
                .orElseThrow(() -> ApiException.notFound("Livraison"));
    }

    DeliveryDto dto(Delivery d) {
        CustomerOrder o = d.getOrder();
        Restaurant r = o.getRestaurant();
        PaymentStatus ps = payments.findByOrderId(o.getId()).map(Payment::getStatus).orElse(null);
        return new DeliveryDto(d.getId(), o.getId(), r.getName(), r.getAddress(), o.getDeliveryAddress(),
                o.getClient().getFullName(), o.getClient().getPhone(), o.getStatus(),
                o.getTotal(), o.getPaymentMethod(), ps, o.getDeliveryFee(), d.getAssignedAt(), d.getDeliveredAt());
    }
}
