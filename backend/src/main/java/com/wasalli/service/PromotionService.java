package com.wasalli.service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Promotion;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.Enums.PromotionType;
import com.wasalli.dto.Dtos.PromotionDto;
import com.wasalli.dto.Dtos.PromotionRequest;
import com.wasalli.repo.PromotionRepository;
import com.wasalli.web.ApiException;

@Service
public class PromotionService {
    private final PromotionRepository promotions;
    private final RestaurantService restaurants;
    private final NotificationService notifications;
    private final OpeningService opening;

    public PromotionService(PromotionRepository promotions, RestaurantService restaurants,
                            NotificationService notifications, OpeningService opening) {
        this.promotions = promotions;
        this.restaurants = restaurants;
        this.notifications = notifications;
        this.opening = opening;
    }

    @Transactional(readOnly = true)
    public List<PromotionDto> mine(Long userId) {
        Long restaurantId = restaurants.ownedBy(userId).getId();
        return promotions.findByRestaurantIdOrderByCreatedAtDesc(restaurantId).stream()
                .map(this::dto).toList();
    }

    @Transactional
    public PromotionDto create(Long userId, PromotionRequest request) {
        Restaurant restaurant = restaurants.ownedBy(userId);
        String code = normalize(request.code());
        validateValue(request.type(), request.value());
        if (!request.expiresAt().isAfter(opening.now())) {
            throw ApiException.badRequest("La date d'expiration doit être dans le futur");
        }
        if (promotions.existsByRestaurantIdAndCode(restaurant.getId(), code)) {
            throw ApiException.conflict("Ce code existe déjà pour votre restaurant");
        }

        Promotion promotion = new Promotion();
        promotion.setRestaurant(restaurant);
        promotion.setCode(code);
        promotion.setDescription(cleanDescription(request.description()));
        promotion.setType(request.type());
        promotion.setValue(request.value());
        promotion.setExpiresAt(request.expiresAt());
        promotion.setActive(true);
        promotion.setCreatedAt(opening.now());
        Promotion saved = promotions.save(promotion);

        String discount = request.type() == PromotionType.PERCENTAGE
                ? request.value().stripTrailingZeros().toPlainString() + "%"
                : request.value().stripTrailingZeros().toPlainString() + " DT";
        notifications.notifyActiveClients("Promotion chez " + restaurant.getName(),
                "Code " + code + " : " + discount + " de réduction jusqu'au " + request.expiresAt().format(
                        java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm")) + ".");
        return dto(saved);
    }

    @Transactional
    public PromotionDto setActive(Long userId, Long promotionId, boolean active) {
        Long restaurantId = restaurants.ownedBy(userId).getId();
        Promotion promotion = promotions.findByIdAndRestaurantId(promotionId, restaurantId)
                .orElseThrow(() -> ApiException.notFound("Promotion"));
        if (active && !promotion.getExpiresAt().isAfter(opening.now())) {
            throw ApiException.conflict("Cette promotion est expirée");
        }
        promotion.setActive(active);
        return dto(promotion);
    }

    @Transactional(readOnly = true)
    public Promotion forOrder(Long restaurantId, String rawCode) {
        if (rawCode == null || rawCode.isBlank()) return null;
        String code = normalize(rawCode);
        Promotion promotion = promotions.findByRestaurantIdAndCode(restaurantId, code)
                .orElseThrow(() -> ApiException.badRequest("Code promotionnel invalide"));
        if (!promotion.isActive()) throw ApiException.conflict("Cette promotion n'est plus active");
        if (!promotion.getExpiresAt().isAfter(opening.now())) {
            throw ApiException.conflict("Cette promotion a expiré");
        }
        return promotion;
    }

    private void validateValue(PromotionType type, BigDecimal value) {
        if (value == null || value.signum() <= 0) {
            throw ApiException.badRequest("La valeur de la réduction doit être supérieure à zéro");
        }
        if (type == PromotionType.PERCENTAGE && value.compareTo(BigDecimal.valueOf(100)) > 0) {
            throw ApiException.badRequest("Une réduction en pourcentage ne peut pas dépasser 100 %");
        }
    }

    private String normalize(String code) {
        return code.trim().toUpperCase(Locale.ROOT);
    }

    private String cleanDescription(String description) {
        return description == null || description.isBlank() ? null : description.trim();
    }

    private PromotionDto dto(Promotion promotion) {
        return new PromotionDto(promotion.getId(), promotion.getCode(), promotion.getDescription(),
                promotion.getType(), promotion.getValue(), promotion.getExpiresAt(),
                promotion.isActive(), promotion.getCreatedAt());
    }
}
