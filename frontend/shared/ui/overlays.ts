import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ToastService } from '../core/toast';
import { ConfirmService } from '../core/confirm';
import { IconComponent } from './icon';
import { ModalComponent } from './primitives';

/** Toasts et boîte de confirmation globale : à placer une fois dans le composant racine. */
@Component({
  selector: 'ws-overlays',
  imports: [IconComponent, ModalComponent, FormsModule],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="toasts" aria-live="polite">
      @for (t of toasts.items(); track t.id) {
        <div class="toast" [class]="t.kind">
          <ws-icon [name]="t.kind === 'error' ? 'warning' : t.kind === 'success' ? 'success' : 'info'" />
          <span>{{ t.text }}</span>
          <button type="button" (click)="toasts.dismiss(t.id)" aria-label="Masquer"><ws-icon name="close" [size]="16" /></button>
        </div>
      }
    </div>
    @if (confirm.current(); as c) {
      <ws-modal [title]="c.title" size="sm" (closed)="cancel()">
        <p class="muted">{{ c.message }}</p>
        @if (c.reasonLabel) {
          <div class="field" style="margin-top:16px">
            <label for="confirm-reason">{{ c.reasonLabel }}</label>
            <textarea id="confirm-reason" class="textarea" [ngModel]="reason()" (ngModelChange)="reason.set($event)" maxlength="255"></textarea>
          </div>
        }
        <div footer class="modal-foot">
          <button type="button" class="btn secondary" (click)="cancel()">Annuler</button>
          <button type="button" class="btn" [class.danger]="c.danger" [class.primary]="!c.danger"
                  [disabled]="!!c.reasonLabel && !reason().trim()" (click)="ok()">{{ c.confirmLabel }}</button>
        </div>
      </ws-modal>
    }`,
})
export class OverlaysComponent {
  toasts = inject(ToastService);
  confirm = inject(ConfirmService);
  reason = signal('');
  ok() { this.confirm.close({ ok: true, reason: this.reason().trim() }); this.reason.set(''); }
  cancel() { this.confirm.close({ ok: false }); this.reason.set(''); }
}
