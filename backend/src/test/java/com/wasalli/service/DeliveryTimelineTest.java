package com.wasalli.service;

import static org.junit.jupiter.api.Assertions.*;

import com.wasalli.domain.Enums.OrderStatus;
import java.util.List;
import org.junit.jupiter.api.Test;

class DeliveryTimelineTest {
    @Test
    void pendingOrderHasConfirmationDoneAndRestaurantStepCurrent() {
        List<String> t = DeliveryService.timeline(OrderStatus.PENDING);
        assertEquals(9, t.size());
        assertTrue(t.get(0).startsWith("✓"));
        assertTrue(t.get(1).startsWith("●"));
        assertTrue(t.get(2).startsWith("○"));
    }

    @Test
    void deliveredOrderHasEveryStepDone() {
        assertTrue(DeliveryService.timeline(OrderStatus.DELIVERED).stream().allMatch(s -> s.startsWith("✓")));
    }

    @Test
    void cancelledAndRejectedOrdersShowASingleFailureLine() {
        assertEquals(1, DeliveryService.timeline(OrderStatus.CANCELLED).size());
        assertEquals(1, DeliveryService.timeline(OrderStatus.REJECTED).size());
    }
}
