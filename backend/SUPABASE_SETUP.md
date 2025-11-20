# Supabase Email Verification Setup

## Disable Email Verification

To allow users to sign up without email verification, you need to disable it in your Supabase dashboard:

1. Go to your Supabase Dashboard: https://supabase.com/dashboard
2. Select your project
3. Navigate to **Authentication** → **Settings**
4. Scroll down to **Email Auth** section
5. Find **"Enable email confirmations"** toggle
6. **Turn it OFF** (disable it)
7. Save the changes

After disabling email confirmation, users will be able to sign up and immediately log in without needing to verify their email address.

## Alternative: Using Service Role Key (Not Recommended)

If you want to bypass email verification programmatically using the service role key, you can modify the signup endpoint to use the admin API. However, this is less secure and not recommended for production use.

