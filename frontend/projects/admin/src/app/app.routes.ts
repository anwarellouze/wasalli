import { Routes } from '@angular/router';
import { roleGuard } from '@shared';
import { AdminLogin, AdminShell } from './layout';

export const routes: Routes = [
  { path: 'login', component: AdminLogin, title: 'Connexion · Wasalli' },
  {
    path: '',
    component: AdminShell,
    canActivate: [roleGuard('ADMIN')],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      { path: 'dashboard', title: 'Tableau de bord · Wasalli', loadComponent: () => import('./pages/dashboard').then((m) => m.DashboardPage) },
      { path: 'orders', title: 'Commandes · Wasalli', loadComponent: () => import('./pages/orders').then((m) => m.OrdersPage) },
      { path: 'payments', title: 'Paiements · Wasalli', loadComponent: () => import('./pages/payments').then((m) => m.PaymentsPage) },
      { path: 'incidents', title: 'Incidents · Wasalli', loadComponent: () => import('./pages/incidents').then((m) => m.IncidentsPage) },
      { path: 'reports', title: 'Signalements · Wasalli', loadComponent: () => import('./pages/reports').then((m) => m.ReportsPage) },
      { path: 'restaurants', title: 'Restaurants · Wasalli', loadComponent: () => import('./pages/restaurants').then((m) => m.RestaurantsPage) },
      { path: 'restaurants/:id', title: 'Restaurant · Wasalli', loadComponent: () => import('./pages/restaurant-detail').then((m) => m.RestaurantDetailPage) },
      { path: 'closures', title: 'Fermetures · Wasalli', loadComponent: () => import('./pages/closures').then((m) => m.ClosuresPage) },
      { path: 'drivers', title: 'Livreurs · Wasalli', loadComponent: () => import('./pages/drivers').then((m) => m.DriversPage) },
      { path: 'clients', title: 'Clients · Wasalli', loadComponent: () => import('./pages/clients').then((m) => m.ClientsPage) },
      { path: 'subscriptions', title: 'Abonnements · Wasalli', loadComponent: () => import('./pages/subscriptions').then((m) => m.SubscriptionsPage) },
      { path: 'rewards', title: 'Récompenses · Wasalli', loadComponent: () => import('./pages/rewards').then((m) => m.RewardsPage) },
    ],
  },
  { path: '**', redirectTo: '' },
];
