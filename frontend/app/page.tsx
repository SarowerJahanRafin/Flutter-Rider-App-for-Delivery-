'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { authAPI, User, RiderStatistics, AdminSummaryReport } from '@/lib/api';

export default function Home() {
    const router = useRouter();
    const [user, setUser] = useState<User | null>(null);
    const [statistics, setStatistics] = useState<RiderStatistics | null>(null);
    const [adminSummary, setAdminSummary] = useState<AdminSummaryReport | null>(null);
    const [loading, setLoading] = useState(true);
    const [loadingStats, setLoadingStats] = useState(false);

    useEffect(() => {
        const checkAuth = async () => {
            const token = localStorage.getItem('access_token');
            if (!token) {
                router.push('/login');
                return;
            }

            try {
                const profile = await authAPI.getProfile();
                setUser(profile);

                // Load statistics if user is a rider or admin
                if (profile.role === 'rider' || profile.role === 'admin') {
                    if (profile.role === 'admin') {
                        loadAdminSummary();
                    } else {
                        loadStatistics();
                    }
                }
            } catch (error) {
                console.error('Failed to fetch profile:', error);
                localStorage.removeItem('access_token');
                router.push('/login');
            } finally {
                setLoading(false);
            }
        };

        checkAuth();
    }, [router]);

    const loadStatistics = async () => {
        setLoadingStats(true);
        try {
            const stats = await authAPI.getRiderStatistics();
            setStatistics(stats);
        } catch (error) {
            console.error('Failed to load statistics:', error);
        } finally {
            setLoadingStats(false);
        }
    };

    const loadAdminSummary = async () => {
        setLoadingStats(true);
        try {
            const summary = await authAPI.getAdminSummary();
            setAdminSummary(summary);
        } catch (error) {
            console.error('Failed to load admin summary:', error);
        } finally {
            setLoadingStats(false);
        }
    };

    const handleLogout = async () => {
        try {
            await authAPI.logout();
            router.push('/login');
        } catch (error) {
            console.error('Logout failed:', error);
            localStorage.removeItem('access_token');
            router.push('/login');
        }
    };

    const formatCurrency = (amount: number) => {
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
        }).format(amount);
    };

    if (loading) {
        return (
            <div className="min-h-screen flex items-center justify-center bg-gray-50">
                <div className="text-center">
                    <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
                    <p className="mt-4 text-gray-600">Loading...</p>
                </div>
            </div>
        );
    }

    if (!user) {
        return null;
    }

    return (
        <div className="min-h-screen bg-gradient-to-br from-blue-50 via-indigo-50 to-purple-50">
            <div className="container mx-auto px-4 py-8">
                <div className="max-w-6xl mx-auto">
                    {/* Header */}
                    <div className="bg-white rounded-xl shadow-lg p-6 mb-6">
                        <div className="flex justify-between items-center">
                            <h1 className="text-3xl font-bold text-gray-800">Welcome Back!</h1>
                            <div className="flex gap-4">
                                {user.role === 'admin' && (
                                    <Link
                                        href="/admin"
                                        className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors duration-200 shadow-md"
                                    >
                                        Admin Dashboard
                                    </Link>
                                )}
                                <button
                                    onClick={handleLogout}
                                    className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors duration-200 shadow-md"
                                >
                                    Logout
                                </button>
                            </div>
                        </div>
                    </div>

                    {/* Profile Header Card */}
                    <div className="bg-gradient-to-r from-blue-600 to-indigo-600 rounded-xl shadow-xl p-8 mb-6 text-white">
                        <div className="flex items-center space-x-6">
                            <div className="w-24 h-24 bg-white rounded-full flex items-center justify-center text-blue-600 text-4xl font-bold shadow-lg">
                                {user.email?.charAt(0).toUpperCase() || 'U'}
                            </div>
                            <div>
                                <h2 className="text-3xl font-bold mb-2">
                                    {user.full_name || 'User'}
                                </h2>
                                <p className="text-blue-100 text-lg">{user.email}</p>
                            </div>
                        </div>
                    </div>

                    {/* Statistics Section - For Riders */}
                    {user.role === 'rider' && (
                        <div className="mb-6">
                            {/* Total Earnings Card */}
                            {statistics && (
                                <div className="bg-gradient-to-r from-green-500 to-emerald-600 rounded-xl shadow-xl p-8 mb-6 text-white">
                                    <div className="flex items-center justify-between">
                                        <div>
                                            <p className="text-green-100 text-lg mb-2">Total Earnings</p>
                                            <p className="text-5xl font-bold">
                                                {formatCurrency(statistics.total_earnings)}
                                            </p>
                                        </div>
                                        <div className="text-6xl opacity-20">
                                            💰
                                        </div>
                                    </div>
                                </div>
                            )}

                            {/* Statistics Grid */}
                            {loadingStats ? (
                                <div className="bg-white rounded-xl shadow-lg p-12 text-center">
                                    <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
                                    <p className="mt-4 text-gray-600">Loading statistics...</p>
                                </div>
                            ) : statistics ? (
                                <>
                                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-6">
                                        <StatCard
                                            title="Orders Assigned"
                                            value={statistics.total_orders_assigned}
                                            icon="📋"
                                            color="blue"
                                        />
                                        <StatCard
                                            title="Orders Accepted"
                                            value={statistics.total_orders_accepted}
                                            icon="✅"
                                            color="orange"
                                        />
                                        <StatCard
                                            title="Orders Delivered"
                                            value={statistics.total_orders_delivered}
                                            icon="🚚"
                                            color="purple"
                                        />
                                        <StatCard
                                            title="This Month"
                                            value={statistics.orders_delivered_this_month}
                                            icon="📅"
                                            color="teal"
                                        />
                                    </div>

                                    {/* Earnings Breakdown */}
                                    <div className="bg-white rounded-xl shadow-lg p-8 mb-6">
                                        <h3 className="text-2xl font-bold text-gray-800 mb-6">Earnings Breakdown</h3>
                                        <div className="space-y-6">
                                            <EarningRow
                                                label="This Month"
                                                amount={formatCurrency(statistics.earnings_this_month)}
                                                icon="📆"
                                                color="blue"
                                            />
                                            <div className="border-t border-gray-200"></div>
                                            <EarningRow
                                                label="This Year"
                                                amount={formatCurrency(statistics.earnings_this_year)}
                                                icon="📊"
                                                color="green"
                                            />
                                        </div>
                                    </div>
                                </>
                            ) : null}
                        </div>
                    )}

                    {/* Admin Summary Report Section */}
                    {user.role === 'admin' && (
                        <div className="mb-6">
                            {loadingStats ? (
                                <div className="bg-white rounded-xl shadow-lg p-12 text-center">
                                    <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
                                    <p className="mt-4 text-gray-600">Loading summary...</p>
                                </div>
                            ) : adminSummary ? (
                                <>
                                    {/* Key Metrics */}
                                    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-6">
                                        <div className="bg-gradient-to-br from-blue-500 to-blue-600 rounded-xl shadow-xl p-6 text-white">
                                            <p className="text-blue-100 text-sm mb-2">Total Orders</p>
                                            <p className="text-4xl font-bold">{adminSummary.total_orders}</p>
                                        </div>
                                        <div className="bg-gradient-to-br from-green-500 to-green-600 rounded-xl shadow-xl p-6 text-white">
                                            <p className="text-green-100 text-sm mb-2">Delivered</p>
                                            <p className="text-4xl font-bold">{adminSummary.delivered_orders}</p>
                                        </div>
                                        <div className="bg-gradient-to-br from-orange-500 to-orange-600 rounded-xl shadow-xl p-6 text-white">
                                            <p className="text-orange-100 text-sm mb-2">Pending</p>
                                            <p className="text-4xl font-bold">{adminSummary.pending_orders}</p>
                                        </div>
                                        <div className="bg-gradient-to-br from-purple-500 to-purple-600 rounded-xl shadow-xl p-6 text-white">
                                            <p className="text-purple-100 text-sm mb-2">Total Revenue</p>
                                            <p className="text-3xl font-bold">{formatCurrency(adminSummary.total_transactions)}</p>
                                        </div>
                                    </div>

                                    {/* Order Status Breakdown */}
                                    <div className="bg-white rounded-xl shadow-lg p-8 mb-6">
                                        <h3 className="text-2xl font-bold text-gray-800 mb-6">Order Status Breakdown</h3>
                                        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
                                            <StatCard title="Assigned" value={adminSummary.assigned_orders} icon="📋" color="blue" />
                                            <StatCard title="Accepted" value={adminSummary.accepted_orders} icon="✅" color="orange" />
                                            <StatCard title="Cancelled" value={adminSummary.cancelled_orders} icon="❌" color="red" />
                                            <StatCard title="Rejected" value={adminSummary.rejected_orders} icon="🚫" color="gray" />
                                        </div>
                                    </div>

                                    {/* Financial Summary */}
                                    <div className="bg-white rounded-xl shadow-lg p-8 mb-6">
                                        <h3 className="text-2xl font-bold text-gray-800 mb-6">Financial Summary</h3>
                                        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                                            <div className="bg-gradient-to-r from-green-50 to-emerald-50 rounded-lg p-6 border-2 border-green-200">
                                                <p className="text-sm font-semibold text-green-700 mb-2 uppercase">Total Earnings Paid</p>
                                                <p className="text-3xl font-bold text-green-800">{formatCurrency(adminSummary.total_earnings_paid)}</p>
                                            </div>
                                            <div className="bg-gradient-to-r from-blue-50 to-indigo-50 rounded-lg p-6 border-2 border-blue-200">
                                                <p className="text-sm font-semibold text-blue-700 mb-2 uppercase">This Month Revenue</p>
                                                <p className="text-3xl font-bold text-blue-800">{formatCurrency(adminSummary.revenue_this_month)}</p>
                                            </div>
                                            <div className="bg-gradient-to-r from-purple-50 to-violet-50 rounded-lg p-6 border-2 border-purple-200">
                                                <p className="text-sm font-semibold text-purple-700 mb-2 uppercase">This Year Revenue</p>
                                                <p className="text-3xl font-bold text-purple-800">{formatCurrency(adminSummary.revenue_this_year)}</p>
                                            </div>
                                            <div className="bg-gradient-to-r from-orange-50 to-amber-50 rounded-lg p-6 border-2 border-orange-200">
                                                <p className="text-sm font-semibold text-orange-700 mb-2 uppercase">Total Transactions</p>
                                                <p className="text-3xl font-bold text-orange-800">{formatCurrency(adminSummary.total_transactions)}</p>
                                            </div>
                                        </div>
                                    </div>

                                    {/* Rider Statistics */}
                                    <div className="bg-white rounded-xl shadow-lg p-8 mb-6">
                                        <h3 className="text-2xl font-bold text-gray-800 mb-6">Rider Statistics</h3>
                                        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                                            <div className="bg-gradient-to-r from-teal-50 to-cyan-50 rounded-lg p-6 border-2 border-teal-200">
                                                <p className="text-sm font-semibold text-teal-700 mb-2 uppercase">Active Riders</p>
                                                <p className="text-4xl font-bold text-teal-800">{adminSummary.active_riders}</p>
                                                <p className="text-sm text-teal-600 mt-2">out of {adminSummary.total_riders} total</p>
                                            </div>
                                            <div className="bg-gradient-to-r from-indigo-50 to-blue-50 rounded-lg p-6 border-2 border-indigo-200">
                                                <p className="text-sm font-semibold text-indigo-700 mb-2 uppercase">Orders This Month</p>
                                                <p className="text-4xl font-bold text-indigo-800">{adminSummary.orders_this_month}</p>
                                            </div>
                                        </div>
                                    </div>
                                </>
                            ) : null}
                        </div>
                    )}

                    {/* User Details Card */}
                    <div className="bg-white rounded-xl shadow-lg p-8">
                        <h2 className="text-2xl font-semibold text-gray-800 mb-6 pb-4 border-b border-gray-200">
                            Your Profile Details
                        </h2>

                        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                            <div className="bg-blue-50 rounded-lg p-5 border border-blue-100">
                                <p className="text-sm font-semibold text-blue-700 mb-2 uppercase tracking-wide">
                                    Full Name
                                </p>
                                <p className="text-lg text-gray-800 font-medium">
                                    {user.full_name || 'Not provided'}
                                </p>
                            </div>

                            <div className="bg-green-50 rounded-lg p-5 border border-green-100">
                                <p className="text-sm font-semibold text-green-700 mb-2 uppercase tracking-wide">
                                    Email Address
                                </p>
                                <p className="text-lg text-gray-800 font-medium break-all">
                                    {user.email}
                                </p>
                            </div>

                            <div className="bg-purple-50 rounded-lg p-5 border border-purple-100">
                                <p className="text-sm font-semibold text-purple-700 mb-2 uppercase tracking-wide">
                                    User ID
                                </p>
                                <p className="text-sm text-gray-800 font-mono break-all">
                                    {user.id}
                                </p>
                            </div>

                            {user.created_at && (
                                <div className="bg-orange-50 rounded-lg p-5 border border-orange-100">
                                    <p className="text-sm font-semibold text-orange-700 mb-2 uppercase tracking-wide">
                                        Member Since
                                    </p>
                                    <p className="text-lg text-gray-800 font-medium">
                                        {new Date(user.created_at).toLocaleDateString('en-US', {
                                            year: 'numeric',
                                            month: 'long',
                                            day: 'numeric'
                                        })}
                                    </p>
                                </div>
                            )}
                        </div>
                    </div>
                </div>
            </div>
        </div>
    );
}

function StatCard({ title, value, icon, color }: { title: string; value: number; icon: string; color: string }) {
    const colorClasses = {
        blue: 'bg-blue-50 border-blue-200 text-blue-700',
        orange: 'bg-orange-50 border-orange-200 text-orange-700',
        purple: 'bg-purple-50 border-purple-200 text-purple-700',
        teal: 'bg-teal-50 border-teal-200 text-teal-700',
        red: 'bg-red-50 border-red-200 text-red-700',
        gray: 'bg-gray-50 border-gray-200 text-gray-700',
    };

    return (
        <div className={`${colorClasses[color as keyof typeof colorClasses]} rounded-xl p-6 border-2 shadow-md hover:shadow-lg transition-shadow`}>
            <div className="text-4xl mb-3">{icon}</div>
            <p className="text-3xl font-bold mb-2">{value}</p>
            <p className="text-sm font-semibold uppercase tracking-wide opacity-80">{title}</p>
        </div>
    );
}

function EarningRow({ label, amount, icon, color }: { label: string; amount: string; icon: string; color: string }) {
    const colorClasses = {
        blue: 'bg-blue-50 border-blue-200',
        green: 'bg-green-50 border-green-200',
    };

    return (
        <div className={`${colorClasses[color as keyof typeof colorClasses]} rounded-lg p-5 border-2 flex items-center space-x-4`}>
            <div className="text-3xl">{icon}</div>
            <div className="flex-1">
                <p className="text-sm font-semibold text-gray-600 mb-1 uppercase tracking-wide">{label}</p>
                <p className="text-2xl font-bold text-gray-800">{amount}</p>
            </div>
        </div>
    );
}
