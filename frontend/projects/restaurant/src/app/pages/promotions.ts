import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, ConfirmService, DateTimePipe, EmptyComponent, IconComponent, LoadingComponent, ModalComponent,
  PageHeaderComponent, PromotionDto, PromotionType, ToastService, errorMessage, loadable,
} from '@shared';

interface PromotionDraft {
  code: string;
  description: string;
  type: PromotionType;
  value: number;
  expiresAt: string;
}

@Component({
  selector: 'ws-resto-promotions',
  imports: [PageHeaderComponent, IconComponent, EmptyComponent, LoadingComponent, ModalComponent, FormsModule, DateTimePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Promotions" subtitle="Créez des codes de réduction pour vos clients.">
      <button type="button" class="btn primary" (click)="openDraft()">
        <ws-icon name="plus" [size]="16" /> Créer une promotion
      </button>
    </ws-page-header>
    @if (promotions.loading() && promotions.data().length === 0) { <ws-loading /> }
    @else if (promotions.error()) {
      <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ promotions.error() }}</span></div>
    } @else if (promotions.data().length === 0) {
      <ws-empty icon="tags" title="Aucune promotion" text="Créez un code pour annoncer une réduction à tous les clients." />
    } @else {
      <section class="panel">
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Code</th><th>Réduction</th><th>Expiration</th><th>Statut</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (promotion of promotions.data(); track promotion.id) {
            <tr>
              <td><div class="cell-main">{{ promotion.code }}</div>@if (promotion.description) { <div class="cell-sub">{{ promotion.description }}</div> }</td>
              <td>{{ valueLabel(promotion) }}</td>
              <td>{{ promotion.expiresAt | dateTime }}</td>
              <td><span class="badge" [class]="isExpired(promotion) ? 'warn' : promotion.active ? 'ok' : ''">{{ statusLabel(promotion) }}</span></td>
              <td class="right">
                @if (!isExpired(promotion)) {
                  <button type="button" class="btn secondary sm" [disabled]="busy()" (click)="toggle(promotion)">
                    {{ promotion.active ? 'Désactiver' : 'Réactiver' }}
                  </button>
                }
              </td>
            </tr>
          }</tbody>
        </table></div>
      </section>
    }

    @if (draft(); as d) {
      <ws-modal title="Créer une promotion" size="md" (closed)="draft.set(null)">
        <div class="form-grid">
          <div class="field"><label for="promo-code">Code promotionnel</label>
            <input id="promo-code" class="input" maxlength="32" minlength="3" pattern="[A-Za-z0-9][A-Za-z0-9_-]{2,31}"
              autocomplete="off" [ngModel]="d.code" (ngModelChange)="patch({ code: $event.toUpperCase() })" placeholder="BIENVENUE10" /></div>
          <div class="field"><label for="promo-description">Description (facultative)</label>
            <input id="promo-description" class="input" maxlength="120" [ngModel]="d.description" (ngModelChange)="patch({ description: $event })" placeholder="Offre de bienvenue" /></div>
          <div class="field"><label for="promo-type">Type de réduction</label>
            <select id="promo-type" class="select" [ngModel]="d.type" (ngModelChange)="patch({ type: $event })">
              <option value="PERCENTAGE">Pourcentage</option><option value="FIXED">Montant fixe (DT)</option>
            </select></div>
          <div class="field"><label for="promo-value">{{ d.type === 'PERCENTAGE' ? 'Pourcentage (%)' : 'Montant (DT)' }}</label>
            <input id="promo-value" class="input" type="number" min="0.001" [max]="d.type === 'PERCENTAGE' ? 100 : null" step="0.001"
              [ngModel]="d.value" (ngModelChange)="patch({ value: $event })" /></div>
          <div class="field full"><label for="promo-expiry">Date et heure d'expiration</label>
            <input id="promo-expiry" class="input" type="datetime-local" required [ngModel]="d.expiresAt" (ngModelChange)="patch({ expiresAt: $event })" /></div>
        </div>
        <p class="muted" style="margin:12px 0 0">Le code est activé immédiatement et une notification sera envoyée à tous les clients.</p>
        @if (draftError()) { <div class="alert error" role="alert" style="margin-top:12px"><ws-icon name="warning" /><span>{{ draftError() }}</span></div> }
        <div footer class="modal-foot">
          <button type="button" class="btn secondary" (click)="draft.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="create()">
            @if (busy()) { <span class="spinner"></span> } Créer
          </button>
        </div>
      </ws-modal>
    }`,
})
export class PromotionsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  private confirm = inject(ConfirmService);
  promotions = loadable(() => this.api.resto.promotions(), [] as PromotionDto[]);
  draft = signal<PromotionDraft | null>(null);
  draftError = signal<string | null>(null);
  busy = signal(false);

  openDraft() {
    this.draftError.set(null);
    this.draft.set({
      code: '',
      description: '',
      type: 'PERCENTAGE',
      value: 10,
      expiresAt: this.defaultExpiry(),
    });
  }

  patch(update: Partial<PromotionDraft>) {
    this.draft.update((draft) => draft ? { ...draft, ...update } : draft);
  }

  valueLabel(promotion: PromotionDto) {
    return promotion.type === 'PERCENTAGE'
      ? `${promotion.value}%`
      : `${promotion.value.toFixed(3)} DT`;
  }

  isExpired(promotion: PromotionDto) {
    return new Date(promotion.expiresAt).getTime() <= Date.now();
  }

  statusLabel(promotion: PromotionDto) {
    if (this.isExpired(promotion)) return 'Expirée';
    return promotion.active ? 'Active' : 'Désactivée';
  }

  create() {
    const draft = this.draft();
    if (!draft) return;
    const code = draft.code.trim().toUpperCase();
    const value = Number(draft.value);
    if (!/^[A-Z0-9][A-Z0-9_-]{2,31}$/.test(code)) {
      this.draftError.set('Le code doit contenir 3 à 32 caractères : lettres, chiffres, tirets ou soulignés.');
      return;
    }
    if (!Number.isFinite(value) || value <= 0 || (draft.type === 'PERCENTAGE' && value > 100)) {
      this.draftError.set('Saisissez une valeur positive; le pourcentage ne peut pas dépasser 100.');
      return;
    }
    if (!draft.expiresAt || new Date(draft.expiresAt).getTime() <= Date.now()) {
      this.draftError.set('Choisissez une date d’expiration future.');
      return;
    }

    this.busy.set(true);
    this.draftError.set(null);
    this.api.resto.createPromotion({
      code,
      description: draft.description.trim() || null,
      type: draft.type,
      value,
      expiresAt: draft.expiresAt,
    }).subscribe({
      next: () => {
        this.busy.set(false);
        this.draft.set(null);
        this.toast.success('Promotion créée. Les clients ont été notifiés.');
        this.promotions.reload();
      },
      error: (error) => {
        this.busy.set(false);
        this.draftError.set(errorMessage(error));
      },
    });
  }

  async toggle(promotion: PromotionDto) {
    const active = !promotion.active;
    const { ok } = await this.confirm.ask({
      title: active ? 'Réactiver cette promotion ?' : 'Désactiver cette promotion ?',
      message: active ? 'Le code pourra de nouveau être utilisé jusqu’à son expiration.' : 'Le code ne pourra plus être utilisé par les clients.',
      confirmLabel: active ? 'Réactiver' : 'Désactiver',
    });
    if (!ok) return;
    this.busy.set(true);
    this.api.resto.setPromotionActive(promotion.id, active).subscribe({
      next: () => {
        this.busy.set(false);
        this.toast.success(active ? 'Promotion réactivée.' : 'Promotion désactivée.');
        this.promotions.reload();
      },
      error: (error) => {
        this.busy.set(false);
        this.toast.error(errorMessage(error));
      },
    });
  }

  private defaultExpiry() {
    const expiry = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
    const pad = (value: number) => value.toString().padStart(2, '0');
    return `${expiry.getFullYear()}-${pad(expiry.getMonth() + 1)}-${pad(expiry.getDate())}T${pad(expiry.getHours())}:${pad(expiry.getMinutes())}`;
  }
}
