import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { MenuDto } from '../core/models';
import { DtPipe } from '../core/format';
import { EmptyComponent } from './primitives';

/** Consultation du menu d'un restaurant (lecture seule), groupé par catégorie. */
@Component({
  selector: 'ws-menu-view',
  imports: [DtPipe, EmptyComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @for (g of groups(); track g.id) {
      <section class="panel" style="margin-bottom:16px">
        <div class="panel-head"><h3>{{ g.name }}</h3><span class="faint">{{ g.items.length }} produit(s)</span></div>
        <div class="table-wrap">
          <table class="table">
            <tbody>
              @for (p of g.items; track p.id) {
                <tr>
                  <td><div class="cell-main">{{ p.name }}</div>
                    @if (p.description) { <div class="cell-sub">{{ p.description }}</div> }
                    @for (o of p.options; track o.id) {
                      <div class="cell-sub">{{ o.name }}{{ o.required ? ' (obligatoire)' : '' }} : {{ names(o.values) }}</div>
                    }
                  </td>
                  <td class="right num">{{ p.price | dt }}</td>
                  <td class="right"><span class="badge" [class]="p.available ? 'ok' : 'danger'">{{ p.available ? 'Disponible' : 'Indisponible' }}</span></td>
                </tr>
              }
            </tbody>
          </table>
        </div>
      </section>
    } @empty { <ws-empty icon="menu_book" title="Menu vide" text="Ce restaurant n'a encore créé aucun produit." /> }`,
})
export class MenuViewComponent {
  menu = input.required<MenuDto>();
  groups = computed(() => {
    const m = this.menu();
    const cats = [...m.categories].sort((a, b) => a.sortOrder - b.sortOrder);
    const out = cats.map((c) => ({ id: c.id, name: c.name, items: m.products.filter((p) => p.categoryId === c.id) }));
    const loose = m.products.filter((p) => p.categoryId === null || !cats.some((c) => c.id === p.categoryId));
    if (loose.length) out.push({ id: -1, name: 'Sans catégorie', items: loose });
    return out.filter((g) => g.items.length > 0);
  });
  names(values: { name: string; extraPrice: number }[]) {
    return values.map((v) => (v.extraPrice > 0 ? `${v.name} (+${v.extraPrice} DT)` : v.name)).join(', ');
  }
}
