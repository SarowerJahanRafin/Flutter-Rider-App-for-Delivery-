# Fix: Email Signups Disabled Error

## Problem
You're getting the error: **"Email signups are disabled"** when trying to sign up.

## Solution: Enable Email Signups in Supabase

### Step 1: Go to Supabase Dashboard
1. Open https://supabase.com/dashboard
2. Select your project

### Step 2: Enable Email Signups
1. Navigate to **Authentication** → **Providers**
2. Find **Email** provider
3. Make sure it's **enabled** (toggle should be ON)
4. Click **Save**

### Step 3: Configure Email Settings (Optional but Recommended)
1. Still in **Authentication** → **Settings**
2. Scroll to **Email Auth** section
3. **Disable email confirmations** (toggle OFF) - This allows immediate login after signup
4. **Enable email signups** - Make sure this is ON
5. Click **Save**

### Step 4: Verify Settings
Your settings should look like:
- ✅ Email provider: **Enabled**
- ✅ Email signups: **Enabled**  
- ❌ Email confirmations: **Disabled** (for immediate login)

## Alternative: Use Admin API (If you can't enable email signups)

If you cannot enable email signups in the dashboard (e.g., free tier restrictions), you can modify the backend to use the Admin API with the service role key:

```python
# In main.py, modify the signup endpoint to use admin API
# This requires SUPABASE_SERVICE_KEY to be set
```

However, **enabling email signups in the dashboard is the recommended approach**.

## Test After Fixing

1. Restart your backend server
2. Try signing up again from the Flutter app
3. You should now see a successful signup

## Common Issues

- **"Email signups are disabled"** → Enable email provider in Authentication → Providers
- **"Email confirmation required"** → Disable email confirmations in Authentication → Settings
- **"Invalid API key"** → Check your SUPABASE_KEY and SUPABASE_SERVICE_KEY in .env file

