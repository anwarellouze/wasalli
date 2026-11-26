import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  ACCOUNT_STATUS_LABEL, AccountStatus, Api, ConfirmService, DateOnlyPipe, EmptyComponent, IconComponent, LoadingComponent,
  PageHeaderComponent, PagerComponent, ToastService, UserDto, errorMessage, loadable, matches,
} from '@shared';

@Component({
  selector: 'ws-admin-clients',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, DateOnlyPipe, PagerComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Clients" subtitle="Comptes clients inscrits sur l'application mobile." />
    <div class="toolbar">
      <div class="search"><ws-icon name="search" [size]="18" />
        <input class="input" type="search" placeholder="Rechercher par nom, e-mail ou téléphone…" aria-label="Rechercher un client" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div>
      <span class="muted">{{ filtered().length }} client(s)</span>
    </div>
    <section class="panel">
      @if (clients.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (clients.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ clients.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="users" title="Aucun client" text="Aucun client ne correspond à votre recherche." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Client</th><th>Téléphone</th><th>Inscrit le</th><th>Compte</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (u of pageItems(); track u.id) {
            <tr><td><div class="cell-main">{{ u.fullName }}</div><div class="cell-sub">{{ u.email }}</div></td>
              <td>{{ u.phone || '—' }}</td><td>{{ u.createdAt | dateOnly }}</td>
              <td><span class="badge" [class]="u.accountStatus === 'ACTIVE' ? 'ok' : u.accountStatus === 'SUSPENDED' ? 'warn' : 'danger'">{{ labels[u.accountStatus] }}</span></td>
              <td><div class="actions">
                @if (u.accountStatus === 'ACTIVE') { <button type="button" class="btn danger-soft sm" (click)="setStatus(u, 'SUSPENDED')">Suspendre</button> }
                @else { <button type="button" class="btn ok sm" (click)="setStatus(u, 'ACTIVE')">Réactiver</button> }
              </div></td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>`,
})
export class ClientsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  clients = loadable(() => this.api.admin.clients(), [] as UserDto[]);
  labels = ACCOUNT_STATUS_LABEL;
  query = signal(''); page = signal(1);
  filtered = computed(() => this.clients.data().filter((u) => matches(this.query(), u.fullName, u.email, u.phone)));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));

  async setStatus(u: UserDto, status: AccountStatus) {
    const suspend = status !== 'ACTIVE';
    const { ok } = await this.confirm.ask({
      title: suspend ? 'Suspendre ce client ?' : 'Réactiver ce client ?',
      message: suspend ? `${u.fullName} ne pourra plus se connecter ni commander.` : `${u.fullName} pourra de nouveau se connecter.`,
      confirmLabel: suspend ? 'Suspendre' : 'Réactiver', danger: suspend,
    });
    if (!ok) return;
    this.api.admin.setUserStatus(u.id, status).subscribe({
      next: () => { this.toast.success('Compte mis à jour.'); this.clients.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
