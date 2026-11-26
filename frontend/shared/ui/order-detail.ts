import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OrderDto, TrackingDto } from '../core/models';
import { DtPipe, DateTimePipe, PAYMENT_METHOD_LABEL, PAYMENT_STATUS_LABEL } from '../core/format';
import { IconComponent } from './icon';
import { ModalComponent, OrderStatusBadgeComponent } from './primitives';

/** Fiche détaillée d'une commande : articles, montants, paiement, livreur et, si fourni, suivi de livraison. */
@Component({
  selector: 'ws-order-detail',
  imports: [ModalComponent, OrderStatusBadgeComponent, DtPipe, DateTimePipe, IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-modal [title]="'Commande #' + order().id" size="lg" (closed)="closed.emit()">
      <div class="row wrap" style="margin-bottom:16px">
        <ws-order-status [status]="order().status" />
        <span class="muted">{{ order().createdAt | dateTime }}</span>
      </div>
      <dl class="kv">
        <dt>Restaurant</dt><dd>{{ order().restaurantName }}</dd>
        <dt>Client</dt><dd>{{ order().clientName }}</dd>
        <dt>Adresse de livraison</dt><dd>{{ order().deliveryAddress }}</dd>
        <dt>Livreur</dt><dd>{{ order().driverName ?? 'Pas encore affecté' }}</dd>
        <dt>Paiement</dt><dd>{{ methods[order().paymentMethod] }} · {{ order().paymentStatus ? statuses[order().paymentStatus!] : '—' }}</dd>
        @if (order().note) { <dt>Note du client</dt><dd>{{ order().note }}</dd> }
      </dl>
      <div class="table-wrap panel" style="margin-top:18px">
        <table class="table">
          <thead><tr><th>Article</th><th class="right">Qté</th><th class="right">Prix unitaire</th><th class="right">Total</th></tr></thead>
          <tbody>
            @for (i of order().items; track $index) {
              <tr>
                <td><div class="cell-main">{{ i.name }}</div>@if (i.options) { <div class="cell-sub">{{ i.options }}</div> }</td>
                <td class="right num">{{ i.quantity }}</td><td class="right num">{{ i.unitPrice | dt }}</td><td class="right num">{{ i.lineTotal | dt }}</td>
              </tr>
            }
          </tbody>
        </table>
      </div>
      <dl class="kv" style="margin-top:16px;max-width:360px;margin-left:auto">
        <dt>Sous-total</dt><dd class="num right">{{ order().subtotal | dt }}</dd>
        <dt>Livraison</dt><dd class="num right">{{ order().deliveryFee | dt }}</dd>
        @if (order().discount > 0) { <dt>Réduction</dt><dd class="num right">− {{ order().discount | dt }}</dd> }
        @if (order().tip > 0) { <dt>Pourboire</dt><dd class="num right">{{ order().tip | dt }}</dd> }
        <dt><strong>Total</strong></dt><dd class="num right"><strong>{{ order().total | dt }}</strong></dd>
      </dl>
      @if (tracking(); as t) {
        <h3 style="margin:24px 0 8px">Suivi de livraison</h3>
        @if (t.delayMinutes) { <div class="alert warn" style="margin-bottom:10px"><ws-icon name="warning" /><span>Retard annoncé : {{ t.delayMinutes }} min.</span></div> }
        <ul class="timeline">
          @for (s of t.timeline; track $index) {
            <li [class.done]="s.startsWith('✓')" [class.current]="s.startsWith('●')">{{ s }}</li>
          }
        </ul>
        @if (t.distanceKm !== null) { <p class="muted">Livreur à {{ t.distanceKm.toFixed(1) }} km · arrivée estimée dans {{ t.etaMinutes }} min.</p> }
      }
    </ws-modal>`,
})
export class OrderDetailComponent {
  order = input.required<OrderDto>();
  tracking = input<TrackingDto | null>(null);
  closed = output<void>();
  methods = PAYMENT_METHOD_LABEL;
  statuses = PAYMENT_STATUS_LABEL;
}
