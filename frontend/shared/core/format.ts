import { Pipe, PipeTransform } from '@angular/core';
import * as M from './models';

export const ORDER_STATUS_LABEL: Record<M.OrderStatus, string> = {
  PENDING: 'En attente', ACCEPTED: 'Acceptée', PREPARING: 'En préparation', READY: 'Prête',
  ASSIGNED: 'Livreur affecté', PICKED_UP: 'Récupérée', ON_DELIVERY: 'En livraison',
  DELIVERED: 'Livrée', CANCELLED: 'Annulée', REJECTED: 'Refusée',
};
export const PAYMENT_STATUS_LABEL: Record<M.PaymentStatus, string> = {
  PENDING: 'En attente', PAID: 'Payé', FAILED: 'Échoué', REFUNDED: 'Remboursé',
};
export const PAYMENT_METHOD_LABEL: Record<M.PaymentMethod, string> = {
  CARD: 'Carte bancaire', CASH_ON_DELIVERY: 'Paiement à la livraison',
};
export const OPENING_LABEL: Record<M.OpeningStatus, string> = {
  OPEN: 'Ouvert', CLOSED: 'Fermé', TEMPORARILY_CLOSED: 'Fermé temporairement',
};
export const ACCOUNT_STATUS_LABEL: Record<M.AccountStatus, string> = {
  ACTIVE: 'Actif', SUSPENDED: 'Suspendu', DISABLED: 'Désactivé',
};
export const CLOSURE_REASON_LABEL: Record<M.ClosureReason, string> = {
  PAUSE: 'Pause', TECHNICAL_ISSUE: 'Problème technique', STAFF_SHORTAGE: 'Manque de personnel',
  MAINTENANCE: 'Maintenance', SPECIAL_EVENT: 'Événement exceptionnel', OUT_OF_STOCK: 'Rupture de stock',
  EXCEPTIONAL: 'Fermeture exceptionnelle', OTHER: 'Autre',
};
export const CLOSURE_STATUS_LABEL: Record<M.ClosureStatus, string> = {
  SCHEDULED: 'Programmée', ACTIVE: 'En cours', ENDED: 'Terminée', CANCELLED: 'Annulée',
};
export const DELAY_REASON_LABEL: Record<M.DelayReason, string> = {
  TRAFFIC: 'Circulation', ACCIDENT: 'Accident', ROAD_BLOCKED: 'Route bloquée', VEHICLE_ISSUE: 'Problème de véhicule',
  RESTAURANT_WAIT: 'Attente au restaurant', ADDRESS_ISSUE: "Problème d'adresse", OTHER: 'Autre',
};
export const REPORT_REASON_LABEL: Record<M.ReportReason, string> = {
  INAPPROPRIATE_BEHAVIOR: 'Comportement inapproprié', MAJOR_DELAY: 'Retard important',
  AGGRESSIVE_BEHAVIOR: 'Comportement agressif', PAYMENT_ISSUE: 'Problème de paiement',
  DAMAGED_ORDER: 'Commande endommagée', RULES_VIOLATION: 'Non-respect des règles',
  COMMUNICATION_ISSUE: 'Problème de communication', OTHER: 'Autre',
};
export const REPORT_STATUS_LABEL: Record<M.ReportStatus, string> = {
  OPEN: 'À traiter', REVIEWED: 'Traité', DISMISSED: 'Classé sans suite',
};
export const SUBSCRIPTION_STATUS_LABEL: Record<M.SubscriptionStatus, string> = {
  PENDING: 'En attente', ACTIVE: 'Actif', EXPIRED: 'Expiré', CANCELLED: 'Annulé',
};
export const REWARD_TYPE_LABEL: Record<M.RewardType, string> = {
  FREE_DELIVERY: 'Livraison gratuite', DISCOUNT: 'Réduction', VOUCHER: "Bon d'achat",
};
export const DAYS: { key: M.DayName; label: string }[] = [
  { key: 'MONDAY', label: 'Lundi' }, { key: 'TUESDAY', label: 'Mardi' }, { key: 'WEDNESDAY', label: 'Mercredi' },
  { key: 'THURSDAY', label: 'Jeudi' }, { key: 'FRIDAY', label: 'Vendredi' }, { key: 'SATURDAY', label: 'Samedi' },
  { key: 'SUNDAY', label: 'Dimanche' },
];

/** Montant en dinars tunisiens : 12 DT, 12,5 DT, 12,500 DT -> "12,500 DT" */
export function dt(v: number | null | undefined): string {
  if (v === null || v === undefined) return '—';
  return `${v.toLocaleString('fr-TN', { minimumFractionDigits: 3, maximumFractionDigits: 3 })} DT`;
}

function parse(v: string | null | undefined): Date | null {
  if (!v) return null;
  const d = new Date(v);
  return isNaN(d.getTime()) ? null : d;
}

export function dateTime(v: string | null | undefined): string {
  const d = parse(v);
  return d ? d.toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '—';
}
export function dateOnly(v: string | null | undefined): string {
  const d = parse(v);
  return d ? d.toLocaleDateString('fr-FR', { day: '2-digit', month: '2-digit', year: 'numeric' }) : '—';
}
export function timeOnly(v: string | null | undefined): string {
  const d = parse(v);
  return d ? d.toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' }) : '—';
}
/** Délai relatif court : "il y a 4 min". */
export function ago(v: string | null | undefined, now = Date.now()): string {
  const d = parse(v);
  if (!d) return '—';
  const m = Math.max(0, Math.round((now - d.getTime()) / 60000));
  if (m < 1) return "à l'instant";
  if (m < 60) return `il y a ${m} min`;
  const h = Math.floor(m / 60);
  return h < 24 ? `il y a ${h} h` : `il y a ${Math.floor(h / 24)} j`;
}

@Pipe({ name: 'dt' }) export class DtPipe implements PipeTransform { transform = dt; }
@Pipe({ name: 'dateTime' }) export class DateTimePipe implements PipeTransform { transform = dateTime; }
@Pipe({ name: 'dateOnly' }) export class DateOnlyPipe implements PipeTransform { transform = dateOnly; }
@Pipe({ name: 'timeOnly' }) export class TimeOnlyPipe implements PipeTransform { transform = timeOnly; }
@Pipe({ name: 'ago' }) export class AgoPipe implements PipeTransform { transform = (v: string | null | undefined) => ago(v); }
