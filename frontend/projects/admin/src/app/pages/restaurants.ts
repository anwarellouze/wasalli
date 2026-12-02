import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { FormsModule } from '@angular/forms';
import {
  AdminRestaurantCreate, Api, CatalogDto, ConfirmService, EmptyComponent, IconComponent, InitialProductRequest, LoadingComponent, ModalComponent,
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
          <div class="stack">
            <div>
              <h3>Produits initiaux (facultatif)</h3>
              <p class="hint">Ajoutez les catégories puis les produits : ils seront disponibles à la commande dès la création. Vous pourrez compléter le menu ensuite.</p>
            </div>
            <div class="field">
              <label for="initial-category-name">Catégories initiales</label>
              <div class="row">
                <input id="initial-category-name" class="input" maxlength="80" placeholder="Ex. Plats, Boissons…"
                       [ngModel]="initialCategoryName()" (ngModelChange)="initialCategoryName.set($event)" />
                <button type="button" class="btn secondary" (click)="addInitialCategory()" [disabled]="busy()">
                  <ws-icon name="plus" [size]="16" /> Ajouter catégorie
                </button>
              </div>
              @if (initialCategoryError()) { <span class="error-text">{{ initialCategoryError() }}</span> }
              @if (initialCategories().length > 0) {
                <div class="chips" style="margin-top:8px">
                  @for (category of initialCategories(); track category) {
                    <span class="chip on">{{ category }}
                      <button type="button" class="btn ghost icon" style="width:20px;min-height:20px"
                              (click)="removeInitialCategory(category)" [attr.aria-label]="'Retirer ' + category">
                        <ws-icon name="close" [size]="12" />
                      </button>
                    </span>
                  }
                </div>
              }
            </div>
            <div class="form-grid">
              <div class="field"><label for="initial-product-name">Nom du produit</label>
                <input id="initial-product-name" class="input" maxlength="120" [ngModel]="initialProductName()" (ngModelChange)="initialProductName.set($event)" /></div>
              <div class="field"><label for="initial-product-price">Prix (DT)</label>
                <input id="initial-product-price" class="input" type="number" min="0" step="0.1" [ngModel]="initialProductPrice()" (ngModelChange)="initialProductPrice.set($event)" /></div>
              <div class="field"><label for="initial-product-category">Catégorie</label>
                <select id="initial-product-category" class="select" [ngModel]="initialProductCategory()" (ngModelChange)="initialProductCategory.set($event)">
                  <option value="">Sans catégorie</option>
                  @for (category of initialCategories(); track category) { <option [value]="category">{{ category }}</option> }
                </select></div>
              <div class="field full"><label for="initial-product-description">Description (facultative)</label>
                <input id="initial-product-description" class="input" maxlength="1000" [ngModel]="initialProductDescription()" (ngModelChange)="initialProductDescription.set($event)" /></div>
            </div>
            @if (initialProductError()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ initialProductError() }}</span></div> }
            <div class="row" style="justify-content:flex-end">
              <button type="button" class="btn secondary" (click)="addInitialProduct()" [disabled]="busy()">
                <ws-icon name="plus" [size]="16" /> Ajouter le produit
              </button>
            </div>
            @if (initialProducts().length > 0) {
              <div class="panel">
                <div class="panel-head"><h4>Produits ajoutés</h4><span class="faint">{{ initialProducts().length }}</span></div>
                <div class="panel-body stack">
                  @for (product of initialProducts(); track $index; let i = $index) {
                    <div class="row">
                      <div><div class="cell-main">{{ product.name }}</div>
                        @if (product.categoryName) { <div class="cell-sub">{{ product.categoryName }}</div> }
                        @if (product.description) { <div class="cell-sub">{{ product.description }}</div> }</div>
                      <span class="spacer"></span><span class="num">{{ product.price }} DT</span>
                      <button type="button" class="btn ghost sm" (click)="removeInitialProduct(i)" [attr.aria-label]="'Retirer ' + product.name">
                        <ws-icon name="trash" [size]="16" />
                      </button>
                    </div>
                  }
                </div>
              </div>
            }
          </div>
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
  initialProductName = signal(''); initialProductDescription = signal(''); initialProductPrice = signal<number | null>(null);
  initialProductCategory = signal(''); initialProducts = signal<InitialProductRequest[]>([]); initialProductError = signal<string | null>(null);
  initialCategoryName = signal(''); initialCategories = signal<string[]>([]); initialCategoryError = signal<string | null>(null);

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

  openCreate() {
    this.ownerName.set(''); this.ownerEmail.set(''); this.ownerPassword.set(''); this.ownerError.set(null);
    this.initialProductName.set(''); this.initialProductDescription.set(''); this.initialProductPrice.set(null);
    this.initialProductCategory.set(''); this.initialProducts.set([]); this.initialProductError.set(null);
    this.initialCategoryName.set(''); this.initialCategories.set([]); this.initialCategoryError.set(null); this.creating.set(true);
  }

  addInitialCategory() {
    const name = this.initialCategoryName().trim();
    if (!name || name.length > 80) {
      this.initialCategoryError.set('Indiquez un nom de catégorie (80 caractères maximum).');
      return;
    }
    if (this.initialCategories().some((category) => category.toLowerCase() === name.toLowerCase())) {
      this.initialCategoryError.set('Cette catégorie a déjà été ajoutée.');
      return;
    }
    this.initialCategories.update((categories) => [...categories, name]);
    this.initialProductCategory.set(name);
    this.initialCategoryName.set(''); this.initialCategoryError.set(null);
  }

  removeInitialCategory(name: string) {
    if (this.initialProducts().some((product) => product.categoryName === name)) {
      this.initialCategoryError.set('Cette catégorie est utilisée par un produit.');
      return;
    }
    this.initialCategories.update((categories) => categories.filter((category) => category !== name));
    if (this.initialProductCategory() === name) this.initialProductCategory.set('');
    this.initialCategoryError.set(null);
  }

  addInitialProduct() {
    const name = this.initialProductName().trim();
    const price = this.initialProductPrice();
    if (!name || name.length > 120 || price === null || !Number.isFinite(price) || price < 0) {
      this.initialProductError.set('Indiquez un nom et un prix valide (positif ou nul).');
      return;
    }
    this.initialProducts.update((products) => [...products, {
      name, price, description: this.initialProductDescription().trim() || null,
      categoryName: this.initialProductCategory() || null,
    }]);
    this.initialProductName.set(''); this.initialProductDescription.set(''); this.initialProductPrice.set(null);
    this.initialProductError.set(null);
  }

  removeInitialProduct(index: number) { this.initialProducts.update((products) => products.filter((_, i) => i !== index)); }

  create(f: RestaurantFields) {
    if (!this.ownerName().trim() || !this.ownerEmail().trim() || this.ownerPassword().length < 8) {
      this.ownerError.set('Renseignez le nom, l\'e-mail et un mot de passe de 8 caractères minimum pour le gérant.');
      return;
    }
    this.ownerError.set(null);
    this.busy.set(true);
    const body: AdminRestaurantCreate = {
      ownerEmail: this.ownerEmail().trim(), ownerPassword: this.ownerPassword(), ownerName: this.ownerName().trim(),
      restaurant: f, initialCategories: this.initialCategories(), initialProducts: this.initialProducts(),
    };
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
