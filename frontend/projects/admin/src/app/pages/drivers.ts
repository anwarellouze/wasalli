import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  ACCOUNT_STATUS_LABEL, AccountStatus, Api, ConfirmService, DriverPerformance, DtPipe, EmptyComponent, IconComponent,
  LoadingComponent, ModalComponent, PageHeaderComponent, PagerComponent, ToastService, UserDto, errorMessage, loadable, matches,
} from '@shared';

interface Row { user: UserDto; perf: DriverPerformance | undefined; }
interface DriverForm { id: number | null; fullName: string; email: string; password: string; phone: string; vehicle: string; }

@Component({
  selector: 'ws-admin-drivers',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, ModalComponent, DtPipe, PagerComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Livreurs" subtitle="Gérez les livreurs et suivez leurs performances.">
      <button type="button" class="btn primary" (click)="openForm(null)"><ws-icon name="user-plus" [size]="16" /> Ajouter un livreur</button>
    </ws-page-header>
    <div class="toolbar">
      <div class="search"><ws-icon name="search" [size]="18" />
        <input class="input" type="search" placeholder="Rechercher un livreur…" aria-label="Rechercher un livreur" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div>
    </div>
    <section class="panel">
      @if (drivers.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (drivers.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ drivers.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="bike" title="Aucun livreur" text="Ajoutez votre premier livreur pour commencer à assurer des livraisons." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Livreur</th><th>Véhicule</th><th class="right">Livraisons</th><th class="right">Retards</th><th class="right">Note</th><th class="right">Signalements</th><th class="right">Pourboires</th><th>Compte</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (r of pageItems(); track r.user.id) {
            <tr>
              <td><div class="cell-main">{{ r.user.fullName }}</div><div class="cell-sub">{{ r.user.email }}{{ r.user.phone ? ' · ' + r.user.phone : '' }}</div></td>
              <td>{{ r.user.vehicle || '—' }}</td>
              <td class="right num">{{ r.perf?.deliveries ?? 0 }}</td>
              <td class="right num">{{ r.perf?.delayedDeliveries ?? 0 }}</td>
              <td class="right num">@if (r.perf?.averageRating != null) { {{ r.perf!.averageRating }} / 5 } @else { <span class="faint">—</span> }</td>
              <td class="right num"><span [style.color]="(r.perf?.reports ?? 0) > 0 ? 'var(--harissa)' : ''">{{ r.perf?.reports ?? 0 }}</span></td>
              <td class="right num">{{ r.perf?.tips ?? 0 | dt }}</td>
              <td><span class="badge" [class]="r.user.accountStatus === 'ACTIVE' ? 'ok' : r.user.accountStatus === 'SUSPENDED' ? 'warn' : 'danger'">{{ labels[r.user.accountStatus] }}</span></td>
              <td><div class="actions">
                <button type="button" class="btn ghost icon" (click)="openForm(r.user)" aria-label="Modifier" title="Modifier"><ws-icon name="edit" /></button>
                @if (r.user.accountStatus === 'ACTIVE') {
                  <button type="button" class="btn danger-soft sm" (click)="setStatus(r.user, 'SUSPENDED')">Suspendre</button>
                } @else {
                  <button type="button" class="btn ok sm" (click)="setStatus(r.user, 'ACTIVE')">Réactiver</button>
                }
                @if (r.user.accountStatus !== 'DISABLED') { <button type="button" class="btn ghost icon" (click)="setStatus(r.user, 'DISABLED')" aria-label="Désactiver" title="Désactiver définitivement"><ws-icon name="ban" /></button> }
              </div></td>
            </tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>

    @if (form(); as f) {
      <ws-modal [title]="f.id ? 'Modifier le livreur' : 'Ajouter un livreur'" size="md" (closed)="form.set(null)">
        <div class="form-grid">
          <div class="field full"><label for="d-name">Nom complet</label><input id="d-name" class="input" [ngModel]="f.fullName" (ngModelChange)="patch({ fullName: $event })" /></div>
          @if (!f.id) {
            <div class="field full"><label for="d-email">E-mail de connexion</label><input id="d-email" class="input" type="email" [ngModel]="f.email" (ngModelChange)="patch({ email: $event })" /></div>
            <div class="field full"><label for="d-pw">Mot de passe provisoire</label><input id="d-pw" class="input" type="password" autocomplete="new-password" [ngModel]="f.password" (ngModelChange)="patch({ password: $event })" />
              <span class="hint">8 caractères minimum.</span></div>
          }
          <div class="field"><label for="d-phone">Téléphone</label><input id="d-phone" class="input" inputmode="tel" [ngModel]="f.phone" (ngModelChange)="patch({ phone: $event })" /></div>
          <div class="field"><label for="d-veh">Véhicule</label><input id="d-veh" class="input" placeholder="Scooter, vélo, voiture…" [ngModel]="f.vehicle" (ngModelChange)="patch({ vehicle: $event })" /></div>
        </div>
        @if (formError()) { <div class="alert error" role="alert" style="margin-top:14px"><ws-icon name="warning" /><span>{{ formError() }}</span></div> }
        <div footer class="modal-foot">
          <button type="button" class="btn secondary" (click)="form.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="save()">@if (busy()) { <span class="spinner"></span> } Enregistrer</button>
        </div>
      </ws-modal>
    }`,
})
export class DriversPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  drivers = loadable(() => this.api.admin.drivers(), [] as UserDto[]);
  perf = loadable(() => this.api.admin.driverPerformance(), [] as DriverPerformance[]);
  labels = ACCOUNT_STATUS_LABEL;
  query = signal(''); page = signal(1); busy = signal(false); formError = signal<string | null>(null);
  form = signal<DriverForm | null>(null);

  rows = computed<Row[]>(() => this.drivers.data().map((u) => ({ user: u, perf: this.perf.data().find((p) => p.driverId === u.id) })));
  filtered = computed(() => this.rows().filter((r) => matches(this.query(), r.user.fullName, r.user.email, r.user.phone, r.user.vehicle)));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));

  openForm(u: UserDto | null) {
    this.formError.set(null);
    this.form.set({ id: u?.id ?? null, fullName: u?.fullName ?? '', email: u?.email ?? '', password: '', phone: u?.phone ?? '', vehicle: u?.vehicle ?? '' });
  }
  patch(p: Partial<DriverForm>) { this.form.update((f) => (f ? { ...f, ...p } : f)); }

  save() {
    const f = this.form();
    if (!f) return;
    const invalid = !f.fullName.trim() || (!f.id && (!f.email.trim() || f.password.length < 8));
    if (invalid) {
      this.formError.set(f.id ? 'Le nom est obligatoire.' : "Renseignez le nom, l'e-mail et un mot de passe de 8 caractères minimum.");
      return;
    }
    this.busy.set(true);
    const done = () => { this.busy.set(false); this.form.set(null); this.drivers.reload(); this.perf.reload(); };
    const fail = (e: unknown) => { this.busy.set(false); this.formError.set(errorMessage(e)); };
    if (f.id) {
      this.api.admin.updateDriver(f.id, { fullName: f.fullName, phone: f.phone, vehicle: f.vehicle }).subscribe({ next: () => { this.toast.success('Livreur mis à jour.'); done(); }, error: fail });
    } else {
      this.api.admin.createDriver({ email: f.email.trim(), password: f.password, fullName: f.fullName.trim(), phone: f.phone || undefined, vehicle: f.vehicle || undefined })
        .subscribe({ next: () => { this.toast.success('Livreur créé.'); done(); }, error: fail });
    }
  }

  async setStatus(u: UserDto, status: AccountStatus) {
    const text = { SUSPENDED: ['Suspendre ce livreur ?', 'Il perdra immédiatement l\'accès à l\'application. Vous pourrez le réactiver.', 'Suspendre'],
      DISABLED: ['Désactiver ce livreur ?', 'Le compte sera désactivé. Cette action est destinée aux départs définitifs.', 'Désactiver'],
      ACTIVE: ['Réactiver ce livreur ?', 'Il pourra de nouveau se connecter et accepter des livraisons.', 'Réactiver'] }[status];
    const { ok } = await this.confirm.ask({ title: text[0], message: `${u.fullName} — ${text[1]}`, confirmLabel: text[2], danger: status !== 'ACTIVE' });
    if (!ok) return;
    this.api.admin.setUserStatus(u.id, status).subscribe({
      next: () => { this.toast.success('Statut du livreur mis à jour.'); this.drivers.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
