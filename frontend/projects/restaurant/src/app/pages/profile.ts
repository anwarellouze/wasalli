import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import {
  Api, CatalogDto, LoadingComponent, PageHeaderComponent, RestaurantFields, RestaurantFormComponent, RestaurantSummary, ToastService, errorMessage,
  IconComponent, loadable,
} from '@shared';

@Component({
  selector: 'ws-resto-profile',
  imports: [PageHeaderComponent, RestaurantFormComponent, LoadingComponent, IconComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ws-page-header title="Profil du restaurant" subtitle="Ces informations sont visibles par les clients dans l'application." />
    @if (profile.loading() || catalog.loading()) { <ws-loading /> }
    @else if (profile.error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ profile.error() }}</span></div> }
    @else if (profile.data(); as p) {
      <section class="panel"><div class="panel-body">
        <ws-restaurant-form [initial]="fields(p)" [catalog]="catalog.data()" [busy]="busy()" (submitted)="save($event)" />
      </div></section>
    }`,
})
export class ProfilePage {
  private api = inject(Api);
  private toast = inject(ToastService);
  profile = loadable(() => this.api.resto.profile(), null as RestaurantSummary | null);
  catalog = loadable(() => this.api.catalog(), null as CatalogDto | null);
  busy = signal(false);

  fields(r: RestaurantSummary): RestaurantFields {
    return { name: r.name, description: r.description, address: r.address, phone: r.phone, imageUrl: r.imageUrl, latitude: r.latitude, longitude: r.longitude,
      types: r.types, cuisines: r.cuisines, specialties: r.specialties, deliveryFee: r.deliveryFee, prepMinutes: r.prepMinutes };
  }

  save(f: RestaurantFields) {
    this.busy.set(true);
    this.api.resto.updateProfile(f).subscribe({
      next: () => { this.busy.set(false); this.toast.success('Profil mis à jour.'); },
      error: (e) => { this.busy.set(false); this.toast.error(errorMessage(e)); },
    });
  }
}
