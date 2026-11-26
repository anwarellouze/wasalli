import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import {
  LucideAngularModule, LucideIconData, LayoutDashboard, Store, Users, Bike, ShoppingBag, CreditCard, TriangleAlert, Flag,
  Gift, Receipt, DoorClosed, DoorOpen, Clock, Search, Plus, Pencil, Trash2, X, Check, LogOut, Bell, Menu, ChevronRight,
  MapPin, Phone, Star, UtensilsCrossed, ChefHat, Timer, Ban, ShieldCheck, TrendingUp, CalendarClock, Eye, RefreshCw,
  CircleAlert, CircleCheck, Info, Package, Banknote, Wallet, Navigation, Layers, ImageOff, Percent, Tags, Settings,
  UserRound, Mail, KeyRound, CookingPot, Truck, Lock, LockOpen, Hourglass, History, BadgeCheck, CircleX, ArrowRight,
  Save, CalendarX, Power, Inbox, ChartColumn, Calendar, UserPlus, ChevronDown, ChevronLeft, ExternalLink, Image,
  SlidersHorizontal, Volume2, VolumeX, ListChecks, Coins, Copy, Sparkles, MessageSquareText,
} from 'lucide-angular';

const REGISTRY = {
  dashboard: LayoutDashboard, store: Store, users: Users, bike: Bike, orders: ShoppingBag, payment: CreditCard,
  alert: TriangleAlert, flag: Flag, gift: Gift, receipt: Receipt, 'door-closed': DoorClosed, 'door-open': DoorOpen,
  clock: Clock, search: Search, plus: Plus, edit: Pencil, trash: Trash2, close: X, check: Check, logout: LogOut,
  bell: Bell, menu: Menu, chevron: ChevronRight, pin: MapPin, phone: Phone, star: Star, menu_book: UtensilsCrossed,
  chef: ChefHat, timer: Timer, ban: Ban, shield: ShieldCheck, trend: TrendingUp, schedule: CalendarClock, eye: Eye,
  refresh: RefreshCw, warning: CircleAlert, success: CircleCheck, info: Info, package: Package, cash: Banknote,
  wallet: Wallet, navigation: Navigation, layers: Layers, 'no-image': ImageOff, percent: Percent, tags: Tags,
  settings: Settings, user: UserRound, mail: Mail, key: KeyRound, pot: CookingPot, truck: Truck, lock: Lock,
  unlock: LockOpen, hourglass: Hourglass, history: History, verified: BadgeCheck, error: CircleX, arrow: ArrowRight,
  save: Save, 'calendar-off': CalendarX, power: Power, inbox: Inbox, chart: ChartColumn, calendar: Calendar,
  'user-plus': UserPlus, 'chevron-down': ChevronDown, 'chevron-left': ChevronLeft, external: ExternalLink, image: Image,
  sliders: SlidersHorizontal, volume: Volume2, 'volume-off': VolumeX, checklist: ListChecks, coins: Coins, copy: Copy,
  sparkles: Sparkles, comment: MessageSquareText,
} satisfies Record<string, LucideIconData>;

export type IconName = keyof typeof REGISTRY;

@Component({
  selector: 'ws-icon',
  imports: [LucideAngularModule],
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { '[attr.aria-hidden]': 'true', style: 'display:inline-flex;line-height:0' },
  template: `<lucide-icon [img]="img()" [size]="size()" [strokeWidth]="1.8" />`,
})
export class IconComponent {
  name = input.required<IconName>();
  size = input(20);
  img = computed(() => REGISTRY[this.name()]);
}
