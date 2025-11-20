-- Migration: Add earnings and statistics to user_profiles table
-- Run this SQL in your Supabase SQL Editor

-- Add earnings and statistics columns to user_profiles
ALTER TABLE user_profiles 
ADD COLUMN IF NOT EXISTS total_earnings DOUBLE PRECISION DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_orders_assigned INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_orders_accepted INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_orders_delivered INTEGER DEFAULT 0;

-- Create index for faster earnings queries
CREATE INDEX IF NOT EXISTS idx_user_profiles_earnings ON user_profiles(total_earnings DESC);

-- Function to update rider earnings when order is delivered
CREATE OR REPLACE FUNCTION public.update_rider_earnings()
RETURNS TRIGGER AS $$
BEGIN
    -- Only update when status changes to 'delivered'
    IF NEW.status = 'delivered' AND (OLD.status IS NULL OR OLD.status != 'delivered') THEN
        -- Check if rider_id exists
        IF NEW.rider_id IS NOT NULL THEN
            -- Update rider's total earnings and delivered count
            UPDATE user_profiles
            SET 
                total_earnings = COALESCE(total_earnings, 0) + COALESCE(NEW.earnings, 0),
                total_orders_delivered = COALESCE(total_orders_delivered, 0) + 1,
                updated_at = NOW()
            WHERE id = NEW.rider_id;
        END IF;
    END IF;
    
    -- Update assigned count when rider_id is set
    IF NEW.rider_id IS NOT NULL AND (OLD.rider_id IS NULL OR OLD.rider_id != NEW.rider_id) THEN
        UPDATE user_profiles
        SET 
            total_orders_assigned = COALESCE(total_orders_assigned, 0) + 1,
            updated_at = NOW()
        WHERE id = NEW.rider_id;
    END IF;
    
    -- Update accepted count when status changes to 'accepted'
    IF NEW.status = 'accepted' AND (OLD.status IS NULL OR OLD.status != 'accepted') THEN
        IF NEW.rider_id IS NOT NULL THEN
            UPDATE user_profiles
            SET 
                total_orders_accepted = COALESCE(total_orders_accepted, 0) + 1,
                updated_at = NOW()
            WHERE id = NEW.rider_id;
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Drop existing triggers if they exist
DROP TRIGGER IF EXISTS on_order_status_change ON orders;
DROP TRIGGER IF EXISTS on_order_insert ON orders;

-- Create trigger to update rider statistics on UPDATE
CREATE TRIGGER on_order_status_change
    AFTER UPDATE ON orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status OR OLD.rider_id IS DISTINCT FROM NEW.rider_id)
    EXECUTE FUNCTION public.update_rider_earnings();

-- Create trigger to handle initial assignments on INSERT
CREATE TRIGGER on_order_insert
    AFTER INSERT ON orders
    FOR EACH ROW
    WHEN (NEW.rider_id IS NOT NULL)
    EXECUTE FUNCTION public.update_rider_earnings();

-- Backfill existing data (optional - run this to update statistics for existing orders)
-- This will calculate statistics for all existing orders
DO $$
DECLARE
    rider_record RECORD;
    assigned_count INTEGER;
    accepted_count INTEGER;
    delivered_count INTEGER;
    total_earned DOUBLE PRECISION;
BEGIN
    FOR rider_record IN SELECT DISTINCT rider_id FROM orders WHERE rider_id IS NOT NULL
    LOOP
        -- Count assigned orders
        SELECT COUNT(*) INTO assigned_count
        FROM orders
        WHERE rider_id = rider_record.rider_id;
        
        -- Count accepted orders
        SELECT COUNT(*) INTO accepted_count
        FROM orders
        WHERE rider_id = rider_record.rider_id AND status = 'accepted';
        
        -- Count delivered orders and calculate total earnings
        SELECT 
            COUNT(*),
            COALESCE(SUM(earnings), 0)
        INTO delivered_count, total_earned
        FROM orders
        WHERE rider_id = rider_record.rider_id AND status = 'delivered';
        
        -- Update user_profiles
        UPDATE user_profiles
        SET 
            total_orders_assigned = assigned_count,
            total_orders_accepted = accepted_count,
            total_orders_delivered = delivered_count,
            total_earnings = total_earned,
            updated_at = NOW()
        WHERE id = rider_record.rider_id;
    END LOOP;
END $$;

