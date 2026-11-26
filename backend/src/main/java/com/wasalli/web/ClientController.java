package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.*;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

/** Espace client (application Android). */
@RestController
@RequestMapping("/api/client")
public class ClientController {
    private final OrderService orders;
    private final DeliveryService deliveries;
    private final LoyaltyService loyalty;
    private final FeedbackService feedback;
    private final AddressService addresses;

    public ClientController(OrderService orders, DeliveryService deliveries, LoyaltyService loyalty,
                            FeedbackService feedback, AddressService addresses) {
        this.orders = orders;
        this.deliveries = deliveries;
        this.loyalty = loyalty;
        this.feedback = feedback;
        this.addresses = addresses;
    }

    // ---- adresses
    @GetMapping("/addresses")
    public List<AddressDto> addresses(@AuthenticationPrincipal Long uid) { return addresses.mine(uid); }

    @PostMapping("/addresses")
    @ResponseStatus(HttpStatus.CREATED)
    public AddressDto addAddress(@AuthenticationPrincipal Long uid, @Valid @RequestBody AddressRequest r) { return addresses.create(uid, r); }

    @DeleteMapping("/addresses/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteAddress(@AuthenticationPrincipal Long uid, @PathVariable Long id) { addresses.delete(uid, id); }

    // ---- panier / commandes
    @PostMapping("/cart/quote")
    public QuoteResponse quote(@AuthenticationPrincipal Long uid, @Valid @RequestBody QuoteRequest r) { return orders.quote(uid, r); }

    @PostMapping("/orders")
    @ResponseStatus(HttpStatus.CREATED)
    public OrderDto create(@AuthenticationPrincipal Long uid, @Valid @RequestBody OrderRequest r) { return orders.create(uid, r); }

    @GetMapping("/orders")
    public List<OrderDto> myOrders(@AuthenticationPrincipal Long uid) { return orders.clientOrders(uid); }

    @GetMapping("/orders/{id}")
    public OrderDto order(@AuthenticationPrincipal Long uid, @PathVariable Long id) { return orders.clientOrder(uid, id); }

    @PostMapping("/orders/{id}/cancel")
    public OrderDto cancel(@AuthenticationPrincipal Long uid, @PathVariable Long id) { return orders.cancel(uid, id); }

    @GetMapping("/orders/{id}/tracking")
    public TrackingDto tracking(@AuthenticationPrincipal Long uid, @PathVariable Long id) { return deliveries.trackingForClient(uid, id); }

    @PostMapping("/orders/{id}/tip")
    public OrderDto tip(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody TipRequest r) {
        return orders.addTip(uid, id, r.amount());
    }

    // ---- avis, signalement, blocage
    @PostMapping("/orders/{id}/review")
    @ResponseStatus(HttpStatus.CREATED)
    public ReviewDto review(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody ReviewRequest r) {
        return feedback.review(uid, id, r);
    }

    @PostMapping("/orders/{id}/report-driver")
    @ResponseStatus(HttpStatus.CREATED)
    public ReportDto report(@AuthenticationPrincipal Long uid, @PathVariable Long id, @Valid @RequestBody ReportRequest r) {
        return feedback.report(uid, id, r);
    }

    @PostMapping("/orders/{id}/block-driver")
    public BlockedDriverDto block(@AuthenticationPrincipal Long uid, @PathVariable Long id) { return feedback.blockDriver(uid, id); }

    @GetMapping("/blocked-drivers")
    public List<BlockedDriverDto> blocked(@AuthenticationPrincipal Long uid) { return feedback.blockedBy(uid); }

    @DeleteMapping("/blocked-drivers/{driverId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void unblock(@AuthenticationPrincipal Long uid, @PathVariable Long driverId) { feedback.unblock(uid, driverId); }

    // ---- fidélité
    @GetMapping("/loyalty")
    public LoyaltyDto points(@AuthenticationPrincipal Long uid) { return loyalty.account(uid); }

    @GetMapping("/rewards")
    public List<RewardDto> rewards() { return loyalty.catalog(); }

    @PostMapping("/rewards/{id}/redeem")
    @ResponseStatus(HttpStatus.CREATED)
    public RedemptionDto redeem(@AuthenticationPrincipal Long uid, @PathVariable Long id) { return loyalty.redeem(uid, id); }

    @GetMapping("/redemptions")
    public List<RedemptionDto> redemptions(@AuthenticationPrincipal Long uid) { return loyalty.availableRedemptions(uid); }
}
