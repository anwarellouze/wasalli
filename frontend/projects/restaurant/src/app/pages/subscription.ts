import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import {
  Api, DateOnlyPipe, DtPipe, EmptyComponent, IconComponent, LoadingComponent, PageHeaderComponent, SUBSCRIPTION_STATUS_LABEL, SubscriptionDto, loadable,
} from '@shared';

@Component({
  selector: 'ws-resto-subscription',
  imports: [PageHeaderComponent, IconComponent, EmptyComponent, LoadingComponent, DtPipe, DateOnlyPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Abonnement" subtitle="Votre abonnement annuel vous permet de recevoir des commandes sur Wasalli." />
    @if (subs.loading()) { <ws-loading /> }
    @else if (subs.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ subs.error() }}</span></div> }
    @else {
      @if (current(); as c) {
        <section class="panel" style="margin-bottom:24px"><div class="panel-body row wrap" style="gap:24px">
          <div class="stat-icon ok" style="width:56px;height:56px"><ws-icon name="verified" [size]="28" /></div>
          <div><div class="muted">Abonnement actif</div><h2 style="font-size:1.6rem">{{ c.plan }}</h2></div>
          <span class="spacer"></span>
          <dl class="kv" style="grid-template-columns:auto auto;gap:6px 24px">
            <dt>Début</dt><dd>{{ c.startDate | dateOnly }}</dd><dt>Fin</dt><dd>{{ c.endDate | dateOnly }}</dd><dt>Prix</dt><dd>{{ c.price | dt }}</dd>
          </dl>
        </div></section>
      } @else {
        <div class="alert warn" role="alert" style="margin-bottom:24px"><ws-icon name="warning" />
          <span><strong>Aucun abonnement actif.</strong> Vos clients ne peuvent pas passer commande. Contactez l'équipe Wasalli pour souscrire ou renouveler votre abonnement.</span></div>
      }
      <section class="panel">
        <div class="panel-head"><h2>Historique</h2></div>
        @if (subs.data().length === 0) { <ws-empty icon="receipt" title="Aucun abonnement" text="Votre historique d'abonnements apparaîtra ici." /> }
        @else { <div class="table-wrap"><table class="table">
          <thead><tr><th>Formule</th><th>Début</th><th>Fin</th><th class="right">Prix</th><th>Statut</th></tr></thead>
          <tbody>@for (s of subs.data(); track s.id) {
            <tr><td class="cell-main">{{ s.plan }}</td><td>{{ s.startDate | dateOnly }}</td><td>{{ s.endDate | dateOnly }}</td><td class="right num">{{ s.price | dt }}</td>
              <td><span class="badge" [class]="s.status === 'ACTIVE' ? 'ok' : s.status === 'PENDING' ? 'warn' : s.status === 'EXPIRED' ? 'danger' : ''">{{ labels[s.status] }}</span></td></tr>
          }</tbody></table></div> }
      </section>
    }`,
})
export class SubscriptionPage {
  private api = inject(Api);
  subs = loadable(() => this.api.resto.subscriptions(), [] as SubscriptionDto[]);
  labels = SUBSCRIPTION_STATUS_LABEL;
  current = computed(() => {
    const today = new Date().toISOString().slice(0, 10);
    return this.subs.data().find((s) => s.status === 'ACTIVE' && s.startDate <= today && s.endDate >= today) ?? null;
  });
}
