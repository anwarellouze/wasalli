package com.wasalli.domain;

/** Énumérations métier issues du cahier des charges. */
public final class Enums {
    private Enums() {}

    public enum Role { CLIENT, RESTAURANT, DRIVER, ADMIN }
    public enum SocialProvider { GOOGLE, FACEBOOK }
    public enum AccountStatus { ACTIVE, SUSPENDED, DISABLED }
    public enum RestaurantStatus { ACTIVE, INACTIVE }
    /** Statut d'ouverture calculé (section 8). */
    public enum OpeningStatus { OPEN, CLOSED, TEMPORARILY_CLOSED }
    public enum ClosureStatus { SCHEDULED, ACTIVE, ENDED, CANCELLED }
    public enum ClosureReason { PAUSE, TECHNICAL_ISSUE, STAFF_SHORTAGE, MAINTENANCE, SPECIAL_EVENT, OUT_OF_STOCK, EXCEPTIONAL, OTHER }
    public enum OrderStatus { PENDING, ACCEPTED, PREPARING, READY, ASSIGNED, PICKED_UP, ON_DELIVERY, DELIVERED, CANCELLED, REJECTED }
    public enum PaymentMethod { CARD, CASH_ON_DELIVERY }
    public enum PaymentStatus { PENDING, PAID, FAILED, REFUNDED }
    public enum SubscriptionStatus { PENDING, ACTIVE, EXPIRED, CANCELLED }
    public enum DelayReason { TRAFFIC, ACCIDENT, ROAD_BLOCKED, VEHICLE_ISSUE, RESTAURANT_WAIT, ADDRESS_ISSUE, OTHER }
    public enum ReportReason { INAPPROPRIATE_BEHAVIOR, MAJOR_DELAY, AGGRESSIVE_BEHAVIOR, PAYMENT_ISSUE, DAMAGED_ORDER, RULES_VIOLATION, COMMUNICATION_ISSUE, OTHER }
    public enum ReportStatus { OPEN, REVIEWED, DISMISSED }
    public enum RewardType { FREE_DELIVERY, DISCOUNT, VOUCHER }
    public enum PromotionType { PERCENTAGE, FIXED }
}
