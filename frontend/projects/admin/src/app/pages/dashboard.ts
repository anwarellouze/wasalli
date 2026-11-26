import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  AdminStats, Api, BarItem, BarsComponent, CLOSURE_REASON_LABEL, ClosedRestaurantRow, DateTimePipe, DtPipe, EmptyComponent,
  IconComponent, LoadingComponent, OpeningBadgeComponent, OrderDto, OrderStatusBadgeComponent, PageHeaderComponent,
  StatComponent, formatCount, loadable,
} from '@shared';

@Component({
  selector: 'ws-admin-dashboard',
  imports: [PageHeaderComponent, StatComponent, RouterLink, IconComponent, BarsComponent, EmptyComponent, LoadingComponent,
    OrderStatusBadgeComponent, DtPipe, DateTimePipe, OpeningBadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Tableau de bord" subtitle="Vue d'ensemble de la plateforme, mise à jour à chaque actualisation.">
      <button type="button" class="btn secondary" (click)="reloadAll()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>

    @if (stats.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ stats.error() }}</span></div> }
    @if (stats.data(); as s) {
      <div class="grid cols-4">
        <ws-stat label="Commandes aujourd'hui" [value]="n(s.ordersToday)" icon="orders" [hint]="n(s.ordersInProgress) + ' en cours'" />
        <ws-stat label="Chiffre d'affaires du jour" [value]="(s.revenueToday | dt)" icon="wallet" tone="ok" hint="Commandes livrées, hors livraison" />
        <ws-stat label="Restaurants ouverts" [value]="n(s.openRestaurants)" icon="door-open" tone="ok" [hint]="n(s.closedRestaurants) + ' fermé(s) sur ' + n(s.restaurants)" />
        <ws-stat label="Livreurs actifs" [value]="n(s.activeDrivers)" icon="bike" [hint]="n(s.clients) + ' clients inscrits'" />
      </div>
      <div class="grid cols-4" style="margin-top:16px">
        <ws-stat label="Signalements à traiter" [value]="n(s.openReports)" icon="flag" [tone]="s.openReports > 0 ? 'warn' : ''" />
        <ws-stat label="Incidents de livraison" [value]="n(s.incidents)" icon="alert" [tone]="s.incidents > 0 ? 'warn' : ''" />
      </div>
    } @else if (stats.loading()) { <ws-loading /> }

    <div class="grid cols-2" style="margin-top:24px;align-items:start">
      <section class="panel">
        <div class="panel-head"><h2>Commandes des 7 derniers jours</h2></div>
        <div class="panel-body"><ws-bars [items]="week()" ariaLabel="Nombre de commandes par jour" /></div>
      </section>

      <section class="panel">
        <div class="panel-head"><h2>Restaurants indisponibles</h2><span class="spacer"></span><a class="btn ghost sm" routerLink="/closures">Tout voir <ws-icon name="chevron" [size]="14" /></a></div>
        @if (closed.data().length === 0) {
          <ws-empty icon="door-open" title="Tout le monde est ouvert" text="Aucun restaurant n'est fermé pour le moment." />
        } @else {
          <div class="table-wrap">
            <table class="table">
              <tbody>
                @for (r of closed.data().slice(0, 6); track r.restaurantId) {
                  <tr>
                    <td><a class="cell-main" [routerLink]="['/restaurants', r.restaurantId]">{{ r.name }}</a>
                      <div class="cell-sub">{{ r.reason ? reasons[r.reason] : 'Hors horaires d\\'ouverture' }}</div></td>
                    <td><ws-opening [status]="r.status" /></td>
                    <td class="right cell-sub">@if (r.reopensAt) { Réouverture {{ r.reopensAt | dateTime }} }</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
        }
      </section>
    </div>

    <section class="panel" style="margin-top:24px">
      <div class="panel-head"><h2>Dernières commandes</h2><span class="spacer"></span><a class="btn ghost sm" routerLink="/orders">Toutes les commandes <ws-icon name="chevron" [size]="14" /></a></div>
      @if (orders.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (orders.data().length === 0) { <ws-empty icon="orders" title="Aucune commande" text="Les commandes passées par les clients apparaîtront ici." /> }
      @else {
        <div class="table-wrap">
          <table class="table">
            <thead><tr><th>N°</th><th>Restaurant</th><th>Client</th><th>Statut</th><th class="right">Total</th><th class="right">Date</th></tr></thead>
            <tbody>
              @for (o of orders.data().slice(0, 8); track o.id) {
                <tr><td class="num cell-main">#{{ o.id }}</td><td>{{ o.restaurantName }}</td><td>{{ o.clientName }}</td>
                  <td><ws-order-status [status]="o.status" /></td><td class="right num">{{ o.total | dt }}</td><td class="right cell-sub">{{ o.createdAt | dateTime }}</td></tr>
              }
            </tbody>
          </table>
        </div>
      }
    </section>`,
})
export class DashboardPage {
  private api = inject(Api);
  stats = loadable(() => this.api.admin.stats(), null as AdminStats | null);
  closed = loadable(() => this.api.admin.closedRestaurants(), [] as ClosedRestaurantRow[]);
  orders = loadable(() => this.api.admin.orders(), [] as OrderDto[]);
  reasons = CLOSURE_REASON_LABEL;
  n = formatCount;

  week = computed<BarItem[]>(() => {
    const days: BarItem[] = [];
    const now = new Date();
    for (let i = 6; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
      const key = `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
      const count = this.orders.data().filter((o) => {
        const c = new Date(o.createdAt);
        return `${c.getFullYear()}-${c.getMonth()}-${c.getDate()}` === key;
      }).length;
      days.push({ label: d.toLocaleDateString('fr-FR', { weekday: 'short' }), value: count, today: i === 0 });
    }
    return days;
  });

  reloadAll() { this.stats.reload(); this.closed.reload(); this.orders.reload(); }
}
