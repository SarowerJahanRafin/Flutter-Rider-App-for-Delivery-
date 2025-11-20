# Backend Setup Guide

## Step 1: Create Virtual Environment

Open PowerShell in the `backend` folder and run:

```powershell
python -m venv venv
```

## Step 2: Activate Virtual Environment

In PowerShell, run:

```powershell
.\venv\Scripts\Activate.ps1
```

If you get an execution policy error, run this first:
```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

Then try activating again:
```powershell
.\venv\Scripts\Activate.ps1
```

You should see `(venv)` at the beginning of your command prompt.

## Step 3: Install Dependencies

With the virtual environment activated, run:

```powershell
pip install -r requirements.txt
```

## Step 4: Create .env File

Copy `env.example` to `.env`:

```powershell
Copy-Item env.example .env
```

Then edit `.env` and make sure all your Supabase credentials are correct.

## Step 5: Run the Server

```powershell
uvicorn main:app --reload
```

The server will start at `http://localhost:8000`

You can also visit `http://localhost:8000/docs` to see the API documentation.

## Deactivate Virtual Environment

When you're done, deactivate the virtual environment:

```powershell
deactivate
```

