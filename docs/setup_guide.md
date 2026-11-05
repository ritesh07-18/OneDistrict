# OneDistrict - Local Setup & Build Guide

## Prerequisites
- Flutter SDK `^3.12.0`
- Dart SDK `^3.12.0`
- PowerShell (Windows) or Terminal (macOS/Linux)

## Environment Setup
1. Copy `.env.example` to `.env`:
   ```bash
   cp .env.example .env
   ```
2. Configure your Supabase URL, Anon Key, and Razorpay Key ID in `.env`.

## Dependency Installation
```bash
flutter pub get
```

## Running Locally
```bash
# Run Web
flutter run -d chrome

# Run Android
flutter run -d android
```

## Production Web Release Build
Run the automated build script:
```powershell
powershell -File tool/build_web.ps1
```
The script compiles `main.dart` for web with environment variables baked in and outputs to `build/web/`.
Copy `build/web/*` to repo root for Hostinger web hosting.
