import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, DateOnlyPipe, DtPipe, EmptyComponent, IconComponent, LoadingComponent, ModalComponent, PageHeaderComponent, PagerComponent,
  RestaurantSummary, SUBSCRIPTION_STATUS_LABEL, SubscriptionDto, SubscriptionStatus, ToastService, errorMessage, loadable, matches,
} from '@shared';

interface SubForm { id: number | null; restaurantId: number | null; plan: string; price: number | null; startDate: string; endDate: string; status: SubscriptionStatus; }
const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

@Component({
  selector: 'ws-admin-subscriptions',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, ModalComponent, DtPipe, DateOnlyPipe, PagerComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Abonnements" subtitle="Un restaurant ne peut recevoir de commandes que s'il dispose d'un abonnement annuel actif.">
      <button type="button" class="btn primary" (click)="open(null)"><ws-icon name="plus" [size]="16" /> Nouvel abonnement</button>
    </ws-page-header>
    <div class="toolbar">
      <div class="search"><ws-icon name="search" [size]="18" />
        <input class="input" type="search" placeholder="Rechercher un restaurant ou une formule…" aria-label="Rechercher un abonnement" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div>
      <div class="seg" role="group" aria-label="Filtrer par statut">
        @for (f of filters; track f.key) { <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key); page.set(1)">{{ f.label }}</button> }
      </div>
    </div>
    <section class="panel">
      @if (subs.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (subs.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ subs.error() }}</span></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="receipt" title="Aucun abonnement" text="Aucun abonnement ne correspond à ces critères." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Restaurant</th><th>Formule</th><th>Début</th><th>Fin</th><th class="right">Prix</th><th>Statut</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (s of pageItems(); track s.id) {
            <tr><td class="cell-main">{{ s.restaurantName }}</td><td>{{ s.plan }}</td><td>{{ s.startDate | dateOnly }}</td><td>{{ s.endDate | dateOnly }}</td>
              <td class="right num">{{ s.price | dt }}</td>
              <td><span class="badge" [class]="s.status === 'ACTIVE' ? 'ok' : s.status === 'PENDING' ? 'warn' : s.status === 'EXPIRED' ? 'danger' : ''">{{ labels[s.status] }}</span></td>
              <td><div class="actions"><button type="button" class="btn ghost icon" (click)="open(s)" aria-label="Modifier" title="Modifier"><ws-icon name="edit" /></button></div></td></tr>
          }</tbody></table></div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>

    @if (form(); as f) {
      <ws-modal [title]="f.id ? 'Modifier l\\'abonnement' : 'Nouvel abonnement'" size="md" (closed)="form.set(null)">
        <div class="form-grid">
          <div class="field full"><label for="s-rest">Restaurant</label>
            <select id="s-rest" class="select" [disabled]="f.id !== null" [ngModel]="f.restaurantId" (ngModelChange)="patch({ restaurantId: $event })">
              <option [ngValue]="null" disabled>Choisir un restaurant…</option>
              @for (r of restaurants.data(); track r.id) { <option [ngValue]="r.id">{{ r.name }}</option> }
            </select></div>
          <div class="field"><label for="s-plan">Formule</label><input id="s-plan" class="input" [ngModel]="f.plan" (ngModelChange)="patch({ plan: $event })" /></div>
          <div class="field"><label for="s-price">Prix (DT)</label><input id="s-price" class="input" type="number" min="0" step="1" [ngModel]="f.price" (ngModelChange)="patch({ price: $event })" /></div>
          <div class="field"><label for="s-start">Début</label><input id="s-start" class="input" type="date" [ngModel]="f.startDate" (ngModelChange)="patch({ startDate: $event })" /></div>
          <div class="field"><label for="s-end">Fin</label><input id="s-end" class="input" type="date" [ngModel]="f.endDate" (ngModelChange)="patch({ endDate: $event })" /></div>
          <div class="field full"><label for="s-status">Statut</label>
            <select id="s-status" class="select" [ngModel]="f.status" (ngModelChange)="patch({ status: $event })">
              @for (k of statusKeys; track k) { <option [value]="k">{{ labels[k] }}</option> }
            </select>
            <span class="hint">Seul un abonnement « Actif » dont la période couvre aujourd'hui permet de recevoir des commandes.</span></div>
        </div>
        @if (formError()) { <div class="alert error" role="alert" style="margin-top:14px"><ws-icon name="warning" /><span>{{ formError() }}</span></div> }
        <div footer class="modal-foot">
          <button type="button" class="btn secondary" (click)="form.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="save()">@if (busy()) { <span class="spinner"></span> } Enregistrer</button>
        </div>
      </ws-modal>
    }`,
})
export class SubscriptionsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  subs = loadable(() => this.api.admin.subscriptions(), [] as SubscriptionDto[]);
  restaurants = loadable(() => this.api.admin.restaurants(), [] as RestaurantSummary[]);
  labels = SUBSCRIPTION_STATUS_LABEL; statusKeys = Object.keys(SUBSCRIPTION_STATUS_LABEL) as SubscriptionStatus[];
  query = signal(''); filter = signal<SubscriptionStatus | 'ALL'>('ALL'); page = signal(1);
  form = signal<SubForm | null>(null); busy = signal(false); formError = signal<string | null>(null);
  filters: { key: SubscriptionStatus | 'ALL'; label: string }[] = [{ key: 'ALL', label: 'Tous' }, { key: 'ACTIVE', label: 'Actifs' }, { key: 'PENDING', label: 'En attente' }, { key: 'EXPIRED', label: 'Expirés' }, { key: 'CANCELLED', label: 'Annulés' }];
  filtered = computed(() => this.subs.data().filter((s) => (this.filter() === 'ALL' || s.status === this.filter()) && matches(this.query(), s.restaurantName, s.plan)));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));

  open(s: SubscriptionDto | null) {
    this.formError.set(null);
    const today = new Date(); const next = new Date(today.getFullYear() + 1, today.getMonth(), today.getDate());
    this.form.set(s
      ? { id: s.id, restaurantId: s.restaurantId, plan: s.plan, price: s.price, startDate: s.startDate, endDate: s.endDate, status: s.status }
      : { id: null, restaurantId: null, plan: 'Annuel', price: 600, startDate: iso(today), endDate: iso(next), status: 'ACTIVE' });
  }
  patch(p: Partial<SubForm>) { this.form.update((f) => (f ? { ...f, ...p } : f)); }

  save() {
    const f = this.form();
    if (!f) return;
    if (!f.restaurantId || !f.plan.trim() || f.price === null || !f.startDate || !f.endDate) { this.formError.set('Tous les champs sont obligatoires.'); return; }
    if (f.endDate <= f.startDate) { this.formError.set('La date de fin doit être postérieure à la date de début.'); return; }
    const body = { restaurantId: f.restaurantId, plan: f.plan.trim(), price: f.price, startDate: f.startDate, endDate: f.endDate, status: f.status };
    this.busy.set(true);
    (f.id ? this.api.admin.updateSubscription(f.id, body) : this.api.admin.createSubscription(body)).subscribe({
      next: () => { this.busy.set(false); this.form.set(null); this.toast.success('Abonnement enregistré.'); this.subs.reload(); },
      error: (e) => { this.busy.set(false); this.formError.set(errorMessage(e)); },
    });
  }
}
