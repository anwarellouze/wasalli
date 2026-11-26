import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { interval } from 'rxjs';
import { Observable } from 'rxjs';
import {
  Api, ConfirmService, DtPipe, EmptyComponent, IconComponent, LoadingComponent, OrderDto, OrderStatus, PAYMENT_METHOD_LABEL,
  PageHeaderComponent, ToastService, errorMessage, hhmm, loadable,
} from '@shared';

interface Lane { key: string; title: string; icon: 'hourglass' | 'chef' | 'package' | 'truck'; statuses: OrderStatus[]; hint: string; }

/** Tableau des commandes façon « tickets de cuisine », actualisé automatiquement. */
@Component({
  selector: 'ws-resto-orders',
  imports: [PageHeaderComponent, IconComponent, DtPipe, EmptyComponent, LoadingComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Commandes" subtitle="Acceptez, préparez et marquez vos commandes comme prêtes. Actualisation automatique toutes les 15 s.">
      <button type="button" class="btn secondary" (click)="sound.set(!sound())" [attr.aria-pressed]="sound()" [title]="sound() ? 'Désactiver l\\'alerte sonore' : 'Activer l\\'alerte sonore'">
        <ws-icon [name]="sound() ? 'volume' : 'volume-off'" [size]="16" /> Alerte sonore
      </button>
      <button type="button" class="btn secondary" (click)="orders.reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>

    @if (orders.error()) { <div class="alert error" role="alert" style="margin-bottom:16px"><ws-icon name="warning" /><span>{{ orders.error() }}</span></div> }
    @if (orders.loading() && orders.data().length === 0) { <ws-loading /> }
    @else if (orders.data().length === 0 && !orders.error()) {
      <ws-empty icon="orders" title="Aucune commande" text="Les nouvelles commandes de vos clients apparaîtront ici en temps réel." />
    } @else {
      <div class="board">
        @for (l of lanes; track l.key) {
          <section class="lane" [attr.aria-label]="l.title">
            <div class="lane-head"><ws-icon [name]="l.icon" [size]="18" /> {{ l.title }} <span class="count">{{ byLane()[l.key].length }}</span></div>
            @for (o of byLane()[l.key]; track o.id) {
              <article class="ticket" [class]="cls(o)">
                <header class="ticket-head">
                  <span class="ticket-no">#{{ o.id }}</span>
                  <span class="ticket-time" [class.late]="isLate(o)"><ws-icon name="clock" [size]="14" /> {{ elapsed(o) }}</span>
                </header>
                <div class="ticket-client">{{ o.clientName }} · {{ methods[o.paymentMethod] }}</div>
                <div class="ticket-tear"></div>
                <ul class="ticket-items">
                  @for (i of o.items; track $index) {
                    <li><span class="qty">{{ i.quantity }}×</span><span>{{ i.name }}</span><span class="num muted">{{ i.lineTotal | dt }}</span>
                      @if (i.options) { <span class="opt">{{ i.options }}</span> }</li>
                  }
                </ul>
                @if (o.note) { <div class="ticket-note"><strong>Note :</strong> {{ o.note }}</div> }
                <footer class="ticket-foot">
                  <div class="ticket-total"><span>Total</span><span class="num">{{ o.total | dt }}</span></div>
                  @switch (o.status) {
                    @case ('PENDING') {
                      <div class="ticket-actions">
                        <button type="button" class="btn secondary" [disabled]="busy() === o.id" (click)="reject(o)"><ws-icon name="close" [size]="16" /> Refuser</button>
                        <button type="button" class="btn primary" [disabled]="busy() === o.id" (click)="run(o, 'accept')"><ws-icon name="check" [size]="16" /> Accepter</button>
                      </div>
                    }
                    @case ('ACCEPTED') {
                      <button type="button" class="btn primary" [disabled]="busy() === o.id" (click)="run(o, 'preparing')"><ws-icon name="chef" [size]="16" /> Lancer la préparation</button>
                    }
                    @case ('PREPARING') {
                      <button type="button" class="btn primary" [disabled]="busy() === o.id" (click)="run(o, 'ready')"><ws-icon name="package" [size]="16" /> Commande prête</button>
                    }
                    @case ('READY') { <div class="muted" style="font-size:.85rem"><ws-icon name="hourglass" [size]="14" /> En attente d'un livreur</div> }
                    @default { <div class="muted" style="font-size:.85rem"><ws-icon name="truck" [size]="14" /> {{ o.driverName ? 'Livreur : ' + o.driverName : 'Livreur en route' }}</div> }
                  }
                </footer>
              </article>
            } @empty { <div class="lane-empty">{{ l.hint }}</div> }
          </section>
        }
      </div>
      @if (history().length > 0) {
        <section class="panel" style="margin-top:24px">
          <div class="panel-head"><h2>Terminées récemment</h2></div>
          <div class="table-wrap"><table class="table">
            <thead><tr><th>N°</th><th>Client</th><th>Résultat</th><th class="right">Total</th><th class="right">Heure</th></tr></thead>
            <tbody>@for (o of history(); track o.id) {
              <tr><td class="num cell-main">#{{ o.id }}</td><td>{{ o.clientName }}</td>
                <td><span class="badge" [class]="o.status === 'DELIVERED' ? 'ok' : 'danger'">{{ o.status === 'DELIVERED' ? 'Livrée' : o.status === 'REJECTED' ? 'Refusée' : 'Annulée' }}</span></td>
                <td class="right num">{{ o.total | dt }}</td><td class="right cell-sub">{{ time(o.updatedAt) }}</td></tr>
            }</tbody></table></div>
        </section>
      }
    }`,
})
export class OrdersPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  orders = loadable(() => this.api.resto.orders(), [] as OrderDto[]);
  methods = PAYMENT_METHOD_LABEL;
  sound = signal(false);
  busy = signal<number | null>(null);
  private now = signal(Date.now());
  private knownPending = new Set<number>();
  private firstLoad = true;

  lanes: Lane[] = [
    { key: 'new', title: 'Nouvelles', icon: 'hourglass', statuses: ['PENDING'], hint: 'Aucune nouvelle commande' },
    { key: 'prep', title: 'En préparation', icon: 'chef', statuses: ['ACCEPTED', 'PREPARING'], hint: 'Rien en cuisine' },
    { key: 'ready', title: 'Prêtes', icon: 'package', statuses: ['READY'], hint: 'Aucune commande prête' },
    { key: 'ship', title: 'En livraison', icon: 'truck', statuses: ['ASSIGNED', 'PICKED_UP', 'ON_DELIVERY'], hint: 'Aucune livraison en cours' },
  ];
  byLane = computed(() => {
    const out: Record<string, OrderDto[]> = {};
    const sorted = [...this.orders.data()].sort((a, b) => a.createdAt.localeCompare(b.createdAt));
    for (const l of this.lanes) out[l.key] = sorted.filter((o) => l.statuses.includes(o.status));
    return out;
  });
  history = computed(() => this.orders.data().filter((o) => ['DELIVERED', 'CANCELLED', 'REJECTED'].includes(o.status))
    .sort((a, b) => b.updatedAt.localeCompare(a.updatedAt)).slice(0, 8));

  constructor() {
    const destroyRef = inject(DestroyRef);
    interval(15_000).pipe(takeUntilDestroyed(destroyRef)).subscribe(() => this.orders.reload());
    interval(30_000).pipe(takeUntilDestroyed(destroyRef)).subscribe(() => this.now.set(Date.now()));
    // détecte l'arrivée de nouvelles commandes pour l'alerte
    const watch = interval(1_000).pipe(takeUntilDestroyed(destroyRef));
    watch.subscribe(() => this.detectNew());
  }

  private detectNew() {
    if (this.orders.loading()) return;
    const pend = this.orders.data().filter((o) => o.status === 'PENDING');
    const fresh = pend.filter((o) => !this.knownPending.has(o.id));
    pend.forEach((o) => this.knownPending.add(o.id));
    if (this.firstLoad) { if (this.orders.data().length || !this.orders.error()) this.firstLoad = false; return; }
    if (fresh.length) {
      this.toast.info(fresh.length === 1 ? `Nouvelle commande #${fresh[0].id}` : `${fresh.length} nouvelles commandes`);
      if (this.sound()) this.beep();
    }
  }

  private beep() {
    try {
      const ctx = new AudioContext();
      const osc = ctx.createOscillator(); const gain = ctx.createGain();
      osc.connect(gain); gain.connect(ctx.destination);
      osc.type = 'sine'; osc.frequency.value = 880; gain.gain.value = 0.08;
      osc.start(); osc.stop(ctx.currentTime + 0.25);
      setTimeout(() => ctx.close(), 400);
    } catch { /* audio indisponible */ }
  }

  cls(o: OrderDto) { return `${o.status.toLowerCase()}${this.isLate(o) ? ' late' : ''}`; }
  minutes(o: OrderDto) { return Math.max(0, Math.floor((this.now() - new Date(o.createdAt).getTime()) / 60_000)); }
  isLate(o: OrderDto) { return ['PENDING', 'ACCEPTED', 'PREPARING'].includes(o.status) && this.minutes(o) >= (o.status === 'PENDING' ? 5 : 30); }
  elapsed(o: OrderDto) { const m = this.minutes(o); return m < 1 ? 'À l\'instant' : m < 60 ? `${m} min` : `${Math.floor(m / 60)} h ${String(m % 60).padStart(2, '0')}`; }
  time(v: string) { return hhmm(v.slice(11)); }

  run(o: OrderDto, action: 'accept' | 'preparing' | 'ready') {
    const call: Observable<OrderDto> = this.api.resto[action](o.id);
    this.busy.set(o.id);
    call.subscribe({
      next: () => { this.busy.set(null); this.toast.success(action === 'accept' ? `Commande #${o.id} acceptée.` : action === 'preparing' ? `Préparation de #${o.id} lancée.` : `Commande #${o.id} prête : un livreur sera notifié.`); this.orders.reload(); },
      error: (e) => { this.busy.set(null); this.toast.error(errorMessage(e)); this.orders.reload(); },
    });
  }

  async reject(o: OrderDto) {
    const { ok, reason } = await this.confirm.ask({
      title: `Refuser la commande #${o.id} ?`, message: 'Le client sera informé et remboursé si le paiement a été effectué.',
      confirmLabel: 'Refuser la commande', danger: true, reasonLabel: 'Motif du refus (visible par le client)',
    });
    if (!ok) return;
    this.busy.set(o.id);
    this.api.resto.reject(o.id, reason ?? '').subscribe({
      next: () => { this.busy.set(null); this.toast.success(`Commande #${o.id} refusée.`); this.orders.reload(); },
      error: (e) => { this.busy.set(null); this.toast.error(errorMessage(e)); },
    });
  }
}
