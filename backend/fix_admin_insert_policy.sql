-- Fix RLS policies to allow admin inserts
-- Run this in Supabase SQL Editor

-- Drop existing insert policy
DROP POLICY IF EXISTS "Authenticated users can create orders" ON orders;

-- Create policy for authenticated users to create orders
CREATE POLICY "Authenticated users can create orders"
    ON orders FOR INSERT
    WITH CHECK (auth.role() = 'authenticated');

-- Create policy for admins to create orders
-- Admins are identified by role in user_profiles
CREATE POLICY "Admins can create orders"
    ON orders FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM user_profiles
            WHERE user_profiles.id = auth.uid()
            AND user_profiles.role = 'admin'
        )
    );

-- Note: The service role (used with SUPABASE_SERVICE_KEY) should bypass RLS automatically
-- This policy is a backup in case the service client isn't used

