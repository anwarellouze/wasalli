import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import {
  Api, DateTimePipe, DtPipe, EmptyComponent, IconComponent, LoadingComponent, PAYMENT_METHOD_LABEL, PAYMENT_STATUS_LABEL, PageHeaderComponent,
  PagerComponent, PaymentDto, PaymentStatus, StatComponent, loadable,
} from '@shared';

@Component({
  selector: 'ws-admin-payments',
  imports: [PageHeaderComponent, IconComponent, EmptyComponent, LoadingComponent, DtPipe, DateTimePipe, PagerComponent, StatComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Paiements" subtitle="Paiements par carte et encaissements à la livraison.">
      <button type="button" class="btn secondary" (click)="payments.reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>
    <div class="grid cols-3" style="margin-bottom:20px">
      <ws-stat label="Encaissé" [value]="(totals().paid | dt)" icon="wallet" tone="ok" hint="Paiements confirmés" />
      <ws-stat label="À encaisser" [value]="(totals().pending | dt)" icon="hourglass" tone="warn" hint="Espèces en attente de livraison" />
      <ws-stat label="Remboursé" [value]="(totals().refunded | dt)" icon="refresh" hint="Commandes annulées ou refusées" />
    </div>
    <div class="toolbar">
      <div class="seg" role="group" aria-label="Filtrer par statut">
        @for (f of filters; track f.key) { <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key); page.set(1)">{{ f.label }}</button> }
      </div>
    </div>
    <section class="panel">
      @if (payments.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (payments.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ payments.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="payment" title="Aucun paiement" text="Aucun paiement ne correspond à ce filtre." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Commande</th><th>Moyen</th><th>Statut</th><th class="right">Montant</th><th>Créé le</th><th>Confirmé le</th></tr></thead>
          <tbody>@for (p of pageItems(); track p.id) {
            <tr><td class="num cell-main">#{{ p.orderId }}</td><td>{{ methods[p.method] }}</td>
              <td><span class="badge" [class]="tone(p.status)">{{ statuses[p.status] }}</span></td>
              <td class="right num">{{ p.amount | dt }}</td><td class="cell-sub">{{ p.createdAt | dateTime }}</td><td class="cell-sub">{{ p.confirmedAt | dateTime }}</td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>`,
})
export class PaymentsPage {
  private api = inject(Api);
  payments = loadable(() => this.api.admin.payments(), [] as PaymentDto[]);
  methods = PAYMENT_METHOD_LABEL; statuses = PAYMENT_STATUS_LABEL;
  filter = signal<PaymentStatus | 'ALL'>('ALL'); page = signal(1);
  filters: { key: PaymentStatus | 'ALL'; label: string }[] = [{ key: 'ALL', label: 'Tous' }, { key: 'PAID', label: 'Payés' }, { key: 'PENDING', label: 'En attente' }, { key: 'REFUNDED', label: 'Remboursés' }, { key: 'FAILED', label: 'Échoués' }];
  totals = computed(() => {
    const sum = (s: PaymentStatus) => this.payments.data().filter((p) => p.status === s).reduce((a, p) => a + p.amount, 0);
    return { paid: sum('PAID'), pending: sum('PENDING'), refunded: sum('REFUNDED') };
  });
  filtered = computed(() => this.payments.data().filter((p) => this.filter() === 'ALL' || p.status === this.filter()));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));
  tone(s: PaymentStatus) { return s === 'PAID' ? 'ok' : s === 'PENDING' ? 'warn' : s === 'REFUNDED' ? 'info' : 'danger'; }
}
