package com.wasalli.service;

import static org.junit.jupiter.api.Assertions.*;

import com.wasalli.domain.Closure;
import com.wasalli.domain.Enums.*;
import com.wasalli.domain.OpeningHour;
import com.wasalli.domain.Restaurant;
import com.wasalli.service.OpeningService.OpeningInfo;
import java.time.DayOfWeek;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Règles d'ouverture (sections 8, 10, 11). 2026-10-19 est un lundi. */
class OpeningServiceTest {
    private static final LocalDateTime MON_12H = LocalDateTime.of(2026, 10, 19, 12, 0);

    private static Restaurant restaurant() { return new Restaurant(); }

    private static OpeningHour hour(DayOfWeek d, int openH, int closeH) {
        OpeningHour h = new OpeningHour();
        h.setDayOfWeek(d);
        h.setOpenTime(LocalTime.of(openH, 0));
        h.setCloseTime(LocalTime.of(closeH, 0));
        return h;
    }

    private static Closure closure(LocalDateTime start, LocalDateTime end, ClosureStatus status) {
        Closure c = new Closure();
        c.setStartDatetime(start);
        c.setEndDatetime(end);
        c.setReason(ClosureReason.MAINTENANCE);
        c.setStatus(status);
        return c;
    }

    @Test
    void openDuringOpeningHours() {
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(), MON_12H);
        assertEquals(OpeningStatus.OPEN, i.status());
        assertTrue(i.canOrder());
    }

    @Test
    void closedBeforeOpeningReportsReopeningTime() {
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(),
                LocalDateTime.of(2026, 10, 19, 10, 0));
        assertEquals(OpeningStatus.CLOSED, i.status());
        assertFalse(i.canOrder());
        assertEquals(LocalDateTime.of(2026, 10, 19, 11, 0), i.reopensAt());
    }

    @Test
    void rangePastMidnightIsOpenTheNextMorning() {
        // Samedi 18:00 -> dimanche 02:00 (close <= open)
        List<OpeningHour> hours = List.of(hour(DayOfWeek.SATURDAY, 18, 2));
        assertEquals(OpeningStatus.OPEN,
                OpeningService.compute(restaurant(), hours, List.of(), LocalDateTime.of(2026, 10, 25, 1, 0)).status());
        assertEquals(OpeningStatus.CLOSED,
                OpeningService.compute(restaurant(), hours, List.of(), LocalDateTime.of(2026, 10, 25, 3, 0)).status());
    }

    @Test
    void exceptionalClosureOverridesOpeningHours() {
        Closure c = closure(MON_12H.minusHours(1), MON_12H.plusHours(4), ClosureStatus.ACTIVE);
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(c), MON_12H);
        assertEquals(OpeningStatus.TEMPORARILY_CLOSED, i.status());
        assertEquals(MON_12H.plusHours(4), i.reopensAt());
        assertFalse(i.canOrder());
    }

    @Test
    void cancelledClosureIsIgnored() {
        Closure c = closure(MON_12H.minusHours(1), MON_12H.plusHours(4), ClosureStatus.CANCELLED);
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(c), MON_12H);
        assertEquals(OpeningStatus.OPEN, i.status());
    }

    @Test
    void scheduledClosureDoesNotAffectNowButShiftsReopening() {
        // Fermé ce matin 10:00 ; ouverture normale à 11:00 mais fermeture programmée jusqu'à 16:00.
        LocalDateTime now = LocalDateTime.of(2026, 10, 19, 10, 0);
        Closure c = closure(LocalDateTime.of(2026, 10, 19, 10, 30), LocalDateTime.of(2026, 10, 19, 16, 0), ClosureStatus.SCHEDULED);
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(c), now);
        assertEquals(OpeningStatus.CLOSED, i.status());
        assertEquals(LocalDateTime.of(2026, 10, 19, 16, 0), i.reopensAt());
    }

    @Test
    void inactiveRestaurantIsNeverOpen() {
        Restaurant r = restaurant();
        r.setStatus(RestaurantStatus.INACTIVE);
        assertFalse(OpeningService.compute(r, List.of(hour(DayOfWeek.MONDAY, 11, 23)), List.of(), MON_12H).canOrder());
    }

    @Test
    void noHoursMeansClosedWithoutReopeningTime() {
        OpeningInfo i = OpeningService.compute(restaurant(), List.of(), List.of(), MON_12H);
        assertEquals(OpeningStatus.CLOSED, i.status());
        assertNull(i.reopensAt());
    }
}
