import { Injectable, inject } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { API_URL } from './config';
import * as M from './models';

/** Client typé de l'API REST Wasalli. Toutes les méthodes renvoient des Observables. */
@Injectable({ providedIn: 'root' })
export class Api {
  private http = inject(HttpClient);
  private base = inject(API_URL);
  private u = (path: string) => `${this.base.value}${path}`;

  // ---- public
  catalog = () => this.http.get<M.CatalogDto>(this.u('/public/catalog'));

  // ---- notifications
  notifications = () => this.http.get<M.NotificationDto[]>(this.u('/notifications'));
  markNotificationRead = (id: number) => this.http.post<void>(this.u(`/notifications/${id}/read`), {});

  // ---- entreprise (admin)
  admin = {
    stats: () => this.http.get<M.AdminStats>(this.u('/admin/stats')),
    clients: () => this.http.get<M.UserDto[]>(this.u('/admin/clients')),
    drivers: () => this.http.get<M.UserDto[]>(this.u('/admin/drivers')),
    driverPerformance: () => this.http.get<M.DriverPerformance[]>(this.u('/admin/drivers/performance')),
    createDriver: (r: M.DriverCreateRequest) => this.http.post<M.UserDto>(this.u('/admin/drivers'), r),
    updateDriver: (id: number, r: M.DriverUpdateRequest) => this.http.put<M.UserDto>(this.u(`/admin/drivers/${id}`), r),
    setUserStatus: (id: number, status: M.AccountStatus) =>
      this.http.patch<M.UserDto>(this.u(`/admin/users/${id}/status`), { status }),
    restaurants: () => this.http.get<M.RestaurantSummary[]>(this.u('/admin/restaurants')),
    restaurant: (id: number) => this.http.get<M.RestaurantDetails>(this.u(`/admin/restaurants/${id}`)),
    createRestaurant: (r: M.AdminRestaurantCreate) => this.http.post<M.RestaurantSummary>(this.u('/admin/restaurants'), r),
    updateRestaurant: (id: number, r: M.RestaurantFields) =>
      this.http.put<M.RestaurantSummary>(this.u(`/admin/restaurants/${id}`), r),
    setRestaurantStatus: (id: number, status: M.RestaurantStatus) =>
      this.http.patch<M.RestaurantSummary>(this.u(`/admin/restaurants/${id}/status`), { status }),
    restaurantMenu: (id: number) => this.http.get<M.MenuDto>(this.u(`/admin/restaurants/${id}/menu`)),
    restaurantOrders: (id: number) => this.http.get<M.OrderDto[]>(this.u(`/admin/restaurants/${id}/orders`)),
    restaurantSubscriptions: (id: number) =>
      this.http.get<M.SubscriptionDto[]>(this.u(`/admin/restaurants/${id}/subscriptions`)),
    restaurantClosures: (id: number) => this.http.get<M.ClosureDto[]>(this.u(`/admin/restaurants/${id}/closures`)),
    closedRestaurants: () => this.http.get<M.ClosedRestaurantRow[]>(this.u('/admin/closed-restaurants')),
    closures: () => this.http.get<M.ClosureDto[]>(this.u('/admin/closures')),
    orders: () => this.http.get<M.OrderDto[]>(this.u('/admin/orders')),
    tracking: (orderId: number) => this.http.get<M.TrackingDto>(this.u(`/admin/orders/${orderId}/tracking`)),
    payments: () => this.http.get<M.PaymentDto[]>(this.u('/admin/payments')),
    incidents: () => this.http.get<M.IncidentDto[]>(this.u('/admin/incidents')),
    reports: () => this.http.get<M.ReportDto[]>(this.u('/admin/reports')),
    setReportStatus: (id: number, status: M.ReportStatus) =>
      this.http.patch<M.ReportDto>(this.u(`/admin/reports/${id}`), { status }),
    rewards: () => this.http.get<M.RewardDto[]>(this.u('/admin/rewards')),
    createReward: (r: M.RewardRequest) => this.http.post<M.RewardDto>(this.u('/admin/rewards'), r),
    updateReward: (id: number, r: M.RewardRequest) => this.http.put<M.RewardDto>(this.u(`/admin/rewards/${id}`), r),
    subscriptions: () => this.http.get<M.SubscriptionDto[]>(this.u('/admin/subscriptions')),
    createSubscription: (r: M.SubscriptionRequest) => this.http.post<M.SubscriptionDto>(this.u('/admin/subscriptions'), r),
    updateSubscription: (id: number, r: M.SubscriptionRequest) =>
      this.http.put<M.SubscriptionDto>(this.u(`/admin/subscriptions/${id}`), r),
  };

  // ---- restaurant
  resto = {
    profile: () => this.http.get<M.RestaurantSummary>(this.u('/restaurant/profile')),
    updateProfile: (f: M.RestaurantFields) => this.http.put<M.RestaurantSummary>(this.u('/restaurant/profile'), f),
    hours: () => this.http.get<M.OpeningHourDto[]>(this.u('/restaurant/hours')),
    setHours: (h: M.OpeningHourDto[]) => this.http.put<M.OpeningHourDto[]>(this.u('/restaurant/hours'), h),
    closures: () => this.http.get<M.ClosureDto[]>(this.u('/restaurant/closures')),
    declareClosure: (r: M.ClosureRequest) => this.http.post<M.ClosureDto>(this.u('/restaurant/closures'), r),
    cancelClosure: (id: number) => this.http.delete<M.ClosureDto>(this.u(`/restaurant/closures/${id}`)),
    stats: () => this.http.get<M.RestaurantStats>(this.u('/restaurant/stats')),
    promotions: () => this.http.get<M.PromotionDto[]>(this.u('/restaurant/promotions')),
    createPromotion: (request: M.PromotionRequest) =>
      this.http.post<M.PromotionDto>(this.u('/restaurant/promotions'), request),
    setPromotionActive: (id: number, active: boolean) =>
      this.http.patch<M.PromotionDto>(this.u(`/restaurant/promotions/${id}/active`), null, {
        params: new HttpParams().set('active', active),
      }),
    subscriptions: () => this.http.get<M.SubscriptionDto[]>(this.u('/restaurant/subscriptions')),
    menu: () => this.http.get<M.MenuDto>(this.u('/restaurant/menu')),
    createCategory: (r: M.CategoryRequest) => this.http.post<M.CategoryDto>(this.u('/restaurant/categories'), r),
    updateCategory: (id: number, r: M.CategoryRequest) =>
      this.http.put<M.CategoryDto>(this.u(`/restaurant/categories/${id}`), r),
    deleteCategory: (id: number) => this.http.delete<void>(this.u(`/restaurant/categories/${id}`)),
    createProduct: (r: M.ProductRequest) => this.http.post<M.ProductDto>(this.u('/restaurant/products'), r),
    updateProduct: (id: number, r: M.ProductRequest) => this.http.put<M.ProductDto>(this.u(`/restaurant/products/${id}`), r),
    setProductAvailability: (id: number, available: boolean) =>
      this.http.patch<M.ProductDto>(this.u(`/restaurant/products/${id}/availability`), null, {
        params: new HttpParams().set('available', available),
      }),
    deleteProduct: (id: number) => this.http.delete<void>(this.u(`/restaurant/products/${id}`)),
    orders: (status?: M.OrderStatus) =>
      this.http.get<M.OrderDto[]>(this.u('/restaurant/orders'), { params: status ? new HttpParams().set('status', status) : undefined }),
    accept: (id: number) => this.http.post<M.OrderDto>(this.u(`/restaurant/orders/${id}/accept`), {}),
    reject: (id: number, reason: string) => this.http.post<M.OrderDto>(this.u(`/restaurant/orders/${id}/reject`), { reason }),
    preparing: (id: number) => this.http.post<M.OrderDto>(this.u(`/restaurant/orders/${id}/preparing`), {}),
    ready: (id: number) => this.http.post<M.OrderDto>(this.u(`/restaurant/orders/${id}/ready`), {}),
  };
}
