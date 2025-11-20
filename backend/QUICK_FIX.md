# Quick Fix: Backend Not Responding

## Immediate Steps

### 1. Check if Backend Server is Running

Open PowerShell in the `backend` directory and run:

```powershell
# Make sure you're in backend directory
cd backend

# Activate virtual environment
.\venv\Scripts\Activate.ps1

# Check if port 8000 is in use (backend is running)
netstat -ano | findstr :8000
```

**If nothing shows up, the server is NOT running. Start it:**

```powershell
uvicorn main:app --reload
```

Keep this terminal open and watch for errors!

### 2. Check if user_profiles Table Exists

**This is likely the issue!** The backend is trying to query a table that doesn't exist yet.

**Solution:**

1. Go to your **Supabase Dashboard**
2. Click **SQL Editor**
3. Copy and paste the entire contents of `backend/database_schema.sql`
4. Click **Run** (or press Ctrl+Enter)

This creates the `user_profiles` table that the backend needs.

### 3. Verify Backend is Working

Open your browser and go to:
- `http://localhost:8000/docs` - Should show API documentation
- `http://localhost:8000/` - Should show `{"message":"FastAPI Supabase Auth API"}`

If these don't work, the server isn't running or there's an error.

### 4. Check for Errors

Look at the terminal where you started `uvicorn main:app --reload`.

**Common errors you might see:**

- **`Table 'user_profiles' does not exist`** 
  → Solution: Run the database_schema.sql in Supabase SQL Editor

- **`Connection refused` or `Invalid API key`**
  → Solution: Check your `.env` file has correct Supabase credentials

- **`Module not found`**
  → Solution: Activate venv and run `pip install -r requirements.txt`

### 5. Restart Everything

1. **Stop the backend server** (Ctrl+C in the terminal)

2. **Restart backend:**
   ```powershell
   cd backend
   .\venv\Scripts\Activate.ps1
   uvicorn main:app --reload
   ```

3. **Wait for server to start** (you'll see "Uvicorn running on http://127.0.0.1:8000")

4. **Test the backend:**
   - Open browser: `http://localhost:8000/docs`
   - Try the `GET /` endpoint

5. **If backend works, restart frontend:**
   ```powershell
   # In a new terminal
   cd frontend
   npm run dev
   ```

### 6. Still Not Working?

**Check the browser console (F12) and Network tab:**
- Are requests to `http://localhost:8000` showing as "pending"?
- Are they failing with errors?
- What error messages do you see?

**Most likely issue:** The `user_profiles` table doesn't exist. Make sure you ran the SQL schema in Supabase!

