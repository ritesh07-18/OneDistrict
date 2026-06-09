import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Text(
          '''
# Privacy Policy – OneDistrict

Last Updated: June 2026

This Privacy Policy applies to the OneDistrict website and mobile application ("OneDistrict", "we", "our", or "us").

OneDistrict is a local marketplace platform that allows users to discover, post, and connect regarding properties, businesses, vehicles, services, and other local opportunities within their district.

## Information We Collect

We may collect the following information:

* Name
* Phone number
* Email address (if provided)
* Property and listing details
* Images uploaded by users
* Location and district information
* Device and usage information necessary for app functionality

## How We Use Information

We use collected information to:

* Create and manage user accounts
* Display listings to other users
* Facilitate communication between buyers and sellers
* Improve platform performance and user experience
* Detect spam, fraud, abuse, or policy violations
* Provide customer support

## User Listings

Information submitted through listings, including titles, descriptions, images, phone numbers, and locations, may be visible to other users of the platform.

Users are responsible for ensuring that the information they publish is accurate and lawful.

## Property and Listing Verification

OneDistrict does not independently verify the ownership, legality, authenticity, pricing, condition, approvals, permissions, documentation, or accuracy of listings published by users.

Users are solely responsible for conducting their own due diligence before entering into any transaction.

## Transactions

OneDistrict is not a buyer, seller, broker, agent, financial institution, legal advisor, or party to any transaction.

All negotiations, inspections, payments, agreements, registrations, transfers, and transactions occur directly between users.

OneDistrict is not responsible for any loss, dispute, fraud, misrepresentation, damages, or legal issues arising from user interactions or transactions.

## Data Security

We take reasonable measures to protect user information. However, no system can guarantee absolute security, and users provide information at their own risk.

## Third-Party Services

We may use third-party services, including cloud and authentication providers, to operate the platform.

## Account Deletion

Users may request deletion of their account and associated profile information by contacting us at:

[ritesh@onedistrict.in](mailto:ritesh@onedistrict.in)

Deletion requests are generally processed within 7 business days.

## Changes to this Policy

We may update this Privacy Policy from time to time. Continued use of OneDistrict after changes constitutes acceptance of the updated policy.

## Contact Us

For questions regarding this Privacy Policy, contact:

Email: [ritesh@onedistrict.in](mailto:ritesh@onedistrict.in)

Website: https://onedistrict.in

''',
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
          ),
        ),
      ),
    );
  }
}