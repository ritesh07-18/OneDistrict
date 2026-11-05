# Google Play Store Readiness Audit & Declaration Report

## 1. Compliance Audit Summary
- **App Name:** OneDistrict
- **Target Android Version:** Android 14 (API Level 34)
- **Primary Package Name:** `com.onedistrict.app`
- **Audit Date:** November 2026

## 2. Mandatory URL Declarations
- **Privacy Policy URL:** `https://onedistrict.in/privacy-policy/`
- **Account Deletion URL:** `https://onedistrict.in/delete-account/`
- **Official Support Email:** `ritesh@onedistrict.in`
- **Support Helpline Phone:** `+917398500509`

## 3. Play Console Data Safety Declarations

| Data Type | Purpose | Shared / Collected | Security Practice |
|---|---|---|---|
| **Name & Contact (Phone, Email)** | Account management & service fulfillment | Shared with assigned partner only | Transmitted via HTTPS |
| **Service Address & Locality** | Doorstep home service delivery | Shared with assigned partner only | Transmitted via HTTPS |
| **Payment Info (Razorpay)** | Service booking payment | Processed directly via Razorpay SDK | Encrypted tokenization |
| **App Interactions & Analytics** | Experience optimization & heatmaps | Anonymous analytics only | Anonymous Session IDs |

## 4. App Permission Audit
- `android.permission.INTERNET`: Required for Supabase, Razorpay, and API communication.
- `android.permission.ACCESS_FINE_LOCATION`: Required for locality auto-detection in service address selection.
- `android.permission.CAMERA` / `READ_MEDIA_IMAGES`: Optional for uploading photo reference attachments for repairs/painting.
