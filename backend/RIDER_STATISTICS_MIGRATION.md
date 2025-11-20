# Rider Statistics & Earnings Migration Guide

This guide explains how to set up the rider statistics and earnings tracking system.

## Overview

The system now tracks:
- **Total earnings** - Cumulative earnings from all delivered orders
- **Order statistics** - Assigned, accepted, and delivered order counts
- **Monthly/Yearly earnings** - Time-based earnings breakdown
- **Automatic updates** - Earnings are automatically added when orders are delivered

## Migration Steps

### 1. Run the Database Migration

Go to your Supabase Dashboard → SQL Editor and run the migration script:

```sql
-- Run: backend/add_rider_statistics.sql
```

This script will:
- Add earnings and statistics columns to `user_profiles` table
- Create a database trigger that automatically updates rider statistics when orders change status
- Backfill existing data for all riders

### 2. Verify the Migration

Check that the columns were added:

```sql
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'user_profiles' 
AND column_name IN ('total_earnings', 'total_orders_assigned', 'total_orders_accepted', 'total_orders_delivered');
```

### 3. Test the Trigger

The trigger automatically:
- Adds earnings to rider profile when order status changes to "delivered"
- Increments order counts when orders are assigned/accepted/delivered

To test, create a test order and mark it as delivered, then check the rider's profile.

### 4. Restart Your Backend

After running the migration, restart your FastAPI backend:

```powershell
# Windows
uvicorn main:app --reload

# Or use your run script
.\run.ps1
```

## How It Works

### Automatic Earnings Update

When an order status changes to "delivered":
1. Database trigger fires automatically
2. Rider's `total_earnings` is incremented by the order's `earnings` amount
3. Rider's `total_orders_delivered` count is incremented
4. Profile `updated_at` timestamp is updated

### Statistics Endpoint

The `/auth/statistics` endpoint provides:
- Total earnings and order counts (from profile table)
- Monthly earnings (calculated from orders this month)
- Yearly earnings (calculated from orders this year)
- Monthly order counts

### Frontend Integration

Both Flutter and Next.js frontends now display:
- **Total Earnings** - Prominently displayed at the top
- **Statistics Cards** - Orders assigned, accepted, delivered, and this month
- **Earnings Breakdown** - Monthly and yearly earnings
- **Beautiful UI** - Modern, gradient-based design with icons

## API Endpoints

### Get Profile (includes basic stats)
```
GET /auth/profile
```

Returns:
```json
{
  "id": "...",
  "email": "...",
  "full_name": "...",
  "role": "rider",
  "total_earnings": 150.50,
  "total_orders_assigned": 10,
  "total_orders_accepted": 8,
  "total_orders_delivered": 7
}
```

### Get Detailed Statistics
```
GET /auth/statistics
```

Returns:
```json
{
  "total_earnings": 150.50,
  "total_orders_assigned": 10,
  "total_orders_accepted": 8,
  "total_orders_delivered": 7,
  "earnings_this_month": 45.00,
  "earnings_this_year": 150.50,
  "orders_assigned_this_month": 3,
  "orders_delivered_this_month": 2
}
```

## Troubleshooting

### Statistics not updating?

1. **Check trigger exists:**
   ```sql
   SELECT * FROM pg_trigger WHERE tgname = 'on_order_status_change';
   ```

2. **Check function exists:**
   ```sql
   SELECT * FROM pg_proc WHERE proname = 'update_rider_earnings';
   ```

3. **Manually backfill data:**
   Run the backfill section of the migration script again.

### Earnings not showing?

1. Ensure orders have `earnings` field set
2. Ensure order status is "delivered"
3. Check that `rider_id` is set on the order
4. Verify the trigger is firing (check Supabase logs)

## Notes

- Earnings are only added when order status changes to "delivered"
- The trigger prevents duplicate earnings if an order is marked delivered multiple times
- Monthly/yearly calculations are done in real-time from the orders table
- All statistics are read-only for riders (updated automatically by the system)

