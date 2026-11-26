import { ChangeDetectionStrategy, Component, effect, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Api, DAYS, DayName, IconComponent, LoadingComponent, OpeningHourDto, PageHeaderComponent, ToastService, errorMessage, hhmm, loadable } from '@shared';

interface Slot { open: string; close: string; }

@Component({
  selector: 'ws-resto-hours',
  imports: [PageHeaderComponent, FormsModule, IconComponent, LoadingComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Horaires d'ouverture" subtitle="Vos clients ne peuvent commander que pendant ces créneaux (sauf fermeture exceptionnelle).">
      <button type="button" class="btn primary" [disabled]="saving() || !dirty()" (click)="save()">
        @if (saving()) { <span class="spinner"></span> } <ws-icon name="save" [size]="16" /> Enregistrer
      </button>
    </ws-page-header>
    @if (hours.loading() && !loaded()) { <ws-loading /> }
    @else {
      @if (hours.error()) { <div class="alert error" role="alert" style="margin-bottom:16px"><ws-icon name="warning" /><span>{{ hours.error() }}</span></div> }
      @if (error()) { <div class="alert error" role="alert" style="margin-bottom:16px"><ws-icon name="warning" /><span>{{ error() }}</span></div> }
      <section class="panel"><div class="panel-body">
        @for (d of days; track d.key) {
          <div class="hours-row">
            <strong>{{ d.label }}</strong>
            <div class="row" style="gap:10px"><span class="switch"><input type="checkbox" [checked]="slots()[d.key].length > 0" (change)="toggleDay(d.key, $any($event.target).checked)" [attr.aria-label]="'Ouvert le ' + d.label" /><span></span></span>
              <span class="muted">{{ slots()[d.key].length ? 'Ouvert' : 'Fermé' }}</span></div>
            <div>
              @for (s of slots()[d.key]; track $index; let i = $index) {
                <div class="hours-slot">
                  <input class="input" type="time" [ngModel]="s.open" (ngModelChange)="edit(d.key, i, 'open', $event)" [attr.aria-label]="'Ouverture ' + d.label" />
                  <span class="muted">à</span>
                  <input class="input" type="time" [ngModel]="s.close" (ngModelChange)="edit(d.key, i, 'close', $event)" [attr.aria-label]="'Fermeture ' + d.label" />
                  <button type="button" class="btn ghost sm" (click)="removeSlot(d.key, i)" aria-label="Supprimer le créneau"><ws-icon name="trash" [size]="16" /></button>
                </div>
              }
              @if (slots()[d.key].length > 0) { <button type="button" class="btn ghost sm" (click)="addSlot(d.key)"><ws-icon name="plus" [size]="14" /> Ajouter un créneau</button> }
              @else { <span class="muted">Aucune commande possible ce jour-là.</span> }
            </div>
          </div>
        }
      </div>
      <div class="panel-body" style="border-top:1px solid var(--line)">
        <div class="row wrap"><span class="muted">Raccourci :</span>
          <button type="button" class="btn secondary sm" (click)="applyToAll()">Copier le lundi sur toute la semaine</button></div>
      </div></section>
    }`,
})
export class HoursPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  days = DAYS;
  hours = loadable(() => this.api.resto.hours(), [] as OpeningHourDto[]);
  slots = signal<Record<DayName, Slot[]>>(this.empty());
  loaded = signal(false);
  dirty = signal(false);
  saving = signal(false);
  error = signal<string | null>(null);

  constructor() {
    effect(() => {
      if (this.hours.loading()) return;
      const data = this.hours.data();
      const out = this.empty();
      for (const h of data) out[h.day].push({ open: hhmm(h.open), close: hhmm(h.close) });
      for (const k of Object.keys(out) as DayName[]) out[k].sort((a, b) => a.open.localeCompare(b.open));
      this.slots.set(out); this.loaded.set(true); this.dirty.set(false);
    });
  }

  private empty(): Record<DayName, Slot[]> {
    return { MONDAY: [], TUESDAY: [], WEDNESDAY: [], THURSDAY: [], FRIDAY: [], SATURDAY: [], SUNDAY: [] };
  }
  private update(fn: (s: Record<DayName, Slot[]>) => void) {
    const copy = Object.fromEntries(Object.entries(this.slots()).map(([k, v]) => [k, v.map((x) => ({ ...x }))])) as Record<DayName, Slot[]>;
    fn(copy); this.slots.set(copy); this.dirty.set(true); this.error.set(null);
  }
  toggleDay(d: DayName, on: boolean) { this.update((s) => { s[d] = on ? [{ open: '11:00', close: '23:00' }] : []; }); }
  addSlot(d: DayName) { this.update((s) => { const last = s[d][s[d].length - 1]; s[d].push({ open: last ? last.close : '18:00', close: '23:00' }); }); }
  removeSlot(d: DayName, i: number) { this.update((s) => s[d].splice(i, 1)); }
  edit(d: DayName, i: number, f: 'open' | 'close', v: string) { this.update((s) => { s[d][i][f] = v; }); }
  applyToAll() {
    this.update((s) => { for (const d of this.days) if (d.key !== 'MONDAY') s[d.key] = s.MONDAY.map((x) => ({ ...x })); });
  }

  save() {
    const payload: OpeningHourDto[] = [];
    for (const d of this.days) {
      const list = this.slots()[d.key];
      for (const s of list) {
        if (!s.open || !s.close) { this.error.set(`${d.label} : renseignez l'heure d'ouverture et de fermeture.`); return; }
        if (s.open === s.close) { this.error.set(`${d.label} : l'ouverture et la fermeture doivent être différentes.`); return; }
        payload.push({ day: d.key, open: s.open, close: s.close });
      }
      const sorted = [...list].filter((s) => s.open < s.close).sort((a, b) => a.open.localeCompare(b.open));
      for (let i = 1; i < sorted.length; i++) {
        if (sorted[i].open < sorted[i - 1].close) { this.error.set(`${d.label} : des créneaux se chevauchent.`); return; }
      }
    }
    this.saving.set(true);
    this.api.resto.setHours(payload).subscribe({
      next: () => { this.saving.set(false); this.dirty.set(false); this.toast.success('Horaires enregistrés.'); },
      error: (e) => { this.saving.set(false); this.error.set(errorMessage(e)); },
    });
  }
}
