# How to View Debug Logs and Error Messages

This guide explains where to find the debug logs and error messages for the Flutter rider app.

## 🌐 For Web (Chrome/Edge/Firefox)

### Method 1: Browser Developer Console (Recommended)

1. **Open the app in your browser** (Chrome, Edge, or Firefox)
2. **Press `F12`** (or `Ctrl+Shift+I` on Windows/Linux, `Cmd+Option+I` on Mac)
3. **Click on the "Console" tab**
4. You'll see all the debug logs with emojis and formatted output:
   - `🗺️ GOOGLE MAPS DIRECTIONS API RESPONSE`
   - `📊 RESPONSE ANALYSIS`
   - `❌ ERROR` messages
   - `✅ SUCCESS` messages

### Method 2: Flutter DevTools

1. Run the app: `flutter run -d chrome`
2. Press `Shift+Cmd+D` (Mac) or look for the DevTools link in the terminal
3. Open the "Logging" tab in DevTools

### Method 3: Terminal/Command Line

When you run `flutter run -d chrome`, the logs will also appear in your terminal/command prompt.

---

## 📱 For Android

### Method 1: Android Studio Logcat

1. Open Android Studio
2. Connect your Android device or start an emulator
3. Run the app: `flutter run`
4. Open the **Logcat** tab at the bottom
5. Filter by tag: `flutter` or search for `GOOGLE MAPS` or `ERROR`

### Method 2: Command Line (adb logcat)

```bash
# View all Flutter logs
adb logcat | grep flutter

# View all logs (more verbose)
adb logcat

# Clear logs and start fresh
adb logcat -c && adb logcat
```

### Method 3: Flutter Logs Command

```bash
# View logs in real-time
flutter logs

# Or with filtering
flutter logs | grep -i "error\|maps\|route"
```

---

## 🍎 For iOS

### Method 1: Xcode Console

1. Open Xcode
2. Run the app from Xcode or use `flutter run`
3. Open the **Console** tab in Xcode (View → Debug Area → Activate Console)
4. You'll see all Flutter logs there

### Method 2: Command Line

```bash
# View iOS device logs
xcrun simctl spawn booted log stream --level=debug

# Or use Flutter logs
flutter logs
```

---

## 💻 For VS Code

1. Open VS Code
2. Run the app using the debugger (F5)
3. The **Debug Console** at the bottom will show all logs
4. You can also use the **Output** panel and select "Flutter" from the dropdown

---

## 🔍 What to Look For

When debugging the Google Maps route issue, look for these specific log sections:

### ✅ Success Indicators:
```
✅ SUCCESS: Route decoded to [number] points
✅ Using step polylines ([number] points)
```

### ⚠️ Warning Indicators:
```
⚠️ Step polylines insufficient
⚠️ RETURNING FALLBACK STRAIGHT LINE (2 points)
```

### ❌ Error Indicators:
```
❌ API ERROR:
❌ HTTP ERROR:
❌ EXCEPTION CAUGHT IN getRoute()
```

### 📊 Important Information:
```
🗺️ GOOGLE MAPS DIRECTIONS API RESPONSE
📊 RESPONSE ANALYSIS
🔍 DECODING ROUTE POLYLINES...
```

---

## 🎯 Quick Test

To quickly see if logging is working:

1. Open an order detail page in the app
2. Open the console (F12 for web)
3. Look for logs starting with `═══════════════════════════════════════════════════════════`
4. You should see detailed route loading information

---

## 📝 Filtering Logs

### In Browser Console:
- Use the filter box at the top
- Search for: `GOOGLE MAPS`, `ERROR`, `WARNING`, or `ROUTE`

### In Terminal:
```bash
# Filter for errors only
flutter logs | grep -i "error\|exception"

# Filter for maps-related logs
flutter logs | grep -i "maps\|route\|polyline"
```

---

## 🐛 Common Issues

### No logs appearing?
- Make sure you're running in **debug mode** (not release mode)
- Check that the console is not filtered
- Try clearing the console and refreshing

### Too many logs?
- Use the filter/search functionality
- Focus on sections with `❌` or `⚠️` emojis
- Look for the separator lines `═══════════════════════════════════════════════════════════`

---

## 💡 Tips

1. **Clear the console** before testing to see fresh logs
2. **Scroll to the top** of the console to see the first error
3. **Copy the full error message** including stack traces
4. **Check the API response** section to see what Google Maps returned
5. **Look for the point count** - if it says "2 points", that's the fallback straight line

---

## 📞 Need Help?

If you see errors in the console:
1. Copy the full error message
2. Check the `📊 RESPONSE ANALYSIS` section
3. Look for `❌ ERROR MESSAGE` in the API response
4. Share the console output for debugging

