import { ChangeDetectionStrategy, Component, inject, input, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { AuthService } from '../core/auth';
import { errorMessage } from '../core/http';
import { Role } from '../core/models';
import { IconComponent } from './icon';
import { LogoComponent } from './primitives';

@Component({
  selector: 'ws-login',
  imports: [FormsModule, IconComponent, LogoComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="login">
      <section class="login-side">
        <div class="row"><ws-logo [size]="40" /><strong style="font-family:var(--font-display);font-size:1.4rem">Wasalli · وصّلي</strong></div>
        <svg class="door" viewBox="0 0 40 46" fill="#fff" aria-hidden="true"><path d="M4 44V19C4 9.6 11.2 2 20 2s16 7.6 16 17v25z"/></svg>
        <h1 class="tagline">{{ tagline() }}</h1>
        <p class="lead">{{ lead() }}</p>
      </section>
      <section class="login-form-wrap">
        <form class="login-form" (ngSubmit)="submit()" novalidate>
          <div><h2>Connexion</h2><p class="muted" style="margin-top:6px">{{ space() }}</p></div>
          @if (error()) { <div class="alert error" role="alert"><ws-icon name="warning" /><span>{{ error() }}</span></div> }
          <div class="field">
            <label for="email">Adresse e-mail</label>
            <input id="email" name="email" type="email" class="input" autocomplete="username" required [ngModel]="email()" (ngModelChange)="email.set($event)" />
          </div>
          <div class="field">
            <label for="password">Mot de passe</label>
            <input id="password" name="password" type="password" class="input" autocomplete="current-password" required [ngModel]="password()" (ngModelChange)="password.set($event)" />
          </div>
          <button class="btn primary block" type="submit" [disabled]="busy() || !email() || !password()">
            @if (busy()) { <span class="spinner"></span> Connexion… } @else { Se connecter }
          </button>
          @if (demo()) { <p class="demo-hint">{{ demo() }}</p> }
        </form>
      </section>
    </div>`,
})
export class LoginComponent {
  role = input.required<Role>(); tagline = input.required<string>(); lead = input.required<string>();
  space = input.required<string>(); demo = input<string>();
  private auth = inject(AuthService);
  private router = inject(Router);
  email = signal(''); password = signal(''); busy = signal(false); error = signal<string | null>(null);

  submit() {
    if (this.busy()) return;
    this.busy.set(true); this.error.set(null);
    this.auth.login(this.email().trim(), this.password(), this.role()).subscribe({
      next: () => void this.router.navigate(['/']),
      error: (e) => {
        this.busy.set(false);
        this.error.set(e?.status === 401 ? 'E-mail ou mot de passe incorrect.' : errorMessage(e));
      },
    });
  }
}
