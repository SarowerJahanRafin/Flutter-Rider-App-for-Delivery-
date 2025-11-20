-- Fix RLS policy to allow riders to update their assigned orders
-- Run this in Supabase SQL Editor

-- Drop existing update policy
DROP POLICY IF EXISTS "Riders can update assigned orders" ON orders;

-- Create policy for riders to update their assigned orders
-- WITH CHECK ensures the policy applies to both USING (for SELECT) and WITH CHECK (for UPDATE/INSERT)
CREATE POLICY "Riders can update assigned orders"
    ON orders FOR UPDATE
    USING (auth.uid() = rider_id)
    WITH CHECK (auth.uid() = rider_id);

-- This policy allows riders to:
-- 1. View orders assigned to them (USING clause)
-- 2. Update orders assigned to them (WITH CHECK clause)

