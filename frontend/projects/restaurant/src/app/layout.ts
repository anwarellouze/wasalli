import { ChangeDetectionStrategy, Component } from '@angular/core';
import { LoginComponent, NavItem, ShellComponent } from '@shared';

export const NAV: NavItem[] = [
  { label: 'Tableau de bord', path: '/dashboard', icon: 'dashboard', group: 'Aujourd\'hui' },
  { label: 'Commandes', path: '/orders', icon: 'orders', group: 'Aujourd\'hui' },
  { label: 'Menu', path: '/menu', icon: 'menu_book', group: 'Mon restaurant' },
  { label: 'Promotions', path: '/promotions', icon: 'tags', group: 'Mon restaurant' },
  { label: 'Horaires', path: '/hours', icon: 'clock', group: 'Mon restaurant' },
  { label: 'Fermetures', path: '/closures', icon: 'door-closed', group: 'Mon restaurant' },
  { label: 'Profil', path: '/profile', icon: 'store', group: 'Mon restaurant' },
  { label: 'Statistiques', path: '/stats', icon: 'chart', group: 'Gestion' },
  { label: 'Abonnement', path: '/subscription', icon: 'receipt', group: 'Gestion' },
];

@Component({
  selector: 'ws-resto-shell',
  imports: [ShellComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-shell [nav]="nav" subtitle="Espace restaurant" />`,
})
export class RestaurantShell { nav = NAV; }

@Component({
  selector: 'ws-resto-login',
  imports: [LoginComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-login role="RESTAURANT" space="Espace réservé aux restaurants partenaires."
    tagline="Votre cuisine, vos commandes, sous contrôle."
    lead="Recevez les commandes en direct, gérez votre menu, vos horaires et vos fermetures." />`,
})
export class RestaurantLogin {}
