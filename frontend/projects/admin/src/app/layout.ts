import { ChangeDetectionStrategy, Component } from '@angular/core';
import { LoginComponent, NavItem, ShellComponent } from '@shared';

export const NAV: NavItem[] = [
  { label: 'Tableau de bord', path: '/dashboard', icon: 'dashboard', group: 'Pilotage' },
  { label: 'Commandes', path: '/orders', icon: 'orders', group: 'Activité' },
  { label: 'Paiements', path: '/payments', icon: 'payment', group: 'Activité' },
  { label: 'Incidents', path: '/incidents', icon: 'alert', group: 'Activité' },
  { label: 'Signalements', path: '/reports', icon: 'flag', group: 'Activité' },
  { label: 'Restaurants', path: '/restaurants', icon: 'store', group: 'Partenaires' },
  { label: 'Fermetures', path: '/closures', icon: 'door-closed', group: 'Partenaires' },
  { label: 'Livreurs', path: '/drivers', icon: 'bike', group: 'Partenaires' },
  { label: 'Clients', path: '/clients', icon: 'users', group: 'Partenaires' },
  { label: 'Abonnements', path: '/subscriptions', icon: 'receipt', group: 'Offres' },
  { label: 'Récompenses', path: '/rewards', icon: 'gift', group: 'Offres' },
];

@Component({
  selector: 'ws-admin-shell',
  imports: [ShellComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-shell [nav]="nav" subtitle="Espace entreprise" />`,
})
export class AdminShell { nav = NAV; }

@Component({
  selector: 'ws-admin-login',
  imports: [LoginComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-login role="ADMIN" space="Espace réservé à l'entreprise gestionnaire de la plateforme."
    tagline="Toute la plateforme, d'un seul regard."
    lead="Supervisez les restaurants, les livreurs, les commandes et les paiements en temps réel." />`,
})
export class AdminLogin {}
