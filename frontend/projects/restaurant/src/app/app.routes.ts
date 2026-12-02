import { Routes } from '@angular/router';
import { roleGuard } from '@shared';
import { RestaurantLogin, RestaurantShell } from './layout';

export const routes: Routes = [
  { path: 'login', component: RestaurantLogin, title: 'Connexion · Wasalli Restaurant' },
  {
    path: '',
    component: RestaurantShell,
    canActivate: [roleGuard('RESTAURANT')],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      { path: 'dashboard', title: 'Tableau de bord · Wasalli', loadComponent: () => import('./pages/dashboard').then((m) => m.DashboardPage) },
      { path: 'orders', title: 'Commandes · Wasalli', loadComponent: () => import('./pages/orders').then((m) => m.OrdersPage) },
      { path: 'menu', title: 'Menu · Wasalli', loadComponent: () => import('./pages/menu').then((m) => m.MenuPage) },
      { path: 'promotions', title: 'Promotions · Wasalli', loadComponent: () => import('./pages/promotions').then((m) => m.PromotionsPage) },
      { path: 'hours', title: 'Horaires · Wasalli', loadComponent: () => import('./pages/hours').then((m) => m.HoursPage) },
      { path: 'closures', title: 'Fermetures · Wasalli', loadComponent: () => import('./pages/closures').then((m) => m.ClosuresPage) },
      { path: 'profile', title: 'Profil · Wasalli', loadComponent: () => import('./pages/profile').then((m) => m.ProfilePage) },
      { path: 'stats', title: 'Statistiques · Wasalli', loadComponent: () => import('./pages/stats').then((m) => m.StatsPage) },
      { path: 'subscription', title: 'Abonnement · Wasalli', loadComponent: () => import('./pages/subscription').then((m) => m.SubscriptionPage) },
    ],
  },
  { path: '**', redirectTo: '' },
];
