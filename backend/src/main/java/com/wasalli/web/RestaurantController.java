package com.wasalli.web;

import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.dto.Dtos.*;
import com.wasalli.service.*;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

/** Espace restaurant (dashboard Angular). Chaque appel est limité au restaurant du compte connecté. */
@RestController
@RequestMapping("/api/restaurant")
public class RestaurantController {
    private final RestaurantService restaurants;
    private final MenuService menus;
    private final OrderService orders;
    private final PromotionService promotions;

    public RestaurantController(RestaurantService restaurants, MenuService menus, OrderService orders,
                                PromotionService promotions) {
        this.restaurants = restaurants;
        this.menus = menus;
        this.orders = orders;
        this.promotions = promotions;
    }

    private Long rid(Long userId) { return restaurants.ownedBy(userId).getId(); }

    // ---- profil, horaires, fermetures
    @GetMapping("/profile")
    public RestaurantSummary profile(@AuthenticationPrincipal Long uid) { return restaurants.profile(uid); }

    @PutMapping("/profile")
    public RestaurantSummary updateProfile(@AuthenticationPrincipal Long uid, @Valid @RequestBody RestaurantFields f) {
        return restaurants.updateProfile(rid(uid), f);
    }

    @GetMapping("/hours")
    public List<OpeningHourDto> hours(@AuthenticationPrincipal Long uid) { return restaurants.hours(rid(uid)); }

    @PutMapping("/hours")
    public List<OpeningHourDto> setHours(@AuthenticationPrincipal Long uid, @Valid @RequestBody List<@Valid OpeningHourDto> hours) {
        return restaurants.setHours(rid(uid), hours);
    }

    @PostMapping("/closures")
    @ResponseStatus(HttpStatus.CREATED)
    public ClosureDto declareClosure(@AuthenticationPrincipal Long uid, @Valid @RequestBody ClosureRequest r) {
        return restaurants.declareClosure(rid(uid), r);
    }

    @GetMapping("/closures")
    public List<ClosureDto> closures(@AuthenticationPrincipal Long uid) { return restaurants.closureHistory(rid(uid)); }

    @DeleteMapping("/closures/{id}")
    public ClosureDto cancelClosure(@AuthenticationPrincipal Long uid, @PathVariable Long id) {
        return restaurants.cancelClosure(rid(uid), id);
    }

    @GetMapping("/stats")
    public RestaurantStats stats(@AuthenticationPrincipal Long uid) { return restaurants.stats(rid(uid)); }

    @GetMapping("/subscriptions")
    public List<SubscriptionDto> subscriptions(@AuthenticationPrincipal Long uid) { return restaurants.subscriptionsOf(rid(uid)); }

    // ---- promotions
    @GetMapping("/promotions")
    public List<PromotionDto> promotions(@AuthenticationPrincipal Long uid) { return promotions.mine(uid); }

    @PostMapping("/promotions")
    @ResponseStatus(HttpStatus.CREATED)
    public PromotionDto createPromotion(@AuthenticationPrincipal Long uid, @Valid @RequestBody PromotionRequest request) {
        return promotions.create(uid, request);
    }

    @PatchMapping("/promotions/{id}/active")
    public PromotionDto setPromotionActive(@AuthenticationPrincipal Long uid, @PathVariable Long id,
                                           @RequestParam boolean active) {
        return promotions.setActive(uid, id, active);
    }

    // ---- menu
    @GetMapping("/menu")
    public MenuDto menu(@AuthenticationPrincipal Long uid) { return menus.menu(rid(uid)); }

    @PostMapping("/categories")
    @ResponseStatus(HttpStatus.CREATED)
    public CategoryDto createCategory(@AuthenticationPrincipal Long uid, @Valid @RequestBody CategoryRequest r) {
        return menus.createCategory(rid(uid), r);
    }

    @PutMapping("/categories/{id}")
    public CategoryDto updateCategory(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody CategoryRequest r) {
        return menus.updateCategory(rid(uid), id, r);
    }

    @DeleteMapping("/categories/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteCategory(@AuthenticationPrincipal Long uid, @PathVariable Long id) { menus.deleteCategory(rid(uid), id); }

    @PostMapping("/products")
    @ResponseStatus(HttpStatus.CREATED)
    public ProductDto createProduct(@AuthenticationPrincipal Long uid, @Valid @RequestBody ProductRequest r) {
        return menus.createProduct(rid(uid), r);
    }

    @PutMapping("/products/{id}")
    public ProductDto updateProduct(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody ProductRequest r) {
        return menus.updateProduct(rid(uid), id, r);
    }

    @PatchMapping("/products/{id}/availability")
    public ProductDto setAvailability(@AuthenticationPrincipal Long uid, @PathVariable Long id, @RequestParam boolean available) {
        return menus.setAvailability(rid(uid), id, available);
    }

    @DeleteMapping("/products/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteProduct(@AuthenticationPrincipal Long uid, @PathVariable Long id) { menus.deleteProduct(rid(uid), id); }

    // ---- commandes
    @GetMapping("/orders")
    public List<OrderDto> orders(@AuthenticationPrincipal Long uid, @RequestParam(required = false) OrderStatus status) {
        return orders.restaurantOrders(rid(uid), status);
    }

    @PostMapping("/orders/{id}/accept")
    public OrderDto accept(@AuthenticationPrincipal Long uid, @PathVariable Long id) {
        return orders.restaurantTransition(rid(uid), id, OrderStatus.ACCEPTED, null);
    }

    @PostMapping("/orders/{id}/reject")
    public OrderDto reject(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody RejectRequest r) {
        return orders.restaurantTransition(rid(uid), id, OrderStatus.REJECTED, r.reason());
    }

    @PostMapping("/orders/{id}/preparing")
    public OrderDto preparing(@AuthenticationPrincipal Long uid, @PathVariable Long id) {
        return orders.restaurantTransition(rid(uid), id, OrderStatus.PREPARING, null);
    }

    @PostMapping("/orders/{id}/ready")
    public OrderDto ready(@AuthenticationPrincipal Long uid, @PathVariable Long id) {
        return orders.restaurantTransition(rid(uid), id, OrderStatus.READY, null);
    }
}
