import axios from 'axios';

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8000';

const api = axios.create({
    baseURL: API_BASE_URL,
    headers: {
        'Content-Type': 'application/json',
    },
});

// Add token to requests
api.interceptors.request.use((config) => {
    if (typeof window !== 'undefined') {
        const token = localStorage.getItem('access_token');
        if (token) {
            config.headers.Authorization = `Bearer ${token}`;
        }
    }
    return config;
});

export interface SignUpData {
    email: string;
    password: string;
    full_name?: string;
}

export interface LoginData {
    email: string;
    password: string;
}

export interface User {
    id: string;
    email: string;
    full_name?: string;
    role?: string;
    created_at?: string;
    total_earnings?: number;
    total_orders_assigned?: number;
    total_orders_accepted?: number;
    total_orders_delivered?: number;
}

export interface RiderStatistics {
    total_earnings: number;
    total_orders_assigned: number;
    total_orders_accepted: number;
    total_orders_delivered: number;
    earnings_this_month: number;
    earnings_this_year: number;
    orders_assigned_this_month: number;
    orders_delivered_this_month: number;
}

export interface AdminSummaryReport {
    total_orders: number;
    pending_orders: number;
    assigned_orders: number;
    accepted_orders: number;
    delivered_orders: number;
    cancelled_orders: number;
    rejected_orders: number;
    total_transactions: number;
    total_earnings_paid: number;
    active_riders: number;
    total_riders: number;
    orders_this_month: number;
    orders_this_year: number;
    revenue_this_month: number;
    revenue_this_year: number;
}

export interface AuthResponse {
    access_token: string;
    token_type: string;
    user: User;
}

export const authAPI = {
    signup: async (data: SignUpData): Promise<AuthResponse> => {
        const response = await api.post<AuthResponse>('/auth/signup', data);
        if (response.data.access_token) {
            localStorage.setItem('access_token', response.data.access_token);
        }
        return response.data;
    },

    login: async (data: LoginData): Promise<AuthResponse> => {
        const response = await api.post<AuthResponse>('/auth/login', data);
        if (response.data.access_token) {
            localStorage.setItem('access_token', response.data.access_token);
        }
        return response.data;
    },

    logout: async (): Promise<void> => {
        await api.post('/auth/logout');
        localStorage.removeItem('access_token');
    },

    getProfile: async (): Promise<User> => {
        const response = await api.get<User>('/auth/profile');
        return response.data;
    },

    getRiderStatistics: async (): Promise<RiderStatistics> => {
        const response = await api.get<RiderStatistics>('/auth/statistics');
        return response.data;
    },

    getAdminSummary: async (): Promise<AdminSummaryReport> => {
        const response = await api.get<AdminSummaryReport>('/admin/summary');
        return response.data;
    },
};

export default api;

