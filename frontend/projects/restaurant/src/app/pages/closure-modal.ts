import { ChangeDetectionStrategy, Component, inject, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Api, CLOSURE_REASON_LABEL, ClosureReason, IconComponent, ModalComponent, ToastService, errorMessage } from '@shared';

const local = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}T${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;

/** Déclaration d'une fermeture exceptionnelle : immédiate ou programmée (cahier des charges §9). */
@Component({
  selector: 'ws-closure-modal',
  imports: [ModalComponent, FormsModule, IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-modal title="Déclarer une fermeture" size="md" (closed)="closed.emit()">
      <div class="stack">
        <div class="seg" role="group" aria-label="Type de fermeture">
          <button type="button" [class.on]="mode() === 'now'" (click)="mode.set('now')">Fermer maintenant</button>
          <button type="button" [class.on]="mode() === 'scheduled'" (click)="mode.set('scheduled')">Programmer</button>
        </div>
        <div class="form-grid">
          @if (mode() === 'scheduled') {
            <div class="field"><label for="c-start">Début</label><input id="c-start" class="input" type="datetime-local" [ngModel]="start()" (ngModelChange)="start.set($event)" /></div>
          }
          <div class="field" [class.full]="mode() === 'now'"><label for="c-end">{{ mode() === 'now' ? 'Réouverture prévue' : 'Fin' }}</label>
            <input id="c-end" class="input" type="datetime-local" [ngModel]="end()" (ngModelChange)="end.set($event)" /></div>
          <div class="field full"><label for="c-reason">Motif</label>
            <select id="c-reason" class="select" [ngModel]="reason()" (ngModelChange)="reason.set($event)">
              @for (k of reasonKeys; track k) { <option [value]="k">{{ reasons[k] }}</option> }
            </select></div>
          <div class="field full"><label for="c-desc">Description (facultatif)</label>
            <textarea id="c-desc" class="textarea" maxlength="1000" [ngModel]="description()" (ngModelChange)="description.set($event)"></textarea></div>
        </div>
        @if (mode() === 'now') {
          <div class="alert warn"><ws-icon name="warning" /><span>Les clients ne pourront plus commander. Les commandes déjà acceptées continuent normalement ; les commandes en attente doivent d'abord être acceptées ou refusées.</span></div>
        }
        @if (error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ error() }}</span></div> }
      </div>
      <div footer class="modal-foot">
        <button type="button" class="btn secondary" (click)="closed.emit()">Annuler</button>
        <button type="button" class="btn danger" [disabled]="busy()" (click)="submit()">@if (busy()) { <span class="spinner"></span> } <ws-icon name="door-closed" [size]="16" /> Déclarer la fermeture</button>
      </div>
    </ws-modal>`,
})
export class ClosureModalComponent {
  private api = inject(Api);
  private toast = inject(ToastService);
  closed = output<void>();
  saved = output<void>();

  reasons = CLOSURE_REASON_LABEL; reasonKeys = Object.keys(CLOSURE_REASON_LABEL) as ClosureReason[];
  mode = signal<'now' | 'scheduled'>('now');
  start = signal(local(new Date(Date.now() + 3600_000)));
  end = signal(local(new Date(Date.now() + 2 * 3600_000)));
  reason = signal<ClosureReason>('PAUSE'); description = signal('');
  busy = signal(false); error = signal<string | null>(null);

  submit() {
    if (!this.end()) { this.error.set('Indiquez la date et l\'heure de fin.'); return; }
    if (this.mode() === 'scheduled' && !this.start()) { this.error.set('Indiquez la date et l\'heure de début.'); return; }
    const from = this.mode() === 'scheduled' ? this.start() : local(new Date());
    if (this.end() <= from) { this.error.set('La fin doit être postérieure au début.'); return; }
    this.error.set(null); this.busy.set(true);
    this.api.resto.declareClosure({
      startDatetime: this.mode() === 'scheduled' ? this.start() : null, endDatetime: this.end(), reason: this.reason(),
      description: this.description().trim() || undefined,
    }).subscribe({
      next: () => { this.busy.set(false); this.toast.success(this.mode() === 'now' ? 'Restaurant fermé. Les clients en sont informés.' : 'Fermeture programmée.'); this.saved.emit(); this.closed.emit(); },
      error: (e) => { this.busy.set(false); this.error.set(errorMessage(e)); },
    });
  }
}
