import 'package:flutter/material.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Text(
          '''
# Terms & Conditions – OneDistrict

Last Updated: June 2026

These Terms and Conditions apply to the OneDistrict website and mobile application.

By using OneDistrict, you agree to these Terms.

## Platform Nature

OneDistrict is an online listing and discovery platform that enables users to publish and browse listings related to properties, businesses, vehicles, services, and local opportunities.

OneDistrict acts solely as a technology platform.

## User Responsibility

Users are solely responsible for:

* The accuracy of their listings
* Property ownership claims
* Pricing information
* Uploaded content and images
* Compliance with applicable laws

Users must ensure that all information submitted is truthful, lawful, and does not infringe upon the rights of others.

## No Verification Guarantee

OneDistrict does not guarantee, certify, verify, endorse, or validate:

* Property ownership
* Legal status of properties
* Government approvals
* Licenses
* Business registrations
* User identities
* Listing accuracy

Users must independently verify all information before making decisions.

## No Brokerage or Agency Relationship

OneDistrict is not a real estate broker, property dealer, legal advisor, consultant, financial institution, escrow service, or agent of any user.

The platform only facilitates discovery and communication.

## Transactions and Payments

All transactions occur directly between users.

OneDistrict is not responsible for:

* Payments
* Refunds
* Property transfers
* Registrations
* Documentation
* Legal disputes
* Fraudulent transactions

Users are encouraged to conduct independent verification and seek professional advice where necessary.

## Prohibited Content

Users must not post:

* Illegal content
* Fraudulent listings
* Misleading information
* Offensive material
* Spam
* Copyright-infringing content

## Listing Moderation

OneDistrict reserves the right to:

* Review listings
* Reject listings
* Remove listings
* Suspend accounts
* Permanently ban users

without prior notice where necessary.

## Limitation of Liability

To the maximum extent permitted by law, OneDistrict shall not be liable for any direct, indirect, incidental, consequential, financial, legal, or property-related losses arising from use of the platform.

## Account Suspension

Accounts may be suspended or terminated for violations of these Terms.

## Changes to Terms

We may update these Terms from time to time. Continued use of the platform constitutes acceptance of updated Terms.

## Contact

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