import { useEffect, useState } from 'react';
import { Customer, Partner, PartnerApplication, Booking, ServiceCategory, SubService, Payment, Payout, SupportTicket, AnalyticsEvent, BookingStatus, VerificationStatus, AdminRole, AdminUser, AdminNotification, SearchResultItem, DateFilterRange } from '../types';
import { INITIAL_CATEGORIES, INITIAL_CUSTOMERS, INITIAL_PARTNERS, INITIAL_APPLICATIONS, INITIAL_BOOKINGS, INITIAL_PAYMENTS, INITIAL_PAYOUTS, INITIAL_SUPPORT_TICKETS, INITIAL_ANALYTICS_EVENTS, INITIAL_ADMIN_USERS, INITIAL_NOTIFICATIONS } from './mockData';

const STORAGE_KEY = 'onedistrict_admin_dark_store_v2';

export interface StoreState {
  currentRole: AdminRole;
  dateFilter: DateFilterRange;
  adminUsers: AdminUser[];
  notifications: AdminNotification[];
  categories: ServiceCategory[];
  customers: Customer[];
  partners: Partner[];
  applications: PartnerApplication[];
  bookings: Booking[];
  payments: Payment[];
  payouts: Payout[];
  tickets: SupportTicket[];
  events: AnalyticsEvent[];
  lastResetAt?: string;
}

class DataStore {
  private state: StoreState;
  private listeners: Set<() => void> = new Set();

  constructor() {
    this.state = this.loadFromStorage();
  }

  private loadFromStorage(): StoreState {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (saved) {
        return JSON.parse(saved);
      }
    } catch (e) {
      console.warn('Failed to load store from localStorage:', e);
    }
    return {
      currentRole: 'super_admin',
      dateFilter: '30d',
      adminUsers: INITIAL_ADMIN_USERS,
      notifications: INITIAL_NOTIFICATIONS,
      categories: INITIAL_CATEGORIES,
      customers: INITIAL_CUSTOMERS,
      partners: INITIAL_PARTNERS,
      applications: INITIAL_APPLICATIONS,
      bookings: INITIAL_BOOKINGS,
      payments: INITIAL_PAYMENTS,
      payouts: INITIAL_PAYOUTS,
      tickets: INITIAL_SUPPORT_TICKETS,
      events: INITIAL_ANALYTICS_EVENTS,
    };
  }

  private save() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(this.state));
    } catch (e) {
      console.warn('Failed to persist store to localStorage:', e);
    }
    this.notify();
  }

  public subscribe(listener: () => void): () => void {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  private notify() {
    this.listeners.forEach(fn => fn());
  }

  public getState(): StoreState {
    return this.state;
  }

  // --- ROLE & DATE ACTIONS ---
  public setAdminRole(role: AdminRole) {
    this.state.currentRole = role;
    this.save();
  }

  public setDateFilter(filter: DateFilterRange) {
    this.state.dateFilter = filter;
    this.save();
  }

  public markNotificationRead(id: string) {
    const notif = this.state.notifications.find(n => n.id === id);
    if (notif) {
      notif.isRead = true;
      this.save();
    }
  }

  public clearNotifications() {
    this.state.notifications = [];
    this.save();
  }

  // --- UNIVERSAL GLOBAL SEARCH ---
  public searchGlobal(query: string): SearchResultItem[] {
    const q = query.toLowerCase().trim();
    if (!q) return [];

    const results: SearchResultItem[] = [];

    // Search Bookings
    this.state.bookings.forEach(b => {
      if (b.bookingNo.toLowerCase().includes(q) || b.customerName.toLowerCase().includes(q) || b.serviceTitle.toLowerCase().includes(q)) {
        results.push({
          id: b.id,
          title: b.bookingNo,
          subtitle: `${b.serviceTitle} • ${b.customerName}`,
          type: 'booking',
          linkTab: 'bookings',
          badge: b.status.toUpperCase()
        });
      }
    });

    // Search Partners
    this.state.partners.forEach(p => {
      if (p.fullName.toLowerCase().includes(q) || p.phone.includes(q) || p.category.toLowerCase().includes(q)) {
        results.push({
          id: p.id,
          title: p.fullName,
          subtitle: `${p.category} • ${p.phone}`,
          type: 'partner',
          linkTab: 'partners',
          badge: p.isActive ? 'ACTIVE' : 'SUSPENDED'
        });
      }
    });

    // Search Customers
    this.state.customers.forEach(c => {
      if (c.name.toLowerCase().includes(q) || c.phone.includes(q) || c.email.toLowerCase().includes(q)) {
        results.push({
          id: c.id,
          title: c.name,
          subtitle: `${c.phone} • ${c.email}`,
          type: 'customer',
          linkTab: 'customers',
          badge: `${c.totalBookings} ORDERS`
        });
      }
    });

    // Search Services
    this.state.categories.forEach(cat => {
      if (cat.name.toLowerCase().includes(q)) {
        results.push({
          id: cat.id,
          title: cat.name,
          subtitle: `${cat.subServicesCount} sub-services`,
          type: 'service',
          linkTab: 'pricing',
          badge: cat.isActive ? 'ACTIVE' : 'INACTIVE'
        });
      }
    });

    return results.slice(0, 8);
  }

  // --- DOMAIN ACTIONS ---
  public reviewPartnerApplication(appId: string, action: 'approve' | 'reject' | 'request_changes', reason?: string) {
    const app = this.state.applications.find(a => a.id === appId);
    if (!app) return;

    app.verificationStatus = action === 'approve' ? 'approved' : action === 'reject' ? 'rejected' : 'changes_requested';
    if (reason) app.rejectionReason = reason;

    if (action === 'approve') {
      const existingP = this.state.partners.find(p => p.phone === app.phone);
      if (existingP) {
        existingP.isVerified = true;
        existingP.isActive = true;
        existingP.verificationStatus = 'approved';
      } else {
        this.state.partners.unshift({
          id: `p-${Date.now()}`,
          fullName: app.fullName,
          photoUrl: app.photoUrl,
          phone: app.phone,
          email: app.email,
          category: app.category,
          district: app.district,
          city: app.city,
          rating: 5.0,
          completedJobs: 0,
          isVerified: true,
          isActive: true,
          isOnline: true,
          verificationStatus: 'approved',
          registeredAt: new Date().toISOString().split('T')[0],
          skills: app.additionalCategories || [app.category],
          serviceArea: `${app.city}, ${app.district} (15 KM)`,
          bankAccount: app.bankAccount,
        });
      }
    }
    this.save();
  }

  public togglePartnerActive(partnerId: string) {
    const partner = this.state.partners.find(p => p.id === partnerId);
    if (partner) {
      partner.isActive = !partner.isActive;
      this.save();
    }
  }

  public assignPartnerToBooking(bookingId: string, partnerId: string) {
    const booking = this.state.bookings.find(b => b.id === bookingId);
    const partner = this.state.partners.find(p => p.id === partnerId);

    if (booking && partner) {
      booking.assignedPartnerId = partner.id;
      booking.assignedPartnerName = partner.fullName;
      booking.assignedPartnerPhone = partner.phone;
      booking.status = 'assigned';
      booking.timeline.push({
        status: 'Assigned',
        timestamp: new Date().toLocaleString(),
        note: `Assigned to partner ${partner.fullName}`
      });
      this.save();
    }
  }

  public updateBookingStatus(bookingId: string, status: BookingStatus, note?: string) {
    const booking = this.state.bookings.find(b => b.id === bookingId);
    if (booking) {
      booking.status = status;
      booking.timeline.push({
        status: status.toUpperCase(),
        timestamp: new Date().toLocaleString(),
        note: note || `Status updated to ${status}`
      });
      this.save();
    }
  }

  public updateSubServicePrice(catId: string, subId: string, newPrice: number) {
    const category = this.state.categories.find(c => c.id === catId);
    if (category) {
      const sub = category.subServices.find(s => s.id === subId);
      if (sub) {
        sub.price = newPrice;
        this.save();
      }
    }
  }

  public addCategory(name: string, description: string, subServices: SubService[]) {
    const newCat: ServiceCategory = {
      id: `cat-${Date.now()}`,
      name,
      description,
      iconName: 'Sparkles',
      imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=500&q=80',
      subServicesCount: subServices.length,
      isActive: true,
      subServices,
    };
    this.state.categories.push(newCat);
    this.save();
  }

  public toggleCategoryActive(catId: string) {
    const category = this.state.categories.find(c => c.id === catId);
    if (category) {
      category.isActive = !category.isActive;
      this.save();
    }
  }

  public resetAnalytics() {
    this.state.events = [];
    this.state.lastResetAt = new Date().toLocaleString();
    this.save();
  }
}

export const LocalStore = new DataStore();

export function useDataStore(): StoreState {
  const [state, setState] = useState<StoreState>(LocalStore.getState());

  useEffect(() => {
    return LocalStore.subscribe(() => {
      setState({ ...LocalStore.getState() });
    });
  }, []);

  return state;
}
