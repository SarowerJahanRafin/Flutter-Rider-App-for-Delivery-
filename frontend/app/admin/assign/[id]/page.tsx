'use client';

import { useEffect, useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import axios from 'axios';
import { authAPI } from '@/lib/api';

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8000';

interface Rider {
  id: string;
  email: string;
  full_name: string;
}

export default function AssignOrderPage() {
  const router = useRouter();
  const params = useParams();
  const orderId = params.id as string;
  const [riders, setRiders] = useState<Rider[]>([]);
  const [loading, setLoading] = useState(true);
  const [assigningRiderId, setAssigningRiderId] = useState<string | null>(null);

  useEffect(() => {
    const init = async () => {
      const isAdmin = await checkAuth();
      if (isAdmin) {
        await loadRiders();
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

  const loadRiders = async () => {
    try {
      const token = localStorage.getItem('access_token');
      const response = await axios.get(`${API_BASE_URL}/riders`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      console.log('Riders response:', response.data);
      setRiders(response.data || []);
    } catch (error: any) {
      console.error('Failed to load riders:', error);
      console.error('Error details:', error.response?.data || error.message);
      alert(`Failed to load riders: ${error.response?.data?.detail || error.message}`);
      setRiders([]);
    } finally {
      setLoading(false);
    }
  };

  const assignOrder = async (riderId: string) => {
    // Prevent multiple simultaneous assignments
    if (assigningRiderId) {
      return;
    }

    setAssigningRiderId(riderId);
    try {
      const token = localStorage.getItem('access_token');
      const response = await axios.post(
        `${API_BASE_URL}/orders/${orderId}/assign`,
        { rider_id: riderId },
        {
          headers: { Authorization: `Bearer ${token}` },
        }
      );

      // Success - redirect to admin page
      router.push('/admin');
    } catch (error: any) {
      console.error('Failed to assign order:', error);
      const errorMessage = error.response?.data?.detail || error.response?.data?.message || 'Failed to assign order';

      // If order was already assigned, refresh and show message
      if (errorMessage.includes('already assigned') || errorMessage.includes('simultaneously')) {
        alert(errorMessage);
        // Refresh the admin page to show updated order status
        router.push('/admin');
      } else {
        alert(errorMessage);
      }
    } finally {
      setAssigningRiderId(null);
    }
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
        <div className="max-w-2xl mx-auto">
          <h1 className="text-4xl font-bold mb-8 text-gray-900">Assign Order to Rider</h1>

          <div className="bg-white rounded-xl shadow-xl p-8 border border-gray-200">
            {riders.length === 0 ? (
              <div className="text-center py-12">
                <p className="text-lg text-gray-600 font-medium">No riders available</p>
                <p className="text-sm text-gray-500 mt-2">Riders need to set themselves as available to receive orders.</p>
              </div>
            ) : (
              <div className="space-y-4">
                {riders.map((rider) => {
                  const isAssigning = assigningRiderId === rider.id;
                  const isDisabled = assigningRiderId !== null;

                  return (
                    <div
                      key={rider.id}
                      className="flex items-center justify-between p-5 border-2 border-gray-200 rounded-xl hover:border-blue-300 hover:shadow-md transition-all bg-white"
                    >
                      <div className="flex-1">
                        <p className="font-bold text-gray-900 text-lg">{rider.full_name || 'Unknown'}</p>
                        <p className="text-sm text-gray-600 mt-1">{rider.email}</p>
                      </div>
                      <button
                        onClick={() => assignOrder(rider.id)}
                        disabled={isDisabled}
                        className={`px-6 py-3 rounded-lg transition-all font-semibold shadow-lg ${isAssigning
                            ? 'bg-blue-600 text-white hover:bg-blue-700 animate-pulse'
                            : isDisabled
                              ? 'bg-gray-400 text-white cursor-not-allowed opacity-60'
                              : 'bg-blue-600 text-white hover:bg-blue-700 hover:shadow-xl'
                          }`}
                      >
                        {isAssigning ? (
                          <span className="flex items-center">
                            <svg className="animate-spin -ml-1 mr-2 h-4 w-4 text-white" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
                              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4"></circle>
                              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
                            </svg>
                            Assigning...
                          </span>
                        ) : (
                          'Assign'
                        )}
                      </button>
                    </div>
                  );
                })}
              </div>
            )}

            <div className="mt-8 pt-6 border-t border-gray-200">
              <button
                onClick={() => router.push('/admin')}
                className="px-6 py-3 border-2 border-gray-300 text-gray-700 rounded-lg hover:bg-gray-50 hover:border-gray-400 transition-all font-semibold w-full"
              >
                ← Back to Orders
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

