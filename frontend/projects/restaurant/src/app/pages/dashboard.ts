import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  Api, DateOnlyPipe, DateTimePipe, DtPipe, IconComponent, LoadingComponent, OpeningBadgeComponent, OrderDto, OrderStatusBadgeComponent,
  PageHeaderComponent, RestaurantStats, RestaurantSummary, StatComponent, SubscriptionDto, ClosureDto, formatCount, loadable, ConfirmService, ToastService, errorMessage,
} from '@shared';
import { ClosureModalComponent } from './closure-modal';

@Component({
  selector: 'ws-resto-dashboard',
  imports: [PageHeaderComponent, StatComponent, IconComponent, RouterLink, LoadingComponent, OpeningBadgeComponent, OrderStatusBadgeComponent,
    DtPipe, DateTimePipe, DateOnlyPipe, ClosureModalComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header [title]="'Bonjour, ' + (profile.data()?.name ?? 'restaurateur')" subtitle="Voici l'activité de votre restaurant aujourd'hui.">
      <button type="button" class="btn secondary" (click)="reloadAll()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>

    @if (pending().length > 0) {
      <a class="alert warn" routerLink="/orders" style="text-decoration:none;margin-bottom:16px">
        <ws-icon name="bell" />
        <span><strong>{{ pending().length }} commande(s) en attente</strong> de votre réponse. Acceptez-les rapidement pour ne pas faire attendre vos clients.</span>
        <ws-icon name="chevron" [size]="16" />
      </a>
    }
    @if (!subLoading() && !activeSub()) {
      <a class="alert error" routerLink="/subscription" style="text-decoration:none;margin-bottom:16px" role="alert">
        <ws-icon name="lock" />
        <span><strong>Aucun abonnement actif.</strong> Vos clients ne peuvent pas commander tant que votre abonnement n'est pas renouvelé.</span>
        <ws-icon name="chevron" [size]="16" />
      </a>
    } @else if (expiringSoon(); as d) {
      <a class="alert warn" routerLink="/subscription" style="text-decoration:none;margin-bottom:16px">
        <ws-icon name="hourglass" />
        <span>Votre abonnement expire le <strong>{{ activeSub()!.endDate | dateOnly }}</strong> (dans {{ d }} jour(s)). Pensez à le renouveler.</span>
        <ws-icon name="chevron" [size]="16" />
      </a>
    }

    <section class="panel" style="margin-bottom:24px">
      <div class="panel-body row wrap" style="gap:20px">
        @if (profile.data(); as p) {
          <div class="stat-icon" [class.ok]="p.openingStatus === 'OPEN'" style="width:56px;height:56px">
            <ws-icon [name]="p.openingStatus === 'OPEN' ? 'door-open' : 'door-closed'" [size]="28" />
          </div>
          <div>
            <div class="muted">Statut actuel</div>
            <div class="row" style="gap:10px;margin-top:4px"><ws-opening [status]="p.openingStatus" />
              @if (p.reopensAt) { <span class="muted">Réouverture {{ p.reopensAt | dateTime }}</span> }
              @if (p.openingStatus === 'OPEN' && !p.canOrder) { <span class="badge warn">Commandes indisponibles</span> }</div>
          </div>
          <span class="spacer"></span>
          @if (activeClosure(); as c) {
            <button type="button" class="btn primary" (click)="reopen(c)"><ws-icon name="unlock" [size]="16" /> Rouvrir maintenant</button>
          } @else {
            <button type="button" class="btn danger" (click)="declaring.set(true)"><ws-icon name="door-closed" [size]="16" /> Déclarer une fermeture</button>
          }
        } @else { <ws-loading /> }
      </div>
    </section>

    @if (stats.data(); as s) {
      <div class="grid cols-4">
        <ws-stat label="Commandes aujourd'hui" [value]="n(s.ordersToday)" icon="orders" />
        <ws-stat label="En préparation" [value]="n(s.ordersInPreparation)" icon="chef" [tone]="s.ordersInPreparation > 0 ? 'warn' : ''" />
        <ws-stat label="Terminées" [value]="n(s.ordersCompleted)" icon="checklist" tone="ok" />
        <ws-stat label="Chiffre d'affaires du jour" [value]="(s.revenueToday | dt)" icon="wallet" tone="ok" [hint]="'Total : ' + (s.revenueTotal | dt)" />
      </div>
    } @else if (stats.loading()) { <ws-loading /> }

    <section class="panel" style="margin-top:24px">
      <div class="panel-head"><h2>Commandes en cours</h2><span class="spacer"></span>
        <a class="btn ghost sm" routerLink="/orders">Ouvrir le tableau <ws-icon name="chevron" [size]="14" /></a></div>
      @if (active().length === 0) {
        <div class="panel-body"><div class="muted" style="text-align:center;padding:12px">Aucune commande en cours pour le moment.</div></div>
      } @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>N°</th><th>Client</th><th>Statut</th><th class="right">Total</th><th class="right">Reçue</th></tr></thead>
          <tbody>@for (o of active().slice(0, 6); track o.id) {
            <tr><td class="num cell-main">#{{ o.id }}</td><td>{{ o.clientName }}</td><td><ws-order-status [status]="o.status" /></td>
              <td class="right num">{{ o.total | dt }}</td><td class="right cell-sub">{{ o.createdAt | dateTime }}</td></tr>
          }</tbody></table></div>
      }
    </section>

    @if (declaring()) { <ws-closure-modal (closed)="declaring.set(false)" (saved)="reloadAll()" /> }`,
})
export class DashboardPage {
  private api = inject(Api);
  private confirm = inject(ConfirmService);
  private toast = inject(ToastService);
  profile = loadable(() => this.api.resto.profile(), null as RestaurantSummary | null);
  stats = loadable(() => this.api.resto.stats(), null as RestaurantStats | null);
  orders = loadable(() => this.api.resto.orders(), [] as OrderDto[]);
  subs = loadable(() => this.api.resto.subscriptions(), [] as SubscriptionDto[]);
  closures = loadable(() => this.api.resto.closures(), [] as ClosureDto[]);
  declaring = signal(false);
  n = formatCount;

  pending = computed(() => this.orders.data().filter((o) => o.status === 'PENDING'));
  active = computed(() => this.orders.data().filter((o) => !['DELIVERED', 'CANCELLED', 'REJECTED'].includes(o.status)));
  subLoading = computed(() => this.subs.loading());
  activeSub = computed(() => this.subs.data().find((s) => s.status === 'ACTIVE' && new Date(s.endDate + 'T23:59:59') >= new Date()) ?? null);
  expiringSoon = computed(() => {
    const s = this.activeSub();
    if (!s) return 0;
    const days = Math.ceil((new Date(s.endDate + 'T23:59:59').getTime() - Date.now()) / 86_400_000);
    return days <= 30 ? days : 0;
  });
  activeClosure = computed(() => this.closures.data().find((c) => c.status === 'ACTIVE') ?? null);

  reloadAll() { this.profile.reload(); this.stats.reload(); this.orders.reload(); this.subs.reload(); this.closures.reload(); }

  async reopen(c: ClosureDto) {
    const { ok } = await this.confirm.ask({ title: 'Rouvrir le restaurant ?', message: 'La fermeture prendra fin immédiatement.', confirmLabel: 'Rouvrir' });
    if (!ok) return;
    this.api.resto.cancelClosure(c.id).subscribe({
      next: () => { this.toast.success('Restaurant rouvert.'); this.reloadAll(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
