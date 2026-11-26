package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.DeliveryService;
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

    public DriverController(DeliveryService deliveries) { this.deliveries = deliveries; }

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

    @GetMapping("/deliveries")
    public List<DeliveryDto> history(@AuthenticationPrincipal Long uid) { return deliveries.history(uid); }

    @GetMapping("/earnings")
    public EarningsDto earnings(@AuthenticationPrincipal Long uid) { return deliveries.earnings(uid); }
}
