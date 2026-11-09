export type AdminRole = 'super_admin' | 'ops_admin' | 'finance_admin' | 'support_admin';

export type BookingStatus =
  | 'new'
  | 'pending'
  | 'assigned'
  | 'in_progress'
  | 'completed'
  | 'cancelled';

export type PaymentStatus = 'paid' | 'pending' | 'refunded' | 'failed';

export type VerificationStatus = 'pending_review' | 'changes_requested' | 'approved' | 'rejected';

export type DateFilterRange = 'today' | 'yesterday' | '7d' | '30d' | 'custom';

export interface Customer {
  id: string;
  name: string;
  phone: string;
  email: string;
  registrationDate: string;
  totalBookings: number;
  totalSpent: number;
  status: 'active' | 'inactive';
  addresses: Address[];
}

export interface Address {
  id: string;
  label: string;
  addressLine: string;
  city: string;
  district: string;
  pincode: string;
  isDefault?: boolean;
}

export interface PartnerDocument {
  id: string;
  type: 'identity_proof' | 'address_proof' | 'certificate' | 'bank_proof';
  title: string;
  url: string;
  status: 'verified' | 'pending' | 'rejected';
}

export interface PartnerApplication {
  id: string;
  partnerId: string;
  applicationNo: string;
  fullName: string;
  photoUrl: string;
  phone: string;
  email: string;
  category: string;
  additionalCategories: string[];
  experienceYears: number;
  address: string;
  district: string;
  city: string;
  pincode: string;
  submittedAt: string;
  verificationStatus: VerificationStatus;
  rejectionReason?: string;
  adminNotes?: string;
  documents: PartnerDocument[];
  bankAccount: {
    bankName: string;
    accountNo: string;
    ifsc: string;
    upiId: string;
  };
}

export interface Partner {
  id: string;
  fullName: string;
  photoUrl: string;
  phone: string;
  email: string;
  category: string;
  district: string;
  city: string;
  rating: number;
  completedJobs: number;
  isVerified: boolean;
  isActive: boolean;
  isOnline: boolean;
  verificationStatus: VerificationStatus;
  registeredAt: string;
  skills: string[];
  serviceArea: string;
  bankAccount: {
    bankName: string;
    accountNo: string;
    ifsc: string;
    upiId: string;
  };
}

export interface BookingTimeline {
  status: string;
  timestamp: string;
  note: string;
}

export interface Booking {
  id: string;
  bookingNo: string;
  customerId: string;
  customerName: string;
  customerPhone: string;
  serviceTitle: string;
  categoryName: string;
  subServiceTitle: string;
  address: string;
  district: string;
  scheduledDate: string;
  scheduledTime: string;
  amount: number;
  paymentStatus: PaymentStatus;
  paymentMethod: 'UPI' | 'COD' | 'Card';
  status: BookingStatus;
  assignedPartnerId?: string;
  assignedPartnerName?: string;
  assignedPartnerPhone?: string;
  notes?: string;
  createdAt: string;
  timeline: BookingTimeline[];
}

export interface SubService {
  id: string;
  title: string;
  description: string;
  price: number;
  pricingType: 'fixed' | 'starting' | 'inspection' | 'custom';
  isActive: boolean;
}

export interface ServiceCategory {
  id: string;
  name: string;
  description: string;
  iconName: string;
  imageUrl: string;
  subServicesCount: number;
  isActive: boolean;
  subServices: SubService[];
}

export interface Payment {
  id: string;
  transactionNo: string;
  bookingId: string;
  customerName: string;
  partnerName: string;
  amount: number;
  platformFee: number;
  partnerPayout: number;
  paymentMethod: string;
  status: PaymentStatus;
  timestamp: string;
}

export interface Payout {
  id: string;
  partnerId: string;
  partnerName: string;
  period: string;
  completedBookings: number;
  grossAmount: number;
  commission: number;
  netPayout: number;
  status: 'paid' | 'pending';
  payoutDate: string;
}

export interface TicketMessage {
  id: string;
  sender: 'customer' | 'admin' | 'partner';
  message: string;
  timestamp: string;
}

export interface SupportTicket {
  id: string;
  ticketNo: string;
  customerId: string;
  customerName: string;
  customerPhone: string;
  bookingId?: string;
  issueCategory: string;
  subject: string;
  priority: 'low' | 'medium' | 'high';
  status: 'open' | 'in_progress' | 'resolved' | 'closed';
  assignedAdmin?: string;
  createdAt: string;
  updatedAt: string;
  messages: TicketMessage[];
}

export interface AnalyticsEvent {
  id: string;
  eventName: string;
  categoryName?: string;
  locality?: string;
  timestamp: string;
}

export interface AdminUser {
  id: string;
  name: string;
  email: string;
  phone: string;
  role: AdminRole;
  isActive: boolean;
}

export interface AdminNotification {
  id: string;
  title: string;
  message: string;
  type: 'booking' | 'partner' | 'payment' | 'support';
  timestamp: string;
  isRead: boolean;
  linkTab: string;
}

export interface SearchResultItem {
  id: string;
  title: string;
  subtitle: string;
  type: 'booking' | 'partner' | 'customer' | 'service' | 'payment' | 'ticket';
  linkTab: string;
  badge?: string;
}
