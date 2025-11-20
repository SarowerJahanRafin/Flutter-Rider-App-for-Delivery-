-- Add status timestamps to orders table
-- This tracks when each status change occurred

-- Add JSONB column to store status timestamps
ALTER TABLE orders 
ADD COLUMN IF NOT EXISTS status_timestamps JSONB DEFAULT '{}'::jsonb;

-- Create index for faster queries
CREATE INDEX IF NOT EXISTS idx_orders_status_timestamps ON orders USING GIN (status_timestamps);

-- Function to update status timestamps
CREATE OR REPLACE FUNCTION public.update_status_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    -- Only update if status changed
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        -- Add timestamp for the new status
        NEW.status_timestamps := COALESCE(NEW.status_timestamps, '{}'::jsonb) || 
            jsonb_build_object(NEW.status, NOW()::text);
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS on_status_change_timestamp ON orders;

-- Create trigger to update status timestamps
CREATE TRIGGER on_status_change_timestamp
    BEFORE UPDATE ON orders
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.update_status_timestamp();

-- Also capture initial status on insert
CREATE OR REPLACE FUNCTION public.set_initial_status_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    -- Set initial status timestamp
    IF NEW.status IS NOT NULL THEN
        NEW.status_timestamps := jsonb_build_object(NEW.status, NOW()::text);
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS on_order_insert_timestamp ON orders;

-- Create trigger for initial status
CREATE TRIGGER on_order_insert_timestamp
    BEFORE INSERT ON orders
    FOR EACH ROW
    EXECUTE FUNCTION public.set_initial_status_timestamp();

-- Backfill existing orders with created_at as initial timestamp
UPDATE orders
SET status_timestamps = jsonb_build_object(status, created_at::text)
WHERE status_timestamps IS NULL OR status_timestamps = '{}'::jsonb;

