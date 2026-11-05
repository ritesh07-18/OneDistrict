import 'package:flutter/material.dart';

class ServiceProcessStep {
  final int stepNumber;
  final String title;
  final String description;

  const ServiceProcessStep({
    required this.stepNumber,
    required this.title,
    required this.description,
  });
}

class TestCategoryItem {
  final String id;
  final String name;
  final String illustrationUrl;
  final String description;
  final List<String> keywords;
  bool isEnabled;
  bool isFeatured;
  int sortOrder;

  TestCategoryItem({
    required this.id,
    required this.name,
    required this.illustrationUrl,
    required this.description,
    this.keywords = const [],
    this.isEnabled = true,
    this.isFeatured = true,
    this.sortOrder = 0,
  });
}

class TestSubcategoryItem {
  final String id;
  final String name;
  final String categoryName;
  final IconData icon;
  bool isEnabled;

  TestSubcategoryItem({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.icon,
    this.isEnabled = true,
  });
}

class TestBannerItem {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String ctaText;
  final String? targetCategory;

  const TestBannerItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.ctaText,
    this.targetCategory,
  });
}

class TestSpotlightItem {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String categoryName;

  const TestSpotlightItem({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.categoryName,
  });
}

class TestPopularService {
  final String id;
  final String name;
  final String categoryName;
  final String imageUrl;
  final double startingPrice;
  final double rating;
  final int ratingCount;
  final String duration;
  final String description;

  const TestPopularService({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.imageUrl,
    required this.startingPrice,
    required this.rating,
    required this.ratingCount,
    required this.duration,
    required this.description,
  });
}

class TestSubService {
  final String id;
  final String name;
  final String categoryName;
  final String subcategoryName;
  final String imageUrl;
  final String description;
  double startingPrice;
  double? previousPrice;
  final String unitLabel;
  final String pricingType; // 'fixed', 'starting', 'per_unit', 'per_bhk', 'per_sqft'
  final List<String> whatsIncluded;
  final List<String> whatsExcluded;
  final String duration;
  final List<ServiceProcessStep> processSteps;
  final List<String> pleaseNote;
  final String? discountLabel;
  bool isEnabled;

  TestSubService({
    required this.id,
    required this.name,
    required this.categoryName,
    this.subcategoryName = 'General',
    required this.imageUrl,
    required this.description,
    required this.startingPrice,
    this.previousPrice,
    this.unitLabel = 'per service',
    this.pricingType = 'starting',
    this.whatsIncluded = const [],
    this.whatsExcluded = const [],
    this.duration = '45 mins',
    this.processSteps = const [],
    this.pleaseNote = const [],
    this.discountLabel,
    this.isEnabled = true,
  });
}

class CartItem {
  final TestSubService service;
  int quantity;
  Map<String, dynamic> answers;

  CartItem({
    required this.service,
    this.quantity = 1,
    this.answers = const {},
  });
}

class TestBookingQuestion {
  final String id;
  final String categoryName;
  final String questionText;
  final String questionType; // 'single_choice', 'multi_choice', 'number', 'text', 'photo'
  final List<String> options;
  final bool isRequired;

  const TestBookingQuestion({
    required this.id,
    required this.categoryName,
    required this.questionText,
    required this.questionType,
    this.options = const [],
    this.isRequired = true,
  });
}

class TestProfessional {
  final String id;
  final String name;
  final String phone;
  final String avatarUrl;
  final String specialization;
  final double rating;
  final int completedJobs;
  final bool isVerified;
  bool isAvailable;
  final String coverageArea;

  TestProfessional({
    required this.id,
    required this.name,
    required this.phone,
    required this.avatarUrl,
    required this.specialization,
    required this.rating,
    required this.completedJobs,
    this.isVerified = true,
    this.isAvailable = true,
    this.coverageArea = 'Central District & Civil Lines',
  });
}

class TestQuotationItem {
  final String title;
  final double cost;
  final bool isMaterial;

  const TestQuotationItem({
    required this.title,
    required this.cost,
    this.isMaterial = false,
  });
}

class TestQuotation {
  final String quotationId;
  final String bookingId;
  final String serviceName;
  final String problemIdentified;
  final List<TestQuotationItem> items;
  final double materialCost;
  final double labourCharges;
  final double additionalCharges;
  final double totalAmount;
  final String expectedCompletionTime;
  String status; // 'Pending Approval', 'Approved', 'Rejected'

  TestQuotation({
    required this.quotationId,
    required this.bookingId,
    required this.serviceName,
    required this.problemIdentified,
    required this.items,
    required this.materialCost,
    required this.labourCharges,
    required this.additionalCharges,
    required this.totalAmount,
    required this.expectedCompletionTime,
    this.status = 'Pending Approval',
  });
}

class TestBookingItem {
  final String id;
  final String serviceName;
  final String categoryName;
  final String subcategoryName;
  final String imageUrl;
  final DateTime bookingDate;
  final String timeSlot;
  final String address;
  double price;
  String status;

  final bool isInspectionBooking;
  Map<String, dynamic> answers;
  TestQuotation? quotation;
  TestProfessional? assignedProfessional;
  String? inspectionNotes;
  List<String> completionPhotos;
  List<String> customerPhotos;
  String procurementChoice; // 'customer_provided' | 'electrician_provided'
  double inspectionFee;
  String paymentStatus; // 'pending' | 'verified' | 'failed'
  String? confirmedSlot;
  List<TestBookingMaterialItem> materials;
  TestServiceReview? review;

  TestBookingItem({
    required this.id,
    required this.serviceName,
    required this.categoryName,
    this.subcategoryName = 'General',
    required this.imageUrl,
    required this.bookingDate,
    required this.timeSlot,
    required this.address,
    required this.price,
    required this.status,
    this.isInspectionBooking = false,
    this.answers = const {},
    this.quotation,
    this.assignedProfessional,
    this.inspectionNotes,
    this.completionPhotos = const [],
    this.customerPhotos = const [],
    this.procurementChoice = 'electrician_provided',
    this.inspectionFee = 99.0,
    this.paymentStatus = 'pending',
    this.confirmedSlot,
    this.materials = const [],
    this.review,
  });
}

class TestPriceHistoryEntry {
  final String serviceId;
  final String serviceName;
  final double previousPrice;
  final double newPrice;
  final String changedBy;
  final DateTime timestamp;
  final String reason;

  const TestPriceHistoryEntry({
    required this.serviceId,
    required this.serviceName,
    required this.previousPrice,
    required this.newPrice,
    required this.changedBy,
    required this.timestamp,
    required this.reason,
  });
}

class TestActivityLogEntry {
  final String id;
  final String adminUser;
  final String action;
  final String details;
  final DateTime timestamp;
  final String? relatedRecordId;

  const TestActivityLogEntry({
    required this.id,
    required this.adminUser,
    required this.action,
    required this.details,
    required this.timestamp,
    this.relatedRecordId,
  });
}

class TestCoupon {
  final String code;
  final String title;
  final double discountAmount;
  final bool isPercentage;
  final double minOrderValue;
  final DateTime expiryDate;
  bool isActive;

  TestCoupon({
    required this.code,
    required this.title,
    required this.discountAmount,
    this.isPercentage = false,
    this.minOrderValue = 299.0,
    required this.expiryDate,
    this.isActive = true,
  });
}

class TestTrustItem {
  final String title;
  final String subtitle;
  final IconData icon;

  const TestTrustItem({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class ServiceTimeSlot {
  final String id;
  final String slotName;
  final bool isEnabled;

  const ServiceTimeSlot({
    required this.id,
    required this.slotName,
    this.isEnabled = true,
  });
}

class TestBookingMaterialItem {
  final String id;
  final String bookingId;
  final String itemName;
  final double estimatedCost;
  final int quantity;
  final String providerType; // 'customer' | 'electrician'
  String status; // 'pending' | 'approved' | 'rejected'
  final String? notes;

  TestBookingMaterialItem({
    required this.id,
    required this.bookingId,
    required this.itemName,
    required this.estimatedCost,
    this.quantity = 1,
    this.providerType = 'electrician',
    this.status = 'pending',
    this.notes,
  });
}

class TestServiceReview {
  final String id;
  final String bookingId;
  final int rating;
  final String? reviewText;
  final DateTime? createdAt;

  const TestServiceReview({
    required this.id,
    required this.bookingId,
    required this.rating,
    this.reviewText,
    this.createdAt,
  });
}

class CombinedServiceCardItem {
  final String id;
  final String name;
  final String imageUrl;
  final String targetCategory;
  final String? targetServiceId;

  const CombinedServiceCardItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.targetCategory,
    this.targetServiceId,
  });
}

class CombinedServiceGroup {
  final String id;
  final String title;
  final List<CombinedServiceCardItem> items;

  const CombinedServiceGroup({
    required this.id,
    required this.title,
    required this.items,
  });
}
