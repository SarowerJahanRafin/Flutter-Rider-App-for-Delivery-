# Debug Guide for Google Maps Issue

## How to View Debug Logs

### Method 1: Flutter Console (Recommended)
1. Open terminal in the project root
2. Run: `cd flutter_rider_app && flutter run`
3. Watch the console output - all logs will appear with icons:
   - ✅ Success
   - ❌ Error
   - ⚠️ Warning
   - ℹ️ Info
   - 🗺️ Map operations
   - 🛣️ Route operations
   - 🌐 API calls

### Method 2: Android Studio
1. Open project in Android Studio
2. Run the app (Shift+F10)
3. View logs in: **View → Tool Windows → Run** (or press Alt+4)
4. Filter by: `RiderApp` or `OrderDetail`

### Method 3: VS Code
1. Open project in VS Code
2. Press F5 to start debugging
3. View logs in: **Debug Console** tab
4. Filter by: `RiderApp`

### Method 4: ADB Logcat (Android)
```bash
adb logcat | grep -E "RiderApp|OrderDetail|MapsService"
```

## What to Look For

### Critical Errors (❌)
Look for these error patterns:
- `❌ Error creating GoogleMap widget`
- `❌ Error in onMapCreated`
- `❌ Error loading route`
- `❌ Failed to parse coordinates`

### Success Indicators (✅)
- `✅ GoogleMap controller received`
- `✅ Map controller initialized and ready`
- `✅ Route decoded successfully`

### Common Issues

1. **"Cannot read properties of undefined (reading 'maps')"**
   - This is a JavaScript error, usually means:
     - Running on Flutter Web (not supported)
     - Google Maps SDK not initialized
     - API key issue

2. **Map not showing**
   - Check if you see: `✅ GoogleMap onMapCreated called`
   - If not, the widget isn't initializing
   - Check API key in AndroidManifest.xml

3. **No route displayed**
   - Check: `🛣️ ROUTE: Loading route...`
   - Check: `✅ Route decoded successfully`
   - If route fails, markers should still show

## Quick Debug Steps

1. **Check API Key**
   ```bash
   # Verify API key in AndroidManifest.xml
   cat flutter_rider_app/android/app/src/main/AndroidManifest.xml | grep API_KEY
   ```

2. **Clean and Rebuild**
   ```bash
   cd flutter_rider_app
   flutter clean
   flutter pub get
   flutter run
   ```

3. **Check Logs for Order Loading**
   - Open an order detail page
   - Look for: `[RiderApp] ============================================================`
   - Follow the logs step by step

4. **Verify Coordinates**
   - Look for: `ℹ️ Source coordinates: ...`
   - Look for: `ℹ️ Destination coordinates: ...`
   - Both should be valid numbers

## Expected Log Flow

When opening an order detail page, you should see:

```
[RiderApp] ============================================================
[RiderApp] OrderDetail Build
[RiderApp] ============================================================
[RiderApp] 🔄 STATE: Loading: false, Map initialized: false...

[RiderApp] ============================================================
[RiderApp] Loading Order
[RiderApp] ============================================================
[RiderApp] ℹ️ Order ID: ...
[RiderApp] ✅ Order loaded: ...
[RiderApp] ℹ️ Source coordinates: ...
[RiderApp] ℹ️ Destination coordinates: ...

[RiderApp] ============================================================
[RiderApp] Loading Route
[RiderApp] ============================================================
[RiderApp] 🌐 API GET: ...
[RiderApp] ✅ Route decoded successfully: ...

[RiderApp] ============================================================
[RiderApp] GoogleMap onMapCreated
[RiderApp] ============================================================
[RiderApp] ✅ GoogleMap controller received
[RiderApp] ✅ Map controller initialized and ready
```

If any step is missing, that's where the issue is!

