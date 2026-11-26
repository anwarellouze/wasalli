package com.wasalli.service;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Comparator;
import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Closure;
import com.wasalli.domain.Enums.ClosureStatus;
import com.wasalli.domain.Enums.OpeningStatus;
import com.wasalli.domain.Enums.RestaurantStatus;
import com.wasalli.domain.OpeningHour;
import com.wasalli.domain.Restaurant;
import com.wasalli.repo.ClosureRepository;
import com.wasalli.repo.OpeningHourRepository;

/**
 * Calcule l'état d'ouverture d'un restaurant (sections 8, 10, 11) à partir de :
 * statut du compte, fermetures déclarées, horaires hebdomadaires.
 */
@Service
public class OpeningService {

    public record OpeningInfo(OpeningStatus status, LocalDateTime reopensAt, Closure closure) {
        public boolean canOrder() { return status == OpeningStatus.OPEN; }
    }

    private final OpeningHourRepository hoursRepo;
    private final ClosureRepository closureRepo;
    private final Clock clock;

    public OpeningService(OpeningHourRepository hoursRepo, ClosureRepository closureRepo, Clock clock) {
        this.hoursRepo = hoursRepo;
        this.closureRepo = closureRepo;
        this.clock = clock;
    }

    public LocalDateTime now() { return LocalDateTime.now(clock); }

    @Transactional(readOnly = true)
    public OpeningInfo info(Restaurant r) {
        return compute(r, hoursRepo.findByRestaurantId(r.getId()),
                closureRepo.findByRestaurantIdAndStatusNot(r.getId(), ClosureStatus.CANCELLED), now());
    }

    /** Version pure (sans accès base) pour faciliter les tests. */
    public static OpeningInfo compute(Restaurant r, List<OpeningHour> hours, List<Closure> closures, LocalDateTime now) {
        if (r.getStatus() != RestaurantStatus.ACTIVE) {
            return new OpeningInfo(OpeningStatus.CLOSED, null, null);
        }
        // 1. Fermeture exceptionnelle en cours (même pendant les horaires habituels)
        Closure active = closures.stream()
                .filter(c -> c.getStatus() != ClosureStatus.CANCELLED)
                .filter(c -> !now.isBefore(c.getStartDatetime()) && now.isBefore(c.getEndDatetime()))
                .max(Comparator.comparing(Closure::getEndDatetime)).orElse(null);
        if (active != null) {
            return new OpeningInfo(OpeningStatus.TEMPORARILY_CLOSED, active.getEndDatetime(), active);
        }
        // 2. Horaires hebdomadaires (plage pouvant passer minuit)
        for (OpeningHour h : hours) {
            for (int back = 0; back <= 1; back++) {
                LocalDate day = now.toLocalDate().minusDays(back);
                if (h.getDayOfWeek() != day.getDayOfWeek()) continue;
                LocalDateTime start = day.atTime(h.getOpenTime());
                LocalDateTime end = endOf(day, h);
                if (!now.isBefore(start) && now.isBefore(end)) {
                    return new OpeningInfo(OpeningStatus.OPEN, null, null);
                }
            }
        }
        // 3. Fermé : prochaine ouverture dans les 7 jours (hors période de fermeture déclarée)
        LocalDateTime next = null;
        for (int ahead = 0; ahead <= 7; ahead++) {
            LocalDate day = now.toLocalDate().plusDays(ahead);
            for (OpeningHour h : hours) {
                if (h.getDayOfWeek() != day.getDayOfWeek()) continue;
                LocalDateTime start = day.atTime(h.getOpenTime());
                if (start.isAfter(now) && (next == null || start.isBefore(next))) next = start;
            }
            if (next != null) break;
        }
        if (next != null) {
            final LocalDateTime candidate = next;
            Closure covering = closures.stream()
                    .filter(c -> c.getStatus() != ClosureStatus.CANCELLED)
                    .filter(c -> !candidate.isBefore(c.getStartDatetime()) && candidate.isBefore(c.getEndDatetime()))
                    .findFirst().orElse(null);
            if (covering != null) next = covering.getEndDatetime();
        }
        return new OpeningInfo(OpeningStatus.CLOSED, next, null);
    }

    private static LocalDateTime endOf(LocalDate day, OpeningHour h) {
        return h.getCloseTime().isAfter(h.getOpenTime()) ? day.atTime(h.getCloseTime()) : day.plusDays(1).atTime(h.getCloseTime());
    }
}
