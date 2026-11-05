import 'package:flutter/material.dart';

class TestCategoryItem {
  final String id;
  final String name;
  final String illustrationUrl;
  final String description;
  final List<String> keywords;
  bool isEnabled;

  TestCategoryItem({
    required this.id,
    required this.name,
    required this.illustrationUrl,
    required this.description,
    this.keywords = const [],
    this.isEnabled = true,
  });
}

class TestSubcategoryItem {
  final String id;
  final String name;
  final String categoryName;
  final IconData? icon;

  const TestSubcategoryItem({
    required this.id,
    required this.name,
    required this.categoryName,
    this.icon,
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
  String duration;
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
    this.unitLabel = 'per visit',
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
  final String slotName; // '10:00 AM - 12:00 PM'
  final bool isEnabled;

  const ServiceTimeSlot({
    required this.id,
    required this.slotName,
    this.isEnabled = true,
  });
}

class TestBookingQuestion {
  final String id;
  final String categoryName;
  final String questionText;
  final String questionType; // 'single_choice', 'multi_choice', 'text'
  final List<String> options;

  const TestBookingQuestion({
    required this.id,
    required this.categoryName,
    required this.questionText,
    required this.questionType,
    required this.options,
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
    this.isAvailable = true,
    this.coverageArea = 'Balrampur & Nearby 15km',
  });
}

class TestQuotationItem {
  final String name;
  final double cost;
  final bool isMaterial;

  String get title => name;

  const TestQuotationItem({
    required this.name,
    required this.cost,
    this.isMaterial = false,
  });
}

class TestQuotation {
  final String quotationId;
  final String bookingId;
  final String technicianName;
  final String problemIdentified;
  final double laborFee;
  final double materialsCost;
  final double additionalCharges;
  final double totalAmount;
  final String expectedCompletionTime;
  final List<TestQuotationItem> items;
  String status; // 'Pending Approval', 'Approved', 'Rejected'

  double get materialCost => materialsCost;
  double get labourCharges => laborFee;

  TestQuotation({
    required this.quotationId,
    required this.bookingId,
    required this.technicianName,
    required this.problemIdentified,
    required this.laborFee,
    required this.materialsCost,
    required this.additionalCharges,
    required this.totalAmount,
    required this.expectedCompletionTime,
    this.items = const [],
    this.status = 'Pending Approval',
  });
}

class TestBookingMaterialItem {
  final String id;
  final String bookingId;
  final String itemName;
  final double estimatedCost;
  final int quantity;
  String status; // 'pending' | 'approved' | 'rejected'

  TestBookingMaterialItem({
    required this.id,
    required this.bookingId,
    required this.itemName,
    required this.estimatedCost,
    this.quantity = 1,
    this.status = 'pending',
  });
}

class TestServiceReview {
  final String id;
  final String bookingId;
  final int rating;
  final String? reviewText;
  final DateTime createdAt;

  TestServiceReview({
    required this.id,
    required this.bookingId,
    required this.rating,
    this.reviewText,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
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
    this.paymentStatus = 'verified',
    this.confirmedSlot,
    List<TestBookingMaterialItem>? materials,
    this.review,
  }) : materials = materials ?? [];
}

class CartItem {
  final TestSubService service;
  int quantity;

  CartItem({
    required this.service,
    this.quantity = 1,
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

class TestActivityLogEntry {
  final String id;
  final String adminUser;
  final String action;
  final String details;
  final DateTime timestamp;
  final String? relatedRecordId;

  TestActivityLogEntry({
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
  final double minOrderValue;
  final double discountAmount;
  final bool isActive;

  const TestCoupon({
    required this.code,
    required this.title,
    required this.minOrderValue,
    required this.discountAmount,
    this.isActive = true,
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

  TestPriceHistoryEntry({
    required this.serviceId,
    required this.serviceName,
    required this.previousPrice,
    required this.newPrice,
    required this.changedBy,
    required this.timestamp,
    required this.reason,
  });
}

class TestSupportMessage {
  final String id;
  final String chatId;
  final String senderType; // 'customer' | 'admin'
  final String senderId;
  final String senderName;
  final String messageText;
  bool isRead;
  final DateTime timestamp;

  TestSupportMessage({
    required this.id,
    required this.chatId,
    required this.senderType,
    required this.senderId,
    required this.senderName,
    required this.messageText,
    this.isRead = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class TestSupportChat {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  String? bookingId;
  String status; // 'open' | 'resolved'
  String lastMessage;
  DateTime lastMessageTime;
  int unreadAdminCount;
  int unreadUserCount;
  List<TestSupportMessage> messages;

  TestSupportChat({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.bookingId,
    this.status = 'open',
    required this.lastMessage,
    required this.lastMessageTime,
    this.unreadAdminCount = 0,
    this.unreadUserCount = 0,
    required this.messages,
  });
}
