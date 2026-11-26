import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { CanActivateFn, Router } from '@angular/router';
import { inject } from '@angular/core';
import { catchError, throwError } from 'rxjs';
import { AuthService } from './auth';
import { Role } from './models';

/** Ajoute le jeton JWT ; une réponse 401 hors écran de connexion déconnecte l'utilisateur. */
export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const auth = inject(AuthService);
  const token = auth.token();
  const authed = token && !req.url.endsWith('/auth/login') ? req.clone({ setHeaders: { Authorization: `Bearer ${token}` } }) : req;
  return next(authed).pipe(
    catchError((err: HttpErrorResponse) => {
      if (err.status === 401 && !req.url.endsWith('/auth/login') && auth.isLoggedIn()) auth.logout();
      return throwError(() => err);
    }),
  );
};

export const roleGuard = (role: Role): CanActivateFn => () => {
  const auth = inject(AuthService);
  const router = inject(Router);
  return auth.session()?.role === role ? true : router.createUrlTree(['/login']);
};

/** Message lisible pour l'utilisateur à partir d'une erreur HTTP du backend. */
export function errorMessage(e: unknown): string {
  if (e instanceof Error && e.message === 'WRONG_ROLE') return "Ce compte n'a pas accès à cet espace.";
  if (e instanceof HttpErrorResponse) {
    if (e.status === 0) return "Le serveur est injoignable. Vérifiez votre connexion et l'adresse de l'API.";
    const body = e.error as { error?: string; details?: Record<string, string> } | null;
    if (body?.details && typeof body.details === 'object') return Object.values(body.details).join(', ');
    if (body?.error) return body.error;
    if (e.status === 403) return "Vous n'avez pas le droit d'effectuer cette action.";
    if (e.status === 404) return 'Élément introuvable.';
  }
  return 'Une erreur est survenue. Réessayez.';
}
