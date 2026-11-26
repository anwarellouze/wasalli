import { ChangeDetectionStrategy, Component, computed, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  ACCOUNT_STATUS_LABEL, Api, CLOSURE_REASON_LABEL, CLOSURE_STATUS_LABEL, CatalogDto, ClosureDto, DAYS, DateTimePipe, DateOnlyPipe, DtPipe,
  EmptyComponent, IconComponent, LoadingComponent, MenuDto, MenuViewComponent, ModalComponent, OpeningBadgeComponent, OpeningHourDto,
  OrderDetailComponent, OrderDto, OrderStatusBadgeComponent, PageHeaderComponent, RestaurantDetails, RestaurantFields,
  RestaurantFormComponent, SUBSCRIPTION_STATUS_LABEL, SubscriptionDto, ToastService, errorMessage, hhmm, loadable,
} from '@shared';

type Tab = 'info' | 'hours' | 'menu' | 'orders' | 'subs' | 'closures';

@Component({
  selector: 'ws-admin-restaurant-detail',
  imports: [PageHeaderComponent, RouterLink, IconComponent, OpeningBadgeComponent, EmptyComponent, LoadingComponent, ModalComponent,
    RestaurantFormComponent, MenuViewComponent, OrderStatusBadgeComponent, OrderDetailComponent, DtPipe, DateTimePipe, DateOnlyPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <a routerLink="/restaurants" class="btn ghost sm" style="margin-bottom:8px"><ws-icon name="chevron-left" [size]="16" /> Tous les restaurants</a>
    @if (detail.loading()) { <ws-loading /> }
    @else if (detail.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ detail.error() }}</span></div> }
    @else if (detail.data(); as d) {
      <ws-page-header [title]="d.restaurant.name" [subtitle]="d.restaurant.address || 'Adresse non renseignée'">
        <ws-opening [status]="d.restaurant.openingStatus" />
        <span class="badge" [class]="d.restaurant.status === 'ACTIVE' ? 'ok' : ''">{{ d.restaurant.status === 'ACTIVE' ? 'Compte actif' : 'Compte désactivé' }}</span>
        <button type="button" class="btn primary" (click)="editing.set(true)"><ws-icon name="edit" [size]="16" /> Modifier</button>
      </ws-page-header>

      <div class="seg" role="tablist" style="margin-bottom:20px">
        @for (t of tabs; track t.key) {
          <button type="button" role="tab" [attr.aria-selected]="tab() === t.key" [class.on]="tab() === t.key" (click)="tab.set(t.key)">{{ t.label }}</button>
        }
      </div>

      @switch (tab()) {
        @case ('info') {
          <div class="grid cols-2" style="align-items:start">
            <section class="panel"><div class="panel-head"><h2>Profil</h2></div><div class="panel-body">
              <dl class="kv">
                <dt>Description</dt><dd>{{ d.restaurant.description || '—' }}</dd>
                <dt>Téléphone</dt><dd>{{ d.restaurant.phone || '—' }}</dd>
                <dt>Coordonnées GPS</dt><dd>@if (d.restaurant.latitude !== null) { {{ d.restaurant.latitude }}, {{ d.restaurant.longitude }} } @else { — }</dd>
                <dt>Frais de livraison</dt><dd>{{ d.restaurant.deliveryFee | dt }}</dd>
                <dt>Préparation</dt><dd>{{ d.restaurant.prepMinutes }} min</dd>
                <dt>Note</dt><dd>@if (d.restaurant.rating !== null) { {{ d.restaurant.rating }} / 5 ({{ d.restaurant.ratingCount }} avis) } @else { Pas encore noté }</dd>
              </dl></div></section>
            <section class="panel"><div class="panel-head"><h2>Catalogue</h2></div><div class="panel-body stack">
              <div><div class="faint" style="font-size:.82rem;margin-bottom:6px">Types</div><div class="tag-list">@for (t of d.restaurant.types; track t) { <span class="tag">{{ t }}</span> } @empty { <span class="faint">—</span> }</div></div>
              <div><div class="faint" style="font-size:.82rem;margin-bottom:6px">Cuisines</div><div class="tag-list">@for (t of d.restaurant.cuisines; track t) { <span class="tag">{{ t }}</span> } @empty { <span class="faint">—</span> }</div></div>
              <div><div class="faint" style="font-size:.82rem;margin-bottom:6px">Spécialités</div><div class="tag-list">@for (t of d.restaurant.specialties; track t) { <span class="tag">{{ t }}</span> } @empty { <span class="faint">—</span> }</div></div>
            </div></section>
          </div>
        }
        @case ('hours') {
          <section class="panel"><div class="panel-head"><h2>Horaires d'ouverture</h2></div><div class="panel-body">
            @for (day of days; track day.key) {
              <div class="hours-row"><strong>{{ day.label }}</strong><span></span>
                <div>@for (h of slots(d.hours, day.key); track $index) { <span class="tag" style="margin-right:6px">{{ hm(h.open) }} – {{ hm(h.close) }}</span> } @empty { <span class="faint">Fermé</span> }</div></div>
            }</div></section>
        }
        @case ('menu') {
          @if (menu.loading()) { <ws-loading /> } @else if (menu.data(); as m) { <ws-menu-view [menu]="m" /> }
        }
        @case ('orders') {
          <section class="panel">
            @if (orders.loading()) { <div class="panel-body"><ws-loading /></div> }
            @else if (orders.data().length === 0) { <ws-empty icon="orders" title="Aucune commande" text="Ce restaurant n'a pas encore reçu de commande." /> }
            @else { <div class="table-wrap"><table class="table">
              <thead><tr><th>N°</th><th>Client</th><th>Statut</th><th class="right">Total</th><th class="right">Date</th></tr></thead>
              <tbody>@for (o of orders.data(); track o.id) {
                <tr class="clickable" tabindex="0" (click)="selected.set(o)" (keydown.enter)="selected.set(o)"><td class="num cell-main">#{{ o.id }}</td><td>{{ o.clientName }}</td>
                  <td><ws-order-status [status]="o.status" /></td><td class="right num">{{ o.total | dt }}</td><td class="right cell-sub">{{ o.createdAt | dateTime }}</td></tr>
              }</tbody></table></div> }
          </section>
        }
        @case ('subs') {
          <section class="panel">
            @if (subs.data().length === 0) { <ws-empty icon="receipt" title="Aucun abonnement" text="Sans abonnement actif, ce restaurant ne peut pas recevoir de commandes." >
              <a routerLink="/subscriptions" class="btn primary sm">Gérer les abonnements</a></ws-empty> }
            @else { <div class="table-wrap"><table class="table">
              <thead><tr><th>Formule</th><th>Début</th><th>Fin</th><th class="right">Prix</th><th>Statut</th></tr></thead>
              <tbody>@for (s of subs.data(); track s.id) {
                <tr><td class="cell-main">{{ s.plan }}</td><td>{{ s.startDate | dateOnly }}</td><td>{{ s.endDate | dateOnly }}</td><td class="right num">{{ s.price | dt }}</td>
                  <td><span class="badge" [class]="s.status === 'ACTIVE' ? 'ok' : s.status === 'PENDING' ? 'warn' : 'danger'">{{ subLabel[s.status] }}</span></td></tr>
              }</tbody></table></div> }
          </section>
        }
        @case ('closures') {
          <section class="panel">
            @if (closures.data().length === 0) { <ws-empty icon="calendar-off" title="Aucune fermeture" text="Ce restaurant n'a déclaré aucune fermeture exceptionnelle." /> }
            @else { <div class="table-wrap"><table class="table">
              <thead><tr><th>Motif</th><th>Début</th><th>Fin</th><th>Statut</th></tr></thead>
              <tbody>@for (c of closures.data(); track c.id) {
                <tr><td><div class="cell-main">{{ reason[c.reason] }}</div>@if (c.description) { <div class="cell-sub">{{ c.description }}</div> }</td>
                  <td>{{ c.startDatetime | dateTime }}</td><td>{{ c.endDatetime | dateTime }}</td>
                  <td><span class="badge" [class]="c.status === 'ACTIVE' ? 'warn' : c.status === 'SCHEDULED' ? 'info' : ''">{{ closureLabel[c.status] }}</span></td></tr>
              }</tbody></table></div> }
          </section>
        }
      }

      @if (editing()) {
        <ws-modal title="Modifier le restaurant" size="lg" (closed)="editing.set(false)">
          <ws-restaurant-form [initial]="toFields(d)" [catalog]="catalog.data()" [busy]="busy()" (submitted)="save($event)" />
        </ws-modal>
      }
      @if (selected(); as o) { <ws-order-detail [order]="o" (closed)="selected.set(null)" /> }
    }`,
})
export class RestaurantDetailPage {
  id = input.required<string>();
  private api = inject(Api);
  private toast = inject(ToastService);
  private rid = computed(() => Number(this.id()));

  detail = loadable(() => this.api.admin.restaurant(this.rid()), null as RestaurantDetails | null);
  menu = loadable(() => this.api.admin.restaurantMenu(this.rid()), { categories: [], products: [] } as MenuDto);
  orders = loadable(() => this.api.admin.restaurantOrders(this.rid()), [] as OrderDto[]);
  subs = loadable(() => this.api.admin.restaurantSubscriptions(this.rid()), [] as SubscriptionDto[]);
  closures = loadable(() => this.api.admin.restaurantClosures(this.rid()), [] as ClosureDto[]);
  catalog = loadable(() => this.api.catalog(), null as CatalogDto | null);

  tab = signal<Tab>('info'); editing = signal(false); busy = signal(false); selected = signal<OrderDto | null>(null);
  tabs: { key: Tab; label: string }[] = [
    { key: 'info', label: 'Informations' }, { key: 'hours', label: 'Horaires' }, { key: 'menu', label: 'Menu' },
    { key: 'orders', label: 'Commandes' }, { key: 'subs', label: 'Abonnements' }, { key: 'closures', label: 'Fermetures' },
  ];
  days = DAYS; hm = hhmm;
  reason = CLOSURE_REASON_LABEL; closureLabel = CLOSURE_STATUS_LABEL; subLabel = SUBSCRIPTION_STATUS_LABEL; account = ACCOUNT_STATUS_LABEL;

  slots(hours: OpeningHourDto[], day: string) { return hours.filter((h) => h.day === day); }

  toFields(d: RestaurantDetails): RestaurantFields {
    const r = d.restaurant;
    return { name: r.name, description: r.description, address: r.address, phone: r.phone, imageUrl: r.imageUrl, latitude: r.latitude, longitude: r.longitude,
      types: r.types, cuisines: r.cuisines, specialties: r.specialties, deliveryFee: r.deliveryFee, prepMinutes: r.prepMinutes };
  }

  save(f: RestaurantFields) {
    this.busy.set(true);
    this.api.admin.updateRestaurant(this.rid(), f).subscribe({
      next: () => { this.busy.set(false); this.editing.set(false); this.toast.success('Restaurant mis à jour.'); this.detail.reload(); },
      error: (e) => { this.busy.set(false); this.toast.error(errorMessage(e)); },
    });
  }
}
