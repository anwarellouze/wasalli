package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.DeliveryService;
import com.wasalli.service.FeedbackService;
import com.wasalli.service.OrderMessageService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

/** Espace livreur (application Android). */
@RestController
@RequestMapping("/api/driver")
public class DriverController {
    private final DeliveryService deliveries;
    private final OrderMessageService messages;
    private final FeedbackService feedback;

    public DriverController(DeliveryService deliveries, OrderMessageService messages, FeedbackService feedback) {
        this.deliveries = deliveries;
        this.messages = messages;
        this.feedback = feedback;
    }

    @GetMapping("/deliveries/available")
    public List<AvailableDeliveryDto> available(@AuthenticationPrincipal Long uid, @RequestParam(required = false) Double lat,
                                                @RequestParam(required = false) Double lng) {
        return deliveries.available(uid, lat, lng);
    }

    @PostMapping("/deliveries/{orderId}/accept")
    public DeliveryDto accept(@AuthenticationPrincipal Long uid, @PathVariable Long orderId) { return deliveries.accept(uid, orderId); }

    /** Statuts acceptés : PICKED_UP, ON_DELIVERY, DELIVERED (dans cet ordre). */
    @PostMapping("/deliveries/{orderId}/status")
    public DeliveryDto status(@AuthenticationPrincipal Long uid, @PathVariable Long orderId, @Valid @RequestBody DriverStatusRequest r) {
        return deliveries.progress(uid, orderId, r.status());
    }

    @PostMapping("/deliveries/{orderId}/location")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void location(@AuthenticationPrincipal Long uid, @PathVariable Long orderId, @Valid @RequestBody LocationRequest r) {
        deliveries.updateLocation(uid, orderId, r);
    }

    @PostMapping("/deliveries/{orderId}/incident")
    @ResponseStatus(HttpStatus.CREATED)
    public void incident(@AuthenticationPrincipal Long uid, @PathVariable Long orderId, @Valid @RequestBody IncidentRequest r) {
        deliveries.reportIncident(uid, orderId, r);
    }

    @GetMapping("/deliveries/{orderId}/messages")
    public List<OrderMessageDto> messages(@AuthenticationPrincipal Long uid, @PathVariable Long orderId) {
        return messages.driverMessages(uid, orderId);
    }

    @PostMapping("/deliveries/{orderId}/messages")
    @ResponseStatus(HttpStatus.CREATED)
    public OrderMessageDto sendMessage(@AuthenticationPrincipal Long uid, @PathVariable Long orderId, @Valid @RequestBody MessageRequest r) {
        return messages.sendFromDriver(uid, orderId, r);
    }

    @GetMapping("/deliveries")
    public List<DeliveryDto> history(@AuthenticationPrincipal Long uid) { return deliveries.history(uid); }

    @GetMapping("/earnings")
    public EarningsDto earnings(@AuthenticationPrincipal Long uid) { return deliveries.earnings(uid); }

    @GetMapping("/withdrawals")
    public List<WithdrawalDto> withdrawals(@AuthenticationPrincipal Long uid) { return deliveries.withdrawalHistory(uid); }

    @PostMapping("/withdrawals")
    @ResponseStatus(HttpStatus.CREATED)
    public WithdrawalDto withdraw(@AuthenticationPrincipal Long uid, @Valid @RequestBody WithdrawRequest r) {
        return deliveries.requestWithdrawal(uid, r);
    }

    @GetMapping("/reviews")
    public DriverReviewsSummaryDto reviews(@AuthenticationPrincipal Long uid) { return feedback.driverReviews(uid); }
}
