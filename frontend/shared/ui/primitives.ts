import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { IconComponent, IconName } from './icon';
import { OrderStatus, OpeningStatus } from '../core/models';
import { ORDER_STATUS_LABEL, OPENING_LABEL } from '../core/format';

export type Tone = 'neutral' | 'ok' | 'danger' | 'warn' | 'info';

@Component({
  selector: 'ws-badge',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<span class="badge" [class]="tone() === 'neutral' ? '' : tone()"><ng-content /></span>`,
})
export class BadgeComponent { tone = input<Tone>('neutral'); }

@Component({
  selector: 'ws-opening',
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-badge [tone]="tone()">{{ label() }}</ws-badge>`,
})
export class OpeningBadgeComponent {
  status = input.required<OpeningStatus>();
  tone = computed<Tone>(() => ({ OPEN: 'ok', CLOSED: 'danger', TEMPORARILY_CLOSED: 'warn' } as const)[this.status()]);
  label = computed(() => OPENING_LABEL[this.status()]);
}

@Component({
  selector: 'ws-order-status',
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<ws-badge [tone]="tone()">{{ label() }}</ws-badge>`,
})
export class OrderStatusBadgeComponent {
  status = input.required<OrderStatus>();
  tone = computed<Tone>(() => {
    switch (this.status()) {
      case 'DELIVERED': return 'ok';
      case 'CANCELLED': case 'REJECTED': return 'danger';
      case 'PENDING': return 'warn';
      case 'NEW' as never: return 'info';
      default: return 'info';
    }
  });
  label = computed(() => ORDER_STATUS_LABEL[this.status()]);
}

@Component({
  selector: 'ws-page-header',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <header class="page-head">
      <div>
        <h1>{{ title() }}</h1>
        @if (subtitle()) { <p>{{ subtitle() }}</p> }
      </div>
      <div class="spacer"></div>
      <div class="row wrap"><ng-content /></div>
    </header>`,
})
export class PageHeaderComponent { title = input.required<string>(); subtitle = input<string>(); }

@Component({
  selector: 'ws-stat',
  imports: [IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="panel stat">
      <div class="stat-top"><span>{{ label() }}</span><span class="stat-icon" [class]="tone()"><ws-icon [name]="icon()" /></span></div>
      <div class="stat-value">{{ value() }}</div>
      @if (hint()) { <div class="stat-hint">{{ hint() }}</div> }
    </div>`,
})
export class StatComponent {
  label = input.required<string>(); value = input.required<string | number>(); icon = input.required<IconName>();
  hint = input<string>(); tone = input<'' | 'ok' | 'danger' | 'warn'>('');
}

@Component({
  selector: 'ws-empty',
  imports: [IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="empty">
      <div class="empty-icon"><ws-icon [name]="icon()" [size]="26" /></div>
      <h3>{{ title() }}</h3>
      @if (text()) { <p>{{ text() }}</p> }
      <ng-content />
    </div>`,
})
export class EmptyComponent { icon = input<IconName>('inbox'); title = input.required<string>(); text = input<string>(); }

@Component({
  selector: 'ws-loading',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<div class="stack-sm" role="status" aria-label="Chargement"><div class="skeleton" style="height:44px"></div><div class="skeleton" style="height:44px"></div><div class="skeleton" style="height:44px"></div></div>`,
})
export class LoadingComponent {}

export interface BarItem { label: string; value: number; today?: boolean; }

@Component({
  selector: 'ws-bars',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="bars" role="img" [attr.aria-label]="ariaLabel()">
      @for (b of items(); track b.label) {
        <div class="bar" [class.today]="b.today">
          <div class="bar-track"><div class="bar-fill" [style.height.%]="pct(b.value)"></div></div>
          <div class="bar-value">{{ b.value }}</div>
          <div class="bar-label">{{ b.label }}</div>
        </div>
      }
    </div>`,
})
export class BarsComponent {
  items = input.required<BarItem[]>(); ariaLabel = input('Histogramme');
  private max = computed(() => Math.max(1, ...this.items().map((i) => i.value)));
  pct(v: number) { return (v / this.max()) * 100; }
}

@Component({
  selector: 'ws-logo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <svg [attr.width]="size()" [attr.height]="size() * 1.15" viewBox="0 0 40 46" fill="none" role="img" aria-label="Wasalli">
      <path d="M4 44V19C4 9.6 11.2 2 20 2s16 7.6 16 17v25z" [attr.fill]="inverse() ? '#fff' : '#1b45b8'" />
      <path d="M10 44V20c0-6.4 4.5-11.4 10-11.4S30 13.6 30 20v24z" [attr.fill]="inverse() ? '#0e2766' : '#fff'" />
      <circle cx="25.5" cy="30" r="1.6" [attr.fill]="inverse() ? '#fff' : '#1b45b8'" />
      <path d="M13 24h9m0 0v6.5c0 2-1.4 3.5-3.4 3.5H16" [attr.stroke]="inverse() ? '#fff' : '#1b45b8'" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" />
    </svg>`,
})
export class LogoComponent { size = input(34); inverse = input(true); }

@Component({
  selector: 'ws-modal',
  imports: [IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { '(document:keydown.escape)': 'closed.emit()' },
  template: `
    <div class="overlay" (mousedown)="onBackdrop($event)">
      <div class="modal" [class]="size()" role="dialog" aria-modal="true" [attr.aria-label]="title()">
        <div class="modal-head">
          <h2>{{ title() }}</h2>
          <button type="button" class="btn ghost icon" (click)="closed.emit()" aria-label="Fermer"><ws-icon name="close" /></button>
        </div>
        <div class="modal-body"><ng-content /></div>
        <ng-content select="[footer]" />
      </div>
    </div>`,
})
export class ModalComponent {
  title = input.required<string>(); size = input<'sm' | 'md' | 'lg'>('md'); closed = output<void>();
  onBackdrop(e: MouseEvent) { if ((e.target as HTMLElement).classList.contains('overlay')) this.closed.emit(); }
}
