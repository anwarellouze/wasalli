package com.wasalli.service;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Delivery;
import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Enums.OpeningStatus;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.ReportStatus;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.Enums.SubscriptionStatus;
import com.wasalli.domain.Payment;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.RestaurantSubscription;
import com.wasalli.domain.Tip;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.AdminStats;
import com.wasalli.dto.Dtos.DriverCreateRequest;
import com.wasalli.dto.Dtos.DriverPerformance;
import com.wasalli.dto.Dtos.DriverUpdateRequest;
import com.wasalli.dto.Dtos.IncidentDto;
import com.wasalli.dto.Dtos.OrderDto;
import com.wasalli.dto.Dtos.PaymentDto;
import com.wasalli.dto.Dtos.ProfileUpdateRequest;
import com.wasalli.dto.Dtos.SubscriptionDto;
import com.wasalli.dto.Dtos.SubscriptionRequest;
import com.wasalli.dto.Dtos.UserDto;
import com.wasalli.repo.DeliveryIncidentRepository;
import com.wasalli.repo.DeliveryRepository;
import com.wasalli.repo.DriverReportRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.repo.PaymentRepository;
import com.wasalli.repo.RestaurantRepository;
import com.wasalli.repo.ReviewRepository;
import com.wasalli.repo.SubscriptionRepository;
import com.wasalli.repo.TipRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.service.OpeningService.OpeningInfo;
import com.wasalli.web.ApiException;

/** Supervision de la plateforme par l'entreprise (sections 32 à 35). */
@Service
public class AdminService {
    private static final List<OrderStatus> IN_PROGRESS = List.of(OrderStatus.PENDING, OrderStatus.ACCEPTED, OrderStatus.PREPARING,
            OrderStatus.READY, OrderStatus.ASSIGNED, OrderStatus.PICKED_UP, OrderStatus.ON_DELIVERY);

    private final UserRepository users;
    private final AuthService auth;
    private final OrderRepository orders;
    private final OrderService orderService;
    private final PaymentRepository payments;
    private final DeliveryRepository deliveries;
    private final DeliveryIncidentRepository incidents;
    private final DriverReportRepository reports;
    private final ReviewRepository reviews;
    private final TipRepository tips;
    private final SubscriptionRepository subscriptions;
    private final RestaurantRepository restaurants;
    private final OpeningService opening;

    public AdminService(UserRepository users, AuthService auth, OrderRepository orders, OrderService orderService,
                        PaymentRepository payments, DeliveryRepository deliveries, DeliveryIncidentRepository incidents,
                        DriverReportRepository reports, ReviewRepository reviews, TipRepository tips,
                        SubscriptionRepository subscriptions, RestaurantRepository restaurants, OpeningService opening) {
        this.users = users;
        this.auth = auth;
        this.orders = orders;
        this.orderService = orderService;
        this.payments = payments;
        this.deliveries = deliveries;
        this.incidents = incidents;
        this.reports = reports;
        this.reviews = reviews;
        this.tips = tips;
        this.subscriptions = subscriptions;
        this.restaurants = restaurants;
        this.opening = opening;
    }

    // ------------------------------------------------------------------ utilisateurs

    @Transactional(readOnly = true)
    public UserDto me(Long userId) {
        return dto(users.findById(userId).orElseThrow(() -> ApiException.notFound("Utilisateur")));
    }

    @Transactional
    public UserDto updateMe(Long userId, ProfileUpdateRequest r) {
        User u = users.findById(userId).orElseThrow(() -> ApiException.notFound("Utilisateur"));
        u.setFullName(r.fullName().trim());
        u.setPhone(r.phone() == null || r.phone().isBlank() ? null : r.phone().trim());
        u.setBio(r.bio() == null || r.bio().isBlank() ? null : r.bio().trim());
        if (u.getRole() == Role.DRIVER && r.vehicle() != null) {
            u.setVehicle(r.vehicle().isBlank() ? null : r.vehicle().trim());
        }
        return dto(users.save(u));
    }

    @Transactional(readOnly = true)
    public List<UserDto> byRole(Role role) {
        return users.findByRole(role).stream().map(AdminService::dto).toList();
    }

    @Transactional
    public UserDto createDriver(DriverCreateRequest r) {
        return dto(auth.createUser(r.email(), r.password(), r.fullName(), r.phone(), Role.DRIVER, r.vehicle()));
    }

    @Transactional
    public UserDto updateDriver(Long id, DriverUpdateRequest r) {
        User u = users.findById(id).filter(x -> x.getRole() == Role.DRIVER).orElseThrow(() -> ApiException.notFound("Livreur"));
        if (r.fullName() != null && !r.fullName().isBlank()) u.setFullName(r.fullName().trim());
        if (r.phone() != null) u.setPhone(r.phone());
        if (r.vehicle() != null) u.setVehicle(r.vehicle());
        return dto(u);
    }

    /** Suspension / désactivation / réactivation d'un client, livreur ou restaurant. Un admin ne peut pas être modifié ici. */
    @Transactional
    public UserDto setAccountStatus(Long id, AccountStatus status) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("Utilisateur"));
        if (u.getRole() == Role.ADMIN) throw ApiException.forbidden("Le statut d'un administrateur ne peut pas être modifié");
        u.setAccountStatus(status);
        return dto(u);
    }

    @Transactional(readOnly = true)
    public List<DriverPerformance> driverPerformance() {
        List<DriverPerformance> out = new ArrayList<>();
        for (User d : users.findByRole(Role.DRIVER)) {
            List<Delivery> ds = deliveries.findByDriverIdOrderByAssignedAtDesc(d.getId());
            long done = ds.stream().filter(x -> x.getOrder().getStatus() == OrderStatus.DELIVERED).count();
            long delayed = ds.stream().filter(x -> x.getDelayMinutes() > 0).count();
            BigDecimal tipSum = tips.findByDriverId(d.getId()).stream().map(Tip::getAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
            Double avg = reviews.averageDriverRating(d.getId());
            out.add(new DriverPerformance(d.getId(), d.getFullName(), done, delayed,
                    avg == null ? null : Math.round(avg * 10) / 10.0, reports.countByDriverId(d.getId()), tipSum));
        }
        return out;
    }

    // ------------------------------------------------------------------ supervision

    @Transactional(readOnly = true)
    public List<OrderDto> orders() {
        return orders.findAllByOrderByCreatedAtDesc().stream().map(orderService::dto).toList();
    }

    @Transactional(readOnly = true)
    public List<PaymentDto> payments() {
        return payments.findAll().stream()
                .sorted(Comparator.comparing(Payment::getCreatedAt).reversed())
                .map(p -> new PaymentDto(p.getId(), p.getOrder().getId(), p.getMethod(), p.getStatus(), p.getAmount(),
                        p.getCreatedAt(), p.getConfirmedAt())).toList();
    }

    @Transactional(readOnly = true)
    public List<IncidentDto> incidents() {
        return incidents.findAllByOrderByCreatedAtDesc().stream()
                .map(i -> new IncidentDto(i.getId(), i.getDelivery().getId(), i.getDelivery().getOrder().getId(),
                        i.getDelivery().getDriver().getFullName(), i.getReason(), i.getDescription(), i.getDelayMinutes(),
                        i.getCreatedAt())).toList();
    }

    @Transactional(readOnly = true)
    public List<SubscriptionDto> subscriptions() {
        return subscriptions.findAllByOrderByEndDateDesc().stream().map(AdminService::dto).toList();
    }

    @Transactional
    public SubscriptionDto saveSubscription(Long id, SubscriptionRequest r) {
        if (!r.endDate().isAfter(r.startDate())) throw ApiException.badRequest("La date de fin doit être postérieure au début");
        RestaurantSubscription s = id == null ? new RestaurantSubscription()
                : subscriptions.findById(id).orElseThrow(() -> ApiException.notFound("Abonnement"));
        s.setRestaurant(restaurants.findById(r.restaurantId()).orElseThrow(() -> ApiException.notFound("Restaurant")));
        s.setPlan(r.plan().trim());
        s.setPrice(r.price());
        s.setStartDate(r.startDate());
        s.setEndDate(r.endDate());
        if (r.status() != null) s.setStatus(r.status());
        return dto(subscriptions.save(s));
    }

    /** Passe en EXPIRED les abonnements dont la date de fin est dépassée. */
    @Transactional
    public void expireSubscriptions() {
        subscriptions.findByStatusAndEndDateBefore(SubscriptionStatus.ACTIVE, opening.now().toLocalDate())
                .forEach(s -> s.setStatus(SubscriptionStatus.EXPIRED));
    }

    @Transactional(readOnly = true)
    public AdminStats stats() {
        var startOfDay = opening.now().toLocalDate().atStartOfDay();
        long open = 0, closed = 0;
        for (Restaurant r : restaurants.findAll()) {
            OpeningInfo i = opening.info(r);
            if (i.status() == OpeningStatus.OPEN) open++; else closed++;
        }
        long openReports = reports.findAll().stream().filter(r -> r.getStatus() == ReportStatus.OPEN).count();
        return new AdminStats(users.countByRole(Role.CLIENT), restaurants.count(),
                users.countByRoleAndAccountStatus(Role.DRIVER, AccountStatus.ACTIVE),
                orders.countByCreatedAtGreaterThanEqual(startOfDay), orders.countByStatusIn(IN_PROGRESS),
                orders.deliveredRevenueSince(startOfDay), open, closed, openReports, incidents.count());
    }

    static UserDto dto(User u) {
        return new UserDto(u.getId(), u.getEmail(), u.getFullName(), u.getPhone(), u.getBio(), u.getRole(), u.getAccountStatus(),
                u.getVehicle(), u.getCreatedAt());
    }

    static SubscriptionDto dto(RestaurantSubscription s) {
        return new SubscriptionDto(s.getId(), s.getRestaurant().getId(), s.getRestaurant().getName(), s.getPlan(),
                s.getPrice(), s.getStartDate(), s.getEndDate(), s.getStatus());
    }
}
