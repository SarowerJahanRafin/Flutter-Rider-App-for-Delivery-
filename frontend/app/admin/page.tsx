'use client';

import { useEffect, useState, useCallback } from 'react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { authAPI } from '@/lib/api';
import MapPicker from '@/components/MapPicker';
import axios from 'axios';

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8000';

interface Order {
    id: string;
    restaurant_name: string;
    source_address: string;
    destination_address: string;
    price: number;
    earnings: number;
    status: string;
    rider_id?: string;
    rider_name?: string;
    created_at: string;
}

export default function AdminPage() {
    const router = useRouter();
    const [orders, setOrders] = useState<Order[]>([]);
    const [loading, setLoading] = useState(true);
    const [showCreateModal, setShowCreateModal] = useState(false);

    useEffect(() => {
        const init = async () => {
            const isAdmin = await checkAuth();
            if (isAdmin) {
                await loadOrders();
            } else {
                setLoading(false);
            }
        };
        init();
    }, []);

    const checkAuth = async () => {
        const token = localStorage.getItem('access_token');
        if (!token) {
            router.push('/login');
            return false;
        }
        try {
            const profile = await authAPI.getProfile();
            if (profile.role !== 'admin') {
                router.push('/');
                return false;
            }
            return true;
        } catch (error) {
            router.push('/login');
            return false;
        }
    };

    const loadOrders = async () => {
        try {
            const token = localStorage.getItem('access_token');
            const response = await axios.get(`${API_BASE_URL}/orders`, {
                headers: { Authorization: `Bearer ${token}` },
            });
            setOrders(response.data);
        } catch (error) {
            console.error('Failed to load orders:', error);
        } finally {
            setLoading(false);
        }
    };

    const handleCancelOrder = async (orderId: string) => {
        if (!confirm('Are you sure you want to cancel this order?')) {
            return;
        }
        try {
            const token = localStorage.getItem('access_token');
            await axios.post(
                `${API_BASE_URL}/orders/${orderId}/cancel`,
                {},
                {
                    headers: { Authorization: `Bearer ${token}` },
                }
            );
            await loadOrders();
        } catch (error: any) {
            console.error('Failed to cancel order:', error);
            alert(error?.response?.data?.detail || 'Failed to cancel order');
        }
    };

    const getStatusColor = (status: string) => {
        const colors: Record<string, string> = {
            pending: 'bg-gray-100 text-gray-800',
            assigned: 'bg-orange-100 text-orange-800',
            accepted: 'bg-blue-100 text-blue-800',
            reached_restaurant: 'bg-purple-100 text-purple-800',
            picked_food: 'bg-indigo-100 text-indigo-800',
            out_for_delivery: 'bg-teal-100 text-teal-800',
            reached_destination: 'bg-cyan-100 text-cyan-800',
            delivered: 'bg-green-100 text-green-800',
            rejected: 'bg-red-100 text-red-800',
        };
        return colors[status] || 'bg-gray-100 text-gray-800';
    };

    const formatStatus = (status: string) => {
        return status.split('_').map(word =>
            word.charAt(0).toUpperCase() + word.slice(1)
        ).join(' ');
    };

    if (loading) {
        return (
            <div className="min-h-screen flex items-center justify-center">
                <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
            </div>
        );
    }

    return (
        <div className="min-h-screen bg-gradient-to-br from-gray-50 to-gray-100">
            <div className="container mx-auto px-4 py-8">
                <div className="flex justify-between items-center mb-8">
                    <h1 className="text-4xl font-bold text-gray-900">Admin Dashboard</h1>
                    <div className="space-x-4">
                        <button
                            onClick={() => setShowCreateModal(true)}
                            className="px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 shadow-lg hover:shadow-xl transition-all duration-200 font-semibold"
                        >
                            + Create Order
                        </button>
                        <Link
                            href="/"
                            className="px-6 py-3 bg-gray-700 text-white rounded-lg hover:bg-gray-800 shadow-lg hover:shadow-xl transition-all duration-200 font-semibold"
                        >
                            Back to Profile
                        </Link>
                    </div>
                </div>

                <div className="bg-white rounded-xl shadow-xl overflow-hidden border border-gray-200">
                    <div className="overflow-x-auto">
                        <table className="min-w-full divide-y divide-gray-200">
                            <thead className="bg-gradient-to-r from-gray-800 to-gray-900">
                                <tr>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Restaurant
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Source Address
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Destination Address
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Order Price
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Earnings
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Status
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Rider
                                    </th>
                                    <th className="px-6 py-4 text-left text-xs font-bold text-white uppercase tracking-wider">
                                        Actions
                                    </th>
                                </tr>
                            </thead>
                            <tbody className="bg-white divide-y divide-gray-200">
                                {orders.map((order) => (
                                    <tr key={order.id} className="hover:bg-gray-50 transition-colors">
                                        <td className="px-6 py-4 whitespace-nowrap">
                                            <div className="text-sm font-semibold text-gray-900">
                                                {order.restaurant_name}
                                            </div>
                                        </td>
                                        <td className="px-6 py-4">
                                            <div className="text-sm text-gray-800 max-w-xs truncate" title={order.source_address}>
                                                {order.source_address}
                                            </div>
                                        </td>
                                        <td className="px-6 py-4">
                                            <div className="text-sm text-gray-800 max-w-xs truncate" title={order.destination_address}>
                                                {order.destination_address}
                                            </div>
                                        </td>
                                        <td className="px-6 py-4 whitespace-nowrap">
                                            <div className="text-sm font-bold text-blue-700">
                                                ${order.price.toFixed(2)}
                                            </div>
                                        </td>
                                        <td className="px-6 py-4 whitespace-nowrap">
                                            <div className="text-sm font-bold text-green-700">
                                                ${order.earnings.toFixed(2)}
                                            </div>
                                        </td>
                                        <td className="px-6 py-4 whitespace-nowrap">
                                            <span className={`px-3 py-1 text-xs font-bold rounded-full ${getStatusColor(order.status)}`}>
                                                {formatStatus(order.status)}
                                            </span>
                                        </td>
                                        <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-700">
                                            {order.rider_name || <span className="text-gray-400 italic">Unassigned</span>}
                                        </td>
                                        <td className="px-6 py-4 whitespace-nowrap text-sm font-medium">
                                            <div className="flex gap-2 items-center">
                                                {order.status === 'pending' ? (
                                                    <>
                                                        <Link
                                                            href={`/admin/assign/${order.id}`}
                                                            className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors font-semibold"
                                                        >
                                                            Assign
                                                        </Link>
                                                        <button
                                                            onClick={() => handleCancelOrder(order.id)}
                                                            className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors font-semibold"
                                                        >
                                                            Cancel
                                                        </button>
                                                    </>
                                                ) : (
                                                    <button
                                                        onClick={() => handleCancelOrder(order.id)}
                                                        className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors font-semibold disabled:opacity-50 disabled:cursor-not-allowed"
                                                        disabled={order.status === 'delivered' || order.status === 'cancelled'}
                                                    >
                                                        Cancel
                                                    </button>
                                                )}
                                            </div>
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            {showCreateModal && (
                <CreateOrderModal
                    onClose={() => {
                        setShowCreateModal(false);
                        loadOrders();
                    }}
                />
            )}
        </div>
    );
}

function CreateOrderModal({ onClose }: { onClose: () => void }) {
    const [formData, setFormData] = useState({
        restaurant_name: '',
        source_address: '',
        source_latitude: '',
        source_longitude: '',
        destination_address: '',
        destination_latitude: '',
        destination_longitude: '',
        price: '',
        earnings: '',
        customer_name: '',
        customer_phone: '',
        notes: '',
    });
    const [loading, setLoading] = useState(false);
    const [showSourceMap, setShowSourceMap] = useState(false);
    const [showDestMap, setShowDestMap] = useState(false);

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();
        setLoading(true);

        try {
            const token = localStorage.getItem('access_token');
            const orderData: any = {
                restaurant_name: formData.restaurant_name,
                source_address: formData.source_address,
                destination_address: formData.destination_address,
                price: parseFloat(formData.price),
                earnings: parseFloat(formData.earnings),
            };

            // Add optional fields only if they have values
            if (formData.source_latitude) {
                orderData.source_latitude = parseFloat(formData.source_latitude);
            }
            if (formData.source_longitude) {
                orderData.source_longitude = parseFloat(formData.source_longitude);
            }
            if (formData.destination_latitude) {
                orderData.destination_latitude = parseFloat(formData.destination_latitude);
            }
            if (formData.destination_longitude) {
                orderData.destination_longitude = parseFloat(formData.destination_longitude);
            }
            if (formData.customer_name) {
                orderData.customer_name = formData.customer_name;
            }
            if (formData.customer_phone) {
                orderData.customer_phone = formData.customer_phone;
            }
            if (formData.notes) {
                orderData.notes = formData.notes;
            }

            await axios.post(
                `${API_BASE_URL}/orders`,
                orderData,
                {
                    headers: { Authorization: `Bearer ${token}` },
                }
            );
            onClose();
        } catch (error: any) {
            console.error('Failed to create order:', error);
            const message =
                error?.response?.data?.detail ||
                error?.response?.data?.message ||
                error?.message ||
                'Unknown error';
            alert(`Failed to create order: ${message}`);
        } finally {
            setLoading(false);
        }
    };

    return (
        <div className="fixed inset-0 bg-black bg-opacity-60 flex items-center justify-center z-50 p-2 sm:p-4">
            <div className="bg-white rounded-xl shadow-2xl p-4 sm:p-6 lg:p-8 w-full max-w-6xl max-h-[95vh] overflow-hidden flex flex-col border border-gray-200">
                {/* Header */}
                <div className="flex justify-between items-center mb-4 sm:mb-6 pb-4 border-b border-gray-200">
                    <h2 className="text-2xl sm:text-3xl font-bold text-gray-900">Create New Order</h2>
                    <button
                        onClick={onClose}
                        className="text-gray-500 hover:text-gray-700 text-3xl font-bold leading-none w-8 h-8 flex items-center justify-center rounded-full hover:bg-gray-100 transition-colors"
                        aria-label="Close"
                    >
                        ×
                    </button>
                </div>

                {/* Scrollable Content */}
                <div className="flex-1 overflow-y-auto pr-2 -mr-2">
                    <form id="create-order-form" onSubmit={handleSubmit} className="space-y-4 sm:space-y-6">
                        {/* Basic Information Section */}
                        <div className="bg-gray-50 rounded-lg p-4 sm:p-6 mb-4">
                            <h3 className="text-lg font-semibold text-gray-800 mb-4 flex items-center">
                                <span className="w-1 h-6 bg-blue-600 rounded-full mr-3"></span>
                                Basic Information
                            </h3>
                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6">
                                <div className="md:col-span-2">
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Restaurant Name *</label>
                                    <input
                                        type="text"
                                        required
                                        value={formData.restaurant_name}
                                        onChange={(e) => setFormData({ ...formData, restaurant_name: e.target.value })}
                                        className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                        placeholder="Enter restaurant name"
                                    />
                                </div>

                                {/* Source Address Section */}
                                <div className="md:col-span-2">
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Source Address *</label>
                                    <div className="flex flex-col sm:flex-row gap-2">
                                        <input
                                            type="text"
                                            required
                                            value={formData.source_address}
                                            onChange={(e) => setFormData({ ...formData, source_address: e.target.value })}
                                            className="flex-1 px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                            placeholder="Enter source address or select on map"
                                        />
                                        <button
                                            type="button"
                                            onClick={() => setShowSourceMap(!showSourceMap)}
                                            className="px-4 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-all font-semibold whitespace-nowrap text-sm sm:text-base flex items-center justify-center gap-2"
                                            title="Select location on map"
                                        >
                                            <span>🗺️</span>
                                            <span>{showSourceMap ? 'Hide Map' : 'Choose on Map'}</span>
                                        </button>
                                    </div>
                                    {/* Map Picker - Full Width when shown */}
                                    {showSourceMap && (
                                        <div className="mt-4 border-2 border-blue-200 rounded-lg p-2 bg-white" key="source-map">
                                            <MapPicker
                                                label="Select Source Location"
                                                initialLat={formData.source_latitude ? parseFloat(formData.source_latitude) : undefined}
                                                initialLng={formData.source_longitude ? parseFloat(formData.source_longitude) : undefined}
                                                onLocationSelect={(lat, lng, address) => {
                                                    setFormData({
                                                        ...formData,
                                                        source_latitude: lat.toString(),
                                                        source_longitude: lng.toString(),
                                                        source_address: address || formData.source_address,
                                                    });
                                                }}
                                            />
                                        </div>
                                    )}
                                    {/* Coordinates - Hidden on mobile when map is shown */}
                                    <div className={`grid grid-cols-2 gap-2 mt-2 ${showSourceMap ? 'hidden sm:grid' : ''}`}>
                                        <div>
                                            <label className="block text-xs font-medium mb-1 text-gray-600">
                                                Latitude <span className="text-gray-400">(Auto)</span>
                                            </label>
                                            <input
                                                type="number"
                                                step="any"
                                                value={formData.source_latitude}
                                                onChange={(e) => setFormData({ ...formData, source_latitude: e.target.value })}
                                                className="w-full px-3 py-2 text-sm border border-gray-300 rounded-lg focus:border-blue-500 outline-none transition-all text-gray-900 bg-gray-50"
                                                placeholder="Auto-filled"
                                                readOnly
                                            />
                                        </div>
                                        <div>
                                            <label className="block text-xs font-medium mb-1 text-gray-600">
                                                Longitude <span className="text-gray-400">(Auto)</span>
                                            </label>
                                            <input
                                                type="number"
                                                step="any"
                                                value={formData.source_longitude}
                                                onChange={(e) => setFormData({ ...formData, source_longitude: e.target.value })}
                                                className="w-full px-3 py-2 text-sm border border-gray-300 rounded-lg focus:border-blue-500 outline-none transition-all text-gray-900 bg-gray-50"
                                                placeholder="Auto-filled"
                                                readOnly
                                            />
                                        </div>
                                    </div>
                                </div>

                                {/* Destination Address Section */}
                                <div className="md:col-span-2">
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Destination Address *</label>
                                    <div className="flex flex-col sm:flex-row gap-2">
                                        <input
                                            type="text"
                                            required
                                            value={formData.destination_address}
                                            onChange={(e) => setFormData({ ...formData, destination_address: e.target.value })}
                                            className="flex-1 px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                            placeholder="Enter destination address or select on map"
                                        />
                                        <button
                                            type="button"
                                            onClick={() => setShowDestMap(!showDestMap)}
                                            className="px-4 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-all font-semibold whitespace-nowrap text-sm sm:text-base flex items-center justify-center gap-2"
                                            title="Select location on map"
                                        >
                                            <span>🗺️</span>
                                            <span>{showDestMap ? 'Hide Map' : 'Choose on Map'}</span>
                                        </button>
                                    </div>
                                    {/* Map Picker - Full Width when shown */}
                                    {showDestMap && (
                                        <div className="mt-4 border-2 border-blue-200 rounded-lg p-2 bg-white" key="dest-map">
                                            <MapPicker
                                                label="Select Destination Location"
                                                initialLat={formData.destination_latitude ? parseFloat(formData.destination_latitude) : undefined}
                                                initialLng={formData.destination_longitude ? parseFloat(formData.destination_longitude) : undefined}
                                                onLocationSelect={(lat, lng, address) => {
                                                    setFormData({
                                                        ...formData,
                                                        destination_latitude: lat.toString(),
                                                        destination_longitude: lng.toString(),
                                                        destination_address: address || formData.destination_address,
                                                    });
                                                }}
                                            />
                                        </div>
                                    )}
                                    {/* Coordinates - Hidden on mobile when map is shown */}
                                    <div className={`grid grid-cols-2 gap-2 mt-2 ${showDestMap ? 'hidden sm:grid' : ''}`}>
                                        <div>
                                            <label className="block text-xs font-medium mb-1 text-gray-600">
                                                Latitude <span className="text-gray-400">(Auto)</span>
                                            </label>
                                            <input
                                                type="number"
                                                step="any"
                                                value={formData.destination_latitude}
                                                onChange={(e) => setFormData({ ...formData, destination_latitude: e.target.value })}
                                                className="w-full px-3 py-2 text-sm border border-gray-300 rounded-lg focus:border-blue-500 outline-none transition-all text-gray-900 bg-gray-50"
                                                placeholder="Auto-filled"
                                                readOnly
                                            />
                                        </div>
                                        <div>
                                            <label className="block text-xs font-medium mb-1 text-gray-600">
                                                Longitude <span className="text-gray-400">(Auto)</span>
                                            </label>
                                            <input
                                                type="number"
                                                step="any"
                                                value={formData.destination_longitude}
                                                onChange={(e) => setFormData({ ...formData, destination_longitude: e.target.value })}
                                                className="w-full px-3 py-2 text-sm border border-gray-300 rounded-lg focus:border-blue-500 outline-none transition-all text-gray-900 bg-gray-50"
                                                placeholder="Auto-filled"
                                                readOnly
                                            />
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Financial Information Section */}
                        <div className="bg-gray-50 rounded-lg p-4 sm:p-6 mb-4">
                            <h3 className="text-lg font-semibold text-gray-800 mb-4 flex items-center">
                                <span className="w-1 h-6 bg-green-600 rounded-full mr-3"></span>
                                Financial Information
                            </h3>
                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6">
                                <div>
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Order Price ($) *</label>
                                    <input
                                        type="number"
                                        step="0.01"
                                        required
                                        value={formData.price}
                                        onChange={(e) => setFormData({ ...formData, price: e.target.value })}
                                        className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                        placeholder="0.00"
                                    />
                                </div>
                                <div>
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Rider Earnings ($) *</label>
                                    <input
                                        type="number"
                                        step="0.01"
                                        required
                                        value={formData.earnings}
                                        onChange={(e) => setFormData({ ...formData, earnings: e.target.value })}
                                        className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                        placeholder="0.00"
                                    />
                                </div>
                            </div>
                        </div>

                        {/* Customer Information Section */}
                        <div className="bg-gray-50 rounded-lg p-4 sm:p-6 mb-4">
                            <h3 className="text-lg font-semibold text-gray-800 mb-4 flex items-center">
                                <span className="w-1 h-6 bg-purple-600 rounded-full mr-3"></span>
                                Customer Information (Optional)
                            </h3>
                            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6">
                                <div>
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Customer Name</label>
                                    <input
                                        type="text"
                                        value={formData.customer_name}
                                        onChange={(e) => setFormData({ ...formData, customer_name: e.target.value })}
                                        className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                        placeholder="Enter customer name"
                                    />
                                </div>
                                <div>
                                    <label className="block text-sm font-semibold mb-2 text-gray-700">Customer Phone</label>
                                    <input
                                        type="text"
                                        value={formData.customer_phone}
                                        onChange={(e) => setFormData({ ...formData, customer_phone: e.target.value })}
                                        className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900"
                                        placeholder="Enter phone number"
                                    />
                                </div>
                            </div>
                        </div>

                        {/* Additional Notes Section */}
                        <div className="bg-gray-50 rounded-lg p-4 sm:p-6">
                            <h3 className="text-lg font-semibold text-gray-800 mb-4 flex items-center">
                                <span className="w-1 h-6 bg-orange-600 rounded-full mr-3"></span>
                                Additional Notes
                            </h3>
                            <textarea
                                value={formData.notes}
                                onChange={(e) => setFormData({ ...formData, notes: e.target.value })}
                                className="w-full px-4 py-2.5 border-2 border-gray-300 rounded-lg focus:border-blue-500 focus:ring-2 focus:ring-blue-200 outline-none transition-all text-gray-900 resize-none"
                                rows={3}
                                placeholder="Additional notes or instructions..."
                            />
                        </div>
                    </form>
                </div>

                {/* Footer with Actions */}
                <div className="flex flex-col sm:flex-row justify-end gap-3 pt-4 mt-4 border-t border-gray-200 bg-white">
                    <button
                        type="button"
                        onClick={onClose}
                        className="px-6 py-2.5 border-2 border-gray-300 text-gray-700 rounded-lg hover:bg-gray-50 hover:border-gray-400 transition-all font-semibold order-2 sm:order-1"
                    >
                        Cancel
                    </button>
                    <button
                        type="submit"
                        form="create-order-form"
                        disabled={loading}
                        onClick={handleSubmit}
                        className="px-6 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed transition-all font-semibold shadow-lg hover:shadow-xl order-1 sm:order-2 flex items-center justify-center gap-2"
                    >
                        {loading ? (
                            <>
                                <svg className="animate-spin h-5 w-5" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
                                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4"></circle>
                                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
                                </svg>
                                Creating...
                            </>
                        ) : (
                            <>
                                <span>✓</span>
                                Create Order
                            </>
                        )}
                    </button>
                </div>
            </div>
        </div>
    );
}

