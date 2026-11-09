import { useEffect, useState } from 'react';
import { Customer, Partner, PartnerApplication, Booking, ServiceCategory, SubService, Payment, Payout, SupportTicket, AnalyticsEvent, BookingStatus, VerificationStatus } from '../types';
import { INITIAL_CATEGORIES, INITIAL_CUSTOMERS, INITIAL_PARTNERS, INITIAL_APPLICATIONS, INITIAL_BOOKINGS, INITIAL_PAYMENTS, INITIAL_PAYOUTS, INITIAL_SUPPORT_TICKETS, INITIAL_ANALYTICS_EVENTS } from './mockData';

const STORAGE_KEY = 'onedistrict_admin_store_v1';

export interface StoreState {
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

  // --- ACTIONS ---

  // 1. Review Partner Application
  public reviewPartnerApplication(
    appId: string,
    action: 'approve' | 'reject' | 'request_changes',
    reason?: string
  ) {
    const appIndex = this.state.applications.findIndex(a => a.id === appId);
    if (appIndex < 0) return;

    const app = this.state.applications[appIndex];
    const newStatus: VerificationStatus =
      action === 'approve' ? 'approved' : action === 'reject' ? 'rejected' : 'changes_requested';

    app.verificationStatus = newStatus;
    if (reason) app.rejectionReason = reason;

    // If approved, create or update partner in Partner Directory
    if (action === 'approve') {
      const existingP = this.state.partners.find(p => p.phone === app.phone);
      if (existingP) {
        existingP.isVerified = true;
        existingP.isActive = true;
        existingP.verificationStatus = 'approved';
      } else {
        const newPartner: Partner = {
          id: `p-${Date.now()}`,
          fullName: app.fullName,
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
        };
        this.state.partners.unshift(newPartner);
      }
    }

    this.save();
  }

  // 2. Toggle Partner Active/Suspended Status
  public togglePartnerActive(partnerId: string) {
    const partner = this.state.partners.find(p => p.id === partnerId);
    if (partner) {
      partner.isActive = !partner.isActive;
      this.save();
    }
  }

  // 3. Assign Partner to Booking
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

  // 4. Update Booking Status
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

  // 5. Service & Sub-service CRUD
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

  public toggleCategoryActive(catId: string) {
    const category = this.state.categories.find(c => c.id === catId);
    if (category) {
      category.isActive = !category.isActive;
      this.save();
    }
  }

  // 6. Reset Analytics Events (Safe reset - clears only events)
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
