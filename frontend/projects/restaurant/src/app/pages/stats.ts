import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import {
  Api, BarItem, BarsComponent, DtPipe, EmptyComponent, IconComponent, LoadingComponent, OrderDto, PageHeaderComponent, RestaurantStats,
  StatComponent, formatCount, loadable,
} from '@shared';

@Component({
  selector: 'ws-resto-stats',
  imports: [PageHeaderComponent, StatComponent, BarsComponent, DtPipe, IconComponent, LoadingComponent, EmptyComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Statistiques" subtitle="Performance de votre restaurant.">
      <button type="button" class="btn secondary" (click)="reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>
    @if (stats.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ stats.error() }}</span></div> }
    @if (stats.data(); as s) {
      <div class="grid cols-4">
        <ws-stat label="Commandes aujourd'hui" [value]="n(s.ordersToday)" icon="orders" />
        <ws-stat label="Commandes terminées" [value]="n(s.ordersCompleted)" icon="checklist" tone="ok" />
        <ws-stat label="CA du jour" [value]="(s.revenueToday | dt)" icon="wallet" tone="ok" />
        <ws-stat label="CA cumulé" [value]="(s.revenueTotal | dt)" icon="coins" />
      </div>
    } @else if (stats.loading()) { <ws-loading /> }

    <div class="grid cols-2" style="margin-top:24px;align-items:start">
      <section class="panel">
        <div class="panel-head"><h2>Commandes sur 7 jours</h2></div>
        <div class="panel-body"><ws-bars [items]="week()" ariaLabel="Commandes par jour" /></div>
      </section>
      <section class="panel">
        <div class="panel-head"><h2>Produits les plus commandés</h2></div>
        @if (top().length === 0) { <ws-empty icon="chart" title="Pas encore de données" text="Les produits les plus vendus apparaîtront ici." /> }
        @else {
          <div class="table-wrap"><table class="table"><tbody>
            @for (p of top(); track p.name; let i = $index) {
              <tr><td class="num muted" style="width:36px">{{ i + 1 }}</td><td class="cell-main">{{ p.name }}</td>
                <td class="right num">{{ p.qty }} vendu(s)</td><td class="right num muted">{{ p.revenue | dt }}</td></tr>
            }</tbody></table></div>
        }
      </section>
    </div>`,
})
export class StatsPage {
  private api = inject(Api);
  stats = loadable(() => this.api.resto.stats(), null as RestaurantStats | null);
  orders = loadable(() => this.api.resto.orders(), [] as OrderDto[]);
  n = formatCount;

  week = computed<BarItem[]>(() => {
    const out: BarItem[] = [];
    const now = new Date();
    for (let i = 6; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
      const key = `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
      const count = this.orders.data().filter((o) => {
        if (o.status === 'REJECTED' || o.status === 'CANCELLED') return false;
        const c = new Date(o.createdAt);
        return `${c.getFullYear()}-${c.getMonth()}-${c.getDate()}` === key;
      }).length;
      out.push({ label: d.toLocaleDateString('fr-FR', { weekday: 'short' }), value: count, today: i === 0 });
    }
    return out;
  });
  top = computed(() => {
    const m = new Map<string, { name: string; qty: number; revenue: number }>();
    for (const o of this.orders.data()) {
      if (o.status === 'REJECTED' || o.status === 'CANCELLED') continue;
      for (const i of o.items) {
        const e = m.get(i.name) ?? { name: i.name, qty: 0, revenue: 0 };
        e.qty += i.quantity; e.revenue += i.lineTotal; m.set(i.name, e);
      }
    }
    return [...m.values()].sort((a, b) => b.qty - a.qty).slice(0, 8);
  });
  reload() { this.stats.reload(); this.orders.reload(); }
}
