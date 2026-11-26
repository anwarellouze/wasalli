import { EnvironmentProviders, InjectionToken, inject, provideAppInitializer } from '@angular/core';

/**
 * Configuration d'exécution : `/config.json` ({ "apiUrl": "https://api.exemple.tn/api" }) permet de
 * changer l'adresse de l'API sans recompiler. Par défaut : `/api` (proxy en dev, reverse proxy en prod).
 */
export const API_URL = new InjectionToken<{ value: string }>('API_URL', {
  providedIn: 'root',
  factory: () => ({ value: '/api' }),
});

export function provideRuntimeConfig(): EnvironmentProviders {
  return provideAppInitializer(async () => {
    const holder = inject(API_URL);
    try {
      const res = await fetch('config.json', { cache: 'no-store' });
      if (res.ok) {
        const cfg = (await res.json()) as { apiUrl?: string };
        if (cfg.apiUrl) holder.value = cfg.apiUrl.replace(/\/$/, '');
      }
    } catch {
      /* config.json absent : on garde /api */
    }
  });
}
