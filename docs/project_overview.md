# OneDistrict - Project Overview

OneDistrict is a district-level super application for local home services, business listings, property discovery, vehicle classifieds, and event tickets.

## Architecture
- **Framework:** Flutter Web & Mobile (Android/iOS)
- **Backend & Auth:** Supabase PostgreSQL Database, Auth & Realtime Subscriptions
- **Payments:** Razorpay Server-Verified Integration
- **State Management:** Provider & ChangeNotifier Store (`TestHomeStore`)
- **Location Services:** GeoQuery & Device Geolocator Service
- **Analytics:** Integrated `AnalyticsTracker` & Tap Heatmap System

## Primary Application Portals
1. **Customer App:** Multi-category home service discovery, dynamic booking workflows, cart checkout, tracking, and account management.
2. **Admin Operations Portal (`/founders` or `AdminWebPortal`):** Centralized operations table, partner assignment, category/service ON/OFF controls, sub-service price management, user behavior analytics, and account deletion request processing.
3. **Partner/Technician Dashboard:** Job assignment acceptance, status updates, site inspection reports, and material estimate submissions.
