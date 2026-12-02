// Contrats de l'API Wasalli (miroir de com.wasalli.dto.Dtos côté backend).

export type Role = 'CLIENT' | 'RESTAURANT' | 'DRIVER' | 'ADMIN';
export type AccountStatus = 'ACTIVE' | 'SUSPENDED' | 'DISABLED';
export type RestaurantStatus = 'ACTIVE' | 'INACTIVE';
export type OpeningStatus = 'OPEN' | 'CLOSED' | 'TEMPORARILY_CLOSED';
export type ClosureStatus = 'SCHEDULED' | 'ACTIVE' | 'ENDED' | 'CANCELLED';
export type ClosureReason =
  | 'PAUSE' | 'TECHNICAL_ISSUE' | 'STAFF_SHORTAGE' | 'MAINTENANCE'
  | 'SPECIAL_EVENT' | 'OUT_OF_STOCK' | 'EXCEPTIONAL' | 'OTHER';
export type OrderStatus =
  | 'PENDING' | 'ACCEPTED' | 'PREPARING' | 'READY' | 'ASSIGNED'
  | 'PICKED_UP' | 'ON_DELIVERY' | 'DELIVERED' | 'CANCELLED' | 'REJECTED';
export type PaymentMethod = 'CARD' | 'CASH_ON_DELIVERY';
export type PaymentStatus = 'PENDING' | 'PAID' | 'FAILED' | 'REFUNDED';
export type SubscriptionStatus = 'PENDING' | 'ACTIVE' | 'EXPIRED' | 'CANCELLED';
export type DelayReason =
  | 'TRAFFIC' | 'ACCIDENT' | 'ROAD_BLOCKED' | 'VEHICLE_ISSUE'
  | 'RESTAURANT_WAIT' | 'ADDRESS_ISSUE' | 'OTHER';
export type ReportReason =
  | 'INAPPROPRIATE_BEHAVIOR' | 'MAJOR_DELAY' | 'AGGRESSIVE_BEHAVIOR' | 'PAYMENT_ISSUE'
  | 'DAMAGED_ORDER' | 'RULES_VIOLATION' | 'COMMUNICATION_ISSUE' | 'OTHER';
export type ReportStatus = 'OPEN' | 'REVIEWED' | 'DISMISSED';
export type RewardType = 'FREE_DELIVERY' | 'DISCOUNT' | 'VOUCHER';
export type PromotionType = 'PERCENTAGE' | 'FIXED';
export type DayName = 'MONDAY' | 'TUESDAY' | 'WEDNESDAY' | 'THURSDAY' | 'FRIDAY' | 'SATURDAY' | 'SUNDAY';

export interface AuthResponse { token: string; role: Role; userId: number; fullName: string; }
export interface Session { token: string; role: Role; userId: number; fullName: string; }

export interface UserDto {
  id: number; email: string; fullName: string; phone: string | null; role: Role;
  accountStatus: AccountStatus; vehicle: string | null; createdAt: string;
}
export interface DriverCreateRequest { email: string; password: string; fullName: string; phone?: string; vehicle?: string; }
export interface DriverUpdateRequest { fullName?: string; phone?: string; vehicle?: string; }

export interface RestaurantFields {
  name: string; description?: string | null; address?: string | null; phone?: string | null; imageUrl?: string | null;
  latitude?: number | null; longitude?: number | null; types: string[]; cuisines: string[]; specialties: string[];
  deliveryFee?: number | null; prepMinutes?: number | null;
}
export interface AdminRestaurantCreate {
  ownerEmail: string; ownerPassword: string; ownerName: string; restaurant: RestaurantFields;
  initialCategories?: string[];
  initialProducts?: InitialProductRequest[];
}
export interface InitialProductRequest { name: string; description?: string | null; price: number; categoryName?: string | null; }
export interface RestaurantSummary {
  id: number; name: string; description: string | null; imageUrl: string | null;
  types: string[]; cuisines: string[]; specialties: string[]; rating: number | null; ratingCount: number;
  deliveryFee: number; prepMinutes: number; openingStatus: OpeningStatus; reopensAt: string | null;
  canOrder: boolean; distanceKm: number | null; status: RestaurantStatus; address: string | null;
  phone: string | null; latitude: number | null; longitude: number | null;
}
export interface OpeningHourDto { day: DayName; open: string; close: string; }
export interface RestaurantDetails { restaurant: RestaurantSummary; hours: OpeningHourDto[]; }

export interface ClosureRequest { startDatetime?: string | null; endDatetime: string; reason: ClosureReason; description?: string; }
export interface ClosureDto {
  id: number; restaurantId: number; restaurantName: string; startDatetime: string; endDatetime: string;
  reason: ClosureReason; description: string | null; status: ClosureStatus; createdAt: string;
}
export interface ClosedRestaurantRow {
  restaurantId: number; name: string; status: OpeningStatus; reopensAt: string | null;
  reason: ClosureReason | null; closureStart: string | null; closureEnd: string | null;
}

export interface CategoryDto { id: number; name: string; parentId: number | null; sortOrder: number; }
export interface CategoryRequest { name: string; parentId?: number | null; sortOrder?: number | null; }
export interface OptionValueDto { id: number; name: string; extraPrice: number; }
export interface OptionGroupDto { id: number; name: string; multiple: boolean; required: boolean; values: OptionValueDto[]; }
export interface ProductDto {
  id: number; categoryId: number | null; name: string; description: string | null; price: number;
  imageUrl: string | null; available: boolean; options: OptionGroupDto[];
}
export interface OptionGroupRequest { name: string; multiple: boolean; required: boolean; values: { name: string; extraPrice: number }[]; }
export interface ProductRequest {
  categoryId?: number | null; name: string; description?: string | null; price: number;
  imageUrl?: string | null; available?: boolean; options?: OptionGroupRequest[];
}
export interface MenuDto { categories: CategoryDto[]; products: ProductDto[]; }

export interface OrderItemDto {
  productId: number; name: string; quantity: number; unitPrice: number; options: string | null; lineTotal: number;
}
export interface OrderDto {
  id: number; clientId: number; clientName: string; restaurantId: number; restaurantName: string;
  status: OrderStatus; paymentMethod: PaymentMethod; paymentStatus: PaymentStatus | null;
  deliveryAddress: string; subtotal: number; deliveryFee: number; discount: number; tip: number; total: number;
  note: string | null; promotionCode: string | null; items: OrderItemDto[]; driverId: number | null; driverName: string | null;
  createdAt: string; updatedAt: string;
}
export interface TrackingDto {
  status: OrderStatus; driverLat: number | null; driverLng: number | null; distanceKm: number | null;
  etaMinutes: number | null; delayMinutes: number | null; delayReason: DelayReason | null;
  driverName: string | null; timeline: string[];
}

export interface RestaurantStats {
  status: OpeningStatus; ordersToday: number; ordersInPreparation: number; ordersCompleted: number;
  revenueToday: number; revenueTotal: number;
}
export interface AdminStats {
  clients: number; restaurants: number; activeDrivers: number; ordersToday: number; ordersInProgress: number;
  revenueToday: number; openRestaurants: number; closedRestaurants: number; openReports: number; incidents: number;
}
export interface PaymentDto {
  id: number; orderId: number; method: PaymentMethod; status: PaymentStatus; amount: number;
  createdAt: string; confirmedAt: string | null;
}
export interface IncidentDto {
  id: number; deliveryId: number; orderId: number; driverName: string; reason: DelayReason;
  description: string | null; delayMinutes: number | null; createdAt: string;
}
export interface DriverPerformance {
  driverId: number; name: string; deliveries: number; delayedDeliveries: number;
  averageRating: number | null; reports: number; tips: number;
}
export interface ReportDto {
  id: number; driverId: number; driverName: string; clientId: number; clientName: string; orderId: number | null;
  reason: ReportReason; description: string | null; status: ReportStatus; createdAt: string;
}
export interface RewardDto { id: number; name: string; pointsCost: number; type: RewardType; value: number; active: boolean; }
export interface RewardRequest { name: string; pointsCost: number; type: RewardType; value: number; active?: boolean; }
export interface PromotionDto {
  id: number; code: string; description: string | null; type: PromotionType; value: number;
  expiresAt: string; active: boolean; createdAt: string;
}
export interface PromotionRequest {
  code: string; description?: string | null; type: PromotionType; value: number; expiresAt: string;
}
export interface SubscriptionDto {
  id: number; restaurantId: number; restaurantName: string; plan: string; price: number;
  startDate: string; endDate: string; status: SubscriptionStatus;
}
export interface SubscriptionRequest {
  restaurantId: number; plan: string; price: number; startDate: string; endDate: string; status?: SubscriptionStatus;
}
export interface CatalogDto { restaurantTypes: Record<string, string[]>; cuisines: string[]; foodCategories: string[]; }
export interface NotificationDto { id: number; title: string; message: string; read: boolean; createdAt: string; }
