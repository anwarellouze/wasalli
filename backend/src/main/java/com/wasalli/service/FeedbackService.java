package com.wasalli.service;

import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.BlockedDriver;
import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Delivery;
import com.wasalli.domain.DriverReport;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.ReportStatus;
import com.wasalli.domain.Review;
import com.wasalli.dto.Dtos.BlockedDriverDto;
import com.wasalli.dto.Dtos.ClientReviewItemDto;
import com.wasalli.dto.Dtos.DriverReviewItemDto;
import com.wasalli.dto.Dtos.DriverReviewsSummaryDto;
import com.wasalli.dto.Dtos.PublicReviewDto;
import com.wasalli.dto.Dtos.ReportDto;
import com.wasalli.dto.Dtos.ReportRequest;
import com.wasalli.dto.Dtos.ReviewDto;
import com.wasalli.dto.Dtos.ReviewRequest;
import com.wasalli.repo.BlockedDriverRepository;
import com.wasalli.repo.DeliveryRepository;
import com.wasalli.repo.DriverReportRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.repo.ReviewRepository;
import com.wasalli.web.ApiException;

/** Évaluations, signalements et blocage de livreurs (sections 25 à 27). */
@Service
public class FeedbackService {
    private final OrderRepository orders;
    private final DeliveryRepository deliveries;
    private final ReviewRepository reviews;
    private final DriverReportRepository reports;
    private final BlockedDriverRepository blocked;
    private final NotificationService notifications;

    public FeedbackService(OrderRepository orders, DeliveryRepository deliveries, ReviewRepository reviews,
                           DriverReportRepository reports, BlockedDriverRepository blocked, NotificationService notifications) {
        this.orders = orders;
        this.deliveries = deliveries;
        this.reviews = reviews;
        this.reports = reports;
        this.blocked = blocked;
        this.notifications = notifications;
    }

    @Transactional
    public ReviewDto review(Long clientId, Long orderId, ReviewRequest r) {
        CustomerOrder o = ownedOrder(clientId, orderId);
        if (o.getStatus() != OrderStatus.DELIVERED) throw ApiException.conflict("L'évaluation est possible après la livraison");
        if (reviews.findByOrderId(orderId).isPresent()) throw ApiException.conflict("Commande déjà évaluée");
        Delivery d = deliveries.findByOrderId(orderId).orElse(null);
        if (r.driverRating() != null && d == null) throw ApiException.badRequest("Aucun livreur à évaluer");
        Review rv = new Review();
        rv.setOrder(o);
        rv.setClient(o.getClient());
        rv.setRestaurant(o.getRestaurant());
        rv.setDriver(d == null ? null : d.getDriver());
        rv.setRestaurantRating(r.restaurantRating());
        rv.setDriverRating(r.driverRating());
        rv.setComment(r.comment());
        rv = reviews.save(rv);
        return new ReviewDto(rv.getId(), orderId, rv.getRestaurantRating(), rv.getDriverRating(), rv.getComment(), rv.getCreatedAt());
    }

    @Transactional
    public ReportDto report(Long clientId, Long orderId, ReportRequest r) {
        CustomerOrder o = ownedOrder(clientId, orderId);
        Delivery d = deliveries.findByOrderId(orderId).orElseThrow(() -> ApiException.conflict("Aucun livreur n'est affecté à cette commande"));
        DriverReport rep = new DriverReport();
        rep.setClient(o.getClient());
        rep.setDriver(d.getDriver());
        rep.setOrder(o);
        rep.setReason(r.reason());
        rep.setDescription(r.description());
        rep = reports.save(rep);
        notifications.notifyAdmins("Signalement livreur", d.getDriver().getFullName() + " : " + r.reason() + " (commande #" + orderId + ")");
        return dto(rep);
    }

    /** « Ne plus m'affecter ce livreur » : n'entraîne aucune sanction automatique (section 27). */
    @Transactional
    public BlockedDriverDto blockDriver(Long clientId, Long orderId) {
        CustomerOrder o = ownedOrder(clientId, orderId);
        Delivery d = deliveries.findByOrderId(orderId).orElseThrow(() -> ApiException.conflict("Aucun livreur n'est affecté à cette commande"));
        BlockedDriver b = blocked.findByClientIdAndDriverId(clientId, d.getDriver().getId()).orElseGet(() -> {
            BlockedDriver nb = new BlockedDriver();
            nb.setClient(o.getClient());
            nb.setDriver(d.getDriver());
            return blocked.save(nb);
        });
        return new BlockedDriverDto(b.getDriver().getId(), b.getDriver().getFullName(), b.getCreatedAt());
    }

    @Transactional
    public void unblock(Long clientId, Long driverId) {
        blocked.findByClientIdAndDriverId(clientId, driverId).ifPresent(blocked::delete);
    }

    @Transactional(readOnly = true)
    public List<BlockedDriverDto> blockedBy(Long clientId) {
        return blocked.findByClientId(clientId).stream()
                .map(b -> new BlockedDriverDto(b.getDriver().getId(), b.getDriver().getFullName(), b.getCreatedAt())).toList();
    }

    @Transactional(readOnly = true)
    public List<PublicReviewDto> restaurantReviews(Long restaurantId) {
        return reviews.findByRestaurantIdOrderByCreatedAtDesc(restaurantId).stream()
                .map(r -> new PublicReviewDto(r.getId(), r.getClient().getFullName(), r.getRestaurantRating(),
                        r.getComment(), r.getCreatedAt()))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ClientReviewItemDto> clientReviews(Long clientId) {
        return reviews.findByClientIdOrderByCreatedAtDesc(clientId).stream()
                .map(r -> new ClientReviewItemDto(r.getId(), r.getOrder().getId(), r.getRestaurant().getId(),
                        r.getRestaurant().getName(), r.getRestaurantRating(), r.getDriverRating(),
                        r.getComment(), r.getCreatedAt()))
                .toList();
    }

    @Transactional(readOnly = true)
    public DriverReviewsSummaryDto driverReviews(Long driverId) {
        List<DriverReviewItemDto> items = reviews.findByDriverIdOrderByCreatedAtDesc(driverId).stream()
                .filter(r -> r.getDriverRating() != null)
                .map(r -> new DriverReviewItemDto(r.getId(), r.getOrder().getId(), r.getClient().getFullName(),
                        r.getRestaurant().getName(), r.getDriverRating(), r.getComment(), r.getCreatedAt()))
                .toList();
        Double avg = reviews.averageDriverRating(driverId);
        return new DriverReviewsSummaryDto(avg == null ? null : Math.round(avg * 10) / 10.0, items.size(), items);
    }

    // ---- administration

    @Transactional(readOnly = true)
    public List<ReportDto> allReports() {
        return reports.findAllByOrderByCreatedAtDesc().stream().map(FeedbackService::dto).toList();
    }

    @Transactional
    public ReportDto setReportStatus(Long id, ReportStatus status) {
        DriverReport r = reports.findById(id).orElseThrow(() -> ApiException.notFound("Signalement"));
        r.setStatus(status);
        return dto(r);
    }

    private CustomerOrder ownedOrder(Long clientId, Long orderId) {
        return orders.findById(orderId).filter(o -> o.getClient().getId().equals(clientId))
                .orElseThrow(() -> ApiException.notFound("Commande"));
    }

    private static ReportDto dto(DriverReport r) {
        return new ReportDto(r.getId(), r.getDriver().getId(), r.getDriver().getFullName(), r.getClient().getId(),
                r.getClient().getFullName(), r.getOrder() == null ? null : r.getOrder().getId(), r.getReason(),
                r.getDescription(), r.getStatus(), r.getCreatedAt());
    }
}
