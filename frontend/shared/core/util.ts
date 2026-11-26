import { DestroyRef, WritableSignal, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Observable } from 'rxjs';
import { errorMessage } from './http';

export interface Loadable<T> {
  data: WritableSignal<T>;
  loading: WritableSignal<boolean>;
  error: WritableSignal<string | null>;
  reload: () => void;
}

/** Charge une source dans des signaux (données / chargement / erreur) et permet de la recharger. */
export function loadable<T>(source: () => Observable<T>, initial: T): Loadable<T> {
  const destroyRef = inject(DestroyRef);
  const data = signal<T>(initial);
  const loading = signal(true);
  const error = signal<string | null>(null);
  const reload = () => {
    loading.set(true);
    error.set(null);
    source().pipe(takeUntilDestroyed(destroyRef)).subscribe({
      next: (v) => { data.set(v); loading.set(false); },
      error: (e) => { error.set(errorMessage(e)); loading.set(false); },
    });
  };
  reload();
  return { data, loading, error, reload };
}

export function formatCount(n: number) { return n.toLocaleString('fr-FR'); }
export function toggle<T>(list: T[], v: T): T[] { return list.includes(v) ? list.filter((x) => x !== v) : [...list, v]; }

/** Recherche insensible à la casse et aux accents sur plusieurs champs. */
export function norm(s: string | null | undefined): string {
  return (s ?? '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
}
export function matches(query: string, ...fields: (string | number | null | undefined)[]): boolean {
  const q = norm(query.trim());
  return !q || fields.some((f) => norm(String(f ?? '')).includes(q));
}

/** « 11:00:00 » -> « 11:00 » (le backend renvoie les heures avec secondes). */
export function hhmm(t: string | null | undefined): string { return (t ?? '').slice(0, 5); }
