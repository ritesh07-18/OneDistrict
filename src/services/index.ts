import { LocalStore } from '../data/store';
import { Booking, BookingStatus, Partner, PartnerApplication, Customer, ServiceCategory, SubService, Payment, Payout, SupportTicket } from '../types';

export const BookingService = {
  getAll: (): Booking[] => LocalStore.getState().bookings,
  assignPartner: (bookingId: string, partnerId: string) => LocalStore.assignPartnerToBooking(bookingId, partnerId),
  updateStatus: (bookingId: string, status: BookingStatus, note?: string) => LocalStore.updateBookingStatus(bookingId, status, note),
};

export const PartnerService = {
  getAllPartners: (): Partner[] => LocalStore.getState().partners,
  getAllApplications: (): PartnerApplication[] => LocalStore.getState().applications,
  reviewApplication: (appId: string, action: 'approve' | 'reject' | 'request_changes', reason?: string) =>
    LocalStore.reviewPartnerApplication(appId, action, reason),
  toggleActive: (partnerId: string) => LocalStore.togglePartnerActive(partnerId),
};

export const CustomerService = {
  getAll: (): Customer[] => LocalStore.getState().customers,
};

export const ServiceCatalogService = {
  getAll: (): ServiceCategory[] => LocalStore.getState().categories,
  addCategory: (name: string, description: string, subServices: SubService[]) =>
    LocalStore.addCategory(name, description, subServices),
  updatePrice: (catId: string, subId: string, newPrice: number) => LocalStore.updateSubServicePrice(catId, subId, newPrice),
  toggleActive: (catId: string) => LocalStore.toggleCategoryActive(catId),
};

export const PaymentService = {
  getPayments: (): Payment[] => LocalStore.getState().payments,
  getPayouts: (): Payout[] => LocalStore.getState().payouts,
};

export const SupportService = {
  getTickets: (): SupportTicket[] => LocalStore.getState().tickets,
};

export const AnalyticsService = {
  getEvents: () => LocalStore.getState().events,
  reset: () => LocalStore.resetAnalytics(),
};
