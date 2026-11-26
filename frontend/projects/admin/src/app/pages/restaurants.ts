import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { FormsModule } from '@angular/forms';
import {
  AdminRestaurantCreate, Api, CatalogDto, ConfirmService, EmptyComponent, IconComponent, LoadingComponent, ModalComponent,
  OpeningBadgeComponent, PageHeaderComponent, PagerComponent, RestaurantFields, RestaurantFormComponent, RestaurantSummary,
  ToastService, errorMessage, loadable, matches,
} from '@shared';

type Filter = 'ALL' | 'OPEN' | 'CLOSED' | 'INACTIVE';

@Component({
  selector: 'ws-admin-restaurants',
  imports: [PageHeaderComponent, RouterLink, FormsModule, IconComponent, EmptyComponent, LoadingComponent, ModalComponent,
    OpeningBadgeComponent, PagerComponent, RestaurantFormComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Restaurants" subtitle="Ajoutez, suivez et activez les restaurants partenaires.">
      <button type="button" class="btn primary" (click)="openCreate()"><ws-icon name="plus" [size]="16" /> Ajouter un restaurant</button>
    </ws-page-header>

    <div class="toolbar">
      <div class="search"><ws-icon name="search" [size]="18" />
        <input class="input" type="search" placeholder="Rechercher par nom, cuisine, type…" aria-label="Rechercher un restaurant" [ngModel]="query()" (ngModelChange)="query.set($event); page.set(1)" /></div>
      <div class="seg" role="group" aria-label="Filtrer par statut">
        @for (f of filters; track f.key) {
          <button type="button" [class.on]="filter() === f.key" (click)="filter.set(f.key); page.set(1)">{{ f.label }}<span class="count">{{ counts()[f.key] }}</span></button>
        }
      </div>
    </div>

    <section class="panel">
      @if (list.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (list.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ list.error() }}</span>
        <button type="button" class="btn secondary sm" style="margin-left:auto" (click)="list.reload()">Réessayer</button></div></div> }
      @else if (filtered().length === 0) { <ws-empty icon="store" title="Aucun restaurant" text="Aucun restaurant ne correspond à votre recherche." /> }
      @else {
        <div class="table-wrap">
          <table class="table">
            <thead><tr><th>Restaurant</th><th>Types & cuisines</th><th>Disponibilité</th><th>Note</th><th>Compte</th><th class="right">Actions</th></tr></thead>
            <tbody>
              @for (r of pageItems(); track r.id) {
                <tr>
                  <td><div class="row">
                    <div class="thumb">@if (r.imageUrl) { <img [src]="r.imageUrl" alt="" loading="lazy" /> } @else { <ws-icon name="store" /> }</div>
                    <div><a class="cell-main" [routerLink]="['/restaurants', r.id]">{{ r.name }}</a><div class="cell-sub">{{ r.address || 'Adresse non renseignée' }}</div></div></div></td>
                  <td><div class="tag-list">@for (t of r.types; track t) { <span class="tag">{{ t }}</span> } @for (c of r.cuisines; track c) { <span class="tag">{{ c }}</span> }</div></td>
                  <td><ws-opening [status]="r.openingStatus" /></td>
                  <td>@if (r.rating !== null) { <span class="rating"><ws-icon name="star" [size]="15" /> {{ r.rating }} <span class="faint">({{ r.ratingCount }})</span></span> } @else { <span class="faint">—</span> }</td>
                  <td><span class="badge" [class]="r.status === 'ACTIVE' ? 'ok' : ''">{{ r.status === 'ACTIVE' ? 'Actif' : 'Désactivé' }}</span></td>
                  <td><div class="actions">
                    <a class="btn secondary sm" [routerLink]="['/restaurants', r.id]"><ws-icon name="eye" [size]="15" /> Détails</a>
                    <button type="button" class="btn sm" [class.danger-soft]="r.status === 'ACTIVE'" [class.ok]="r.status !== 'ACTIVE'" (click)="toggle(r)">
                      {{ r.status === 'ACTIVE' ? 'Désactiver' : 'Activer' }}</button>
                  </div></td>
                </tr>
              }
            </tbody>
          </table>
        </div>
        <ws-pager [total]="filtered().length" [(page)]="page" />
      }
    </section>

    @if (creating()) {
      <ws-modal title="Ajouter un restaurant" size="lg" (closed)="creating.set(false)">
        <div class="stack">
          <h3>Compte du gérant</h3>
          <div class="form-grid">
            <div class="field"><label for="o-name">Nom du gérant</label><input id="o-name" class="input" [ngModel]="ownerName()" (ngModelChange)="ownerName.set($event)" /></div>
            <div class="field"><label for="o-email">E-mail de connexion</label><input id="o-email" class="input" type="email" [ngModel]="ownerEmail()" (ngModelChange)="ownerEmail.set($event)" /></div>
            <div class="field full"><label for="o-pw">Mot de passe provisoire</label><input id="o-pw" class="input" type="password" autocomplete="new-password" [ngModel]="ownerPassword()" (ngModelChange)="ownerPassword.set($event)" />
              <span class="hint">8 caractères minimum. À communiquer au gérant, qui pourra se connecter à l'espace restaurant.</span></div>
          </div>
          @if (ownerError()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ ownerError() }}</span></div> }
          <div class="divider"></div>
          <h3>Informations du restaurant</h3>
          <ws-restaurant-form [catalog]="catalog.data()" [busy]="busy()" submitLabel="Créer le restaurant" (submitted)="create($event)" />
        </div>
      </ws-modal>
    }`,
})
export class RestaurantsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);

  list = loadable(() => this.api.admin.restaurants(), [] as RestaurantSummary[]);
  catalog = loadable(() => this.api.catalog(), null as CatalogDto | null);
  query = signal(''); filter = signal<Filter>('ALL'); page = signal(1);
  creating = signal(false); busy = signal(false);
  ownerName = signal(''); ownerEmail = signal(''); ownerPassword = signal(''); ownerError = signal<string | null>(null);

  filters: { key: Filter; label: string }[] = [
    { key: 'ALL', label: 'Tous' }, { key: 'OPEN', label: 'Ouverts' }, { key: 'CLOSED', label: 'Fermés' }, { key: 'INACTIVE', label: 'Désactivés' },
  ];
  private inFilter = (r: RestaurantSummary, f: Filter) =>
    f === 'ALL' || (f === 'INACTIVE' ? r.status === 'INACTIVE' : r.status === 'ACTIVE' && (f === 'OPEN' ? r.openingStatus === 'OPEN' : r.openingStatus !== 'OPEN'));
  counts = computed(() => {
    const l = this.list.data();
    return { ALL: l.length, OPEN: l.filter((r) => this.inFilter(r, 'OPEN')).length, CLOSED: l.filter((r) => this.inFilter(r, 'CLOSED')).length, INACTIVE: l.filter((r) => this.inFilter(r, 'INACTIVE')).length };
  });
  filtered = computed(() => this.list.data().filter((r) => this.inFilter(r, this.filter()) && matches(this.query(), r.name, r.address, ...r.types, ...r.cuisines, ...r.specialties)));
  pageItems = computed(() => this.filtered().slice((this.page() - 1) * 15, this.page() * 15));

  openCreate() { this.ownerName.set(''); this.ownerEmail.set(''); this.ownerPassword.set(''); this.ownerError.set(null); this.creating.set(true); }

  create(f: RestaurantFields) {
    if (!this.ownerName().trim() || !this.ownerEmail().trim() || this.ownerPassword().length < 8) {
      this.ownerError.set('Renseignez le nom, l\'e-mail et un mot de passe de 8 caractères minimum pour le gérant.');
      return;
    }
    this.ownerError.set(null);
    this.busy.set(true);
    const body: AdminRestaurantCreate = { ownerEmail: this.ownerEmail().trim(), ownerPassword: this.ownerPassword(), ownerName: this.ownerName().trim(), restaurant: f };
    this.api.admin.createRestaurant(body).subscribe({
      next: (r) => { this.busy.set(false); this.creating.set(false); this.toast.success(`« ${r.name} » a été créé. Pensez à lui ajouter un abonnement.`); this.list.reload(); },
      error: (e) => { this.busy.set(false); this.toast.error(errorMessage(e)); },
    });
  }

  async toggle(r: RestaurantSummary) {
    const next = r.status === 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    const { ok } = await this.confirm.ask({
      title: next === 'INACTIVE' ? 'Désactiver ce restaurant ?' : 'Réactiver ce restaurant ?',
      message: next === 'INACTIVE' ? `« ${r.name} » ne sera plus visible ni commandable par les clients.` : `« ${r.name} » redeviendra visible selon ses horaires.`,
      confirmLabel: next === 'INACTIVE' ? 'Désactiver' : 'Réactiver', danger: next === 'INACTIVE',
    });
    if (!ok) return;
    this.api.admin.setRestaurantStatus(r.id, next).subscribe({
      next: () => { this.toast.success(next === 'INACTIVE' ? 'Restaurant désactivé.' : 'Restaurant réactivé.'); this.list.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
