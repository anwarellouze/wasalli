import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import {
  Api, DtPipe, EmptyComponent, IconComponent, LoadingComponent, ModalComponent, PageHeaderComponent, REWARD_TYPE_LABEL, RewardDto, RewardRequest,
  RewardType, ToastService, errorMessage, loadable,
} from '@shared';

interface RewardForm { id: number | null; name: string; pointsCost: number | null; type: RewardType; value: number | null; active: boolean; }

@Component({
  selector: 'ws-admin-rewards',
  imports: [PageHeaderComponent, FormsModule, IconComponent, EmptyComponent, LoadingComponent, ModalComponent, DtPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Récompenses de fidélité" subtitle="1 DT dépensé = 1 point. Les clients échangent leurs points contre ces récompenses.">
      <button type="button" class="btn primary" (click)="open(null)"><ws-icon name="plus" [size]="16" /> Nouvelle récompense</button>
    </ws-page-header>
    <section class="panel">
      @if (rewards.loading()) { <div class="panel-body"><ws-loading /></div> }
      @else if (rewards.error()) { <div class="panel-body"><div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ rewards.error() }}</span></div></div> }
      @else if (rewards.data().length === 0) { <ws-empty icon="gift" title="Aucune récompense" text="Créez des paliers pour encourager vos clients fidèles." /> }
      @else {
        <div class="table-wrap"><table class="table">
          <thead><tr><th>Récompense</th><th>Type</th><th class="right">Coût</th><th class="right">Valeur</th><th>Statut</th><th class="right">Actions</th></tr></thead>
          <tbody>@for (r of rewards.data(); track r.id) {
            <tr><td class="cell-main">{{ r.name }}</td><td>{{ types[r.type] }}</td>
              <td class="right num">{{ r.pointsCost }} pts</td>
              <td class="right num">{{ r.type === 'FREE_DELIVERY' ? 'Frais offerts' : (r.value | dt) }}</td>
              <td><span class="badge" [class]="r.active ? 'ok' : ''">{{ r.active ? 'Active' : 'Désactivée' }}</span></td>
              <td><div class="actions"><button type="button" class="btn ghost icon" (click)="open(r)" aria-label="Modifier" title="Modifier"><ws-icon name="edit" /></button></div></td></tr>
          }</tbody></table></div>
      }
    </section>

    @if (form(); as f) {
      <ws-modal [title]="f.id ? 'Modifier la récompense' : 'Nouvelle récompense'" size="md" (closed)="form.set(null)">
        <div class="form-grid">
          <div class="field full"><label for="r-name">Nom</label><input id="r-name" class="input" [ngModel]="f.name" (ngModelChange)="patch({ name: $event })" placeholder="Réduction 5 DT" /></div>
          <div class="field"><label for="r-type">Type</label>
            <select id="r-type" class="select" [ngModel]="f.type" (ngModelChange)="patch({ type: $event })">
              @for (t of typeKeys; track t) { <option [value]="t">{{ types[t] }}</option> }
            </select></div>
          <div class="field"><label for="r-cost">Coût en points</label><input id="r-cost" class="input" type="number" min="1" [ngModel]="f.pointsCost" (ngModelChange)="patch({ pointsCost: $event })" /></div>
          @if (f.type !== 'FREE_DELIVERY') {
            <div class="field full"><label for="r-val">Valeur (DT)</label><input id="r-val" class="input" type="number" min="0" step="0.5" [ngModel]="f.value" (ngModelChange)="patch({ value: $event })" />
              <span class="hint">Montant déduit de la commande, plafonné au sous-total.</span></div>
          }
          <label class="row full" style="cursor:pointer"><span class="switch"><input type="checkbox" [ngModel]="f.active" (ngModelChange)="patch({ active: $event })" /><span></span></span> Récompense disponible pour les clients</label>
        </div>
        @if (formError()) { <div class="alert error" role="alert" style="margin-top:14px"><ws-icon name="warning" /><span>{{ formError() }}</span></div> }
        <div footer class="modal-foot">
          <button type="button" class="btn secondary" (click)="form.set(null)">Annuler</button>
          <button type="button" class="btn primary" [disabled]="busy()" (click)="save()">@if (busy()) { <span class="spinner"></span> } Enregistrer</button>
        </div>
      </ws-modal>
    }`,
})
export class RewardsPage {
  private api = inject(Api);
  private toast = inject(ToastService);
  rewards = loadable(() => this.api.admin.rewards(), [] as RewardDto[]);
  types = REWARD_TYPE_LABEL; typeKeys = Object.keys(REWARD_TYPE_LABEL) as RewardType[];
  form = signal<RewardForm | null>(null); busy = signal(false); formError = signal<string | null>(null);

  open(r: RewardDto | null) {
    this.formError.set(null);
    this.form.set({ id: r?.id ?? null, name: r?.name ?? '', pointsCost: r?.pointsCost ?? 100, type: r?.type ?? 'DISCOUNT', value: r?.value ?? 5, active: r?.active ?? true });
  }
  patch(p: Partial<RewardForm>) { this.form.update((f) => (f ? { ...f, ...p } : f)); }

  save() {
    const f = this.form();
    if (!f) return;
    if (!f.name.trim() || !f.pointsCost || f.pointsCost < 1) { this.formError.set('Renseignez un nom et un coût en points valide.'); return; }
    if (f.type !== 'FREE_DELIVERY' && (!f.value || f.value <= 0)) { this.formError.set('Une réduction ou un bon doit avoir une valeur positive.'); return; }
    const body: RewardRequest = { name: f.name.trim(), pointsCost: f.pointsCost, type: f.type, value: f.type === 'FREE_DELIVERY' ? 0 : (f.value ?? 0), active: f.active };
    this.busy.set(true);
    const req = f.id ? this.api.admin.updateReward(f.id, body) : this.api.admin.createReward(body);
    req.subscribe({
      next: () => { this.busy.set(false); this.form.set(null); this.toast.success('Récompense enregistrée.'); this.rewards.reload(); },
      error: (e) => { this.busy.set(false); this.formError.set(errorMessage(e)); },
    });
  }
}
