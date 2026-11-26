import { ChangeDetectionStrategy, Component, DestroyRef, OnInit, computed, inject, input, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { filter, interval, startWith, switchMap, catchError, of } from 'rxjs';
import { Api } from '../core/api';
import { AuthService } from '../core/auth';
import { NotificationDto } from '../core/models';
import { ago } from '../core/format';
import { IconComponent, IconName } from './icon';
import { LogoComponent } from './primitives';

export interface NavItem { label: string; path: string; icon: IconName; group?: string; }

@Component({
  selector: 'ws-shell',
  imports: [RouterOutlet, RouterLink, RouterLinkActive, IconComponent, LogoComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="app">
      @if (menuOpen()) { <div class="scrim" (click)="menuOpen.set(false)"></div> }
      <aside class="sidebar" [class.open]="menuOpen()" aria-label="Navigation principale">
        <a class="brand" routerLink="/">
          <ws-logo [size]="34" />
          <div><div class="brand-name">Wasalli · وصّلي</div><div class="brand-sub">{{ subtitle() }}</div></div>
        </a>
        <nav class="nav">
          @for (item of nav(); track item.path; let i = $index) {
            @if (item.group && item.group !== nav()[i - 1]?.group) { <div class="nav-group">{{ item.group }}</div> }
            <a [routerLink]="item.path" routerLinkActive="active" [routerLinkActiveOptions]="{ exact: item.path === '/' || item.path === '/dashboard' }">
              <ws-icon [name]="item.icon" /> {{ item.label }}
            </a>
          }
        </nav>
        <div class="sidebar-foot">
          <div class="avatar">{{ initials() }}</div>
          <div class="who"><strong>{{ auth.session()?.fullName }}</strong><span>{{ roleLabel() }}</span></div>
          <button type="button" class="btn ghost icon" (click)="auth.logout()" aria-label="Se déconnecter" title="Se déconnecter"><ws-icon name="logout" /></button>
        </div>
      </aside>
      <div class="main">
        <div class="topbar">
          <button type="button" class="btn secondary icon menu-btn" (click)="menuOpen.set(true)" aria-label="Ouvrir le menu"><ws-icon name="menu" /></button>
          <div class="spacer"></div>
          <div class="bell">
            <button type="button" class="btn secondary icon" (click)="togglePanel()" [attr.aria-expanded]="panel()" aria-label="Notifications">
              <ws-icon name="bell" />
            </button>
            @if (unread() > 0) { <span class="dot">{{ unread() > 9 ? '9+' : unread() }}</span> }
            @if (panel()) {
              <div class="popover" role="dialog" aria-label="Notifications">
                <div class="popover-head">Notifications <span class="spacer"></span>
                  <button type="button" class="btn ghost sm" (click)="refreshNow()"><ws-icon name="refresh" [size]="16" /> Actualiser</button></div>
                <div class="popover-list">
                  @for (n of notifications(); track n.id) {
                    <div class="notif" [class.unread]="!n.read" (click)="read(n)" (keydown.enter)="read(n)" tabindex="0" role="button">
                      <span class="t">{{ n.title }}</span><span class="m">{{ n.message }}</span><span class="d">{{ since(n.createdAt) }}</span>
                    </div>
                  } @empty { <div class="empty" style="padding:32px 16px"><p>Aucune notification pour le moment.</p></div> }
                </div>
              </div>
            }
          </div>
        </div>
        <main class="content" id="contenu"><router-outlet /></main>
      </div>
    </div>`,
})
export class ShellComponent implements OnInit {
  nav = input.required<NavItem[]>();
  subtitle = input.required<string>();
  auth = inject(AuthService);
  private api = inject(Api);
  private router = inject(Router);
  private destroyRef = inject(DestroyRef);

  menuOpen = signal(false);
  panel = signal(false);
  notifications = signal<NotificationDto[]>([]);
  unread = computed(() => this.notifications().filter((n) => !n.read).length);
  initials = computed(() => (this.auth.session()?.fullName ?? '?').split(/\s+/).map((p) => p[0]).slice(0, 2).join('').toUpperCase());
  roleLabel = computed(() => ({ ADMIN: 'Entreprise', RESTAURANT: 'Restaurant', DRIVER: 'Livreur', CLIENT: 'Client' })[this.auth.session()?.role ?? 'CLIENT']);
  since = (v: string) => ago(v);

  ngOnInit() {
    this.router.events.pipe(filter((e) => e instanceof NavigationEnd), takeUntilDestroyed(this.destroyRef))
      .subscribe(() => { this.menuOpen.set(false); this.panel.set(false); });
    // Interrogation toutes les 30 s (le backend n'expose pas encore de WebSocket).
    interval(30_000).pipe(startWith(0), switchMap(() => this.api.notifications().pipe(catchError(() => of(null)))), takeUntilDestroyed(this.destroyRef))
      .subscribe((list) => { if (list) this.notifications.set(list); });
  }

  togglePanel() { this.panel.update((v) => !v); }
  refreshNow() { this.api.notifications().subscribe((l) => this.notifications.set(l)); }
  read(n: NotificationDto) {
    if (n.read) return;
    this.api.markNotificationRead(n.id).subscribe(() => this.notifications.update((l) => l.map((x) => (x.id === n.id ? { ...x, read: true } : x))));
  }
}
