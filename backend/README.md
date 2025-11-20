# FastAPI Supabase Auth Backend

## Setup

1. Install dependencies:
```bash
pip install -r requirements.txt
```

2. Create a `.env` file in the backend directory with your Supabase credentials:
```
SUPABASE_URL=your_supabase_project_url
SUPABASE_KEY=your_supabase_anon_key
SUPABASE_SERVICE_KEY=your_supabase_service_role_key  # required for admin/rider management
```

3. Run the server:
```bash
uvicorn main:app --reload
```

The API will be available at `http://localhost:8000`

## API Endpoints

### Authentication
- `POST /auth/signup` - Sign up a new user (defaults to role `rider`)
- `POST /auth/login` - Login an existing user
- `POST /auth/logout` - Logout current user (requires authentication)
- `GET /auth/profile` - Get current user profile (requires authentication)

### Orders (admin-only unless noted)
- `POST /orders` - Create a new order (admin)
- `GET /orders` - List orders (admin sees all, riders see their assignments)
- `GET /orders/{id}` - Get order details (admin/all, riders only their own)
- `POST /orders/{id}/assign` - Assign an order to a rider (admin)
- `POST /orders/{id}/accept` - Rider accepts an assigned order (rider)
- `POST /orders/{id}/reject` - Rider rejects an order (rider)
- `POST /orders/{id}/status` - Rider updates delivery status (rider)
- `GET /riders` - List riders (admin, requires service key)

cd backend
.\.venv\Scripts\activate
uvicorn main:app --reload