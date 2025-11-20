# How to Run Flutter App on Physical Android Phone

## Quick Setup Guide

### Step 1: Find Your Computer's IP Address

**Windows:**
```powershell
ipconfig | findstr /i "IPv4"
```
Look for something like: `192.168.1.106`

**Mac/Linux:**
```bash
ifconfig | grep "inet "
```
or
```bash
ip addr show | grep "inet "
```

### Step 2: Update Flutter App Configuration

The app is already configured to use `192.168.1.106:8000` for physical devices.

If your IP is different, update these files:
- `flutter_rider_app/lib/services/api_service.dart` (line 7-8)
- `flutter_rider_app/lib/services/maps_service.dart` (line 11)

Change `192.168.1.106` to your actual IP address.

### Step 3: Start the Backend Server

Make sure the backend is running and accessible from the network:

```bash
cd backend
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

The `--host 0.0.0.0` makes it accessible from your local network (not just localhost).

### Step 4: Connect Your Phone

1. **Connect your phone to the same WiFi network** as your computer
2. **Enable USB Debugging** on your phone:
   - Go to Settings → About Phone
   - Tap "Build Number" 7 times to enable Developer Options
   - Go to Settings → Developer Options
   - Enable "USB Debugging"

### Step 5: Connect Phone via USB

1. Connect your phone to your computer via USB
2. On your phone, allow USB debugging when prompted
3. Verify connection:
   ```bash
   flutter devices
   ```
   You should see your phone listed

### Step 6: Run the App

```bash
cd flutter_rider_app
flutter run
```

Flutter will detect your phone and install the app automatically.

---

## Alternative: Connect via WiFi (No USB)

### Enable Wireless Debugging (Android 11+)

1. On your phone: Settings → Developer Options → Wireless debugging
2. Enable "Wireless debugging"
3. Tap "Pair device with pairing code"
4. Note the IP address and port (e.g., `192.168.1.105:12345`)

### Connect from Computer

```bash
adb pair 192.168.1.105:12345
# Enter the pairing code when prompted

adb connect 192.168.1.105:XXXXX
# Use the IP and port shown on your phone
```

Then run:
```bash
cd flutter_rider_app
flutter run
```

---

## Troubleshooting

### Phone Not Detected

1. Check USB connection
2. Verify USB debugging is enabled
3. Try: `adb devices` to see if phone is listed
4. Install USB drivers if needed (usually automatic on Windows)

### Can't Connect to Backend

1. **Check firewall**: Windows Firewall might be blocking port 8000
   - Go to Windows Defender Firewall → Allow an app
   - Allow Python or add port 8000 exception

2. **Verify IP address**: Make sure both devices are on the same WiFi
   ```bash
   # Test from phone browser:
   http://192.168.1.106:8000/docs
   ```
   Should show FastAPI docs

3. **Check backend is running**:
   ```bash
   # Should show: Uvicorn running on http://0.0.0.0:8000
   ```

4. **Update IP in app**: If your IP changed, update the baseUrl in:
   - `api_service.dart`
   - `maps_service.dart`

### CORS Errors

The backend CORS is already configured to allow your local network IP. If you still get CORS errors:
1. Make sure backend is running with `--host 0.0.0.0`
2. Check that your IP is in the `allow_origins` list in `backend/main.py`

---

## Quick Commands Reference

```bash
# Find your IP (Windows)
ipconfig | findstr /i "IPv4"

# Start backend (accessible from network)
cd backend
uvicorn main:app --reload --host 0.0.0.0 --port 8000

# Check connected devices
flutter devices

# Run on connected phone
cd flutter_rider_app
flutter run

# Test backend from phone browser
# Open: http://192.168.1.106:8000/docs
```

---

## Notes

- **IP Address Changes**: If your computer's IP changes (e.g., after restart), update the IP in the Flutter app files
- **Firewall**: You may need to allow port 8000 in Windows Firewall
- **Same Network**: Phone and computer must be on the same WiFi network
- **Backend Must Be Running**: The backend server must be running before you can use the app

