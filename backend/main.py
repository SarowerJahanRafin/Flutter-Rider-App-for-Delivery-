from fastapi import FastAPI, HTTPException, Depends, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, EmailStr
from supabase import create_client, Client
import os
from dotenv import load_dotenv
from typing import Optional, List, Dict, Any
from datetime import datetime, timedelta, timezone
from enum import Enum
import httpx
import asyncio

load_dotenv()

app = FastAPI(title="Supabase Auth API")

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:3000", 
        "http://localhost:8080",
        "http://192.168.1.106:8000",  # Allow requests from local network
    ],
    allow_origin_regex=r"https?://(localhost|192\.168\.\d+\.\d+)(:\d+)?",  # allow localhost and local network IPs
    allow_credentials=False,  # tokens travel in Authorization header, so cookies not needed
    allow_methods=["*"],
    allow_headers=["*"],
)
# Note: 
# - Flutter web typically runs on ports like 56215, 8080, etc.
# - For physical devices on same WiFi, use your local IP (e.g., 192.168.1.106)
# - The regex above matches both localhost and local network IPs

# Supabase client initialization
supabase_url = os.getenv("SUPABASE_URL")
supabase_key = os.getenv("SUPABASE_KEY")
supabase_service_key = os.getenv("SUPABASE_SERVICE_KEY")

if not supabase_url or not supabase_key:
    raise ValueError("SUPABASE_URL and SUPABASE_KEY must be set in environment variables")

# Client with anon key (for user-facing operations)
supabase: Client = create_client(supabase_url, supabase_key)

# Client with service key (for backend operations that need to bypass RLS)
# Use this for user_profiles queries since RLS only allows users to see their own profile
supabase_service: Optional[Client] = None
if supabase_service_key:
    supabase_service = create_client(supabase_url, supabase_service_key)
else:
    print("WARNING: SUPABASE_SERVICE_KEY not set. Some operations may fail due to RLS policies.")

# Security
security = HTTPBearer()

# Pydantic models
class SignUpRequest(BaseModel):
    email: EmailStr
    password: str
    full_name: Optional[str] = None

class LoginRequest(BaseModel):
    email: EmailStr
    password: str

class UserProfile(BaseModel):
    id: str
    email: str
    full_name: Optional[str] = None
    role: Optional[str] = None
    created_at: Optional[str] = None
    total_earnings: Optional[float] = None
    total_orders_assigned: Optional[int] = None
    total_orders_accepted: Optional[int] = None
    total_orders_delivered: Optional[int] = None

class RiderStatistics(BaseModel):
    total_earnings: float
    total_orders_assigned: int
    total_orders_accepted: int
    total_orders_delivered: int
    earnings_this_month: float
    earnings_this_year: float
    orders_assigned_this_month: int
    orders_delivered_this_month: int

class AdminSummaryReport(BaseModel):
    total_orders: int
    pending_orders: int
    assigned_orders: int
    accepted_orders: int
    delivered_orders: int
    cancelled_orders: int
    rejected_orders: int
    total_transactions: float
    total_earnings_paid: float
    active_riders: int
    total_riders: int
    orders_this_month: int
    orders_this_year: int
    revenue_this_month: float
    revenue_this_year: float

class TokenResponse(BaseModel):
    access_token: str
    token_type: str
    user: dict

# Role helpers
DEFAULT_RIDER_ROLE = "rider"

def _get_user_metadata(user: Any) -> Dict[str, Any]:
    metadata = getattr(user, "user_metadata", None)
    return metadata or {}

async def _get_user_profile_from_db(user_id: str) -> Optional[Dict[str, Any]]:
    """Get user profile from user_profiles table"""
    try:
        # Use service client to bypass RLS policies
        # RLS only allows users to see their own profile, but backend needs to query any profile
        client = supabase_service if supabase_service else supabase
        result = client.table("user_profiles").select("*").eq("id", user_id).execute()
        if result.data and len(result.data) > 0:
            return result.data[0]
        return None
    except Exception as e:
        # Log error but don't crash - fallback to user_metadata
        print(f"Warning: Could not fetch user profile from database: {str(e)}")
        return None

def _get_user_role(user: Any) -> str:
    """Get user role from user_metadata (fallback for backward compatibility)"""
    metadata = _get_user_metadata(user)
    return metadata.get("role", DEFAULT_RIDER_ROLE)

async def _get_user_role_from_db(user_id: str) -> str:
    """Get user role from user_profiles table"""
    profile = await _get_user_profile_from_db(user_id)
    if profile and profile.get("role"):
        return profile.get("role")
    return DEFAULT_RIDER_ROLE

def require_admin(user: Any):
    if _get_user_role(user) != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required"
        )

async def require_admin_async(user_id: str):
    """Async version of require_admin that checks database"""
    role = await _get_user_role_from_db(user_id)
    if role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required"
        )

def _ensure_service_key() -> str:
    if not supabase_service_key:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="SUPABASE_SERVICE_KEY is required for this operation"
        )
    return supabase_service_key

# Order Management Models
class DeliveryStatus(str, Enum):
    PENDING = "pending"
    ASSIGNED = "assigned"
    ACCEPTED = "accepted"
    REJECTED = "rejected"
    REACHED_RESTAURANT = "reached_restaurant"
    PICKED_FOOD = "picked_food"
    OUT_FOR_DELIVERY = "out_for_delivery"
    REACHED_DESTINATION = "reached_destination"
    DELIVERED = "delivered"

class Location(BaseModel):
    latitude: float
    longitude: float
    address: str

class OrderCreate(BaseModel):
    restaurant_name: str
    source_address: str
    source_latitude: Optional[float] = None
    source_longitude: Optional[float] = None
    destination_address: str
    destination_latitude: Optional[float] = None
    destination_longitude: Optional[float] = None
    price: float
    earnings: float
    customer_name: Optional[str] = None
    customer_phone: Optional[str] = None
    notes: Optional[str] = None

class OrderAssign(BaseModel):
    rider_id: str

class OrderResponse(BaseModel):
    id: str
    restaurant_name: str
    source_address: str
    source_latitude: Optional[float] = None
    source_longitude: Optional[float] = None
    destination_address: str
    destination_latitude: Optional[float] = None
    destination_longitude: Optional[float] = None
    price: float
    earnings: float
    status: str
    rider_id: Optional[str] = None
    rider_name: Optional[str] = None
    customer_name: Optional[str] = None
    customer_phone: Optional[str] = None
    notes: Optional[str] = None
    created_at: str
    updated_at: str
    status_timestamps: Optional[dict] = None

class OrderStatusUpdate(BaseModel):
    status: DeliveryStatus

# Dependency to get current user
async def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)):
    token = credentials.credentials
    try:
        # Use the Supabase REST API to verify the token
        # We'll make a direct request to the Supabase auth endpoint
        headers = {
            "Authorization": f"Bearer {token}",
            "apikey": supabase_key
        }
        
        # Verify token by getting user info
        async with httpx.AsyncClient() as client:
            response = await client.get(
                f"{supabase_url}/auth/v1/user",
                headers=headers,
                timeout=10.0
            )
            
            if response.status_code != 200:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Invalid authentication credentials",
                )
            
            user_data = response.json()
            
            # Return in the format expected by the profile endpoint
            class UserResponse:
                def __init__(self, user_data):
                    self.user = type('User', (), {
                        'id': user_data.get('id'),
                        'email': user_data.get('email'),
                        'user_metadata': user_data.get('user_metadata', {}),
                        'created_at': user_data.get('created_at')
                    })()
            
            return UserResponse(user_data)
            
    except httpx.HTTPError as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Failed to verify token",
        )
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid authentication credentials: {str(e)}",
        )

@app.get("/")
async def root():
    return {"message": "FastAPI Supabase Auth API"}

@app.post("/auth/signup", response_model=TokenResponse)
async def signup(request: SignUpRequest):
    """Sign up a new user (email verification disabled)"""
    try:
        # Try to create user with regular auth API first
        try:
            response = supabase.auth.sign_up({
                "email": request.email,
                "password": request.password,
                "options": {
                    "data": {
                        "full_name": request.full_name or "",
                        "role": DEFAULT_RIDER_ROLE
                    },
                    "email_redirect_to": None
                }
            })
        except Exception as signup_error:
            # If email signups are disabled, try using Admin API with service key
            error_msg = str(signup_error).lower()
            if "email signups are disabled" in error_msg or "signups disabled" in error_msg:
                if not supabase_service_key:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Email signups are disabled. Please enable email signups in Supabase Dashboard: Authentication > Providers > Email, or set SUPABASE_SERVICE_KEY to use admin API."
                    )
                
                # Use Admin API to create user
                headers = {
                    "Authorization": f"Bearer {supabase_service_key}",
                    "apikey": supabase_service_key,
                    "Content-Type": "application/json"
                }
                
                async with httpx.AsyncClient() as client:
                    # Create user via Admin API
                    admin_response = await client.post(
                        f"{supabase_url}/auth/v1/admin/users",
                        headers=headers,
                        json={
                            "email": request.email,
                            "password": request.password,
                            "email_confirm": True,  # Auto-confirm email
                            "user_metadata": {
                                "full_name": request.full_name or "",
                                "role": DEFAULT_RIDER_ROLE
                            }
                        },
                        timeout=10.0
                    )
                    
                    if admin_response.status_code not in [200, 201]:
                        error_detail = admin_response.text
                        try:
                            error_json = admin_response.json()
                            error_detail = error_json.get("message", error_json.get("error_description", error_detail))
                        except:
                            pass
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Failed to create user: {error_detail}"
                        )
                    
                    user_data = admin_response.json()
                    user_id = user_data.get("id")
                    
                    # Sign in the user to get a session
                    sign_in_response = supabase.auth.sign_in_with_password({
                        "email": request.email,
                        "password": request.password
                    })
                    
                    if not sign_in_response.session:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail="User created but unable to sign in. Please try logging in."
                        )
                    
                    # Create a mock response object
                    class MockUser:
                        def __init__(self, user_data):
                            self.id = user_data.get("id")
                            self.email = user_data.get("email")
                            self.user_metadata = user_data.get("user_metadata", {})
                            self.created_at = user_data.get("created_at")
                    
                    class MockResponse:
                        def __init__(self, user, session):
                            self.user = user
                            self.session = session
                    
                    response = MockResponse(
                        MockUser(user_data),
                        sign_in_response.session
                    )
            else:
                # Re-raise the original error
                raise
        
        if not response.user:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to create user"
            )
        
        # Get session - if email verification is disabled, session should be available
        session = response.session
        if not session:
            # If no session, user might need to verify email first
            # But since we're disabling email verification, this shouldn't happen
            # Try to sign in immediately after signup
            try:
                sign_in_response = supabase.auth.sign_in_with_password({
                    "email": request.email,
                    "password": request.password
                })
                if sign_in_response.session:
                    session = sign_in_response.session
                else:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Account created but unable to sign in. Please check if email verification is disabled in Supabase settings."
                    )
            except Exception as sign_in_error:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Account created but unable to sign in automatically. Please try logging in."
                )
        
        # Get profile from database (trigger should have created it)
        # Wait a moment for trigger to complete, then fetch profile
        await asyncio.sleep(0.1)  # Small delay to ensure trigger completes
        
        profile = await _get_user_profile_from_db(response.user.id)
        user_data = response.user.user_metadata or {}
        
        role = DEFAULT_RIDER_ROLE
        full_name = request.full_name or ""
        if profile:
            role = profile.get("role", DEFAULT_RIDER_ROLE)
            full_name = profile.get("full_name") or user_data.get("full_name", request.full_name or "")
        else:
            # Fallback to user_metadata if profile doesn't exist yet
            role = user_data.get("role", DEFAULT_RIDER_ROLE)
            full_name = user_data.get("full_name", request.full_name or "")
        
        return TokenResponse(
            access_token=session.access_token,
            token_type="bearer",
            user={
                "id": response.user.id,
                "email": response.user.email,
                "full_name": full_name,
                "role": role
            }
        )
    except HTTPException:
        raise
    except Exception as e:
        error_msg = str(e)
        # Provide more helpful error messages
        if "already registered" in error_msg.lower() or "user already exists" in error_msg.lower():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="An account with this email already exists"
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to create account: {error_msg}"
        )

@app.post("/auth/login", response_model=TokenResponse)
async def login(request: LoginRequest):
    """Login an existing user"""
    try:
        # Sign in with Supabase
        response = supabase.auth.sign_in_with_password({
            "email": request.email,
            "password": request.password
        })
        
        if not response.user or not response.session:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid email or password"
            )
        
        # Get profile from database
        profile = await _get_user_profile_from_db(response.user.id)
        user_data = response.user.user_metadata or {}
        
        role = DEFAULT_RIDER_ROLE
        full_name = ""
        if profile:
            role = profile.get("role", DEFAULT_RIDER_ROLE)
            full_name = profile.get("full_name") or user_data.get("full_name", "")
        else:
            # Fallback to user_metadata if profile doesn't exist
            role = user_data.get("role", DEFAULT_RIDER_ROLE)
            full_name = user_data.get("full_name", "")
        
        return TokenResponse(
            access_token=response.session.access_token,
            token_type="bearer",
            user={
                "id": response.user.id,
                "email": response.user.email,
                "full_name": full_name,
                "role": role
            }
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )

@app.post("/auth/logout")
async def logout(current_user=Depends(get_current_user)):
    """Logout the current user"""
    try:
        supabase.auth.sign_out()
        return {"message": "Successfully logged out"}
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

@app.get("/auth/profile", response_model=UserProfile)
async def get_profile(current_user=Depends(get_current_user)):
    """Get current user profile"""
    try:
        user = current_user.user
        if not user or not user.id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="User not authenticated"
            )
        
        # Get profile from database
        profile = await _get_user_profile_from_db(user.id)
        user_data = user.user_metadata or {}
        
        role = DEFAULT_RIDER_ROLE
        full_name = ""
        is_available = False
        total_earnings = 0.0
        total_orders_assigned = 0
        total_orders_accepted = 0
        total_orders_delivered = 0
        
        if profile:
            role = profile.get("role", DEFAULT_RIDER_ROLE)
            full_name = profile.get("full_name") or user_data.get("full_name", "")
            is_available = profile.get("is_available", False)
            total_earnings = profile.get("total_earnings", 0.0) or 0.0
            total_orders_assigned = profile.get("total_orders_assigned", 0) or 0
            total_orders_accepted = profile.get("total_orders_accepted", 0) or 0
            total_orders_delivered = profile.get("total_orders_delivered", 0) or 0
        else:
            # Fallback to user_metadata if profile doesn't exist
            role = user_data.get("role", DEFAULT_RIDER_ROLE)
            full_name = user_data.get("full_name", "")
            # If profile doesn't exist, create it (should be created by trigger, but just in case)
            print(f"Warning: Profile not found for user {user.id}, using metadata fallback")
        
        return {
            "id": user.id,
            "email": user.email or "",
            "full_name": full_name,
            "role": role,
            "is_available": is_available,
            "created_at": user.created_at,
            "total_earnings": total_earnings,
            "total_orders_assigned": total_orders_assigned,
            "total_orders_accepted": total_orders_accepted,
            "total_orders_delivered": total_orders_delivered
        }
    except HTTPException:
        raise
    except Exception as e:
        print(f"Error in get_profile: {str(e)}")
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to get profile: {str(e)}"
        )

class AvailabilityToggle(BaseModel):
    is_available: bool

@app.post("/auth/availability")
async def toggle_availability(
    availability: AvailabilityToggle,
    current_user=Depends(get_current_user)
):
    """Toggle rider availability status (Rider only)"""
    try:
        user = current_user.user
        
        # Get profile to check role
        profile = await _get_user_profile_from_db(user.id)
        if not profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found"
            )
        
        role = profile.get("role", DEFAULT_RIDER_ROLE)
        if role != "rider":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only riders can toggle availability"
            )
        
        # Update availability status
        # Use service client to bypass RLS policies
        client = supabase_service if supabase_service else supabase
        result = client.table("user_profiles").update({
            "is_available": availability.is_available,
            "updated_at": datetime.utcnow().isoformat()
        }).eq("id", user.id).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to update availability"
            )
        
        return {
            "message": "Availability updated successfully",
            "is_available": availability.is_available
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to update availability: {str(e)}"
        )

# Order Management Endpoints

@app.post("/orders", response_model=OrderResponse)
async def create_order(order: OrderCreate, current_user=Depends(get_current_user)):
    """Create a new order (Admin only)"""
    try:
        user = current_user.user
        await require_admin_async(user.id)

        # Use service client for admin operations to bypass RLS
        if not supabase_service:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Service key not configured. Cannot create orders. SUPABASE_SERVICE_KEY must be set in environment."
            )
        client = supabase_service  # Always use service client for admin operations

        # Store order in Supabase
        order_data = {
            "restaurant_name": order.restaurant_name,
            "source_address": order.source_address,
            "source_latitude": order.source_latitude,
            "source_longitude": order.source_longitude,
            "destination_address": order.destination_address,
            "destination_latitude": order.destination_latitude,
            "destination_longitude": order.destination_longitude,
            "price": order.price,
            "earnings": order.earnings,
            "status": DeliveryStatus.PENDING.value,
            "customer_name": order.customer_name,
            "customer_phone": order.customer_phone,
            "notes": order.notes,
            "created_by": current_user.user.id,
            "created_at": datetime.utcnow().isoformat(),
            "updated_at": datetime.utcnow().isoformat()
        }
        # Remove None values to avoid issues with Supabase
        order_data = {k: v for k, v in order_data.items() if v is not None}
        
        result = client.table("orders").insert(order_data).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to create order"
            )
        
        order_created = result.data[0]
        return OrderResponse(**order_created)
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to create order: {str(e)}"
        )

@app.get("/orders", response_model=List[OrderResponse])
async def get_orders(
    status: Optional[DeliveryStatus] = None,
    rider_id: Optional[str] = None,
    current_user=Depends(get_current_user)
):
    """Get orders (filtered by status or rider_id)"""
    try:
        user = current_user.user
        user_role = await _get_user_role_from_db(user.id)
        is_admin = user_role == "admin"

        # Use service client for admin to bypass RLS, regular client for riders
        # For riders, we need to use the regular client so RLS policies apply correctly
        # RLS should allow riders to see orders assigned to them
        client = supabase_service if (is_admin and supabase_service) else supabase
        query = client.table("orders").select("*")
        
        if status:
            query = query.eq("status", status.value)
        if rider_id and is_admin:
            # Admin can filter by any rider_id
            query = query.eq("rider_id", rider_id)
        elif not is_admin:
            # Rider can only see orders assigned to them (RLS should enforce this, but we filter explicitly too)
            query = query.eq("rider_id", user.id)
            print(f"DEBUG: Fetching orders for rider {user.id}")
        
        result = query.order("created_at", desc=True).execute()
        
        print(f"DEBUG: Found {len(result.data) if result.data else 0} orders for user {user.id} (admin: {is_admin})")
        if result.data:
            for order in result.data:
                print(f"DEBUG: Order {order.get('id')} - Status: {order.get('status')}, Rider ID: {order.get('rider_id')}")
        
        return [OrderResponse(**order) for order in result.data]
        
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to fetch orders: {str(e)}"
        )

@app.get("/orders/{order_id}", response_model=OrderResponse)
async def get_order(order_id: str, current_user=Depends(get_current_user)):
    """Get a specific order"""
    try:
        user = current_user.user
        user_role = await _get_user_role_from_db(user.id)
        is_admin = user_role == "admin"

        # Use service client for admin to bypass RLS
        client = supabase_service if (is_admin and supabase_service) else supabase
        result = client.table("orders").select("*").eq("id", order_id).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found"
            )
        
        order = result.data[0]
        print(f"DEBUG: get_order - Order {order_id}: status={order.get('status')}, rider_id={order.get('rider_id')}, user_id={user.id}, is_admin={is_admin}")
        
        if not is_admin and order.get("rider_id") != user.id:
            print(f"WARNING: Rider {user.id} tried to access order {order_id} assigned to {order.get('rider_id')}")
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This order is not assigned to you"
            )
        
        return OrderResponse(**order)
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to fetch order: {str(e)}"
        )

@app.post("/orders/{order_id}/assign", response_model=OrderResponse)
async def assign_order(order_id: str, assign: OrderAssign, current_user=Depends(get_current_user)):
    """Assign an order to a rider (Admin only) - Only works if rider is currently active/logged in"""
    try:
        user = current_user.user
        await require_admin_async(user.id)

        # Verify the rider is active (logged in within last 5 minutes)
        rider_profile = await _get_user_profile_from_db(assign.rider_id)
        if not rider_profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Rider not found"
            )
        
        # Check if rider has the correct role
        rider_role = rider_profile.get("role", DEFAULT_RIDER_ROLE)
        if rider_role != "rider":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="User is not a rider"
            )
        
        # Check if rider is currently available (has manually set themselves as active)
        is_available = rider_profile.get("is_available", False)
        if not is_available:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Rider is not currently available. Only riders who have set themselves as available can receive order assignments."
            )
        
        # Get rider name
        rider_name = rider_profile.get("full_name", "Unknown Rider")
        if not rider_name:
            # Fallback to user_metadata if profile doesn't have full_name
            try:
                rider_response = await get_user_by_id(assign.rider_id)
                rider_name = rider_response.get("user_metadata", {}).get("full_name", "Unknown Rider")
            except Exception:
                rider_name = "Unknown Rider"
        
        # Verify order exists and is in pending status
        # Use service client for admin operations to bypass RLS
        # IMPORTANT: Service client MUST be used for admin updates to bypass RLS
        if not supabase_service:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Service key not configured. Cannot access orders. SUPABASE_SERVICE_KEY must be set in environment."
            )
        client = supabase_service  # Always use service client for admin operations
        
        try:
            order_result = client.table("orders").select("*").eq("id", order_id).execute()
        except Exception as query_error:
            print(f"Error querying order {order_id}: {str(query_error)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to query order: {str(query_error)}"
            )
        
        if not order_result.data or len(order_result.data) == 0:
            # Try to get all orders to debug (admin only)
            try:
                all_orders = client.table("orders").select("id, status").limit(10).execute()
                print(f"Debug: Found {len(all_orders.data) if all_orders.data else 0} orders in database")
                if all_orders.data:
                    print(f"Debug: Sample order IDs: {[o.get('id') for o in all_orders.data[:3]]}")
            except:
                pass
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Order not found with ID: {order_id}. Please verify the order exists."
            )
        
        order = order_result.data[0]
        order_status = order.get("status")
        existing_rider_id = order.get("rider_id")
        
        print(f"DEBUG: Order {order_id} - Status: '{order_status}' (type: {type(order_status)}), Rider ID: {existing_rider_id}, Target Rider: {assign.rider_id}")
        print(f"DEBUG: PENDING value: '{DeliveryStatus.PENDING.value}' (type: {type(DeliveryStatus.PENDING.value)})")
        print(f"DEBUG: Status match: {order_status == DeliveryStatus.PENDING.value}")
        print(f"DEBUG: Service client initialized: {supabase_service is not None}")
        print(f"DEBUG: Using client: {'service' if client == supabase_service else 'anon'}")
        
        # Check if order is already assigned to another rider
        if existing_rider_id and existing_rider_id != assign.rider_id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Order is already assigned to another rider. Please unassign it first."
            )
        
        # Check if order is already assigned to this rider
        if existing_rider_id == assign.rider_id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Order is already assigned to this rider"
            )
        
        # Check status - allow both 'pending' and None/null status
        if order_status and order_status != DeliveryStatus.PENDING.value:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Cannot assign order that is already {order_status}"
            )
        
        # Update order atomically - only update if:
        # 1. Order ID matches
        # 2. Status is still PENDING (prevents race conditions)
        # This ensures only one assignment can succeed even with concurrent requests
        # The status check acts as a lock - if another request already assigned it,
        # the status will be ASSIGNED and this update will fail
        # Use service client for admin operations
        
        # Perform atomic update - only succeeds if order is still PENDING (or NULL)
        # This prevents race conditions when multiple admins try to assign the same order
        try:
            # Build the update query - handle both PENDING status and NULL status
            # Use OR condition: (status = 'pending' OR status IS NULL)
            update_data = {
            "rider_id": assign.rider_id,
            "rider_name": rider_name,
            "status": DeliveryStatus.ASSIGNED.value,
            "updated_at": datetime.utcnow().isoformat()
            }
            
            # Perform update - use service client which should bypass RLS
            # The Supabase Python client requires .select() to return data from updates
            result = None
            
            if order_status == DeliveryStatus.PENDING.value or (order_status is None):
                # Execute update - use service client which bypasses RLS
                # Try with status check first for atomicity (prevents race conditions)
                print(f"DEBUG: Attempting assignment update for order {order_id} to rider {assign.rider_id}")
                print(f"DEBUG: Update data: {update_data}")
                
                # First attempt: Update with status check for atomicity
                # Handle both PENDING status and NULL status
                update_result = None
                try:
                    if order_status == DeliveryStatus.PENDING.value:
                        # Status is explicitly PENDING - use status check for atomicity
                        update_result = client.table("orders").update(update_data).eq("id", order_id).eq("status", DeliveryStatus.PENDING.value).execute()
                        print(f"DEBUG: Update with status check executed (status was PENDING)")
                        print(f"DEBUG: Update result data: {update_result.data if update_result else 'None'}")
                    else:
                        # Status is NULL - update without status check (can't use .is_() for NULL in WHERE clause reliably)
                        update_result = client.table("orders").update(update_data).eq("id", order_id).execute()
                        print(f"DEBUG: Update without status check executed (status was NULL)")
                        print(f"DEBUG: Update result data: {update_result.data if update_result else 'None'}")
                except Exception as update_ex:
                    print(f"ERROR: Update with status check failed: {str(update_ex)}")
                    print(f"ERROR: Error type: {type(update_ex)}")
                    import traceback
                    print(f"ERROR: Traceback: {traceback.format_exc()}")
                    # Try without status check as fallback
                    try:
                        update_result = client.table("orders").update(update_data).eq("id", order_id).execute()
                        print(f"DEBUG: Update without status check executed (fallback)")
                        print(f"DEBUG: Update result data: {update_result.data if update_result else 'None'}")
                    except Exception as update_ex2:
                        print(f"ERROR: Update without status check also failed: {str(update_ex2)}")
                        print(f"ERROR: Error type: {type(update_ex2)}")
                        import traceback
                        print(f"ERROR: Traceback: {traceback.format_exc()}")
                        raise HTTPException(
                            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                            detail=f"Failed to update order: {str(update_ex2)}"
                        )
                
                # Check if update_result actually returned data
                if update_result and update_result.data and len(update_result.data) > 0:
                    print(f"DEBUG: Update returned data directly: {update_result.data[0]}")
                    updated_order = update_result.data[0]
                    # Verify the update succeeded
                    if updated_order.get("status") == DeliveryStatus.ASSIGNED.value and updated_order.get("rider_id") == assign.rider_id:
                        print(f"DEBUG: Assignment successful via direct update result - order {order_id} assigned to rider {assign.rider_id}")
                        # Wait a tiny bit to ensure database commit
                        import asyncio
                        await asyncio.sleep(0.1)
                        return OrderResponse(**updated_order)
                    else:
                        print(f"WARNING: Update returned data but values don't match - status: {updated_order.get('status')}, rider_id: {updated_order.get('rider_id')}")
                elif update_result:
                    # Update executed but returned no data - this might mean no rows matched
                    print(f"WARNING: Update executed but returned no data. This might mean the WHERE clause didn't match any rows.")
                    print(f"WARNING: Order status was: {order_status}, Order ID: {order_id}")
                else:
                    print(f"WARNING: Update result is None - update may have failed silently")
                
                # Wait a tiny bit to ensure database commit
                import asyncio
                await asyncio.sleep(0.2)  # Increased wait time
                
                # Re-fetch the updated order to verify (fallback if update_result didn't return data)
                result = client.table("orders").select("*").eq("id", order_id).execute()
                
                if not result.data or len(result.data) == 0:
                    raise HTTPException(
                        status_code=status.HTTP_404_NOT_FOUND,
                        detail="Order not found after update"
                    )
                
                updated_order = result.data[0]
                print(f"DEBUG: After update - Order {order_id}: status={updated_order.get('status')}, rider_id={updated_order.get('rider_id')}, rider_name={updated_order.get('rider_name')}")
                
                # Verify the update succeeded
                if updated_order.get("status") == DeliveryStatus.ASSIGNED.value and updated_order.get("rider_id") == assign.rider_id:
                    print(f"DEBUG: Assignment successful - order {order_id} assigned to rider {assign.rider_id}")
                    
                    # Verify the rider can see this order (using regular client to simulate rider view)
                    try:
                        # Use a separate query to verify RLS allows the rider to see it
                        # This simulates what happens when the rider fetches orders
                        rider_check = supabase.table("orders").select("*").eq("id", order_id).execute()
                        if rider_check.data and len(rider_check.data) > 0:
                            rider_order = rider_check.data[0]
                            if rider_order.get("rider_id") == assign.rider_id:
                                print(f"DEBUG: Verified - rider {assign.rider_id} can see the assigned order via RLS")
                            else:
                                print(f"WARNING: Rider {assign.rider_id} cannot see order via RLS - rider_id mismatch: {rider_order.get('rider_id')}")
                        else:
                            print(f"WARNING: Rider {assign.rider_id} cannot see the assigned order via RLS (no data returned)")
                    except Exception as rls_check_error:
                        print(f"WARNING: Could not verify rider can see order via RLS: {str(rls_check_error)}")
                    
                    return OrderResponse(**updated_order)
                else:
                    # Update didn't work as expected
                    print(f"ERROR: Assignment failed - Order status: {updated_order.get('status')}, Expected: {DeliveryStatus.ASSIGNED.value}")
                    print(f"ERROR: Order rider_id: {updated_order.get('rider_id')}, Expected: {assign.rider_id}")
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail=f"Failed to assign order. Order status is '{updated_order.get('status')}' and rider_id is '{updated_order.get('rider_id')}'. Expected status 'assigned' and rider_id '{assign.rider_id}'."
                    )
            else:
                # Status is something else - this shouldn't happen but handle it
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Order status is '{order_status}', not 'pending'. Cannot assign."
                )
            
        except HTTPException:
            raise
        except Exception as update_error:
            print(f"ERROR: Update query failed for order {order_id}: {str(update_error)}")
            print(f"ERROR: Full error details: {repr(update_error)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to update order: {str(update_error)}"
            )
        
        # This should not be reached if assignment succeeded, but handle edge cases
        if not result or not result.data or len(result.data) == 0:
            # Update failed - this usually means the order was already assigned by another request
            # Re-fetch the order to see its current state and provide a helpful error message
            try:
                order_check = client.table("orders").select("*").eq("id", order_id).execute()
                if order_check.data and len(order_check.data) > 0:
                    current_order = order_check.data[0]
                    current_status = current_order.get("status")
                    current_rider_id = current_order.get("rider_id")
                    
                    # Order was already assigned to someone else (race condition detected)
                    if current_rider_id and current_rider_id != assign.rider_id:
                        # Get the rider name for better error message
                        assigned_rider_name = "another rider"
                        try:
                            assigned_rider_profile = await _get_user_profile_from_db(current_rider_id)
                            if assigned_rider_profile:
                                assigned_rider_name = assigned_rider_profile.get("full_name", "another rider") or "another rider"
                        except:
                            pass
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Order was already assigned to {assigned_rider_name}. Another admin may have assigned it simultaneously. Please refresh the page to see the current assignment."
                        )
                    
                    # Order was already assigned to this rider (shouldn't happen, but handle gracefully)
                    if current_rider_id == assign.rider_id:
                        # Return the existing order since it's already assigned correctly
                        return OrderResponse(**current_order)
                    
                    # Order status changed (not PENDING anymore) - likely assigned by another request
                    if current_status != DeliveryStatus.PENDING.value:
                        if current_status == DeliveryStatus.ASSIGNED.value:
                            raise HTTPException(
                                status_code=status.HTTP_400_BAD_REQUEST,
                                detail="Order was already assigned to another rider. The order may have been assigned by another admin at the same time. Please refresh the page to see the current assignment."
                            )
                        else:
                            raise HTTPException(
                                status_code=status.HTTP_400_BAD_REQUEST,
                                detail=f"Order status is '{current_status}'. Cannot assign order that is not in pending status."
                            )
                    
                    # If status is still PENDING but update failed, something unexpected happened
                    print(f"DEBUG: Update failed but order status is still {current_status}. Order ID: {order_id}, Rider ID: {current_rider_id}")
                    print(f"DEBUG: Original order status was: {order_status}, Current status: {current_status}")
                    print(f"DEBUG: Using service client: {client == supabase_service}")
                    
                    # Check if there's a rider_id mismatch
                    if current_rider_id and current_rider_id != assign.rider_id:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Order was assigned to another rider while processing. Please refresh the page."
                        )
                    
                    # If status is still PENDING and no rider_id, try the update again without status check
                    # This handles cases where RLS or triggers might be interfering
                    if current_status == DeliveryStatus.PENDING.value and not current_rider_id:
                        print(f"DEBUG: Retrying update without status check for order {order_id}")
                        try:
                            # Try with just ID match - no status check
                            retry_result = client.table("orders").update({
            "rider_id": assign.rider_id,
            "rider_name": rider_name,
            "status": DeliveryStatus.ASSIGNED.value,
            "updated_at": datetime.utcnow().isoformat()
        }).eq("id", order_id).execute()
        
                            print(f"DEBUG: Retry result: {len(retry_result.data) if retry_result.data else 0} rows updated")
                            
                            if retry_result.data and len(retry_result.data) > 0:
                                print(f"DEBUG: Retry successful for order {order_id}")
                                return OrderResponse(**retry_result.data[0])
                            else:
                                # Retry also failed - check if order was updated by trigger or something else
                                final_check = client.table("orders").select("*").eq("id", order_id).execute()
                                if final_check.data and len(final_check.data) > 0:
                                    final_order = final_check.data[0]
                                    if final_order.get("rider_id") == assign.rider_id:
                                        # Order was actually updated, just not returned
                                        print(f"DEBUG: Order was updated but not returned in response")
                                        return OrderResponse(**final_order)
                        except Exception as retry_error:
                            print(f"ERROR: Retry update also failed: {str(retry_error)}")
                            print(f"ERROR: Retry error type: {type(retry_error)}")
                            import traceback
                            print(f"ERROR: Retry traceback: {traceback.format_exc()}")
                    
                    # Final attempt: try with raw SQL-like approach using filter
                    print(f"DEBUG: Attempting final update with minimal conditions")
                    try:
                        final_update = client.table("orders").update({
                            "rider_id": assign.rider_id,
                            "rider_name": rider_name,
                            "status": DeliveryStatus.ASSIGNED.value,
                            "updated_at": datetime.utcnow().isoformat()
                        }).eq("id", order_id).execute()
                        
                        if final_update.data and len(final_update.data) > 0:
                            print(f"DEBUG: Final update successful")
                            return OrderResponse(**final_update.data[0])
                    except Exception as final_error:
                        print(f"ERROR: Final update attempt failed: {str(final_error)}")
                    
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Failed to assign order. The update query returned no results. This may be due to database constraints or RLS policies. Please verify the order exists and try again."
                    )
                else:
                    # Order doesn't exist
                    raise HTTPException(
                        status_code=status.HTTP_404_NOT_FOUND,
                        detail=f"Order not found with ID: {order_id}"
                    )
            except HTTPException:
                # Re-raise HTTP exceptions (our specific error messages)
                raise
            except Exception as check_error:
                # If we can't check the order, provide a helpful generic error
                print(f"Error checking order state after failed update: {str(check_error)}")
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Failed to assign order. The order may have been assigned by another request. Please refresh the page and try again."
                )
        
        # Ensure only one order was updated
        if len(result.data) > 1:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Multiple orders were updated. This should not happen."
            )
        
        return OrderResponse(**result.data[0])
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to assign order: {str(e)}"
        )

@app.post("/orders/{order_id}/accept", response_model=OrderResponse)
async def accept_order(order_id: str, current_user=Depends(get_current_user)):
    """Accept an assigned order (Rider only)"""
    try:
        # Check if order is assigned to this rider
        result = supabase.table("orders").select("*").eq("id", order_id).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found"
            )
        
        order = result.data[0]
        if order.get("rider_id") != current_user.user.id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This order is not assigned to you"
            )
        
        if order.get("status") != DeliveryStatus.ASSIGNED.value:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Order is not in assigned status"
            )
        
        # Update order status atomically - only if still in ASSIGNED status
        # This prevents race conditions
        # Note: Supabase Python client update() doesn't return data reliably
        # We'll update and then re-fetch the data
        update_data = {
            "status": DeliveryStatus.ACCEPTED.value,
            "updated_at": datetime.utcnow().isoformat()
        }
        
        # Execute update with atomic status check
        try:
            update_result = supabase.table("orders").update(update_data).eq("id", order_id).eq("status", DeliveryStatus.ASSIGNED.value).execute()
            print(f"DEBUG: Accept order update executed for order {order_id}")
        except Exception as update_error:
            print(f"ERROR: Update failed for order {order_id}: {str(update_error)}")
            print(f"ERROR: Update error type: {type(update_error)}")
            # Continue to check the order state
        
        # Re-fetch the updated order to verify and return
        result = supabase.table("orders").select("*").eq("id", order_id).execute()
        
        if not result.data or len(result.data) == 0:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found after update"
            )
        
        updated_order = result.data[0]
        current_status = updated_order.get("status")
        updated_rider_id = updated_order.get("rider_id")
        
        print(f"DEBUG: After update - Order {order_id} status: {current_status}, rider_id: {updated_rider_id}, expected rider: {current_user.user.id}")
        
        # Check if update succeeded
        if current_status == DeliveryStatus.ACCEPTED.value and updated_rider_id == current_user.user.id:
            # Success - order was accepted
            print(f"DEBUG: Order {order_id} successfully accepted")
            return OrderResponse(**updated_order)
        elif current_status == DeliveryStatus.ASSIGNED.value:
            # Update didn't work - order is still assigned
            # This could be due to RLS or the status check in the WHERE clause
            print(f"WARNING: Update didn't change status - order {order_id} is still ASSIGNED")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to accept order. The order state may have changed or RLS policy is blocking the update. Please refresh and try again."
            )
        elif current_status != DeliveryStatus.ASSIGNED.value and current_status != DeliveryStatus.ACCEPTED.value:
            # Order status changed to something else
            print(f"WARNING: Order {order_id} status changed to {current_status}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Order status is '{current_status}'. Cannot accept order that is not in assigned status."
            )
        else:
            # Order was already accepted (race condition)
            print(f"DEBUG: Order {order_id} was already accepted")
            return OrderResponse(**updated_order)
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to accept order: {str(e)}"
        )

@app.post("/orders/{order_id}/reject", response_model=OrderResponse)
async def reject_order(order_id: str, current_user=Depends(get_current_user)):
    """Reject an assigned order (Rider only)"""
    try:
        # Check if order is assigned to this rider
        result = supabase.table("orders").select("*").eq("id", order_id).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found"
            )
        
        order = result.data[0]
        if order.get("rider_id") != current_user.user.id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This order is not assigned to you"
            )
        
        # Update order status and remove rider assignment
        # Only update if still in ASSIGNED status (atomic operation)
        update_result = supabase.table("orders").update({
            "status": DeliveryStatus.REJECTED.value,
            "rider_id": None,
            "rider_name": None,
            "updated_at": datetime.utcnow().isoformat()
        }).eq("id", order_id).eq("status", DeliveryStatus.ASSIGNED.value).execute()
        
        if not update_result.data or len(update_result.data) == 0:
            # Update failed - check what happened
            try:
                order_check = supabase.table("orders").select("*").eq("id", order_id).execute()
                if order_check.data and len(order_check.data) > 0:
                    current_order = order_check.data[0]
                    current_status = current_order.get("status")
                    if current_status == DeliveryStatus.REJECTED.value:
                        # Already rejected - return the current order
                        return OrderResponse(**current_order)
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Order status changed to '{current_status}'. Cannot reject order that is not in assigned status."
                        )
                else:
                    raise HTTPException(
                        status_code=status.HTTP_404_NOT_FOUND,
                        detail="Order not found"
                    )
            except HTTPException:
                raise
            except Exception as check_error:
                print(f"Error checking order state after failed update: {str(check_error)}")
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Failed to reject order. The order state may have changed. Please refresh and try again."
                )
        
        return OrderResponse(**update_result.data[0])
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to reject order: {str(e)}"
        )

@app.post("/orders/{order_id}/status", response_model=OrderResponse)
async def update_order_status(
    order_id: str,
    status_update: OrderStatusUpdate,
    current_user=Depends(get_current_user)
):
    """Update order delivery status (Rider only)"""
    try:
        # Check if order is accepted by this rider
        result = supabase.table("orders").select("*").eq("id", order_id).execute()
        
        if not result.data:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found"
            )
        
        order = result.data[0]
        if order.get("rider_id") != current_user.user.id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This order is not assigned to you"
            )
        
        # Validate status transition
        current_status = order.get("status")
        new_status = status_update.status.value
        
        valid_transitions = {
            DeliveryStatus.ACCEPTED.value: [
                DeliveryStatus.REACHED_RESTAURANT.value
            ],
            DeliveryStatus.REACHED_RESTAURANT.value: [
                DeliveryStatus.PICKED_FOOD.value
            ],
            DeliveryStatus.PICKED_FOOD.value: [
                DeliveryStatus.OUT_FOR_DELIVERY.value
            ],
            DeliveryStatus.OUT_FOR_DELIVERY.value: [
                DeliveryStatus.REACHED_DESTINATION.value
            ],
            DeliveryStatus.REACHED_DESTINATION.value: [
                DeliveryStatus.DELIVERED.value
            ]
        }
        
        if current_status in valid_transitions:
            if new_status not in valid_transitions[current_status]:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Cannot transition from {current_status} to {new_status}"
                )
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Invalid status transition from {current_status}"
            )
        
        # Update order status atomically - only if still in expected current status
        # This prevents race conditions
        update_result = supabase.table("orders").update({
            "status": new_status,
            "updated_at": datetime.utcnow().isoformat()
        }).eq("id", order_id).eq("status", current_status).execute()
        
        if not update_result.data or len(update_result.data) == 0:
            # Update failed - check what happened
            try:
                order_check = supabase.table("orders").select("*").eq("id", order_id).execute()
                if order_check.data and len(order_check.data) > 0:
                    current_order = order_check.data[0]
                    updated_status = current_order.get("status")
                    if updated_status == new_status:
                        # Already updated - return the current order
                        return OrderResponse(**current_order)
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Order status changed to '{updated_status}'. Cannot update from '{current_status}' to '{new_status}'."
                        )
                else:
                    raise HTTPException(
                        status_code=status.HTTP_404_NOT_FOUND,
                        detail="Order not found"
                    )
            except HTTPException:
                raise
            except Exception as check_error:
                print(f"Error checking order state after failed update: {str(check_error)}")
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Failed to update order status. The order state may have changed. Please refresh and try again."
                )
        
        return OrderResponse(**update_result.data[0])
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to update order status: {str(e)}"
        )

@app.get("/riders", response_model=List[dict])
async def get_riders(current_user=Depends(get_current_user)):
    """Get only active/available riders (Admin only) - Only returns riders who have manually set themselves as available"""
    try:
        user = current_user.user
        await require_admin_async(user.id)

        # Get only available riders from user_profiles table
        # Active riders are those who have is_available = true
        try:
            # Use service client to bypass RLS policies
            # RLS only allows users to see their own profile, but admin needs to see all riders
            if not supabase_service:
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Service key not configured. Cannot fetch riders."
                )
            client = supabase_service
            
            # Query for riders who are available
            # Try both boolean True and string 'true' for compatibility
            try:
                profiles_result = client.table("user_profiles").select("*").eq("role", "rider").eq("is_available", True).order("full_name").execute()
            except Exception as bool_error:
                print(f"WARNING: Boolean query failed, trying alternative: {str(bool_error)}")
                # Fallback: try with string 'true'
                profiles_result = client.table("user_profiles").select("*").eq("role", "rider").eq("is_available", "true").order("full_name").execute()
            
            print(f"DEBUG: Found {len(profiles_result.data) if profiles_result.data else 0} available riders in database")
            
            # If no results, check all riders to debug
            if not profiles_result.data:
                all_riders = client.table("user_profiles").select("*").eq("role", "rider").execute()
                print(f"DEBUG: Total riders in database: {len(all_riders.data) if all_riders.data else 0}")
                if all_riders.data:
                    for rider in all_riders.data:
                        print(f"DEBUG: Rider {rider.get('id')}: is_available = {rider.get('is_available')} (type: {type(rider.get('is_available'))})")
            
            if not profiles_result.data:
                print("DEBUG: No riders found with is_available=true")
                return []
            
            # Get user details from auth for these riders
            user_ids = [p["id"] for p in profiles_result.data]
            profiles_dict = {p["id"]: p for p in profiles_result.data}
            
            print(f"DEBUG: Fetching user details for {len(user_ids)} riders")
            
            service_key = _ensure_service_key()
            if not service_key:
                print("ERROR: SUPABASE_SERVICE_KEY is not set")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Service key not configured"
                )
            
            headers = {
                "Authorization": f"Bearer {service_key}",
                "apikey": service_key
            }
            
            riders = []
            failed_count = 0
            async with httpx.AsyncClient() as client:
                # Fetch user details for each available rider
                for user_id in user_ids:
                    try:
                        response = await client.get(
                            f"{supabase_url}/auth/v1/admin/users/{user_id}",
                            headers=headers,
                            timeout=5.0
                        )
                        
                        if response.status_code == 200:
                            supa_user = response.json()
                            profile = profiles_dict.get(user_id, {})
                            
                            riders.append({
                                "id": user_id,
                                "email": supa_user.get("email", ""),
                                "full_name": profile.get("full_name", "") or supa_user.get("user_metadata", {}).get("full_name", ""),
                                "is_available": profile.get("is_available", False)
                            })
                        else:
                            print(f"WARNING: Failed to fetch user {user_id}: Status {response.status_code}")
                            failed_count += 1
                    except Exception as e:
                        # Skip riders we can't fetch details for
                        print(f"ERROR: Could not fetch user details for {user_id}: {str(e)}")
                        failed_count += 1
                        continue
            
            print(f"DEBUG: Successfully fetched {len(riders)} riders, {failed_count} failed")
            return riders
            
        except HTTPException:
            raise
        except Exception as e:
            # Log the full error for debugging
            import traceback
            error_trace = traceback.format_exc()
            print(f"ERROR in get_riders - Query failed: {str(e)}")
            print(f"ERROR Traceback: {error_trace}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to fetch riders: {str(e)}"
            )
            
    except HTTPException:
        raise
    except Exception as e:
        # Return error instead of empty list
        import traceback
        error_trace = traceback.format_exc()
        print(f"ERROR in get_riders - Outer exception: {str(e)}")
        print(f"ERROR Traceback: {error_trace}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to fetch riders: {str(e)}"
        )

async def get_user_by_id(user_id: str) -> dict:
    """Helper function to get user by ID"""
    service_key = _ensure_service_key()
    headers = {
        "Authorization": f"Bearer {service_key}",
        "apikey": service_key
    }
    
    async with httpx.AsyncClient() as client:
        response = await client.get(
            f"{supabase_url}/auth/v1/admin/users/{user_id}",
            headers=headers,
            timeout=10.0
        )
        
        if response.status_code != 200:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User not found"
            )
        
        return response.json()

@app.get("/auth/statistics", response_model=RiderStatistics)
async def get_rider_statistics(current_user=Depends(get_current_user)):
    """Get detailed rider statistics including monthly and yearly earnings (Available for riders and admins)"""
    try:
        user = current_user.user
        user_role = await _get_user_role_from_db(user.id)
        
        # Allow both riders and admins to access statistics
        if user_role not in ["rider", "admin"]:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Statistics are only available for riders and admins"
            )
        
        # Get profile from database
        profile = await _get_user_profile_from_db(user.id)
        
        # For admins, show aggregate statistics across all orders
        # For riders, show their personal statistics
        if user_role == "admin":
            # Admin statistics: aggregate all orders
            client = supabase_service if supabase_service else supabase
            if not client:
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Service key not configured. Cannot fetch statistics."
                )
            
            # Get all orders for admin statistics
            all_orders = client.table("orders").select("earnings, status, created_at, rider_id").execute()
            
            # Calculate aggregate statistics
            total_earnings = 0.0
            total_orders_assigned = 0
            total_orders_accepted = 0
            total_orders_delivered = 0
            
            if all_orders.data:
                for order in all_orders.data:
                    if order.get("rider_id"):
                        total_orders_assigned += 1
                    if order.get("status") == "accepted":
                        total_orders_accepted += 1
                    if order.get("status") == "delivered":
                        total_orders_delivered += 1
                        total_earnings += order.get("earnings", 0.0) or 0.0
            
            # Calculate monthly and yearly statistics
            now = datetime.now(timezone.utc)
            start_of_month = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
            start_of_year = now.replace(month=1, day=1, hour=0, minute=0, second=0, microsecond=0)
            
            earnings_this_month = 0.0
            earnings_this_year = 0.0
            orders_assigned_this_month = 0
            orders_delivered_this_month = 0
            
            if all_orders.data:
                for order in all_orders.data:
                    try:
                        created_at_str = order.get("created_at", "")
                        if created_at_str:
                            if created_at_str.endswith("Z"):
                                created_at_str = created_at_str[:-1] + "+00:00"
                            elif "+" not in created_at_str and "Z" not in created_at_str:
                                created_at_str = created_at_str + "+00:00"
                            order_created = datetime.fromisoformat(created_at_str)
                        else:
                            continue
                    except (ValueError, AttributeError):
                        continue
                    
                    earnings = order.get("earnings", 0.0) or 0.0
                    order_status = order.get("status", "")
                    
                    if order_created >= start_of_month:
                        if order_status == "delivered":
                            earnings_this_month += earnings
                            orders_delivered_this_month += 1
                        if order.get("rider_id"):
                            orders_assigned_this_month += 1
                    
                    if order_created >= start_of_year and order_status == "delivered":
                        earnings_this_year += earnings
            
            return RiderStatistics(
                total_earnings=float(total_earnings),
                total_orders_assigned=total_orders_assigned,
                total_orders_accepted=total_orders_accepted,
                total_orders_delivered=total_orders_delivered,
                earnings_this_month=earnings_this_month,
                earnings_this_year=earnings_this_year,
                orders_assigned_this_month=orders_assigned_this_month,
                orders_delivered_this_month=orders_delivered_this_month
            )
        
        # Rider statistics: personal statistics
        if not profile:
            # Return zeros if profile doesn't exist
            return RiderStatistics(
                total_earnings=0.0,
                total_orders_assigned=0,
                total_orders_accepted=0,
                total_orders_delivered=0,
                earnings_this_month=0.0,
                earnings_this_year=0.0,
                orders_assigned_this_month=0,
                orders_delivered_this_month=0
            )
        
        # Get total statistics from profile
        total_earnings = profile.get("total_earnings", 0.0) or 0.0
        total_orders_assigned = profile.get("total_orders_assigned", 0) or 0
        total_orders_accepted = profile.get("total_orders_accepted", 0) or 0
        total_orders_delivered = profile.get("total_orders_delivered", 0) or 0
        
        # Calculate monthly and yearly statistics from orders
        now = datetime.now(timezone.utc)
        start_of_month = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        start_of_year = now.replace(month=1, day=1, hour=0, minute=0, second=0, microsecond=0)
        
        # Use service client to query orders
        client = supabase_service if supabase_service else supabase
        
        # Get orders for this rider
        all_orders = client.table("orders").select("earnings, status, created_at, rider_id").eq("rider_id", user.id).execute()
        
        earnings_this_month = 0.0
        earnings_this_year = 0.0
        orders_assigned_this_month = 0
        orders_delivered_this_month = 0
        
        if all_orders.data:
            for order in all_orders.data:
                try:
                    created_at_str = order.get("created_at", "")
                    if created_at_str:
                        # Handle different datetime formats
                        if created_at_str.endswith("Z"):
                            created_at_str = created_at_str[:-1] + "+00:00"
                        elif "+" not in created_at_str and "Z" not in created_at_str:
                            created_at_str = created_at_str + "+00:00"
                        order_created = datetime.fromisoformat(created_at_str)
                    else:
                        continue
                except (ValueError, AttributeError):
                    # Skip orders with invalid dates
                    continue
                
                earnings = order.get("earnings", 0.0) or 0.0
                order_status = order.get("status", "")
                
                # Monthly statistics
                if order_created >= start_of_month:
                    if order_status == "delivered":
                        earnings_this_month += earnings
                        orders_delivered_this_month += 1
                    if order.get("rider_id"):
                        orders_assigned_this_month += 1
                
                # Yearly statistics
                if order_created >= start_of_year and order_status == "delivered":
                    earnings_this_year += earnings
        
        return RiderStatistics(
            total_earnings=float(total_earnings),
            total_orders_assigned=total_orders_assigned,
            total_orders_accepted=total_orders_accepted,
            total_orders_delivered=total_orders_delivered,
            earnings_this_month=earnings_this_month,
            earnings_this_year=earnings_this_year,
            orders_assigned_this_month=orders_assigned_this_month,
            orders_delivered_this_month=orders_delivered_this_month
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to fetch statistics: {str(e)}"
        )

@app.get("/admin/summary", response_model=AdminSummaryReport)
async def get_admin_summary(current_user=Depends(get_current_user)):
    """Get comprehensive admin summary report (Admin only)"""
    try:
        user = current_user.user
        await require_admin_async(user.id)
        
        client = supabase_service if supabase_service else supabase
        if not client:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Service key not configured. Cannot fetch summary."
            )
        
        # Get all orders
        all_orders_result = client.table("orders").select("*").execute()
        all_orders = all_orders_result.data if all_orders_result.data else []
        
        # Get all riders
        riders_result = client.table("user_profiles").select("*").eq("role", "rider").execute()
        all_riders = riders_result.data if riders_result.data else []
        
        # Initialize counters
        total_orders = len(all_orders)
        pending_orders = 0
        assigned_orders = 0
        accepted_orders = 0
        delivered_orders = 0
        cancelled_orders = 0
        rejected_orders = 0
        total_transactions = 0.0
        total_earnings_paid = 0.0
        active_riders = 0
        orders_this_month = 0
        orders_this_year = 0
        revenue_this_month = 0.0
        revenue_this_year = 0.0
        
        # Calculate date ranges
        now = datetime.now(timezone.utc)
        start_of_month = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        start_of_year = now.replace(month=1, day=1, hour=0, minute=0, second=0, microsecond=0)
        
        # Count orders by status
        for order in all_orders:
            order_status = order.get("status", "").lower()
            price = order.get("price", 0.0) or 0.0
            earnings = order.get("earnings", 0.0) or 0.0
            
            # Count by status
            if order_status == "pending":
                pending_orders += 1
            elif order_status == "assigned":
                assigned_orders += 1
            elif order_status == "accepted":
                accepted_orders += 1
            elif order_status == "delivered":
                delivered_orders += 1
                total_earnings_paid += earnings
            elif order_status == "rejected":
                rejected_orders += 1
            elif order_status in ["cancelled", "canceled"]:
                cancelled_orders += 1
            
            # Total transactions (all orders with price)
            total_transactions += price
            
            # Time-based statistics
            try:
                created_at_str = order.get("created_at", "")
                if created_at_str:
                    if created_at_str.endswith("Z"):
                        created_at_str = created_at_str[:-1] + "+00:00"
                    elif "+" not in created_at_str and "Z" not in created_at_str:
                        created_at_str = created_at_str + "+00:00"
                    order_created = datetime.fromisoformat(created_at_str)
                    
                    if order_created >= start_of_month:
                        orders_this_month += 1
                        if order_status == "delivered":
                            revenue_this_month += price
                    
                    if order_created >= start_of_year:
                        orders_this_year += 1
                        if order_status == "delivered":
                            revenue_this_year += price
            except (ValueError, AttributeError):
                pass
        
        # Count active riders (those with is_available = true)
        for rider in all_riders:
            if rider.get("is_available", False):
                active_riders += 1
        
        return AdminSummaryReport(
            total_orders=total_orders,
            pending_orders=pending_orders,
            assigned_orders=assigned_orders,
            accepted_orders=accepted_orders,
            delivered_orders=delivered_orders,
            cancelled_orders=cancelled_orders,
            rejected_orders=rejected_orders,
            total_transactions=float(total_transactions),
            total_earnings_paid=float(total_earnings_paid),
            active_riders=active_riders,
            total_riders=len(all_riders),
            orders_this_month=orders_this_month,
            orders_this_year=orders_this_year,
            revenue_this_month=float(revenue_this_month),
            revenue_this_year=float(revenue_this_year)
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to fetch admin summary: {str(e)}"
        )

@app.post("/orders/{order_id}/cancel", response_model=OrderResponse)
async def cancel_order(order_id: str, current_user=Depends(get_current_user)):
    """Cancel an order (Admin only)"""
    try:
        user = current_user.user
        await require_admin_async(user.id)
        
        client = supabase_service if supabase_service else supabase
        if not client:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Service key not configured. Cannot access orders."
            )
        
        # Get order
        order_result = client.table("orders").select("*").eq("id", order_id).execute()
        
        if not order_result.data or len(order_result.data) == 0:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Order not found"
            )
        
        order = order_result.data[0]
        current_status = order.get("status", "")
        
        # Don't allow cancelling already delivered or cancelled orders
        if current_status == "delivered":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot cancel an order that has already been delivered"
            )
        
        if current_status in ["cancelled", "canceled"]:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Order is already cancelled"
            )
        
        # Update order to cancelled status
        update_result = client.table("orders").update({
            "status": "cancelled",
            "updated_at": datetime.utcnow().isoformat()
        }).eq("id", order_id).execute()
        
        if not update_result.data or len(update_result.data) == 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Failed to cancel order"
            )
        
        return OrderResponse(**update_result.data[0])
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to cancel order: {str(e)}"
        )

# Google Maps Directions API Proxy (to avoid CORS issues in web)
@app.get("/api/maps/directions")
async def get_directions(
    origin: str,
    destination: str,
    current_user=Depends(get_current_user)
):
    """
    Proxy endpoint for Google Maps Directions API.
    This avoids CORS issues when calling from Flutter web.
    Requires authentication.
    """
    try:
        google_maps_api_key = os.getenv("GOOGLE_MAPS_API_KEY", "AIzaSyBKULRK2LFiItI-9aHcVm_ZL7Ft0Uhk-RY")
        
        # Build the Google Maps Directions API URL
        url = f"https://maps.googleapis.com/maps/api/directions/json"
        params = {
            "origin": origin,
            "destination": destination,
            "key": google_maps_api_key,
            "alternatives": "false",
            "mode": "driving"
        }
        
        # Make request to Google Maps API from server (no CORS issues)
        async with httpx.AsyncClient() as client:
            response = await client.get(url, params=params, timeout=30.0)
            
            if response.status_code == 200:
                return response.json()
            else:
                raise HTTPException(
                    status_code=response.status_code,
                    detail=f"Google Maps API error: {response.text}"
                )
    except httpx.HTTPError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Failed to reach Google Maps API: {str(e)}"
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error fetching directions: {str(e)}"
        )

if __name__ == "__main__":
    import uvicorn
    # Use 0.0.0.0 to allow connections from network (not just localhost)
    # This allows physical devices on the same WiFi to connect
    uvicorn.run(app, host="0.0.0.0", port=8000)

