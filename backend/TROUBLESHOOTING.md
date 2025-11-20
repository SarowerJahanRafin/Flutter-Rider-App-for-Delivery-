# Troubleshooting: Backend Not Responding

## Common Issues and Solutions

### 1. Backend Server Not Running

**Check if the server is running:**
```powershell
# In the backend directory
cd backend
# Activate virtual environment if not already activated
.\venv\Scripts\Activate.ps1
# Check if server is running on port 8000
# If not, start it:
uvicorn main:app --reload
```

**Verify server is responding:**
- Open browser: `http://localhost:8000/docs`
- Should see FastAPI documentation page
- Try `GET /` endpoint: `http://localhost:8000/`

### 2. user_profiles Table Doesn't Exist

**If you haven't run the database migration yet:**

1. Go to Supabase Dashboard → SQL Editor
2. Run the `database_schema.sql` file completely
3. This creates the `user_profiles` table and trigger

**Check if table exists:**
```sql
-- Run this in Supabase SQL Editor
SELECT * FROM user_profiles LIMIT 1;
```

If you get an error "relation does not exist", you need to run the schema SQL.

### 3. Database Connection Issues

**Check your .env file:**
```powershell
# In backend directory
cat .env
```

Should have:
```
SUPABASE_URL=your_supabase_url
SUPABASE_KEY=your_supabase_anon_key
SUPABASE_SERVICE_KEY=your_supabase_service_role_key
```

**Test connection:**
```powershell
# In backend directory with venv activated
python -c "from supabase import create_client; import os; from dotenv import load_dotenv; load_dotenv(); supabase = create_client(os.getenv('SUPABASE_URL'), os.getenv('SUPABASE_KEY')); print('Connected!')"
```

### 4. CORS Issues (Frontend Can't Connect)

Check `main.py` - CORS should allow your frontend origin:
```python
allow_origins=["http://localhost:3000", "http://localhost:8080"],
```

### 5. Frontend/App Loading Forever

**If frontend shows loading spinner:**

1. Open browser Developer Tools (F12)
2. Check Console tab for errors
3. Check Network tab - see if requests to `http://localhost:8000` are:
   - Pending (server not running)
   - Failed (CORS or connection error)
   - 500 error (backend error)

**Common fixes:**

- Make sure backend is running on port 8000
- Check browser console for CORS errors
- Verify API URL in frontend code matches backend URL

### 6. Check Backend Logs

When you start the server, watch for errors:
```powershell
uvicorn main:app --reload
```

Common errors:
- `Table 'user_profiles' does not exist` → Run database_schema.sql
- `Connection refused` → Check Supabase credentials in .env
- `Import error` → Activate venv and install requirements: `pip install -r requirements.txt`

### 7. Quick Diagnostic Steps

1. **Check backend is running:**
   ```powershell
   curl http://localhost:8000/
   # Should return: {"message":"FastAPI Supabase Auth API"}
   ```

2. **Check database connection:**
   - Go to Supabase Dashboard
   - Verify project is active
   - Check API keys in Settings → API

3. **Check if user_profiles table exists:**
   - Supabase Dashboard → Table Editor
   - Look for `user_profiles` table

4. **Test a simple endpoint:**
   - Open `http://localhost:8000/docs`
   - Try `GET /` endpoint
   - If this works, backend is running

### 8. Reset and Restart

If nothing works:

1. **Stop all running servers** (Ctrl+C in all terminals)

2. **Restart backend:**
   ```powershell
   cd backend
   .\venv\Scripts\Activate.ps1
   uvicorn main:app --reload
   ```

3. **Check for errors in terminal**

4. **In a new terminal, restart frontend:**
   ```powershell
   cd frontend
   npm run dev
   ```

### 9. Emergency Fallback

If `user_profiles` table doesn't exist and you can't create it right now, the code will fallback to `user_metadata`, but some endpoints might fail. Best solution is to create the table.

### Need More Help?

1. Check backend terminal output for error messages
2. Check browser console (F12) for frontend errors  
3. Check Supabase Dashboard → Logs for database errors
4. Verify all environment variables are set correctly

