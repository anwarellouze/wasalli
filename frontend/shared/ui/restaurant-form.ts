import { ChangeDetectionStrategy, Component, OnInit, computed, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { CatalogDto, RestaurantFields } from '../core/models';
import { toggle } from '../core/util';
import { IconComponent } from './icon';

/** Formulaire de profil restaurant, partagé entre l'espace entreprise (création/édition) et l'espace restaurant. */
@Component({
  selector: 'ws-restaurant-form',
  imports: [FormsModule, IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <form class="stack" (ngSubmit)="submit()" novalidate>
      <div class="form-grid">
        <div class="field full">
          <label for="rf-name">Nom du restaurant</label>
          <input id="rf-name" name="name" class="input" [class.invalid]="tried() && !name().trim()" [ngModel]="name()" (ngModelChange)="name.set($event)" maxlength="150" />
          @if (tried() && !name().trim()) { <span class="error-text">Le nom est obligatoire.</span> }
        </div>
        <div class="field full">
          <label for="rf-desc">Description</label>
          <textarea id="rf-desc" name="description" class="textarea" [ngModel]="description()" (ngModelChange)="description.set($event)" maxlength="2000"></textarea>
        </div>
        <div class="field full">
          <label for="rf-address">Adresse</label>
          <input id="rf-address" name="address" class="input" [ngModel]="address()" (ngModelChange)="address.set($event)" />
        </div>
        <div class="field">
          <label for="rf-phone">Téléphone</label>
          <input id="rf-phone" name="phone" class="input" inputmode="tel" [ngModel]="phone()" (ngModelChange)="phone.set($event)" />
        </div>
        <div class="field">
          <label for="rf-image">Image (URL)</label>
          <input id="rf-image" name="imageUrl" class="input" type="url" placeholder="https://…" [ngModel]="imageUrl()" (ngModelChange)="imageUrl.set($event)" />
        </div>
        <div class="field">
          <label for="rf-lat">Latitude</label>
          <input id="rf-lat" name="lat" class="input" type="number" step="any" [class.invalid]="tried() && geoInvalid()" [ngModel]="lat()" (ngModelChange)="lat.set($event)" />
        </div>
        <div class="field">
          <label for="rf-lng">Longitude</label>
          <input id="rf-lng" name="lng" class="input" type="number" step="any" [class.invalid]="tried() && geoInvalid()" [ngModel]="lng()" (ngModelChange)="lng.set($event)" />
          <span class="hint">Sert au calcul des distances et au suivi du livreur.</span>
        </div>
        <div class="field">
          <label for="rf-fee">Frais de livraison (DT)</label>
          <input id="rf-fee" name="fee" class="input" type="number" min="0" step="0.5" [ngModel]="fee()" (ngModelChange)="fee.set($event)" />
        </div>
        <div class="field">
          <label for="rf-prep">Temps de préparation (min)</label>
          <input id="rf-prep" name="prep" class="input" type="number" min="1" max="240" [ngModel]="prep()" (ngModelChange)="prep.set($event)" />
        </div>
      </div>

      <fieldset class="field" style="border:0;padding:0;margin:0">
        <legend class="label">Types de restaurant</legend>
        @if (tried() && types().length === 0) { <span class="error-text">Choisissez au moins un type.</span> }
        @for (g of groups(); track g[0]) {
          <div class="faint" style="font-size:.8rem;margin:8px 0 6px;font-weight:600">{{ g[0] }}</div>
          <div class="chips">
            @for (t of g[1]; track t) {
              <button type="button" class="chip" [class.on]="types().includes(t)" [attr.aria-pressed]="types().includes(t)" (click)="types.set(flip(types(), t))">
                @if (types().includes(t)) { <ws-icon name="check" [size]="14" /> } {{ t }}
              </button>
            }
          </div>
        }
      </fieldset>

      <fieldset class="field" style="border:0;padding:0;margin:0">
        <legend class="label">Cuisines</legend>
        <div class="chips">
          @for (c of catalog()?.cuisines ?? []; track c) {
            <button type="button" class="chip" [class.on]="cuisines().includes(c)" [attr.aria-pressed]="cuisines().includes(c)" (click)="cuisines.set(flip(cuisines(), c))">
              @if (cuisines().includes(c)) { <ws-icon name="check" [size]="14" /> } {{ c }}
            </button>
          }
        </div>
      </fieldset>

      <div class="field">
        <label for="rf-spec">Spécialités</label>
        <div class="chips" style="margin-bottom:6px">
          @for (s of specialties(); track s) {
            <span class="chip on">{{ s }}
              <button type="button" class="btn ghost icon" style="width:20px;min-height:20px" (click)="removeSpecialty(s)" [attr.aria-label]="'Retirer ' + s"><ws-icon name="close" [size]="12" /></button>
            </span>
          }
        </div>
        <div class="row">
          <input id="rf-spec" name="spec" class="input" placeholder="Pizza, Makloub, Ojja…" [ngModel]="specInput()" (ngModelChange)="specInput.set($event)"
                 (keydown.enter)="addSpecialty(); $event.preventDefault()" />
          <button type="button" class="btn secondary" (click)="addSpecialty()" [disabled]="!specInput().trim()"><ws-icon name="plus" [size]="16" /> Ajouter</button>
        </div>
      </div>

      <div class="row" style="justify-content:flex-end">
        <button class="btn primary" type="submit" [disabled]="busy()">
          @if (busy()) { <span class="spinner"></span> } @else { <ws-icon name="save" [size]="16" /> } {{ submitLabel() }}
        </button>
      </div>
    </form>`,
})
export class RestaurantFormComponent implements OnInit {
  initial = input<RestaurantFields | null>(null);
  catalog = input<CatalogDto | null>(null);
  busy = input(false);
  submitLabel = input('Enregistrer');
  submitted = output<RestaurantFields>();

  name = signal(''); description = signal(''); address = signal(''); phone = signal(''); imageUrl = signal('');
  lat = signal<number | null>(null); lng = signal<number | null>(null);
  fee = signal<number | null>(3); prep = signal<number | null>(20);
  types = signal<string[]>([]); cuisines = signal<string[]>([]); specialties = signal<string[]>([]);
  specInput = signal(''); tried = signal(false);

  groups = computed(() => Object.entries(this.catalog()?.restaurantTypes ?? {}));
  geoInvalid = computed(() => (this.lat() === null) !== (this.lng() === null));
  flip = toggle;

  ngOnInit() {
    const i = this.initial();
    if (!i) return;
    this.name.set(i.name); this.description.set(i.description ?? ''); this.address.set(i.address ?? '');
    this.phone.set(i.phone ?? ''); this.imageUrl.set(i.imageUrl ?? '');
    this.lat.set(i.latitude ?? null); this.lng.set(i.longitude ?? null);
    this.fee.set(i.deliveryFee ?? 3); this.prep.set(i.prepMinutes ?? 20);
    this.types.set([...i.types]); this.cuisines.set([...i.cuisines]); this.specialties.set([...i.specialties]);
  }

  addSpecialty() {
    const v = this.specInput().trim();
    if (v && !this.specialties().some((s) => s.toLowerCase() === v.toLowerCase())) this.specialties.update((l) => [...l, v]);
    this.specInput.set('');
  }
  removeSpecialty(s: string) { this.specialties.update((l) => l.filter((x) => x !== s)); }

  submit() {
    this.tried.set(true);
    if (!this.name().trim() || this.types().length === 0 || this.geoInvalid()) return;
    this.submitted.emit({
      name: this.name().trim(), description: this.description().trim() || null, address: this.address().trim() || null,
      phone: this.phone().trim() || null, imageUrl: this.imageUrl().trim() || null, latitude: this.lat(), longitude: this.lng(),
      types: this.types(), cuisines: this.cuisines(), specialties: this.specialties(),
      deliveryFee: this.fee(), prepMinutes: this.prep(),
    });
  }
}
