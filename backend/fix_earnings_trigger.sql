-- Fix and verify the earnings update trigger
-- Run this in Supabase SQL Editor to ensure earnings are updated correctly

-- First, drop and recreate the trigger function to ensure it's correct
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
            
            -- Log for debugging (remove in production)
            RAISE NOTICE 'Updated earnings for rider %: Added % earnings', NEW.rider_id, NEW.earnings;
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

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS on_order_status_change ON orders;

-- Create trigger to update rider statistics
-- This trigger fires on UPDATE when status or rider_id changes
CREATE TRIGGER on_order_status_change
    AFTER UPDATE ON orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status OR OLD.rider_id IS DISTINCT FROM NEW.rider_id)
    EXECUTE FUNCTION public.update_rider_earnings();

-- Also create trigger for INSERT to handle initial assignments
CREATE OR REPLACE TRIGGER on_order_insert
    AFTER INSERT ON orders
    FOR EACH ROW
    WHEN (NEW.rider_id IS NOT NULL)
    EXECUTE FUNCTION public.update_rider_earnings();

-- Verify the trigger exists
SELECT 
    trigger_name,
    event_manipulation,
    event_object_table,
    action_statement
FROM information_schema.triggers
WHERE trigger_name = 'on_order_status_change';

-- Test query to check if earnings are being tracked correctly
-- Run this after marking an order as delivered to verify
SELECT 
    u.id,
    u.full_name,
    u.total_earnings,
    u.total_orders_delivered,
    COUNT(o.id) as actual_delivered_count,
    COALESCE(SUM(o.earnings), 0) as actual_total_earnings
FROM user_profiles u
LEFT JOIN orders o ON o.rider_id = u.id AND o.status = 'delivered'
WHERE u.role = 'rider'
GROUP BY u.id, u.full_name, u.total_earnings, u.total_orders_delivered
ORDER BY u.total_earnings DESC;

