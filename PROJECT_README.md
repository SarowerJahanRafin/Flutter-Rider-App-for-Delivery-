# Food Delivery Rider App - Complete Project

A full-stack food delivery rider management system with FastAPI backend, Next.js admin frontend, and Flutter mobile app.

## Project Structure

```
supabase/
├── backend/              # FastAPI backend
│   ├── main.py          # Main API with auth and order management
│   ├── requirements.txt  # Python dependencies
│   └── database_schema.sql  # Database schema for Supabase
├── frontend/            # Next.js admin frontend
│   ├── app/             # Next.js app directory
│   │   ├── admin/       # Admin dashboard for order management
│   │   └── ...
│   └── ...
└── flutter_rider_app/    # Flutter mobile app for riders
    ├── lib/
    │   ├── screens/     # App screens
    │   └── services/    # API and auth services
    └── ...
```

## Features

### Backend (FastAPI)
- ✅ User authentication (Signup/Login/Logout)
- ✅ Role-based access control (admin vs rider)
- ✅ Order management (Create, Assign, Accept, Reject)
- ✅ Delivery status tracking
- ✅ Rider management
- ✅ RESTful API with Supabase integration

### Admin Frontend (Next.js)
- ✅ User authentication
- ✅ Create orders with restaurant and delivery addresses
- ✅ Assign orders to riders
- ✅ View all orders and their status
- ✅ Beautiful UI with Tailwind CSS

### Rider App (Flutter)
- ✅ Rider authentication
- ✅ View assigned orders
- ✅ Accept/Reject order requests
- ✅ Update delivery status (Reached Restaurant, Picked Food, Out for Delivery, etc.)
- ✅ Google Maps integration for routing
- ✅ Modern Material Design 3 UI

## Setup Instructions

### 1. Database Setup

Run the SQL script in your Supabase SQL Editor:
```sql
-- See backend/database_schema.sql
```

### 2. Backend Setup

```bash
cd backend
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
pip install -r requirements.txt

# Create .env file with your Supabase credentials
# SUPABASE_URL=your_url
# SUPABASE_KEY=your_key
# SUPABASE_SERVICE_KEY=your_service_role_key  # required for admin endpoints

uvicorn main:app --reload
```

Backend runs on `http://localhost:8000`

### 3. Admin Frontend Setup

```bash
cd frontend
npm install

# Create .env.local
# NEXT_PUBLIC_API_URL=http://localhost:8000

npm run dev
```

Admin frontend runs on `http://localhost:3000`

### 4. Flutter App Setup

```bash
cd flutter_rider_app
flutter pub get

# Update API URL in lib/services/api_service.dart
# For Android Emulator: http://10.0.2.2:8000
# For iOS Simulator: http://localhost:8000
# For Physical Device: http://YOUR_COMPUTER_IP:8000

flutter run
```

## API Endpoints

### Authentication
- `POST /auth/signup` - Sign up new user
- `POST /auth/login` - Login user
- `POST /auth/logout` - Logout user
- `GET /auth/profile` - Get user profile

### Orders
- `POST /orders` - Create new order (Admin)
- `GET /orders` - Get orders (filtered by status/rider)
- `GET /orders/{id}` - Get specific order
- `POST /orders/{id}/assign` - Assign order to rider (Admin)
- `POST /orders/{id}/accept` - Accept order (Rider)
- `POST /orders/{id}/reject` - Reject order (Rider)
- `POST /orders/{id}/status` - Update delivery status (Rider)

### Riders
- `GET /riders` - Get all riders (Admin)

## Delivery Status Flow

1. **pending** - Order created, waiting for assignment
2. **assigned** - Admin assigned to rider
3. **accepted** - Rider accepted the order
4. **reached_restaurant** - Rider reached restaurant
5. **picked_food** - Rider picked up food
6. **out_for_delivery** - Rider on the way to destination
7. **reached_destination** - Rider reached delivery location
8. **delivered** - Order delivered successfully
9. **rejected** - Rider rejected the order

## Google Maps Setup

For Flutter app, you need to:

1. Get Google Maps API key from [Google Cloud Console](https://console.cloud.google.com/)
2. Enable Maps SDK for Android and iOS
3. Add API key to:
   - Android: `android/app/src/main/AndroidManifest.xml`
   - iOS: `ios/Runner/AppDelegate.swift`

## Usage Flow

1. **Admin creates order** via Next.js frontend (`/admin`)
2. **Admin assigns order** to a rider
3. **Rider receives notification** (assigned status)
4. **Rider accepts/rejects** the order via Flutter app
5. **Rider updates status** as they progress through delivery
6. **Order marked as delivered** when completed

## Environment Variables

### Backend (.env)
```
SUPABASE_URL=your_supabase_url
SUPABASE_KEY=your_supabase_anon_key
SUPABASE_SERVICE_KEY=your_supabase_service_role_key
```

### Frontend (.env.local)
```
NEXT_PUBLIC_API_URL=http://localhost:8000
```

## Notes

- Email verification is disabled in Supabase settings
- Make sure to run the database schema SQL in Supabase
- Update API URLs in Flutter app based on your testing environment
- Google Maps requires API key for routing features
- Supabase users need a `user_metadata.role` value: riders created via the app default to `rider`, and admins must be created manually (e.g., via the Supabase dashboard) with `role` set to `admin`

## Technologies Used

- **Backend**: FastAPI, Supabase, Python
- **Admin Frontend**: Next.js, React, Tailwind CSS, TypeScript
- **Mobile App**: Flutter, Dart, Google Maps
- **Database**: Supabase (PostgreSQL)
- **Authentication**: Supabase Auth

