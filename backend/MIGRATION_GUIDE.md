# Migration Guide: Adding Role Column to User Profiles

## Problem
Supabase's `auth.users` table doesn't have a dedicated `role` column. Roles were being stored in `user_metadata` (JSONB field), which isn't ideal for queries and RLS policies.

## Solution
Created a `user_profiles` table with a proper `role` column that references `auth.users`.

## Steps to Migrate

### 1. Run the Updated SQL Schema

Go to your Supabase Dashboard → SQL Editor and run the updated `database_schema.sql` file. This will:

1. Create the `user_profiles` table with a `role` column
2. Set up Row Level Security (RLS) policies
3. Create a trigger that automatically creates a profile when a user signs up
4. The trigger reads the role from `user_metadata` during signup and stores it in the profiles table

### 2. Migrate Existing Users (if any)

If you already have users in your system, you'll need to migrate their roles from `user_metadata` to the `user_profiles` table. Run this SQL in your Supabase SQL Editor:

```sql
-- Migrate existing users to user_profiles table
INSERT INTO user_profiles (id, role, full_name)
SELECT 
    id,
    COALESCE(raw_user_meta_data->>'role', 'rider') as role,
    raw_user_meta_data->>'full_name' as full_name
FROM auth.users
WHERE id NOT IN (SELECT id FROM user_profiles)
ON CONFLICT (id) DO NOTHING;
```

### 3. Verify the Migration

Check that all users have profiles:

```sql
-- Count users without profiles
SELECT COUNT(*) 
FROM auth.users 
WHERE id NOT IN (SELECT id FROM user_profiles);

-- View all profiles
SELECT * FROM user_profiles;
```

### 4. Update Your Backend Code

The backend code has already been updated to:
- Read roles from the `user_profiles` table
- Fall back to `user_metadata` for backward compatibility
- Use async functions to query the profiles table

### 5. Restart Your Backend Server

After running the SQL migration, restart your FastAPI backend server:

```powershell
uvicorn main:app --reload
```

## How It Works Now

1. **New User Signup**: When a user signs up:
   - The trigger automatically creates a row in `user_profiles`
   - The role is read from `user_metadata` (set to "rider" by default)
   - The role is stored in the `user_profiles.role` column

2. **Reading Roles**: The backend:
   - First checks the `user_profiles` table
   - Falls back to `user_metadata` if profile doesn't exist
   - Defaults to "rider" if neither has a role

3. **Admin Operations**: Admin-only endpoints now check the database for the role

## Benefits

- ✅ Proper column for role queries
- ✅ Better performance (indexed column vs JSONB)
- ✅ Easier to use in RLS policies
- ✅ Can be queried directly with SQL
- ✅ Backward compatible with existing `user_metadata` approach

## Testing

1. Test signup - verify a profile is created automatically
2. Test login - verify role is read from profile
3. Test admin endpoints - verify they check the database role
4. Test rider endpoints - verify they work with profile roles

