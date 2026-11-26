import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import {
  Api, CLOSURE_REASON_LABEL, CLOSURE_STATUS_LABEL, ClosureDto, ConfirmService, DateTimePipe, EmptyComponent, IconComponent, LoadingComponent,
  PageHeaderComponent, ToastService, errorMessage, loadable,
} from '@shared';
import { ClosureModalComponent } from './closure-modal';

@Component({
  selector: 'ws-resto-closures',
  imports: [PageHeaderComponent, IconComponent, EmptyComponent, LoadingComponent, DateTimePipe, ClosureModalComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Fermetures" subtitle="Déclarez une pause ou une fermeture exceptionnelle, même pendant vos horaires habituels.">
      <button type="button" class="btn danger" (click)="declaring.set(true)"><ws-icon name="door-closed" [size]="16" /> Déclarer une fermeture</button>
    </ws-page-header>
    <section class="panel">
      @if (closures.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (closures.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ closures.error() }}</span></div></div> }
      @else if (closures.data().length === 0) { <ws-empty icon="calendar-off" title="Aucune fermeture déclarée" text="Vos fermetures exceptionnelles et leur historique apparaîtront ici." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Motif</th><th>Début</th><th>Fin</th><th>Statut</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (c of closures.data(); track c.id) {
            <tr><td><div class="cell-main">{{ reasons[c.reason] }}</div>@if (c.description) { <div class="cell-sub">{{ c.description }}</div> }</td>
              <td>{{ c.startDatetime | dateTime }}</td><td>{{ c.endDatetime | dateTime }}</td>
              <td><span class="badge" [class]="c.status === 'ACTIVE' ? 'warn' : c.status === 'SCHEDULED' ? 'info' : ''">{{ statuses[c.status] }}</span></td>
              <td><div class="actions">
                @if (c.status === 'ACTIVE' || c.status === 'SCHEDULED') {
                  <button type="button" class="btn secondary sm" (click)="cancel(c)">{{ c.status === 'ACTIVE' ? 'Rouvrir maintenant' : 'Annuler' }}</button>
                }</div></td></tr>
          }</tbody></table></div>
      }
    </section>
    @if (declaring()) { <ws-closure-modal (closed)="declaring.set(false)" (saved)="closures.reload()" /> }`,
})
export class ClosuresPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  closures = loadable(() => this.api.resto.closures(), [] as ClosureDto[]);
  reasons = CLOSURE_REASON_LABEL; statuses = CLOSURE_STATUS_LABEL;
  declaring = signal(false);

  async cancel(c: ClosureDto) {
    const active = c.status === 'ACTIVE';
    const { ok } = await this.confirm.ask({
      title: active ? 'Rouvrir le restaurant ?' : 'Annuler cette fermeture ?',
      message: active ? 'La fermeture prendra fin immédiatement et vos clients pourront de nouveau commander (si vos horaires le permettent).' : 'La fermeture programmée sera annulée.',
      confirmLabel: active ? 'Rouvrir' : 'Annuler la fermeture',
    });
    if (!ok) return;
    this.api.resto.cancelClosure(c.id).subscribe({
      next: () => { this.toast.success(active ? 'Restaurant rouvert.' : 'Fermeture annulée.'); this.closures.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
