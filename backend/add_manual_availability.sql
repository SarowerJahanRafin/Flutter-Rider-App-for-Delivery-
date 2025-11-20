-- Migration: Manual Availability Toggle for Riders
-- Run this SQL in your Supabase SQL Editor
-- This adds support for riders to manually toggle their availability status

-- Ensure is_available column exists and defaults to false
ALTER TABLE user_profiles 
ADD COLUMN IF NOT EXISTS is_available BOOLEAN DEFAULT false;

-- Create index for faster queries on available riders
CREATE INDEX IF NOT EXISTS idx_user_profiles_available 
ON user_profiles(is_available) 
WHERE role = 'rider';

-- Set all existing riders to unavailable by default
-- (They need to manually toggle to available when they log in)
UPDATE user_profiles 
SET is_available = false 
WHERE role = 'rider' AND is_available IS NULL;

-- Verify the changes
SELECT 
    COUNT(*) as total_riders,
    COUNT(*) FILTER (WHERE is_available = true) as available_riders,
    COUNT(*) FILTER (WHERE is_available = false) as unavailable_riders
FROM user_profiles
WHERE role = 'rider';

-- Note: The last_seen column can remain in the table for future use,
-- but the system will now use is_available to determine active riders

