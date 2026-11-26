import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import {
  Api, ConfirmService, DateTimePipe, EmptyComponent, IconComponent, LoadingComponent, PageHeaderComponent, REPORT_REASON_LABEL,
  REPORT_STATUS_LABEL, ReportDto, ReportStatus, ToastService, errorMessage, loadable,
} from '@shared';

@Component({
  selector: 'ws-admin-reports',
  imports: [PageHeaderComponent, IconComponent, EmptyComponent, LoadingComponent, DateTimePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Signalements de livreurs" subtitle="Analysez les signalements des clients. Le blocage d'un livreur par un client n'entraîne aucune sanction automatique.">
      <button type="button" class="btn secondary" (click)="reports.reload()"><ws-icon name="refresh" [size]="16" /> Actualiser</button>
    </ws-page-header>
    <div class="toolbar">
      <div class="seg" role="group" aria-label="Filtrer par statut">
        @for (f of filters; track f.key) { <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key)">{{ f.label }}<span class="count">{{ counts()[f.key] }}</span></button> }
      </div>
    </div>
    @if (reports.loading()) { <section class="panel"><div class="panel-body"><ws-loading /></div></section> }
    @else if (reports.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ reports.error() }}</span></div> }
    @else if (filtered().length === 0) { <section class="panel"><ws-empty icon="flag" title="Aucun signalement" text="Aucun signalement ne correspond à ce filtre." /></section> }
    @else {
      <div class="stack">
        @for (r of filtered(); track r.id) {
          <article class="panel"><div class="panel-body stack-sm">
            <div class="row wrap">
              <strong style="font-family:var(--font-display);font-size:1.05rem">{{ r.driverName }}</strong>
              <span class="badge warn">{{ reasons[r.reason] }}</span>
              <span class="badge" [class]="r.status === 'OPEN' ? 'danger' : r.status === 'REVIEWED' ? 'ok' : ''">{{ statuses[r.status] }}</span>
              <span class="spacer"></span>
              <span class="faint">{{ r.createdAt | dateTime }}</span>
            </div>
            <div class="muted">Signalé par <strong>{{ r.clientName }}</strong>@if (r.orderId) { · commande #{{ r.orderId }} }</div>
            @if (r.description) { <p style="background:var(--chaux);padding:10px 12px;border-radius:10px">{{ r.description }}</p> }
            @if (r.status === 'OPEN') {
              <div class="row" style="justify-content:flex-end">
                <button type="button" class="btn secondary sm" (click)="update(r, 'DISMISSED')">Classer sans suite</button>
                <button type="button" class="btn primary sm" (click)="update(r, 'REVIEWED')"><ws-icon name="check" [size]="15" /> Marquer comme traité</button>
              </div>
            }
          </div></article>
        }
      </div>
    }`,
})
export class ReportsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  reports = loadable(() => this.api.admin.reports(), [] as ReportDto[]);
  reasons = REPORT_REASON_LABEL; statuses = REPORT_STATUS_LABEL;
  filter = signal<ReportStatus | 'ALL'>('OPEN');
  filters: { key: ReportStatus | 'ALL'; label: string }[] = [{ key: 'OPEN', label: 'À traiter' }, { key: 'REVIEWED', label: 'Traités' }, { key: 'DISMISSED', label: 'Classés' }, { key: 'ALL', label: 'Tous' }];
  counts = computed(() => {
    const l = this.reports.data();
    return { OPEN: l.filter((r) => r.status === 'OPEN').length, REVIEWED: l.filter((r) => r.status === 'REVIEWED').length, DISMISSED: l.filter((r) => r.status === 'DISMISSED').length, ALL: l.length };
  });
  filtered = computed(() => this.reports.data().filter((r) => this.filter() === 'ALL' || r.status === this.filter()));

  async update(r: ReportDto, status: ReportStatus) {
    const { ok } = await this.confirm.ask({
      title: status === 'REVIEWED' ? 'Marquer comme traité ?' : 'Classer sans suite ?',
      message: `Signalement concernant ${r.driverName}. Pour suspendre le livreur, utilisez la page Livreurs.`,
      confirmLabel: status === 'REVIEWED' ? 'Marquer comme traité' : 'Classer',
    });
    if (!ok) return;
    this.api.admin.setReportStatus(r.id, status).subscribe({
      next: () => { this.toast.success('Signalement mis à jour.'); this.reports.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
