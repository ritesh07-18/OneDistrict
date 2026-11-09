import { Customer, Partner, PartnerApplication, Booking, ServiceCategory, Payment, Payout, SupportTicket, AnalyticsEvent, AdminUser, AdminNotification } from '../types';

export const INITIAL_ADMIN_USERS: AdminUser[] = [
  { id: 'adm-1', name: 'Ritesh Srivastava', email: 'ritesh@onedistrict.in', phone: '9839123456', role: 'super_admin', isActive: true },
  { id: 'adm-2', name: 'Anil Kumar Ops', email: 'ops.anil@onedistrict.in', phone: '9450112233', role: 'ops_admin', isActive: true },
  { id: 'adm-3', name: 'Sanjay Finance', email: 'finance@onedistrict.in', phone: '9792001122', role: 'finance_admin', isActive: true },
  { id: 'adm-4', name: 'Neha Support', email: 'support@onedistrict.in', phone: '9415887766', role: 'support_admin', isActive: true },
];

export const INITIAL_NOTIFICATIONS: AdminNotification[] = [
  { id: 'notif-1', title: 'New Booking Created', message: 'Split AC Jet Servicing booked by Anoop Kumar (#OD-BLP-8801)', type: 'booking', timestamp: '10 mins ago', isRead: false, linkTab: 'bookings' },
  { id: 'notif-2', title: 'Partner Onboarding Application', message: 'Sunil Vishwakarma submitted application for RO Purifier', type: 'partner', timestamp: '25 mins ago', isRead: false, linkTab: 'verification' },
  { id: 'notif-3', title: 'Payment Confirmed', message: '₹599 received via UPI for booking #OD-BLP-8801', type: 'payment', timestamp: '1 hour ago', isRead: true, linkTab: 'payments' },
  { id: 'notif-4', title: 'Customer Ticket Raised', message: 'Anoop Srivastava requested timing shift for #OD-BLP-8801', type: 'support', timestamp: '2 hours ago', isRead: false, linkTab: 'support' },
];

export const INITIAL_CATEGORIES: ServiceCategory[] = [
  {
    id: 'cat-1',
    name: 'Electrician Services',
    description: 'Switchboard repair, wiring, fan & light installation, MCB & fuse repair',
    iconName: 'Zap',
    imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&q=80',
    subServicesCount: 4,
    isActive: true,
    subServices: [
      { id: 'sub-101', title: 'Switch & Socket Replacement', description: 'Modular switch repair and replacement', price: 199, pricingType: 'fixed', isActive: true },
      { id: 'sub-102', title: 'Fan Installation / Repair', description: 'Ceiling or exhaust fan mounting & regulator repair', price: 249, pricingType: 'fixed', isActive: true },
      { id: 'sub-103', title: 'Full House Inspection', description: 'Complete electrical safety audit and load check', price: 399, pricingType: 'inspection', isActive: true },
      { id: 'sub-104', title: 'Inverter & Battery Wiring', description: 'Inverter connection & battery setup', price: 499, pricingType: 'starting', isActive: true },
    ]
  },
  {
    id: 'cat-2',
    name: 'Plumbing Services',
    description: 'Tap repair, pipe leaks, basin installation, water tank cleaning',
    iconName: 'Droplet',
    imageUrl: 'https://images.unsplash.com/photo-1585704032915-c3400ca199e7?w=500&q=80',
    subServicesCount: 3,
    isActive: true,
    subServices: [
      { id: 'sub-201', title: 'Tap & Mixer Fitting', description: 'Tap replacement or washer washer leak fix', price: 149, pricingType: 'fixed', isActive: true },
      { id: 'sub-202', title: 'Water Tank Cleaning (1000L)', description: 'Mechanized vacuum & UV sanitation', price: 799, pricingType: 'fixed', isActive: true },
      { id: 'sub-203', title: 'Blockage Removal', description: 'Drainage pipe or sink clogging removal', price: 299, pricingType: 'starting', isActive: true },
    ]
  },
  {
    id: 'cat-3',
    name: 'Carpentry Services',
    description: 'Door lock repair, furniture assembly, hinge fixing, cabinet repair',
    iconName: 'Hammer',
    imageUrl: 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?w=500&q=80',
    subServicesCount: 3,
    isActive: true,
    subServices: [
      { id: 'sub-301', title: 'Door Lock Repair & Fitting', description: 'Main door mortise lock or latch fitting', price: 299, pricingType: 'fixed', isActive: true },
      { id: 'sub-302', title: 'Furniture Assembly / Repair', description: 'Bed, wardrobe or table hinge adjustment', price: 349, pricingType: 'starting', isActive: true },
      { id: 'sub-303', title: 'Custom Wooden Shelf / Rack', description: 'Wall mounting shelves & woodwork', price: 499, pricingType: 'inspection', isActive: true },
    ]
  },
  {
    id: 'cat-4',
    name: 'RO & Water Purifier',
    description: 'Filter replacement, membrane sanitation, repair & installation',
    iconName: 'Shield',
    imageUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-401', title: 'RO Servicing & Filter Change', description: 'Sediment, carbon & inline filter replacement', price: 499, pricingType: 'starting', isActive: true },
      { id: 'sub-402', title: 'RO Installation / Uninstallation', description: 'Wall mounting and water inlet setup', price: 399, pricingType: 'fixed', isActive: true },
    ]
  },
  {
    id: 'cat-5',
    name: "Women's Salon & Beauty",
    description: 'Facial, waxing, manicure, pedicure, hair spa at home',
    iconName: 'Sparkles',
    imageUrl: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?w=500&q=80',
    subServicesCount: 3,
    isActive: true,
    subServices: [
      { id: 'sub-501', title: 'Glow Facial & Cleanup', description: 'Organic herbal facial for skin brightening', price: 599, pricingType: 'fixed', isActive: true },
      { id: 'sub-502', title: 'Rica Waxing Package', description: 'Full arms, full legs & underarms waxing', price: 799, pricingType: 'fixed', isActive: true },
      { id: 'sub-503', title: 'Pedicure & Manicure Combo', description: 'Relaxing spa pedicure and manicure', price: 699, pricingType: 'fixed', isActive: true },
    ]
  },
  {
    id: 'cat-6',
    name: 'Makeup Services',
    description: 'Bridal makeup, party makeup, engagement look by experts',
    iconName: 'Sparkles',
    imageUrl: 'https://images.unsplash.com/photo-1487412720507-e7ab37603c6f?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-601', title: 'Party Glam Makeup', description: 'HD makeup with hairstyling & saree draping', price: 1999, pricingType: 'starting', isActive: true },
      { id: 'sub-602', title: 'Bridal Makeup Package', description: 'Airbrush bridal makeup & premium draping', price: 6999, pricingType: 'fixed', isActive: true },
    ]
  },
  {
    id: 'cat-7',
    name: 'CCTV & Security',
    description: 'CCTV installation, DVR setup, camera wiring, smart locks',
    iconName: 'Camera',
    imageUrl: 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-701', title: 'CCTV Camera Setup (per camera)', description: 'HD bullet/dome camera mounting & DVR config', price: 349, pricingType: 'fixed', isActive: true },
      { id: 'sub-702', title: 'CCTV Inspection & Repair', description: 'DVR connection fix or wiring fault audit', price: 299, pricingType: 'inspection', isActive: true },
    ]
  },
  {
    id: 'cat-8',
    name: 'AC & Appliance Repair',
    description: 'AC jet service, gas refill, washing machine & fridge repair',
    iconName: 'Wind',
    imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&q=80',
    subServicesCount: 3,
    isActive: true,
    subServices: [
      { id: 'sub-801', title: 'Split AC Foam & Jet Service', description: 'Deep high-pressure water wash of indoor & outdoor units', price: 599, pricingType: 'fixed', isActive: true },
      { id: 'sub-802', title: 'AC Gas Top Up / Refill', description: 'R32 / R410 refrigerant leak fix and charging', price: 1899, pricingType: 'starting', isActive: true },
      { id: 'sub-803', title: 'Washing Machine Checkup', description: 'Drum vibration, drain pump or motor issue audit', price: 299, pricingType: 'inspection', isActive: true },
    ]
  },
  {
    id: 'cat-9',
    name: 'Home Cleaning',
    description: 'Full house deep cleaning, bathroom sanitation, sofa & mattress cleaning',
    iconName: 'Sparkles',
    imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-901', title: 'Bathroom Deep Sanitation', description: 'Tile scrubbing, hard water stain removal & sanitization', price: 399, pricingType: 'fixed', isActive: true },
      { id: 'sub-902', title: 'Sofa Shampooing (5 Seater)', description: 'Fabric injection-extraction deep vacuum cleaning', price: 799, pricingType: 'fixed', isActive: true },
    ]
  },
  {
    id: 'cat-10',
    name: 'Home Painting',
    description: 'Interior wall painting, exterior coating, waterproofing & putty',
    iconName: 'Palette',
    imageUrl: 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-1001', title: 'Single Wall Accent Painting', description: 'Texture or premium emulsion accent wall', price: 1499, pricingType: 'fixed', isActive: true },
      { id: 'sub-1002', title: 'Full House Painting Consultation', description: 'Laser wall measurement & color shade consultation', price: 199, pricingType: 'inspection', isActive: true },
    ]
  },
  {
    id: 'cat-11',
    name: 'Home Improvement',
    description: 'False ceiling, modular kitchen repair, tiling & flooring work',
    iconName: 'Home',
    imageUrl: 'https://images.unsplash.com/photo-1513694203232-719a280e022f?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-1101', title: 'Tile Leakage & Grouting', description: 'Epoxy grout seal for bathroom/kitchen tiles', price: 499, pricingType: 'starting', isActive: true },
      { id: 'sub-1102', title: 'Modular Kitchen Cabinet Repair', description: 'Hydraulic hinge replacement & drawer repair', price: 399, pricingType: 'starting', isActive: true },
    ]
  },
  {
    id: 'cat-12',
    name: "Men's Grooming",
    description: 'Haircut, beard styling, hair color, facial at home for men',
    iconName: 'User',
    imageUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-1201', title: 'Men\'s Haircut & Beard Trim', description: 'Precision haircut with beard shaping', price: 249, pricingType: 'fixed', isActive: true },
      { id: 'sub-1202', title: 'De-Tan Facial for Men', description: 'Skin de-tanning and face massage', price: 499, pricingType: 'fixed', isActive: true },
    ]
  },
  {
    id: 'cat-13',
    name: 'Massage & Spa',
    description: 'Swedish therapy, deep tissue massage, stress relief for men & women',
    iconName: 'Heart',
    imageUrl: 'https://images.unsplash.com/photo-1544161515-4ab6ce6db874?w=500&q=80',
    subServicesCount: 2,
    isActive: true,
    subServices: [
      { id: 'sub-1301', title: 'Stress Relief Body Massage (60 min)', description: 'Relaxing Swedish aroma oil massage', price: 1299, pricingType: 'fixed', isActive: true },
      { id: 'sub-1302', title: 'Deep Tissue Muscle Relief (60 min)', description: 'Targeted deep pressure therapy for back pain', price: 1499, pricingType: 'fixed', isActive: true },
    ]
  }
];

export const INITIAL_CUSTOMERS: Customer[] = [
  {
    id: 'cust-1',
    name: 'Anoop Kumar Srivastava',
    phone: '9839123456',
    email: 'anoop.sriv@gmail.com',
    registrationDate: '2026-10-12',
    totalBookings: 6,
    totalSpent: 3450,
    status: 'active',
    addresses: [
      { id: 'addr-1', label: 'Home', addressLine: 'Plot 42, Civil Lines', city: 'Balrampur Sadar', district: 'Balrampur', pincode: '271201', isDefault: true }
    ]
  },
  {
    id: 'cust-2',
    name: 'Priya Sharma',
    phone: '9450987654',
    email: 'priya.balrampur@yahoo.com',
    registrationDate: '2026-10-18',
    totalBookings: 3,
    totalSpent: 2199,
    status: 'active',
    addresses: [
      { id: 'addr-2', label: 'Home', addressLine: 'Near Railway Station Road', city: 'Balrampur', district: 'Balrampur', pincode: '271201', isDefault: true }
    ]
  },
  {
    id: 'cust-3',
    name: 'Mohd Imran Khan',
    phone: '9792112233',
    email: 'imran.khan.utr@gmail.com',
    registrationDate: '2026-10-25',
    totalBookings: 4,
    totalSpent: 1850,
    status: 'active',
    addresses: [
      { id: 'addr-3', label: 'Shop Address', addressLine: 'Main Market Road', city: 'Utraula', district: 'Balrampur', pincode: '271604', isDefault: true }
    ]
  },
  {
    id: 'cust-4',
    name: 'Dr. Ramesh Chandra Gupta',
    phone: '9415012890',
    email: 'dr.gupta.blp@clinic.in',
    registrationDate: '2026-11-01',
    totalBookings: 2,
    totalSpent: 1298,
    status: 'active',
    addresses: [
      { id: 'addr-4', label: 'Clinic', addressLine: 'Hospital Colony, Near District Hospital', city: 'Balrampur', district: 'Balrampur', pincode: '271201', isDefault: true }
    ]
  }
];

export const INITIAL_PARTNERS: Partner[] = [
  {
    id: 'p-101',
    fullName: 'Ramesh Verma',
    photoUrl: 'https://images.unsplash.com/photo-1540569014015-19a7be504e3a?w=200&q=80',
    phone: '9838011223',
    email: 'ramesh.verma.elec@gmail.com',
    category: 'Electrician Services',
    district: 'Balrampur',
    city: 'Balrampur Sadar',
    rating: 4.9,
    completedJobs: 48,
    isVerified: true,
    isActive: true,
    isOnline: true,
    verificationStatus: 'approved',
    registeredAt: '2026-09-15',
    skills: ['Switch Repair', 'Fan Fitting', 'Inverter Setup'],
    serviceArea: 'Civil Lines, Station Road & Sadar (15 KM)',
    bankAccount: {
      bankName: 'State Bank of India',
      accountNo: '30981234567',
      ifsc: 'SBIN0000028',
      upiId: '9838011223@paytm'
    }
  },
  {
    id: 'p-102',
    fullName: 'Shyam Sundar Plumber',
    photoUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200&q=80',
    phone: '9415443322',
    email: 'shyam.plumbing.blp@gmail.com',
    category: 'Plumbing Services',
    district: 'Balrampur',
    city: 'Tulsipur',
    rating: 4.8,
    completedJobs: 32,
    isVerified: true,
    isActive: true,
    isOnline: false,
    verificationStatus: 'approved',
    registeredAt: '2026-09-20',
    skills: ['Pipe Fitting', 'Tank Sanitation', 'Tap Repair'],
    serviceArea: 'Tulsipur Town & Surrounding Localities (12 KM)',
    bankAccount: {
      bankName: 'Punjab National Bank',
      accountNo: '08120001002345',
      ifsc: 'PUNB0081200',
      upiId: '9415443322@ybl'
    }
  },
  {
    id: 'p-103',
    fullName: 'Sanjay Kumar Carpenter',
    photoUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=200&q=80',
    phone: '9793887766',
    email: 'sanjay.wood.utr@gmail.com',
    category: 'Carpentry Services',
    district: 'Balrampur',
    city: 'Utraula',
    rating: 4.7,
    completedJobs: 21,
    isVerified: true,
    isActive: true,
    isOnline: true,
    verificationStatus: 'approved',
    registeredAt: '2026-10-02',
    skills: ['Lock Repair', 'Cabinet Work', 'Furniture Repair'],
    serviceArea: 'Utraula Main Market & Radius 10 KM',
    bankAccount: {
      bankName: 'Baroda UP Bank',
      accountNo: '5401010009876',
      ifsc: 'BARB0BUPGBX',
      upiId: '9793887766@upi'
    }
  }
];

export const INITIAL_APPLICATIONS: PartnerApplication[] = [
  {
    id: 'app-501',
    partnerId: 'p-201',
    applicationNo: '#APP-BLP-501',
    fullName: 'Sunil Kumar Vishwakarma',
    photoUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=200&q=80',
    phone: '9839998877',
    email: 'sunil.ro.blp@gmail.com',
    category: 'RO & Water Purifier',
    additionalCategories: ['Electrician Services'],
    experienceYears: 4,
    address: 'Near Bhagwati Ganj, Ward No 4',
    district: 'Balrampur',
    city: 'Balrampur Sadar',
    pincode: '271201',
    submittedAt: '2026-11-07T10:30:00Z',
    verificationStatus: 'pending_review',
    documents: [
      { id: 'doc-1', type: 'identity_proof', title: 'Aadhaar Card (Sample Document)', url: 'https://images.unsplash.com/photo-1568602471122-7832951cc4c5?w=500&q=80', status: 'pending' },
      { id: 'doc-2', type: 'address_proof', title: 'Voter ID Card (Sample Document)', url: 'https://images.unsplash.com/photo-1544717305-2782549b5136?w=500&q=80', status: 'pending' }
    ],
    bankAccount: {
      bankName: 'HDFC Bank Balrampur',
      accountNo: '50100234567890',
      ifsc: 'HDFC0002145',
      upiId: '9839998877@hdfc'
    }
  },
  {
    id: 'app-502',
    partnerId: 'p-202',
    applicationNo: '#APP-TLP-502',
    fullName: 'Pooja Beauty Parlour',
    photoUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=200&q=80',
    phone: '9451223344',
    email: 'pooja.beauty.tlp@gmail.com',
    category: "Women's Salon & Beauty",
    additionalCategories: ['Makeup Services'],
    experienceYears: 6,
    address: 'Devipatan Temple Road',
    district: 'Balrampur',
    city: 'Tulsipur',
    pincode: '271208',
    submittedAt: '2026-11-08T14:15:00Z',
    verificationStatus: 'pending_review',
    documents: [
      { id: 'doc-3', type: 'identity_proof', title: 'Aadhaar Card Copy (Sample)', url: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=500&q=80', status: 'pending' },
      { id: 'doc-4', type: 'certificate', title: 'Beauty & Hair Spa Certification', url: 'https://images.unsplash.com/photo-1589829545856-d10d557cf95f?w=500&q=80', status: 'pending' }
    ],
    bankAccount: {
      bankName: 'State Bank of India',
      accountNo: '20491234889',
      ifsc: 'SBIN0001234',
      upiId: '9451223344@sbi'
    }
  }
];

export const INITIAL_BOOKINGS: Booking[] = [
  {
    id: 'b-901',
    bookingNo: 'OD-BLP-8801',
    customerId: 'cust-1',
    customerName: 'Anoop Kumar Srivastava',
    customerPhone: '9839123456',
    serviceTitle: 'Split AC Foam & Jet Service',
    categoryName: 'AC & Appliance Repair',
    subServiceTitle: 'Split AC Foam & Jet Service',
    address: 'Plot 42, Civil Lines, Balrampur Sadar',
    district: 'Balrampur',
    scheduledDate: '2026-11-09',
    scheduledTime: '11:00 AM - 12:00 PM',
    amount: 599,
    paymentStatus: 'paid',
    paymentMethod: 'UPI',
    status: 'assigned',
    assignedPartnerId: 'p-101',
    assignedPartnerName: 'Ramesh Verma',
    assignedPartnerPhone: '9838011223',
    notes: 'Please bring ladder for outdoor unit cleaning.',
    createdAt: '2026-11-09T08:15:00Z',
    timeline: [
      { status: 'Booked', timestamp: '2026-11-09 08:15 AM', note: 'Customer created booking online' },
      { status: 'Assigned', timestamp: '2026-11-09 08:45 AM', note: 'Assigned to partner Ramesh Verma' }
    ]
  },
  {
    id: 'b-902',
    bookingNo: 'OD-BLP-8802',
    customerId: 'cust-2',
    customerName: 'Priya Sharma',
    customerPhone: '9450987654',
    serviceTitle: 'Switch & Socket Replacement',
    categoryName: 'Electrician Services',
    subServiceTitle: 'Switch & Socket Replacement',
    address: 'Near Railway Station Road, Balrampur',
    district: 'Balrampur',
    scheduledDate: '2026-11-09',
    scheduledTime: '02:00 PM - 03:00 PM',
    amount: 199,
    paymentStatus: 'paid',
    paymentMethod: 'UPI',
    status: 'completed',
    assignedPartnerId: 'p-101',
    assignedPartnerName: 'Ramesh Verma',
    assignedPartnerPhone: '9838011223',
    createdAt: '2026-11-08T16:20:00Z',
    timeline: [
      { status: 'Booked', timestamp: '2026-11-08 04:20 PM', note: 'Customer created booking' },
      { status: 'Completed', timestamp: '2026-11-09 02:40 PM', note: 'Work verified & completed' }
    ]
  },
  {
    id: 'b-903',
    bookingNo: 'OD-UTR-8803',
    customerId: 'cust-3',
    customerName: 'Mohd Imran Khan',
    customerPhone: '9792112233',
    serviceTitle: 'Door Lock Repair & Fitting',
    categoryName: 'Carpentry Services',
    subServiceTitle: 'Door Lock Repair & Fitting',
    address: 'Main Market Road, Utraula',
    district: 'Balrampur',
    scheduledDate: '2026-11-10',
    scheduledTime: '10:00 AM - 11:00 AM',
    amount: 299,
    paymentStatus: 'pending',
    paymentMethod: 'COD',
    status: 'pending',
    createdAt: '2026-11-09T09:00:00Z',
    timeline: [
      { status: 'Booked', timestamp: '2026-11-09 09:00 AM', note: 'Awaiting admin partner assignment' }
    ]
  }
];

export const INITIAL_PAYMENTS: Payment[] = [
  {
    id: 'pay-1',
    transactionNo: 'TXN-OD-90112',
    bookingId: 'b-901',
    customerName: 'Anoop Kumar Srivastava',
    partnerName: 'Ramesh Verma',
    amount: 599,
    platformFee: 90,
    partnerPayout: 509,
    paymentMethod: 'UPI / Razorpay',
    status: 'paid',
    timestamp: '2026-11-09 08:15 AM'
  },
  {
    id: 'pay-2',
    transactionNo: 'TXN-OD-90113',
    bookingId: 'b-902',
    customerName: 'Priya Sharma',
    partnerName: 'Ramesh Verma',
    amount: 199,
    platformFee: 30,
    partnerPayout: 169,
    paymentMethod: 'UPI',
    status: 'paid',
    timestamp: '2026-11-08 04:20 PM'
  }
];

export const INITIAL_PAYOUTS: Payout[] = [
  {
    id: 'po-1',
    partnerId: 'p-101',
    partnerName: 'Ramesh Verma',
    period: 'Nov 1 - Nov 7, 2026',
    completedBookings: 6,
    grossAmount: 3450,
    commission: 517,
    netPayout: 2933,
    status: 'paid',
    payoutDate: '2026-11-08'
  }
];

export const INITIAL_SUPPORT_TICKETS: SupportTicket[] = [
  {
    id: 'tick-101',
    ticketNo: 'SUP-BLP-101',
    customerId: 'cust-1',
    customerName: 'Anoop Kumar Srivastava',
    customerPhone: '9839123456',
    bookingId: 'b-901',
    issueCategory: 'Timing Confirmation',
    subject: 'Requesting partner to arrive after 11:30 AM',
    priority: 'medium',
    status: 'open',
    assignedAdmin: 'Neha Support',
    createdAt: '2026-11-09 08:30 AM',
    updatedAt: '2026-11-09 08:30 AM',
    messages: [
      { id: 'm-1', sender: 'customer', message: 'Hello, please confirm if Ramesh Verma can reach at 11:30 AM instead of 11:00 AM.', timestamp: '2026-11-09 08:30 AM' }
    ]
  }
];

export const INITIAL_ANALYTICS_EVENTS: AnalyticsEvent[] = [
  { id: 'evt-1', eventName: 'category_view', categoryName: 'Electrician Services', locality: 'Civil Lines', timestamp: '2026-11-09T08:00:00Z' },
  { id: 'evt-2', eventName: 'category_view', categoryName: 'AC & Appliance Repair', locality: 'Civil Lines', timestamp: '2026-11-09T08:10:00Z' },
  { id: 'evt-3', eventName: 'booking_completed', categoryName: 'Electrician Services', locality: 'Station Road', timestamp: '2026-11-09T08:40:00Z' }
];
