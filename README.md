# Supabase Authentication App

A full-stack authentication application built with FastAPI (backend) and Next.js with Tailwind CSS (frontend), using Supabase for authentication.

## Project Structure

```
supabase/
├── backend/          # FastAPI backend
│   ├── main.py      # FastAPI application with auth endpoints
│   ├── requirements.txt
│   └── .env.example
└── frontend/         # Next.js frontend
    ├── app/          # Next.js app directory
    ├── lib/          # API utilities
    └── package.json
```

## Setup Instructions

### Backend Setup

1. Navigate to the backend directory:
```bash
cd backend
```

2. Create a virtual environment (recommended):
```bash
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
```

3. Install dependencies:
```bash
pip install -r requirements.txt
```

4. Create a `.env` file in the backend directory:
```env
SUPABASE_URL=your_supabase_project_url
SUPABASE_KEY=your_supabase_anon_key
```

5. Run the FastAPI server:
```bash
uvicorn main:app --reload
```

The backend will be available at `http://localhost:8000`

### Frontend Setup

1. Navigate to the frontend directory:
```bash
cd frontend
```

2. Install dependencies:
```bash
npm install
```

3. Create a `.env.local` file in the frontend directory:
```env
NEXT_PUBLIC_API_URL=http://localhost:8000
```

4. Run the development server:
```bash
npm run dev
```

The frontend will be available at `http://localhost:3000`

## Supabase Setup

1. Create a Supabase account at [supabase.com](https://supabase.com)
2. Create a new project
3. Go to Project Settings > API
4. Copy your Project URL and anon/public key
5. Add these to your backend `.env` file

## Features

- ✅ User Sign Up
- ✅ User Login
- ✅ User Logout
- ✅ Protected Profile Page
- ✅ Beautiful UI with Tailwind CSS
- ✅ Token-based Authentication

## API Endpoints

- `POST /auth/signup` - Create a new user account
- `POST /auth/login` - Login with email and password
- `POST /auth/logout` - Logout current user (requires auth)
- `GET /auth/profile` - Get current user profile (requires auth)

## Usage

1. Start the backend server (port 8000)
2. Start the frontend server (port 3000)
3. Visit `http://localhost:3000`
4. Sign up for a new account or login
5. View your profile on the home page

backend:

cd backend
.\.venv\Scripts\activate
uvicorn main:app --reload

   cd backend
   .\.venv\Scripts\activate
   uvicorn main:app --reload --host 0.0.0.0 --port 8000