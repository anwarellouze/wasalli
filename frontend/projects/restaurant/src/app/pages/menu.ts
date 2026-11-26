import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, CategoryDto, ConfirmService, DtPipe, EmptyComponent, IconComponent, LoadingComponent, MenuDto, ModalComponent, OptionGroupRequest,
  PageHeaderComponent, ProductDto, ToastService, errorMessage, loadable, matches,
} from '@shared';

interface OptDraft { name: string; multiple: boolean; required: boolean; values: { name: string; extraPrice: number }[]; }
interface ProductDraft { id: number | null; categoryId: number | null; name: string; description: string; price: number | null; imageUrl: string; available: boolean; options: OptDraft[]; }

@Component({
  selector: 'ws-resto-menu',
  imports: [PageHeaderComponent, IconComponent, FormsModule, DtPipe, EmptyComponent, LoadingComponent, ModalComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Menu" subtitle="Gérez vos catégories, vos produits, leurs options et leur disponibilité.">
      <button type="button" class="btn secondary" (click)="catDraft.set({ id: null, name: '' })"><ws-icon name="layers" [size]="16" /> Nouvelle catégorie</button>
      <button type="button" class="btn primary" (click)="newProduct()"><ws-icon name="plus" [size]="16" /> Nouveau produit</button>
    </ws-page-header>

    @if (menu.loading() && menu.data().products.length === 0 && menu.data().categories.length === 0) { <ws-loading /> }
    @else if (menu.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ menu.error() }}</span></div> }
    @else if (menu.data().products.length === 0 && menu.data().categories.length === 0) {
      <ws-empty icon="menu_book" title="Votre menu est vide" text="Commencez par créer une catégorie (Entrées, Plats, Desserts…) puis ajoutez vos produits." />
    } @else {
      <div class="toolbar">
        <div class="search"><ws-icon name="search" [size]="16" /><input class="input" type="search" placeholder="Rechercher un produit" [ngModel]="q()" (ngModelChange)="q.set($event)" aria-label="Rechercher un produit" /></div>
      </div>
      @for (g of groups(); track g.id) {
        <section class="panel" style="margin-bottom:16px">
          <div class="panel-head"><h3>{{ g.name }}</h3><span class="faint">{{ g.items.length }} produit(s)</span><span class="spacer"></span>
            @if (g.cat) {
              <button type="button" class="btn ghost sm" (click)="catDraft.set({ id: g.cat.id, name: g.cat.name })" [attr.aria-label]="'Renommer ' + g.name"><ws-icon name="edit" [size]="16" /></button>
              <button type="button" class="btn ghost sm" (click)="removeCategory(g.cat)" [attr.aria-label]="'Supprimer ' + g.name"><ws-icon name="trash" [size]="16" /></button>
            }
          </div>
          @if (g.items.length === 0) { <div class="panel-body muted">Aucun produit dans cette catégorie.</div> }
          @else {
            <div class="table-wrap"><table class="table"><tbody>
              @for (p of g.items; track p.id) {
                <tr [style.opacity]="p.available ? 1 : 0.6">
                  <td><div class="cell-main">{{ p.name }}</div>
                    @if (p.description) { <div class="cell-sub">{{ p.description }}</div> }
                    @if (p.options.length) { <div class="cell-sub">{{ p.options.length }} groupe(s) d'options</div> }</td>
                  <td class="right num">{{ p.price | dt }}</td>
                  <td class="right"><div class="row" style="justify-content:flex-end;gap:8px">
                    <span class="muted" style="font-size:.82rem">{{ p.available ? 'Disponible' : 'Épuisé' }}</span>
                    <span class="switch"><input type="checkbox" [checked]="p.available" (change)="setAvailable(p, $any($event.target).checked)" [attr.aria-label]="'Disponibilité de ' + p.name" /><span></span></span></div></td>
                  <td class="right"><div class="actions">
                    <button type="button" class="btn ghost sm" (click)="editProduct(p)" [attr.aria-label]="'Modifier ' + p.name"><ws-icon name="edit" [size]="16" /></button>
                    <button type="button" class="btn ghost sm" (click)="removeProduct(p)" [attr.aria-label]="'Supprimer ' + p.name"><ws-icon name="trash" [size]="16" /></button></div></td>
                </tr>
              }</tbody></table></div>
          }
        </section>
      } @empty { <ws-empty icon="search" title="Aucun résultat" text="Aucun produit ne correspond à votre recherche." /> }
    }

    @if (catDraft(); as c) {
      <ws-modal [title]="c.id ? 'Renommer la catégorie' : 'Nouvelle catégorie'" size="sm" (closed)="catDraft.set(null)">
        <div class="field"><label for="cat-name">Nom</label>
          <input id="cat-name" class="input" maxlength="80" [ngModel]="c.name" (ngModelChange)="catDraft.set({ id: c.id, name: $event })" (keydown.enter)="saveCategory()" /></div>
        @if (catError()) { <div class="alert error" role="alert" style="margin-top:12px"><ws-icon name="warning" /><span>{{ catError() }}</span></div> }
        <div footer class="modal-foot"><button type="button" class="btn secondary" (click)="catDraft.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="saveCategory()">Enregistrer</button></div>
      </ws-modal>
    }

    @if (draft(); as d) {
      <ws-modal [title]="d.id ? 'Modifier le produit' : 'Nouveau produit'" size="lg" (closed)="draft.set(null)">
        <div class="form-grid">
          <div class="field"><label for="p-name">Nom</label><input id="p-name" class="input" maxlength="120" [ngModel]="d.name" (ngModelChange)="patch({ name: $event })" /></div>
          <div class="field"><label for="p-price">Prix (DT)</label><input id="p-price" class="input" type="number" min="0" step="0.1" [ngModel]="d.price" (ngModelChange)="patch({ price: $event })" /></div>
          <div class="field"><label for="p-cat">Catégorie</label>
            <select id="p-cat" class="select" [ngModel]="d.categoryId" (ngModelChange)="patch({ categoryId: $event })">
              <option [ngValue]="null">Sans catégorie</option>
              @for (c of menu.data().categories; track c.id) { <option [ngValue]="c.id">{{ c.name }}</option> }
            </select></div>
          <div class="field"><label for="p-img">Image (URL, facultatif)</label><input id="p-img" class="input" type="url" placeholder="https://…" [ngModel]="d.imageUrl" (ngModelChange)="patch({ imageUrl: $event })" /></div>
          <div class="field full"><label for="p-desc">Description</label><textarea id="p-desc" class="textarea" maxlength="500" [ngModel]="d.description" (ngModelChange)="patch({ description: $event })"></textarea></div>
          <div class="field full"><div class="row"><span class="switch"><input id="p-av" type="checkbox" [checked]="d.available" (change)="patch({ available: $any($event.target).checked })" /><span></span></span><label for="p-av">Produit disponible à la commande</label></div></div>
        </div>

        <div class="row" style="margin:24px 0 8px"><h3 style="margin:0">Options</h3><span class="spacer"></span>
          <button type="button" class="btn secondary sm" (click)="addGroup()"><ws-icon name="plus" [size]="14" /> Groupe d'options</button></div>
        <p class="muted" style="margin:0 0 12px;font-size:.88rem">Ex. « Taille » (obligatoire, un seul choix) ou « Suppléments » (plusieurs choix, avec supplément de prix).</p>
        @for (g of d.options; track $index; let gi = $index) {
          <div class="panel" style="margin-bottom:12px"><div class="panel-body stack">
            <div class="row wrap">
              <input class="input" style="flex:1;min-width:160px" placeholder="Nom du groupe" maxlength="80" [ngModel]="g.name" (ngModelChange)="patchGroup(gi, { name: $event })" [attr.aria-label]="'Nom du groupe ' + (gi + 1)" />
              <label class="row" style="gap:6px"><input type="checkbox" [checked]="g.required" (change)="patchGroup(gi, { required: $any($event.target).checked })" /> Obligatoire</label>
              <label class="row" style="gap:6px"><input type="checkbox" [checked]="g.multiple" (change)="patchGroup(gi, { multiple: $any($event.target).checked })" /> Choix multiple</label>
              <button type="button" class="btn ghost sm" (click)="removeGroup(gi)" aria-label="Supprimer le groupe"><ws-icon name="trash" [size]="16" /></button>
            </div>
            @for (v of g.values; track $index; let vi = $index) {
              <div class="row">
                <input class="input" style="flex:1" placeholder="Choix (ex. Grande)" maxlength="80" [ngModel]="v.name" (ngModelChange)="patchValue(gi, vi, { name: $event })" [attr.aria-label]="'Choix ' + (vi + 1)" />
                <input class="input" style="width:110px" type="number" min="0" step="0.1" placeholder="+ DT" [ngModel]="v.extraPrice" (ngModelChange)="patchValue(gi, vi, { extraPrice: $event })" aria-label="Supplément de prix" />
                <button type="button" class="btn ghost sm" (click)="removeValue(gi, vi)" aria-label="Supprimer le choix"><ws-icon name="close" [size]="16" /></button>
              </div>
            }
            <div><button type="button" class="btn ghost sm" (click)="addValue(gi)"><ws-icon name="plus" [size]="14" /> Ajouter un choix</button></div>
          </div></div>
        }
        @if (prodError()) { <div class="alert error" role="alert" style="margin-top:12px"><ws-icon name="warning" /><span>{{ prodError() }}</span></div> }
        <div footer class="modal-foot"><button type="button" class="btn secondary" (click)="draft.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="saveProduct()">@if (busy()) { <span class="spinner"></span> } Enregistrer</button></div>
      </ws-modal>
    }`,
})
export class MenuPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  menu = loadable(() => this.api.resto.menu(), { categories: [], products: [] } as MenuDto);
  q = signal('');
  busy = signal(false);
  catDraft = signal<{ id: number | null; name: string } | null>(null);
  catError = signal<string | null>(null);
  draft = signal<ProductDraft | null>(null);
  prodError = signal<string | null>(null);

  groups = computed(() => {
    const m = this.menu.data(); const q = this.q();
    const cats = [...m.categories].sort((a, b) => a.sortOrder - b.sortOrder || a.name.localeCompare(b.name));
    const filter = (list: ProductDto[]) => list.filter((p) => matches(q, p.name, p.description));
    const out = cats.map((c) => ({ id: c.id, name: c.name, cat: c as CategoryDto | null, items: filter(m.products.filter((p) => p.categoryId === c.id)) }));
    const loose = filter(m.products.filter((p) => p.categoryId === null || !cats.some((c) => c.id === p.categoryId)));
    if (loose.length) out.push({ id: -1, name: 'Sans catégorie', cat: null, items: loose });
    return q ? out.filter((g) => g.items.length > 0) : out;
  });

  // ----- catégories
  saveCategory() {
    const c = this.catDraft(); if (!c) return;
    const name = c.name.trim();
    if (!name) { this.catError.set('Le nom est obligatoire.'); return; }
    this.busy.set(true); this.catError.set(null);
    const req = { name };
    const call = c.id ? this.api.resto.updateCategory(c.id, req) : this.api.resto.createCategory(req);
    call.subscribe({
      next: () => { this.busy.set(false); this.catDraft.set(null); this.toast.success('Catégorie enregistrée.'); this.menu.reload(); },
      error: (e) => { this.busy.set(false); this.catError.set(errorMessage(e)); },
    });
  }
  async removeCategory(c: CategoryDto) {
    const { ok } = await this.confirm.ask({ title: `Supprimer « ${c.name} » ?`, message: 'Les produits de cette catégorie seront conservés dans « Sans catégorie ».', confirmLabel: 'Supprimer', danger: true });
    if (!ok) return;
    this.api.resto.deleteCategory(c.id).subscribe({
      next: () => { this.toast.success('Catégorie supprimée.'); this.menu.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }

  // ----- produits
  newProduct() {
    this.prodError.set(null);
    this.draft.set({ id: null, categoryId: this.menu.data().categories[0]?.id ?? null, name: '', description: '', price: null, imageUrl: '', available: true, options: [] });
  }
  editProduct(p: ProductDto) {
    this.prodError.set(null);
    this.draft.set({
      id: p.id, categoryId: p.categoryId, name: p.name, description: p.description ?? '', price: p.price, imageUrl: p.imageUrl ?? '', available: p.available,
      options: p.options.map((o) => ({ name: o.name, multiple: o.multiple, required: o.required, values: o.values.map((v) => ({ name: v.name, extraPrice: v.extraPrice })) })),
    });
  }
  patch(p: Partial<ProductDraft>) { this.draft.update((d) => (d ? { ...d, ...p } : d)); }
  private mapGroups(fn: (o: OptDraft[]) => OptDraft[]) { this.draft.update((d) => (d ? { ...d, options: fn(d.options.map((o) => ({ ...o, values: o.values.map((v) => ({ ...v })) }))) } : d)); }
  addGroup() { this.mapGroups((o) => [...o, { name: '', multiple: false, required: false, values: [{ name: '', extraPrice: 0 }] }]); }
  removeGroup(i: number) { this.mapGroups((o) => o.filter((_, k) => k !== i)); }
  patchGroup(i: number, p: Partial<OptDraft>) { this.mapGroups((o) => { Object.assign(o[i], p); return o; }); }
  addValue(i: number) { this.mapGroups((o) => { o[i].values.push({ name: '', extraPrice: 0 }); return o; }); }
  removeValue(i: number, j: number) { this.mapGroups((o) => { o[i].values.splice(j, 1); return o; }); }
  patchValue(i: number, j: number, p: Partial<{ name: string; extraPrice: number }>) { this.mapGroups((o) => { Object.assign(o[i].values[j], p); return o; }); }

  saveProduct() {
    const d = this.draft(); if (!d) return;
    const name = d.name.trim();
    if (!name) { this.prodError.set('Le nom du produit est obligatoire.'); return; }
    if (d.price === null || d.price === undefined || Number.isNaN(Number(d.price)) || Number(d.price) < 0) { this.prodError.set('Indiquez un prix valide.'); return; }
    const options: OptionGroupRequest[] = [];
    for (const g of d.options) {
      const values = g.values.filter((v) => v.name.trim()).map((v) => ({ name: v.name.trim(), extraPrice: Number(v.extraPrice) || 0 }));
      if (!g.name.trim() && values.length === 0) continue;
      if (!g.name.trim()) { this.prodError.set('Chaque groupe d\'options doit avoir un nom.'); return; }
      if (values.length === 0) { this.prodError.set(`Le groupe « ${g.name} » doit contenir au moins un choix.`); return; }
      options.push({ name: g.name.trim(), multiple: g.multiple, required: g.required, values });
    }
    this.busy.set(true); this.prodError.set(null);
    const req = { categoryId: d.categoryId, name, description: d.description.trim() || null, price: Number(d.price), imageUrl: d.imageUrl.trim() || null, available: d.available, options };
    const call = d.id ? this.api.resto.updateProduct(d.id, req) : this.api.resto.createProduct(req);
    call.subscribe({
      next: () => { this.busy.set(false); this.draft.set(null); this.toast.success('Produit enregistré.'); this.menu.reload(); },
      error: (e) => { this.busy.set(false); this.prodError.set(errorMessage(e)); },
    });
  }
  setAvailable(p: ProductDto, available: boolean) {
    this.api.resto.setProductAvailability(p.id, available).subscribe({
      next: () => { this.toast.success(available ? `« ${p.name} » est de nouveau disponible.` : `« ${p.name} » est marqué épuisé.`); this.menu.reload(); },
      error: (e) => { this.toast.error(errorMessage(e)); this.menu.reload(); },
    });
  }
  async removeProduct(p: ProductDto) {
    const { ok } = await this.confirm.ask({ title: `Supprimer « ${p.name} » ?`, message: 'Ce produit ne sera plus proposé. Les commandes passées ne sont pas affectées.', confirmLabel: 'Supprimer', danger: true });
    if (!ok) return;
    this.api.resto.deleteProduct(p.id).subscribe({
      next: () => { this.toast.success('Produit supprimé.'); this.menu.reload(); },
      error: (e) => this.toast.error(errorMessage(e)),
    });
  }
}
