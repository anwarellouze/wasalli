import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, DELAY_REASON_LABEL, DateTimePipe, EmptyComponent, IncidentDto, IconComponent, LoadingComponent, PageHeaderComponent, PagerComponent,
  loadable, matches,
} from '@shared';

@Component({
  selector: 'ws-admin-incidents',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, DateTimePipe, PagerComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Incidents de livraison" subtitle="Retards et incidents déclarés par les livreurs pendant leurs courses.">
      <button type="button" class="btn secondary" (click)="incidents.reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>
    <div class="toolbar"><div class="search"><ws-icon name="search" [size]="18" />
      <input class="input" type="search" placeholder="Livreur, motif, commande…" aria-label="Rechercher un incident" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div></div>
    <section class="panel">
      @if (incidents.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (incidents.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ incidents.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="success" title="Aucun incident" text="Aucun incident de livraison n'a été déclaré." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Date</th><th>Commande</th><th>Livreur</th><th>Motif</th><th class="right">Retard</th><th>Détails</th></tr></thead>
          <tbody>@for (i of pageItems(); track i.id) {
            <tr><td class="cell-sub">{{ i.createdAt | dateTime }}</td><td class="num cell-main">#{{ i.orderId }}</td><td>{{ i.driverName }}</td>
              <td><span class="badge warn">{{ reasons[i.reason] }}</span></td>
              <td class="right num">{{ i.delayMinutes ? i.delayMinutes + ' min' : '—' }}</td><td class="muted">{{ i.description || '—' }}</td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>`,
})
export class IncidentsPage {
  private api = inject(Api);
  incidents = loadable(() => this.api.admin.incidents(), [] as IncidentDto[]);
  reasons = DELAY_REASON_LABEL;
  query = signal(''); page = signal(1);
  filtered = computed(() => this.incidents.data().filter((i) => matches(this.query(), i.driverName, i.orderId, this.reasons[i.reason], i.description)));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));
}
