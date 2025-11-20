-- Debug SQL to check available riders
-- Run this in Supabase SQL Editor to verify riders are marked as available

-- Check total riders
SELECT 
    COUNT(*) as total_riders,
    COUNT(*) FILTER (WHERE is_available = true) as available_riders,
    COUNT(*) FILTER (WHERE is_available = false) as unavailable_riders,
    COUNT(*) FILTER (WHERE is_available IS NULL) as null_availability
FROM user_profiles
WHERE role = 'rider';

-- Check specific riders and their availability status
SELECT 
    id,
    email,
    full_name,
    role,
    is_available,
    last_seen,
    created_at
FROM user_profiles
WHERE role = 'rider'
ORDER BY is_available DESC, full_name;

-- Check if any riders have is_available = true (exact match)
SELECT 
    id,
    full_name,
    is_available,
    CASE 
        WHEN is_available = true THEN 'TRUE'
        WHEN is_available = false THEN 'FALSE'
        ELSE 'NULL'
    END as availability_status
FROM user_profiles
WHERE role = 'rider';

-- Update a specific rider to be available (replace USER_ID with actual user ID)
-- UPDATE user_profiles SET is_available = true WHERE id = 'USER_ID_HERE';

