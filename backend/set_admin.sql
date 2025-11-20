-- Set user with email 'sjrafin123@gmail.com' as admin
-- Run this in Supabase SQL Editor

-- First, verify the user exists and get their ID
SELECT id, email 
FROM auth.users 
WHERE email = 'sjrafin123@gmail.com';

-- Update or insert admin role for this user
INSERT INTO user_profiles (id, role, full_name, updated_at)
SELECT 
    id,
    'admin' as role,
    raw_user_meta_data->>'full_name' as full_name,
    NOW() as updated_at
FROM auth.users
WHERE email = 'sjrafin123@gmail.com'
ON CONFLICT (id) 
DO UPDATE SET 
    role = 'admin',
    updated_at = NOW();

-- Verify the update
SELECT 
    up.id,
    u.email,
    up.role,
    up.full_name,
    up.updated_at
FROM user_profiles up
JOIN auth.users u ON u.id = up.id
WHERE u.email = 'sjrafin123@gmail.com';

