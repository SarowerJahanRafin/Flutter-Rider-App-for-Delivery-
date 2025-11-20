-- Migration: Add Active Riders Tracking
-- Run this SQL in your Supabase SQL Editor to add support for tracking active riders

-- Add columns for tracking active riders (if they don't exist)
ALTER TABLE user_profiles 
ADD COLUMN IF NOT EXISTS is_available BOOLEAN DEFAULT false,
ADD COLUMN IF NOT EXISTS last_seen TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Create index for faster queries on active riders
CREATE INDEX IF NOT EXISTS idx_user_profiles_available 
ON user_profiles(is_available, last_seen);

-- Update existing riders to have last_seen timestamp set to now
-- This marks them as potentially active (they'll need to make an API call to stay active)
UPDATE user_profiles 
SET last_seen = NOW() 
WHERE last_seen IS NULL AND role = 'rider';

-- Verify the changes
SELECT 
    COUNT(*) as total_riders,
    COUNT(*) FILTER (WHERE last_seen > NOW() - INTERVAL '5 minutes') as active_riders
FROM user_profiles
WHERE role = 'rider';

