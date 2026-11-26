import { ChangeDetectionStrategy, Component, computed, input, model } from '@angular/core';
import { IconComponent } from './icon';

/** Pagination côté client pour les tableaux. */
@Component({
  selector: 'ws-pager',
  imports: [IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (total() > size()) {
      <nav class="row" style="justify-content:space-between;padding:12px 20px;border-top:1px solid var(--line)" aria-label="Pagination">
        <span class="faint" style="font-size:.85rem">{{ from() }}–{{ to() }} sur {{ total() }}</span>
        <div class="row" style="gap:6px">
          <button type="button" class="btn secondary icon" [disabled]="page() <= 1" (click)="page.set(page() - 1)" aria-label="Page précédente"><ws-icon name="chevron-left" /></button>
          <span class="muted" style="min-width:64px;text-align:center">{{ page() }} / {{ pages() }}</span>
          <button type="button" class="btn secondary icon" [disabled]="page() >= pages()" (click)="page.set(page() + 1)" aria-label="Page suivante"><ws-icon name="chevron" /></button>
        </div>
      </nav>
    }`,
})
export class PagerComponent {
  total = input.required<number>();
  size = input(15);
  page = model(1);
  pages = computed(() => Math.max(1, Math.ceil(this.total() / this.size())));
  from = computed(() => (this.total() === 0 ? 0 : (this.page() - 1) * this.size() + 1));
  to = computed(() => Math.min(this.total(), this.page() * this.size()));
}
