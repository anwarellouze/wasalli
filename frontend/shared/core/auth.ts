import { Injectable, computed, inject, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Router } from '@angular/router';
import { tap } from 'rxjs';
import { API_URL } from './config';
import { AuthResponse, Role, Session } from './models';

const KEY = 'wasalli.session';

@Injectable({ providedIn: 'root' })
export class AuthService {
  private http = inject(HttpClient);
  private router = inject(Router);
  private api = inject(API_URL);

  private _session = signal<Session | null>(this.restore());
  readonly session = this._session.asReadonly();
  readonly isLoggedIn = computed(() => this._session() !== null);
  readonly token = computed(() => this._session()?.token ?? null);

  login(email: string, password: string, expectedRole: Role) {
    return this.http.post<AuthResponse>(`${this.api.value}/auth/login`, { email, password }).pipe(
      tap((r) => {
        if (r.role !== expectedRole) {
          throw new Error('WRONG_ROLE');
        }
        const s: Session = { token: r.token, role: r.role, userId: r.userId, fullName: r.fullName };
        this._session.set(s);
        try { sessionStorage.setItem(KEY, JSON.stringify(s)); } catch { /* stockage indisponible */ }
      }),
    );
  }

  logout(redirect = true) {
    this._session.set(null);
    try { sessionStorage.removeItem(KEY); } catch { /* ignore */ }
    if (redirect) void this.router.navigate(['/login']);
  }

  private restore(): Session | null {
    try {
      const raw = sessionStorage.getItem(KEY);
      return raw ? (JSON.parse(raw) as Session) : null;
    } catch {
      return null;
    }
  }
}
