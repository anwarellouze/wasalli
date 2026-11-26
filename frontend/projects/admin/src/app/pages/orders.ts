import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, DateTimePipe, DtPipe, EmptyComponent, IconComponent, LoadingComponent, ORDER_STATUS_LABEL, OrderDetailComponent, OrderDto,
  OrderStatus, OrderStatusBadgeComponent, PageHeaderComponent, PagerComponent, TrackingDto, loadable, matches,
} from '@shared';

type Filter = 'ALL' | 'ACTIVE' | 'DELIVERED' | 'CLOSED';
const ACTIVE: OrderStatus[] = ['PENDING', 'ACCEPTED', 'PREPARING', 'READY', 'ASSIGNED', 'PICKED_UP', 'ON_DELIVERY'];
const LIVE: OrderStatus[] = ['ASSIGNED', 'PICKED_UP', 'ON_DELIVERY'];

@Component({
  selector: 'ws-admin-orders',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, OrderStatusBadgeComponent, DtPipe, DateTimePipe,
    PagerComponent, OrderDetailComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Commandes" subtitle="Toutes les commandes de la plateforme, du plus récent au plus ancien.">
      <button type="button" class="btn secondary" (click)="orders.reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>
    <div class="toolbar">
      <div class="search"><ws-icon name="search" [size]="18" />
        <input class="input" type="search" placeholder="N°, restaurant, client, livreur…" aria-label="Rechercher une commande" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div>
      <div class="seg" role="group" aria-label="Filtrer par état">
        @for (f of filters; track f.key) { <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key); page.set(1)">{{ f.label }}<span class="count">{{ counts()[f.key] }}</span></button> }
      </div>
    </div>
    <section class="panel">
      @if (orders.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (orders.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ orders.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="orders" title="Aucune commande" text="Aucune commande ne correspond à ces critères." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>N°</th><th>Restaurant</th><th>Client</th><th>Livreur</th><th>Statut</th><th class="right">Total</th><th class="right">Date</th></tr></thead>
          <tbody>@for (o of pageItems(); track o.id) {
            <tr class="clickable" tabindex="0" (click)="open(o)" (keydown.enter)="open(o)">
              <td class="num cell-main">#{{ o.id }}</td><td>{{ o.restaurantName }}</td><td>{{ o.clientName }}</td>
              <td>{{ o.driverName ?? '—' }}</td><td><ws-order-status [status]="o.status" /></td>
              <td class="right num">{{ o.total | dt }}</td><td class="right cell-sub">{{ o.createdAt | dateTime }}</td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>
    @if (selected(); as o) { <ws-order-detail [order]="o" [tracking]="tracking()" (closed)="close()" /> }`,
})
export class OrdersPage {
  private api = inject(Api);
  orders = loadable(() => this.api.admin.orders(), [] as OrderDto[]);
  query = signal(''); filter = signal<Filter>('ALL'); page = signal(1);
  selected = signal<OrderDto | null>(null); tracking = signal<TrackingDto | null>(null);
  labels = ORDER_STATUS_LABEL;
  filters: { key: Filter; label: string }[] = [{ key: 'ALL', label: 'Toutes' }, { key: 'ACTIVE', label: 'En cours' }, { key: 'DELIVERED', label: 'Livrées' }, { key: 'CLOSED', label: 'Annulées / refusées' }];
  private inFilter = (o: OrderDto, f: Filter) => f === 'ALL' || (f === 'ACTIVE' ? ACTIVE.includes(o.status) : f === 'DELIVERED' ? o.status === 'DELIVERED' : o.status === 'CANCELLED' || o.status === 'REJECTED');
  counts = computed(() => {
    const l = this.orders.data();
    return { ALL: l.length, ACTIVE: l.filter((o) => this.inFilter(o, 'ACTIVE')).length, DELIVERED: l.filter((o) => this.inFilter(o, 'DELIVERED')).length, CLOSED: l.filter((o) => this.inFilter(o, 'CLOSED')).length };
  });
  filtered = computed(() => this.orders.data().filter((o) => this.inFilter(o, this.filter()) && matches(this.query(), o.id, o.restaurantName, o.clientName, o.driverName, this.labels[o.status])));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));

  open(o: OrderDto) {
    this.selected.set(o); this.tracking.set(null);
    if (o.driverId !== null) this.api.admin.tracking(o.id).subscribe({ next: (t) => this.tracking.set(t), error: () => this.tracking.set(null) });
  }
  close() { this.selected.set(null); this.tracking.set(null); }
  readonly live = LIVE;
}
