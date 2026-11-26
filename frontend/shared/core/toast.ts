import { Injectable, signal } from '@angular/core';

export interface Toast { id: number; kind: 'success' | 'error' | 'info'; text: string; }

@Injectable({ providedIn: 'root' })
export class ToastService {
  private seq = 0;
  readonly items = signal<Toast[]>([]);

  success(text: string) { this.push('success', text, 3500); }
  info(text: string) { this.push('info', text, 3500); }
  error(text: string) { this.push('error', text, 7000); }

  dismiss(id: number) { this.items.update((l) => l.filter((t) => t.id !== id)); }

  private push(kind: Toast['kind'], text: string, ms: number) {
    const id = ++this.seq;
    this.items.update((l) => [...l.slice(-3), { id, kind, text }]);
    setTimeout(() => this.dismiss(id), ms);
  }
}
