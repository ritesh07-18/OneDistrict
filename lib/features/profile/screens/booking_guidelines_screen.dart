import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class BookingGuidelinesScreen extends StatelessWidget {
  const BookingGuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: const Text('Service Booking Guidelines', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: TestColors.navy.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.assignment_turned_in_rounded, color: TestColors.navy, size: 32),
                  ),
                  const SizedBox(height: 12),
                  const Text('How OneDistrict Service Booking Works', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: TestColors.black)),
                  const SizedBox(height: 4),
                  const Text('Step-by-step guide for booking, material estimates, partner visits, and payments.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Step 1
            _stepTile(
              stepNumber: '1',
              title: 'Select Service & Answer Specific Questions',
              description: 'Choose your required category (e.g. Electrician, AC Repair, Cleaning, Painting) and provide quick details about your appliance brand, property size, or wall condition.',
            ),

            // Step 2
            _stepTile(
              stepNumber: '2',
              title: 'Confirm Location & Preferred Time Slot',
              description: 'Confirm your home address in Balrampur / district locality and select a convenient 2-hour schedule slot.',
            ),

            // Step 3
            _stepTile(
              stepNumber: '3',
              title: 'Material Procurement & Quotations',
              description: 'For standard repairs, specify if you will provide spare parts or if the partner should arrange materials. For complex jobs (e.g. Painting), the technician performs a site survey and submits an itemized estimate for your approval.',
            ),

            // Step 4
            _stepTile(
              stepNumber: '4',
              title: 'Verified Professional Arrival',
              description: 'OneDistrict assigns a background-verified local professional carrying proper disinfected tools and single-use hygienic sheets.',
            ),

            // Step 5
            _stepTile(
              stepNumber: '5',
              title: 'Service Inspection, Completion & Safety Warranty',
              description: 'Once work is completed to your satisfaction, status is updated and payment is processed securely via Razorpay or confirmed advance. Covered by OneDistrict quality promise.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepTile({required String stepNumber, required String title, required String description}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TestColors.cardBorder),
        boxShadow: TestDecorations.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: TestColors.navy,
            child: Text(stepNumber, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: TestColors.black)),
                const SizedBox(height: 4),
                Text(description, style: const TextStyle(fontSize: 12, color: TestColors.textMuted, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
