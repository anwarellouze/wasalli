import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  Api, CLOSURE_REASON_LABEL, CLOSURE_STATUS_LABEL, ClosedRestaurantRow, ClosureDto, DateTimePipe, EmptyComponent, IconComponent,
  LoadingComponent, OpeningBadgeComponent, PageHeaderComponent, PagerComponent, loadable,
} from '@shared';

@Component({
  selector: 'ws-admin-closures',
  imports: [PageHeaderComponent, RouterLink, IconComponent, EmptyComponent, LoadingComponent, OpeningBadgeComponent, DateTimePipe, PagerComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Fermetures" subtitle="Restaurants actuellement indisponibles et historique des fermetures exceptionnelles.">
      <button type="button" class="btn secondary" (click)="reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>

    <section class="panel">
      <div class="panel-head"><h2>Indisponibles en ce moment</h2><span class="badge" [class]="closed.data().length ? 'warn' : 'ok'">{{ closed.data().length }}</span></div>
      @if (closed.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (closed.data().length === 0) { <ws-empty icon="door-open" title="Tous les restaurants sont ouverts" text="Aucun restaurant n'est fermé actuellement." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Restaurant</th><th>Statut</th><th>Motif</th><th>Début</th><th>Fin prévue</th><th>Réouverture</th></tr></thead>
          <tbody>@for (r of closed.data(); track r.restaurantId) {
            <tr><td><a class="cell-main" [routerLink]="['/restaurants', r.restaurantId]">{{ r.name }}</a></td>
              <td><ws-opening [status]="r.status" /></td>
              <td>{{ r.reason ? reasons[r.reason] : 'Hors horaires' }}</td>
              <td class="cell-sub">{{ r.closureStart | dateTime }}</td><td class="cell-sub">{{ r.closureEnd | dateTime }}</td>
              <td class="num">{{ r.reopensAt ? (r.reopensAt | dateTime) : '—' }}</td></tr>
          }</tbody></table></div>
      }
    </section>

    <section class="panel" style="margin-top:24px">
      <div class="panel-head"><h2>Historique des fermetures</h2><span class="spacer"></span>
        <div class="seg" role="group" aria-label="Filtrer l'historique">
          @for (f of filters; track f.key) { <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key); page.set(1)">{{ f.label }}</button> }
        </div></div>
      @if (history.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (filtered().length === 0) { <ws-empty icon="calendar-off" title="Aucune fermeture" text="Aucune fermeture ne correspond à ce filtre." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Restaurant</th><th>Motif</th><th>Début</th><th>Fin</th><th>Statut</th></tr></thead>
          <tbody>@for (c of pageItems(); track c.id) {
            <tr><td><a class="cell-main" [routerLink]="['/restaurants', c.restaurantId]">{{ c.restaurantName }}</a></td>
              <td><div>{{ reasons[c.reason] }}</div>@if (c.description) { <div class="cell-sub">{{ c.description }}</div> }</td>
              <td class="cell-sub">{{ c.startDatetime | dateTime }}</td><td class="cell-sub">{{ c.endDatetime | dateTime }}</td>
              <td><span class="badge" [class]="c.status === 'ACTIVE' ? 'warn' : c.status === 'SCHEDULED' ? 'info' : ''">{{ statuses[c.status] }}</span></td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>`,
})
export class ClosuresPage {
  private api = inject(Api);
  closed = loadable(() => this.api.admin.closedRestaurants(), [] as ClosedRestaurantRow[]);
  history = loadable(() => this.api.admin.closures(), [] as ClosureDto[]);
  reasons = CLOSURE_REASON_LABEL; statuses = CLOSURE_STATUS_LABEL;
  filter = signal<'ALL' | 'ACTIVE' | 'SCHEDULED' | 'ENDED'>('ALL'); page = signal(1);
  filters = [{ key: 'ALL' as const, label: 'Toutes' }, { key: 'ACTIVE' as const, label: 'En cours' }, { key: 'SCHEDULED' as const, label: 'Programmées' }, { key: 'ENDED' as const, label: 'Terminées' }];
  filtered = computed(() => this.history.data().filter((c) => this.filter() === 'ALL' || c.status === this.filter()));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));
  reload() { this.closed.reload(); this.history.reload(); }
}
