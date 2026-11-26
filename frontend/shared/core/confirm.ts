import { Injectable, signal } from '@angular/core';

export interface ConfirmRequest {
  title: string; message: string; confirmLabel: string; danger?: boolean;
  /** Si défini, l'utilisateur doit saisir un motif (renvoyé à la confirmation). */
  reasonLabel?: string; resolve: (result: { ok: boolean; reason?: string }) => void;
}

@Injectable({ providedIn: 'root' })
export class ConfirmService {
  readonly current = signal<ConfirmRequest | null>(null);

  ask(opts: Omit<ConfirmRequest, 'resolve'>): Promise<{ ok: boolean; reason?: string }> {
    return new Promise((resolve) => this.current.set({ ...opts, resolve }));
  }

  close(result: { ok: boolean; reason?: string }) {
    this.current()?.resolve(result);
    this.current.set(null);
  }
}
