# Flutter Rider App

Food delivery rider application built with Flutter.

## Setup

1. Install Flutter dependencies:
```bash
flutter pub get
```

2. Update API URL in `lib/services/api_service.dart`:
   - For Android Emulator: Use `http://10.0.2.2:8000`
   - For iOS Simulator: Use `http://localhost:8000`
   - For Physical Device: Use your computer's IP address (e.g., `http://192.168.1.100:8000`)

3. Add Google Maps API Key:
   - Get your Google Maps API key from Google Cloud Console
   - For Android: Add to `android/app/src/main/AndroidManifest.xml`
   - For iOS: Add to `ios/Runner/AppDelegate.swift`

4. Run the app:
```bash
flutter run
```

## Features

- User authentication (Login/Signup)
- View assigned orders
- Accept/Reject orders
- Update delivery status
- Google Maps integration for routing
- Beautiful UI with Material Design 3

## API Integration

The app connects to the FastAPI backend for:
- Authentication
- Order management
- Status updates

Make sure the backend is running on `http://localhost:8000` (or update the URL in `api_service.dart`).

AIzaSyBKULRK2LFiItI-9aHcVm_ZL7Ft0Uhk-RY