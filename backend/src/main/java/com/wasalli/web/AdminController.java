package com.wasalli.web;

import com.wasalli.domain.Enums.*;
import com.wasalli.dto.Dtos.*;
import com.wasalli.service.*;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

/** Espace entreprise (dashboard Angular) : supervision de toute la plateforme. */
@RestController
@RequestMapping("/api/admin")
public class AdminController {
    private final AdminService admin;
    private final RestaurantService restaurants;
    private final MenuService menus;
    private final OrderService orders;
    private final DeliveryService deliveries;
    private final FeedbackService feedback;
    private final LoyaltyService loyalty;

    public AdminController(AdminService admin, RestaurantService restaurants, MenuService menus, OrderService orders,
                           DeliveryService deliveries, FeedbackService feedback, LoyaltyService loyalty) {
        this.admin = admin;
        this.restaurants = restaurants;
        this.menus = menus;
        this.orders = orders;
        this.deliveries = deliveries;
        this.feedback = feedback;
        this.loyalty = loyalty;
    }

    @GetMapping("/stats")
    public AdminStats stats() { return admin.stats(); }

    // ---- clients et livreurs
    @GetMapping("/clients")
    public List<UserDto> clients() { return admin.byRole(Role.CLIENT); }

    @GetMapping("/drivers")
    public List<UserDto> drivers() { return admin.byRole(Role.DRIVER); }

    @PostMapping("/drivers")
    @ResponseStatus(HttpStatus.CREATED)
    public UserDto createDriver(@Valid @RequestBody DriverCreateRequest r) { return admin.createDriver(r); }

    @PutMapping("/drivers/{id}")
    public UserDto updateDriver(@PathVariable Long id, @RequestBody DriverUpdateRequest r) { return admin.updateDriver(id, r); }

    @GetMapping("/drivers/performance")
    public List<DriverPerformance> performance() { return admin.driverPerformance(); }

    @PatchMapping("/users/{id}/status")
    public UserDto setStatus(@PathVariable Long id, @Valid @RequestBody AccountStatusRequest r) { return admin.setAccountStatus(id, r.status()); }

    // ---- restaurants
    @GetMapping("/restaurants")
    public List<RestaurantSummary> restaurants() { return restaurants.adminList(); }

    @PostMapping("/restaurants")
    @ResponseStatus(HttpStatus.CREATED)
    public RestaurantSummary createRestaurant(@Valid @RequestBody AdminRestaurantCreate r) { return restaurants.adminCreate(r); }

    @GetMapping("/restaurants/{id}")
    public RestaurantDetails restaurant(@PathVariable Long id) { return restaurants.details(id); }

    @PutMapping("/restaurants/{id}")
    public RestaurantSummary updateRestaurant(@PathVariable Long id, @Valid @RequestBody RestaurantFields f) { return restaurants.updateProfile(id, f); }

    @PatchMapping("/restaurants/{id}/status")
    public RestaurantSummary restaurantStatus(@PathVariable Long id, @Valid @RequestBody RestaurantStatusRequest r) {
        return restaurants.adminSetStatus(id, r.status());
    }

    @GetMapping("/restaurants/{id}/menu")
    public MenuDto menu(@PathVariable Long id) { return menus.menu(id); }

    @GetMapping("/restaurants/{id}/orders")
    public List<OrderDto> restaurantOrders(@PathVariable Long id) { return orders.restaurantOrders(id, null); }

    @GetMapping("/restaurants/{id}/subscriptions")
    public List<SubscriptionDto> restaurantSubscriptions(@PathVariable Long id) { return restaurants.subscriptionsOf(id); }

    @GetMapping("/restaurants/{id}/closures")
    public List<ClosureDto> restaurantClosures(@PathVariable Long id) { return restaurants.closureHistory(id); }

    @GetMapping("/closed-restaurants")
    public List<ClosedRestaurantRow> closedRestaurants() { return restaurants.closedOverview(); }

    @GetMapping("/closures")
    public List<ClosureDto> closures() { return restaurants.allClosures(); }

    // ---- commandes, livraisons, paiements
    @GetMapping("/orders")
    public List<OrderDto> orders() { return admin.orders(); }

    @GetMapping("/orders/{id}/tracking")
    public TrackingDto tracking(@PathVariable Long id) { return deliveries.trackingForAdmin(id); }

    @GetMapping("/payments")
    public List<PaymentDto> payments() { return admin.payments(); }

    @GetMapping("/incidents")
    public List<IncidentDto> incidents() { return admin.incidents(); }

    // ---- signalements
    @GetMapping("/reports")
    public List<ReportDto> reports() { return feedback.allReports(); }

    @PatchMapping("/reports/{id}")
    public ReportDto updateReport(@PathVariable Long id, @Valid @RequestBody ReportStatusRequest r) { return feedback.setReportStatus(id, r.status()); }

    // ---- récompenses et abonnements
    @GetMapping("/rewards")
    public List<RewardDto> rewards() { return loyalty.allRewards(); }

    @PostMapping("/rewards")
    @ResponseStatus(HttpStatus.CREATED)
    public RewardDto createReward(@Valid @RequestBody RewardRequest r) { return loyalty.saveReward(null, r); }

    @PutMapping("/rewards/{id}")
    public RewardDto updateReward(@PathVariable Long id, @Valid @RequestBody RewardRequest r) { return loyalty.saveReward(id, r); }

    @GetMapping("/subscriptions")
    public List<SubscriptionDto> subscriptions() { return admin.subscriptions(); }

    @PostMapping("/subscriptions")
    @ResponseStatus(HttpStatus.CREATED)
    public SubscriptionDto createSubscription(@Valid @RequestBody SubscriptionRequest r) { return admin.saveSubscription(null, r); }

    @PutMapping("/subscriptions/{id}")
    public SubscriptionDto updateSubscription(@PathVariable Long id, @Valid @RequestBody SubscriptionRequest r) { return admin.saveSubscription(id, r); }
}
