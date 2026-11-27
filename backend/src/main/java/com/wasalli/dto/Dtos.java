package com.wasalli.dto;

import com.wasalli.domain.Enums.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.time.*;
import java.util.List;
import java.util.Set;

/** Objets d'échange de l'API REST. */
public final class Dtos {
    private Dtos() {}

    // ---- Authentification
    public record RegisterRequest(@Email @NotBlank String email, @NotBlank @Size(min = 8, max = 100) String password,
                                  @NotBlank String fullName, String phone) {}
    public record LoginRequest(@NotBlank String email, @NotBlank String password) {}
    public record SocialLoginRequest(@NotNull Role role, @NotNull SocialProvider provider,
                                     @NotBlank @Size(max = 8192) String credential) {}
    public record AuthResponse(String token, Role role, Long userId, String fullName) {}

    // ---- Utilisateurs
    public record UserDto(Long id, String email, String fullName, String phone, Role role, AccountStatus accountStatus,
                          String vehicle, LocalDateTime createdAt) {}
    public record DriverCreateRequest(@Email @NotBlank String email, @NotBlank @Size(min = 8) String password,
                                      @NotBlank String fullName, String phone, String vehicle) {}
    public record DriverUpdateRequest(String fullName, String phone, String vehicle) {}
    public record AccountStatusRequest(@NotNull AccountStatus status) {}

    // ---- Restaurants
    public record RestaurantFields(@NotBlank String name, String description, String address, String phone, String imageUrl,
                                   Double latitude, Double longitude, Set<String> types, Set<String> cuisines,
                                   Set<String> specialties, @DecimalMin("0") BigDecimal deliveryFee, @Min(1) Integer prepMinutes) {}
    public record AdminRestaurantCreate(@Email @NotBlank String ownerEmail, @NotBlank @Size(min = 8) String ownerPassword,
                                        @NotBlank String ownerName, @Valid @NotNull RestaurantFields restaurant) {}
    public record RestaurantStatusRequest(@NotNull RestaurantStatusValue status) {}
    public enum RestaurantStatusValue { ACTIVE, INACTIVE }
    public record RestaurantSummary(Long id, String name, String description, String imageUrl, Set<String> types,
                                    Set<String> cuisines, Set<String> specialties, Double rating, int ratingCount,
                                    BigDecimal deliveryFee, int prepMinutes, OpeningStatus openingStatus,
                                    LocalDateTime reopensAt, boolean canOrder, Double distanceKm,
                                    RestaurantStatus status, String address, String phone, Double latitude, Double longitude) {}
    public record RestaurantDetails(RestaurantSummary restaurant, List<OpeningHourDto> hours) {}

    public record OpeningHourDto(@NotNull DayOfWeek day, @NotNull LocalTime open, @NotNull LocalTime close) {}

    public record ClosureRequest(LocalDateTime startDatetime, @NotNull LocalDateTime endDatetime,
                                 @NotNull ClosureReason reason, @Size(max = 1000) String description) {}
    public record ClosureDto(Long id, Long restaurantId, String restaurantName, LocalDateTime startDatetime,
                             LocalDateTime endDatetime, ClosureReason reason, String description, ClosureStatus status,
                             LocalDateTime createdAt) {}
    public record ClosedRestaurantRow(Long restaurantId, String name, OpeningStatus status, LocalDateTime reopensAt,
                                      ClosureReason reason, LocalDateTime closureStart, LocalDateTime closureEnd) {}

    // ---- Menu
    public record CategoryRequest(@NotBlank String name, Long parentId, Integer sortOrder) {}
    public record CategoryDto(Long id, String name, Long parentId, int sortOrder) {}
    public record OptionValueRequest(@NotBlank String name, @DecimalMin("0") BigDecimal extraPrice) {}
    public record OptionGroupRequest(@NotBlank String name, boolean multiple, boolean required,
                                     @Valid @NotEmpty List<OptionValueRequest> values) {}
    public record ProductRequest(Long categoryId, @NotBlank String name, String description,
                                 @NotNull @DecimalMin("0") BigDecimal price, String imageUrl, Boolean available,
                                 @Valid List<OptionGroupRequest> options) {}
    public record OptionValueDto(Long id, String name, BigDecimal extraPrice) {}
    public record OptionGroupDto(Long id, String name, boolean multiple, boolean required, List<OptionValueDto> values) {}
    public record ProductDto(Long id, Long categoryId, String name, String description, BigDecimal price, String imageUrl,
                             boolean available, List<OptionGroupDto> options) {}
    public record MenuDto(List<CategoryDto> categories, List<ProductDto> products) {}

    // ---- Adresses
    public record AddressRequest(String label, @NotBlank String line, String city, Double latitude, Double longitude) {}
    public record AddressDto(Long id, String label, String line, String city, Double latitude, Double longitude) {}

    // ---- Commandes
    public record OrderItemRequest(@NotNull Long productId, @Min(1) @Max(50) int quantity, List<Long> optionValueIds) {}
    public record OrderRequest(@NotNull Long restaurantId, Long addressId, String address, Double latitude, Double longitude,
                               @NotNull PaymentMethod paymentMethod, @Valid @NotEmpty List<OrderItemRequest> items,
                               Long redemptionId, @Size(max = 500) String note) {}
    public record OrderItemDto(Long productId, String name, int quantity, BigDecimal unitPrice, String options,
                               BigDecimal lineTotal) {}
    public record OrderDto(Long id, Long clientId, String clientName, Long restaurantId, String restaurantName,
                           OrderStatus status, PaymentMethod paymentMethod, PaymentStatus paymentStatus,
                           String deliveryAddress, BigDecimal subtotal, BigDecimal deliveryFee, BigDecimal discount,
                           BigDecimal tip, BigDecimal total, String note, List<OrderItemDto> items,
                           Long driverId, String driverName, LocalDateTime createdAt, LocalDateTime updatedAt) {}
    public record TipRequest(@NotNull @DecimalMin("0") @DecimalMax("200") BigDecimal amount) {}
    public record TrackingDto(OrderStatus status, Double driverLat, Double driverLng, Double distanceKm, Integer etaMinutes,
                              Integer delayMinutes, DelayReason delayReason, String driverName, LocalDateTime lastUpdatedAt,
                              List<String> timeline) {}

    // ---- Livraisons / livreur
    public record DeliveryDto(Long id, Long orderId, String restaurantName, String restaurantAddress, String deliveryAddress,
                              OrderStatus status, BigDecimal total, PaymentMethod paymentMethod, PaymentStatus paymentStatus,
                              BigDecimal deliveryFee, LocalDateTime assignedAt, LocalDateTime deliveredAt) {}
    public record AvailableDeliveryDto(Long orderId, String restaurantName, String restaurantAddress, String deliveryAddress,
                                       BigDecimal deliveryFee, BigDecimal total, PaymentMethod paymentMethod, Double distanceToRestaurantKm) {}
    public record DriverStatusRequest(@NotNull OrderStatus status) {}
    public record LocationRequest(@DecimalMin("-90") @DecimalMax("90") double latitude, @DecimalMin("-180") @DecimalMax("180") double longitude) {}
    public record IncidentRequest(@NotNull DelayReason reason, @Size(max = 1000) String description, @Min(0) @Max(240) Integer delayMinutes) {}
    public record EarningsDto(int deliveries, BigDecimal deliveryFees, BigDecimal tips, BigDecimal total) {}

    // ---- Fidélité
    public record LoyaltyDto(int points, List<LoyaltyTxDto> history) {}
    public record LoyaltyTxDto(int points, String reason, Long orderId, LocalDateTime createdAt) {}
    public record RewardRequest(@NotBlank String name, @Min(1) int pointsCost, @NotNull RewardType type, @DecimalMin("0") BigDecimal value, Boolean active) {}
    public record RewardDto(Long id, String name, int pointsCost, RewardType type, BigDecimal value, boolean active) {}
    public record RedemptionDto(Long id, RewardDto reward, boolean used, LocalDateTime createdAt) {}

    // ---- Avis, signalements, blocage
    public record ReviewRequest(@Min(1) @Max(5) int restaurantRating, @Min(1) @Max(5) Integer driverRating, @Size(max = 1000) String comment) {}
    public record ReportRequest(@NotNull ReportReason reason, @Size(max = 2000) String description) {}
    public record ReportDto(Long id, Long driverId, String driverName, Long clientId, String clientName, Long orderId,
                            ReportReason reason, String description, ReportStatus status, LocalDateTime createdAt) {}
    public record ReportStatusRequest(@NotNull ReportStatus status) {}

    // ---- Abonnements
    public record SubscriptionRequest(@NotNull Long restaurantId, @NotBlank String plan, @NotNull @DecimalMin("0") BigDecimal price,
                                      @NotNull LocalDate startDate, @NotNull LocalDate endDate, SubscriptionStatus status) {}
    public record SubscriptionDto(Long id, Long restaurantId, String restaurantName, String plan, BigDecimal price,
                                  LocalDate startDate, LocalDate endDate, SubscriptionStatus status) {}

    // ---- Notifications, statistiques, paiements
    public record NotificationDto(Long id, String title, String message, boolean read, LocalDateTime createdAt) {}
    public record PaymentDto(Long id, Long orderId, PaymentMethod method, PaymentStatus status, BigDecimal amount, LocalDateTime createdAt, LocalDateTime confirmedAt) {}
    public record RestaurantStats(OpeningStatus status, long ordersToday, long ordersInPreparation, long ordersCompleted,
                                  BigDecimal revenueToday, BigDecimal revenueTotal) {}
    public record AdminStats(long clients, long restaurants, long activeDrivers, long ordersToday, long ordersInProgress,
                             BigDecimal revenueToday, long openRestaurants, long closedRestaurants, long openReports, long incidents) {}
    public record IncidentDto(Long id, Long deliveryId, Long orderId, String driverName, DelayReason reason, String description,
                              Integer delayMinutes, LocalDateTime createdAt) {}
    public record DriverPerformance(Long driverId, String name, long deliveries, long delayedDeliveries, Double averageRating,
                                    long reports, BigDecimal tips) {}

    // ---- Ajouts : devis de panier, catalogue, refus, avis, blocage
    public record QuoteRequest(@NotNull Long restaurantId, @Valid @NotEmpty List<OrderItemRequest> items, Long redemptionId) {}
    public record QuoteResponse(BigDecimal subtotal, BigDecimal deliveryFee, BigDecimal discount, BigDecimal total,
                                boolean canOrder, String message) {}
    public record CatalogDto(java.util.Map<String, List<String>> restaurantTypes, List<String> cuisines, List<String> foodCategories) {}
    public record RejectRequest(@NotBlank @Size(max = 255) String reason) {}
    public record ReviewDto(Long id, Long orderId, int restaurantRating, Integer driverRating, String comment, LocalDateTime createdAt) {}
    public record BlockedDriverDto(Long driverId, String driverName, LocalDateTime since) {}
}
