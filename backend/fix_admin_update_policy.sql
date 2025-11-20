-- Fix RLS policies to allow admin updates
-- Run this in Supabase SQL Editor

-- Drop existing update policy
DROP POLICY IF EXISTS "Riders can update assigned orders" ON orders;

-- Create policy for riders to update their assigned orders
CREATE POLICY "Riders can update assigned orders"
    ON orders FOR UPDATE
    USING (auth.uid() = rider_id);

-- Create policy for admins to update any order
-- Admins are identified by role in user_profiles
CREATE POLICY "Admins can update any order"
    ON orders FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM user_profiles
            WHERE user_profiles.id = auth.uid()
            AND user_profiles.role = 'admin'
        )
    );

-- Alternative: Allow service role to bypass RLS (if using service key)
-- Note: Service role should already bypass RLS, but this ensures it works
-- The service client uses the service role key which should bypass RLS automatically

