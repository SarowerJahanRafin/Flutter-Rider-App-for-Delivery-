# Migration: Active Riders Feature

## What Changed

The system now only allows assigning orders to **currently active/logged-in riders**. This prevents 404 errors and ensures orders are only assigned to riders who are available to accept them.

## Database Changes Required

You need to run SQL to add new columns to the `user_profiles` table:

```sql
-- Add columns for tracking active riders
ALTER TABLE user_profiles 
ADD COLUMN IF NOT EXISTS is_available BOOLEAN DEFAULT false,
ADD COLUMN IF NOT EXISTS last_seen TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Create index for faster queries
CREATE INDEX IF NOT EXISTS idx_user_profiles_available 
ON user_profiles(is_available, last_seen);

-- Update existing riders to have last_seen timestamp
UPDATE user_profiles 
SET last_seen = NOW() 
WHERE last_seen IS NULL;
```

Or simply re-run the updated `database_schema.sql` file - it will add these columns.

## How It Works

1. **Automatic Activity Tracking**: 
   - When a rider makes any API call (login, get orders, update status, etc.), their `last_seen` timestamp is automatically updated
   - This marks them as "active" and available for order assignment

2. **Active Rider Definition**:
   - A rider is considered "active" if they have made an API call within the last **5 minutes**
   - Only active riders appear in the `/riders` endpoint for admins

3. **Assignment Validation**:
   - When an admin tries to assign an order, the system checks:
     - Rider exists in the database
     - Rider has role = "rider"
     - Rider has been active within the last 5 minutes
   - If any check fails, assignment is rejected with a clear error message

## Benefits

✅ No more 404 errors when assigning to inactive riders
✅ Admin only sees riders who are currently available
✅ Orders are only assigned to riders who can accept them
✅ Better user experience - no confusion about inactive riders

## Testing

1. **Test with active rider**:
   - Have a rider log into the app
   - Admin should see that rider in the assignment list
   - Admin can successfully assign an order to that rider

2. **Test with inactive rider**:
   - Have a rider log in, then close the app (wait 5+ minutes)
   - Admin should NOT see that rider in the assignment list
   - If admin somehow tries to assign to that rider (direct API call), they'll get an error

3. **Test rider activity tracking**:
   - Rider logs in → `last_seen` is updated
   - Rider views orders → `last_seen` is updated
   - Rider updates status → `last_seen` is updated
   - After 5 minutes of inactivity → Rider no longer appears in active list

## Migration Steps

1. Run the SQL migration above (or re-run `database_schema.sql`)
2. Restart your backend server
3. Existing riders will need to log in at least once to get their `last_seen` timestamp set
4. Test the assignment flow with active riders

## Troubleshooting

**Q: No riders appear in the assignment list**
- A: Make sure riders have logged in recently (within last 5 minutes)
- A: Check if riders have role = "rider" in user_profiles table

**Q: Assignment fails with "Rider is not currently active"**
- A: Rider needs to log in and use the app (make an API call)
- A: The 5-minute window starts from their last API call

**Q: Rider appears but assignment still fails**
- A: Check if `last_seen` column was added to user_profiles table
- A: Check if rider's role is set to "rider" (not "admin" or null)

