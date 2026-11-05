# OneDistrict - Project Directory Structure

```
lib/
├── app/                  # App routes, navigator controller, and notification wrappers
├── config/               # Supabase and Mapbox configuration
├── core/                 # Shared core utilities, theme, constants, widgets, and services
│   ├── constants/        # App constants, category definitions
│   ├── services/         # Analytics tracker, Razorpay checkout, FCM, auto notifications
│   ├── theme/            # OneDistrict color palette, typography, and decorations
│   └── widgets/          # Shared loaders, image skeletons, responsive content containers
├── features/             # Modular feature domain components
│   ├── admin/            # Admin Web Portal and Founders route screens
│   ├── auth/             # Login, signup, and authentication gate
│   ├── home/             # Primary home screen and banner services
│   ├── location/         # User location provider, map preview, and locality selector
│   ├── profile/          # Profile screen, legal documents, account deletion, support
│   └── test_home/        # Home services catalog, store, dynamic booking, and admin views
│       ├── admin/views/  # All Bookings, Analytics, Categories, Pricing, Deletions
│       ├── data/         # Catalog data, mock data, and store singletons
│       ├── models/       # Data models for bookings, services, quotations, analytics
│       └── screens/      # Dashboard, category details, dynamic booking, tracker
```
