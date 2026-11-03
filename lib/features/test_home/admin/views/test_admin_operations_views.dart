import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

// --- 1. Professionals Management View ---
class TestAdminProfessionalsView extends StatelessWidget {
  const TestAdminProfessionalsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final partners = TestHomeStore.instance.professionals;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Verified Partner Database & Skill Approvals', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
            const SizedBox(height: 16),
            ...partners.map((pro) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder), boxShadow: TestDecorations.cardShadow),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 28, backgroundImage: NetworkImage(pro.avatarUrl)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pro.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            Text('${pro.specialization} • ${pro.coverageArea}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                            Text('★ ${pro.rating} Rating • ${pro.completedJobs} Jobs Completed', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
                          ],
                        ),
                      ),
                      Switch(value: pro.isAvailable, activeThumbColor: TestColors.navy, onChanged: (_) {}),
                    ],
                  ),
                )),
          ],
        );
      },
    );
  }
}

// --- 2. Hybrid Assignment Management View ---
class TestAdminAssignmentsView extends StatelessWidget {
  const TestAdminAssignmentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final unassigned = TestHomeStore.instance.bookings.where((b) => b.assignedProfessional == null).toList();
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Hybrid Professional Assignment & Auto-Recommendation Engine', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
            const SizedBox(height: 16),
            if (unassigned.isEmpty)
              const Text('All current customer bookings have assigned professionals.', style: TextStyle(fontSize: 13, color: TestColors.textMuted))
            else
              ...unassigned.map((b) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${b.id} • ${b.serviceName}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              Text('Locality: ${b.address}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            TestHomeStore.instance.assignProfessional(b.id, TestHomeStore.instance.professionals.first);
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                          child: const Text('Auto-Assign Ramesh Kumar'),
                        ),
                      ],
                    ),
                  )),
          ],
        );
      },
    );
  }
}

// --- 3. Quotations Management View ---
class TestAdminQuotationsView extends StatelessWidget {
  const TestAdminQuotationsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final quotations = TestHomeStore.instance.bookings.where((b) => b.quotation != null).map((b) => b.quotation!).toList();
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Technician Quotations & Customer Approval Review', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
            const SizedBox(height: 16),
            ...quotations.map((q) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Quotation #${q.quotationId} (Booking: ${q.bookingId})', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy)),
                          Text(q.status, style: const TextStyle(fontWeight: FontWeight.w800, color: TestColors.black)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Problem: ${q.problemIdentified}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      Text('Total Amount: ₹${q.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: TestColors.navy)),
                    ],
                  ),
                )),
          ],
        );
      },
    );
  }
}

// --- 4. Customers Management View ---
class TestAdminCustomersView extends StatelessWidget {
  const TestAdminCustomersView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Registered Customers Database', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const ListTile(
            leading: CircleAvatar(backgroundColor: TestColors.navy, child: Text('U', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
            title: Text('OneDistrict Customer', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('+91 98765 43210 • Civil Lines, Balrampur'),
            trailing: Text('3 Bookings', style: TextStyle(fontWeight: FontWeight.w800, color: TestColors.navy)),
          ),
        ),
      ],
    );
  }
}

// --- 5. Service Areas View ---
class TestAdminServiceAreasView extends StatelessWidget {
  const TestAdminServiceAreasView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Service Areas & Locality Coverage Control', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Primary District: Balrampur, Uttar Pradesh', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              SizedBox(height: 6),
              Text('Covered Localities: Civil Lines, Main Market, Station Road, Hospital Colony, Balrampur Sadar', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

// --- 6. Availability View ---
class TestAdminAvailabilityView extends StatelessWidget {
  const TestAdminAvailabilityView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Capacity & Time Slot Scheduling', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Daily Time Slots: 09:00 AM - 08:00 PM', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('Maximum Concurrent Capacity: 5 Bookings per slot', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

// --- 7. Offers & Coupons View ---
class TestAdminCouponsView extends StatelessWidget {
  const TestAdminCouponsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final coupons = TestHomeStore.instance.coupons;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Promotional Offers & Discount Coupons', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
            const SizedBox(height: 16),
            ...coupons.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
                  child: ListTile(
                    leading: const Icon(Icons.confirmation_number_rounded, color: TestColors.navy, size: 28),
                    title: Text('${c.code} • ${c.title}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    subtitle: Text('Min Order: ₹${c.minOrderValue.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                    trailing: Switch(value: c.isActive, activeThumbColor: TestColors.navy, onChanged: (_) {}),
                  ),
                )),
          ],
        );
      },
    );
  }
}

// --- 8. Payments & Refunds View ---
class TestAdminPaymentsView extends StatelessWidget {
  const TestAdminPaymentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Payments Ledger & Server Verification', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const ListTile(
            leading: Icon(Icons.payment_rounded, color: TestColors.navy),
            title: Text('TXN-90812 • ₹1,249 Confirmed Advance', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('Payment Gateway: Razorpay Test Mode • Verified Server-Side'),
          ),
        ),
      ],
    );
  }
}

// --- 9. Reviews View ---
class TestAdminReviewsView extends StatelessWidget {
  const TestAdminReviewsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Customer Feedback & Review Moderation', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const ListTile(
            title: Text('★ 5.0 - "Excellent AC Foam Jet Servicing! On time and clean."', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            subtitle: Text('By Verified Customer on AC & Appliance Repair'),
          ),
        ),
      ],
    );
  }
}

// --- 10. Notifications View ---
class TestAdminNotificationsView extends StatelessWidget {
  const TestAdminNotificationsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Notification Templates & Automated Triggers', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Template: Booking Confirmation Push Notification', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('"Your OneDistrict booking {{booking_id}} for {{service_name}} is confirmed."', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

// --- 11. Reports & Analytics View ---
class TestAdminAnalyticsView extends StatelessWidget {
  const TestAdminAnalyticsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Downloadable Reports & Revenue Analytics', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Downloading Bookings_Report.csv...'), backgroundColor: TestColors.navy),
                );
              },
              icon: const Icon(Icons.download_rounded),
              label: const Text('Export CSV Report'),
              style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
            ),
          ],
        ),
      ],
    );
  }
}

// --- 12. Settings & Roles View ---
class TestAdminSettingsView extends StatelessWidget {
  const TestAdminSettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Role Permissions & Security Settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Active Admin Role: Founder / Super Admin', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              SizedBox(height: 4),
              Text('Permissions: Full Catalogue Control, Pricing Modification, Partner Verification, Financial Ledger Access', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

// --- 13. Activity Logs View ---
class TestAdminActivityLogsView extends StatelessWidget {
  const TestAdminActivityLogsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final logs = TestHomeStore.instance.activityLogs;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('System Activity Logs & Audit Trail', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
            const SizedBox(height: 16),
            ...logs.map((log) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: TestColors.cardBorder)),
                  child: ListTile(
                    title: Text('${log.id} • ${log.action}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    subtitle: Text('${log.details}\nBy: ${log.adminUser}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                  ),
                )),
          ],
        );
      },
    );
  }
}
