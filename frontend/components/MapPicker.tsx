'use client';

import { useEffect, useRef, useState, useCallback } from 'react';

declare global {
  interface Window {
    google: typeof google;
  }
}

interface MapPickerProps {
  onLocationSelect: (lat: number, lng: number, address: string) => void;
  initialLat?: number;
  initialLng?: number;
  label: string;
}

export default function MapPicker({ onLocationSelect, initialLat, initialLng, label }: MapPickerProps) {
  const mapRef = useRef<HTMLDivElement>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [selectedAddress, setSelectedAddress] = useState<string>('');
  const mapInstanceRef = useRef<google.maps.Map | null>(null);
  const markerInstanceRef = useRef<google.maps.Marker | null>(null);
  const isInitializedRef = useRef(false);
  const onLocationSelectRef = useRef(onLocationSelect);

  // Update the ref when callback changes (but don't trigger re-initialization)
  useEffect(() => {
    onLocationSelectRef.current = onLocationSelect;
  }, [onLocationSelect]);

  useEffect(() => {
    // Prevent re-initialization if map is already initialized
    if (isInitializedRef.current && mapInstanceRef.current) {
      return;
    }

    // Wait for the DOM element to be available
    if (!mapRef.current) {
      return;
    }

    // Check if element is actually in the DOM
    if (!mapRef.current.isConnected) {
      return;
    }

    let mapInstance: google.maps.Map | null = null;
    let markerInstance: google.maps.Marker | null = null;

    const loadGoogleMaps = () => {
      if (window.google && window.google.maps) {
        // Small delay to ensure DOM is ready
        setTimeout(() => initializeMap(), 100);
      } else {
        const apiKey = process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY || 'AIzaSyBKULRK2LFiItI-9aHcVm_ZL7Ft0Uhk-RY';
        // Use the loader API for better performance
        // Note: We're not including 'marker' library since we're using legacy Marker API
        const script = document.createElement('script');
        script.src = `https://maps.googleapis.com/maps/api/js?key=${apiKey}&libraries=places,geometry&loading=async`;
        script.async = true;
        script.defer = true;
        script.onload = () => {
          // Small delay to ensure DOM is ready
          setTimeout(() => {
            if (window.google?.maps) {
              initializeMap();
            } else {
              setIsLoading(false);
              console.error('Google Maps API not fully loaded');
            }
          }, 100);
        };
        script.onerror = () => {
          setIsLoading(false);
          console.error('Failed to load Google Maps');
        };
        document.head.appendChild(script);
      }
    };

    const reverseGeocode = (lat: number, lng: number, callback: (address: string) => void) => {
      if (!window.google || !window.google.maps) return;

      const geocoder = new window.google.maps.Geocoder();
      geocoder.geocode({ location: { lat, lng } }, (results, status) => {
        if (status === 'OK' && results && results[0]) {
          const address = results[0].formatted_address;
          setSelectedAddress(address);
          callback(address);
        } else {
          callback('');
        }
      });
    };

    const initializeMap = () => {
      // Prevent re-initialization
      if (isInitializedRef.current && mapInstanceRef.current) {
        setIsLoading(false);
        return;
      }

      // Double-check element exists and is connected
      if (!mapRef.current || !mapRef.current.isConnected) {
        setIsLoading(false);
        return;
      }

      if (!window.google || !window.google.maps) {
        setIsLoading(false);
        return;
      }

      // Verify the element is a valid DOM element
      if (!(mapRef.current instanceof HTMLElement)) {
        setIsLoading(false);
        return;
      }

      try {
        const defaultCenter = initialLat && initialLng
          ? { lat: initialLat, lng: initialLng }
          : { lat: 40.7128, lng: -74.0060 }; // Default to New York

        // Advanced Markers require a Map ID, but we'll use legacy markers if not available
        // For now, we'll use legacy markers to avoid requiring Map ID setup
        const mapOptions: google.maps.MapOptions = {
          center: defaultCenter,
          zoom: initialLat && initialLng ? 15 : 10,
          mapTypeControl: true,
          streetViewControl: true,
          fullscreenControl: true,
        };

        // Only add mapId if Advanced Markers are available and Map ID is configured
        // For now, we'll use legacy markers which don't require Map ID
        // Uncomment the line below if you have a Map ID configured:
        // mapOptions.mapId = 'YOUR_MAP_ID_HERE';

        mapInstance = new window.google.maps.Map(mapRef.current, mapOptions);

        mapInstanceRef.current = mapInstance;
        isInitializedRef.current = true;

        // Use legacy Marker to avoid Map ID requirement
        // AdvancedMarkerElement requires a Map ID which needs to be configured in Google Cloud Console
        // For simplicity, we'll use the legacy Marker API which works without Map ID
        const useAdvancedMarker = false; // Set to true only if you have Map ID configured

        if (initialLat && initialLng) {
          // Always use legacy Marker for now (no Map ID required)
          markerInstance = new window.google.maps.Marker({
            position: { lat: initialLat, lng: initialLng },
            map: mapInstance,
            draggable: true,
          });

          markerInstanceRef.current = markerInstance;

          // Get address for initial location
          reverseGeocode(initialLat, initialLng, (address) => {
            if (address) {
              onLocationSelectRef.current(initialLat, initialLng, address);
            }
          });
        }

        // Add click listener to map
        mapInstance.addListener('click', (e: google.maps.MapMouseEvent) => {
          if (e.latLng) {
            const lat = e.latLng.lat();
            const lng = e.latLng.lng();

            // Remove existing marker
            if (markerInstance) {
              (markerInstance as google.maps.Marker).setMap(null);
            }

            // Create new marker at clicked location (using legacy Marker)
            markerInstance = new window.google.maps.Marker({
              position: { lat, lng },
              map: mapInstance,
              draggable: true,
            });

            markerInstanceRef.current = markerInstance;

            // Get address for clicked location
            reverseGeocode(lat, lng, (address) => {
              onLocationSelectRef.current(lat, lng, address || `${lat}, ${lng}`);
            });
          }
        });

        // Add drag listener to marker (using legacy Marker API)
        if (markerInstance) {
          (markerInstance as google.maps.Marker).addListener('dragend', (e: google.maps.MapMouseEvent) => {
            if (e.latLng) {
              const lat = e.latLng.lat();
              const lng = e.latLng.lng();
              reverseGeocode(lat, lng, (address) => {
                onLocationSelectRef.current(lat, lng, address || `${lat}, ${lng}`);
              });
            }
          });
        }

        setIsLoading(false);
      } catch (error) {
        console.error('Error initializing map:', error);
        setIsLoading(false);
      }
    };

    // Use a small delay to ensure the component is fully mounted
    const timer = setTimeout(() => {
      loadGoogleMaps();
    }, 50);

    // Cleanup
    return () => {
      clearTimeout(timer);
      if (markerInstanceRef.current) {
        markerInstanceRef.current.setMap(null);
        markerInstanceRef.current = null;
      }
      if (mapInstanceRef.current) {
        // Clear all listeners
        window.google?.maps?.event?.clearInstanceListeners?.(mapInstanceRef.current);
        mapInstanceRef.current = null;
      }
      isInitializedRef.current = false;
    };
  }, [initialLat, initialLng]); // Removed onLocationSelect from dependencies to prevent re-initialization

  return (
    <div className="w-full">
      <label className="block text-sm font-semibold mb-2 text-gray-700">{label}</label>
      <div className="border-2 border-gray-300 rounded-lg overflow-hidden" style={{ height: 'min(400px, 50vh)' }}>
        {isLoading && (
          <div className="w-full h-full flex items-center justify-center bg-gray-100">
            <div className="text-center">
              <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
              <p className="text-gray-600">Loading map...</p>
            </div>
          </div>
        )}
        <div ref={mapRef} className="w-full h-full" style={{ display: isLoading ? 'none' : 'block' }} />
      </div>
      {selectedAddress && (
        <p className="mt-2 text-sm text-gray-600">
          <strong>Selected:</strong> {selectedAddress}
        </p>
      )}
      <p className="mt-2 text-xs text-gray-500">
        💡 Click on the map to select a location, or drag the marker to adjust
      </p>
    </div>
  );
}

