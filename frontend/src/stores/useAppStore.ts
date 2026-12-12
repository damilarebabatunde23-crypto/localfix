import { create } from 'zustand'
import { persist } from 'zustand/middleware'
import type { Theme, User } from '@/types'
import { countryCodeToCurrency } from '@/lib/utils'

interface AppState {
  // Theme
  theme: Theme
  setTheme: (theme: Theme) => void

  // Auth
  user: User | null
  accessToken: string | null
  setUser: (user: User | null) => void
  setAccessToken: (token: string | null) => void
  logout: () => void
  isAuthenticated: boolean

  // Location & Global Currency
  currency: string
  setCurrency: (c: string) => void
  userLocation: { lat: number; lng: number } | null
  locationName: string
  hasLocationSet: boolean
  isDeviceGps: boolean
  gpsAccuracy?: number
  gpsUpdatedAt?: string
  isLocationPromptOpen: boolean
  setLocationPromptOpen: (open: boolean) => void
  setUserLocation: (loc: { lat: number; lng: number } | null, name: string) => void
  requestGPSLocation: () => Promise<boolean>

  // UI
  isMobileNavOpen: boolean
  setMobileNavOpen: (open: boolean) => void
  unreadMessages: number
  unreadNotifications: number
  setUnreadCounts: (messages: number, notifications: number) => void

  // Global AI Assistant Popup
  isAIPopupOpen: boolean
  aiPopupSize: 'compact' | 'expanded'
  aiInitialPrompt: string | null
  openAIPopup: (prompt?: string) => void
  closeAIPopup: () => void
  toggleAIPopupSize: () => void
  clearAIInitialPrompt: () => void

  // Search
  searchQuery: string
  setSearchQuery: (q: string) => void
}

export const useAppStore = create<AppState>()(
  persist(
    (set, get) => ({
      // Theme
      theme: 'dark',
      setTheme: (theme) => {
        set({ theme })
        const root = document.documentElement
        if (theme === 'dark') {
          root.classList.add('dark')
        } else if (theme === 'light') {
          root.classList.remove('dark')
        } else {
          const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches
          root.classList.toggle('dark', prefersDark)
        }
      },

      // Auth
      user: null,
      accessToken: null,
      isAuthenticated: false,
      setUser: (user) => set({ user, isAuthenticated: !!user }),
      setAccessToken: (token) => set({ accessToken: token }),
      logout: () => {
        set({ user: null, accessToken: null, isAuthenticated: false })
        localStorage.removeItem('localfix-refresh')
      },

      // Location & Global Currency
      currency: 'USD',
      setCurrency: (currency) => set({ currency }),
      userLocation: { lat: 6.5887, lng: 3.3645 },
      locationName: 'Ikeja, Lagos, Nigeria',
      hasLocationSet: true,
      isDeviceGps: false,
      gpsAccuracy: undefined,
      gpsUpdatedAt: undefined,
      isLocationPromptOpen: false, // Don't show manual prompt - device automatically chooses
      setLocationPromptOpen: (open) => set({ isLocationPromptOpen: open }),
      setUserLocation: (loc, name) => {
        set({ userLocation: loc, locationName: name, hasLocationSet: true, isLocationPromptOpen: false })
      },
      requestGPSLocation: async () => {
        // Helper to do IP-based geolocation fallback if device GPS is denied or times out
        const fallbackToIpLocation = async (resolve: (val: boolean) => void) => {
          try {
            const res = await fetch('https://ipapi.co/json/')
            if (res.ok) {
              const data = await res.json()
              const lat = parseFloat(data.latitude) || 6.5887
              const lng = parseFloat(data.longitude) || 3.3645
              const city = data.city || ''
              const region = data.region || ''
              const country = data.country_name || ''
              const countryCode = data.country_code || ''
              const detectedName = [city, region, country].filter(Boolean).join(', ')
              const detectedCurrency = data.currency || countryCodeToCurrency(countryCode, country)

              set({
                userLocation: { lat, lng },
                locationName: detectedName || 'Lagos, Nigeria',
                currency: detectedCurrency,
                hasLocationSet: true,
                isDeviceGps: false,
                gpsAccuracy: 1000,
                gpsUpdatedAt: new Date().toISOString(),
                isLocationPromptOpen: false,
              })

              if (get().isAuthenticated && get().user) {
                try {
                  const { authApi } = await import('@/lib/api')
                  authApi.updateProfile({
                    latitude: lat,
                    longitude: lng,
                    location_name: detectedName,
                  }).catch(() => {})
                } catch {
                  // Ignore
                }
              }

              resolve(true)
              return
            }
          } catch {
            // Secondary fallback
          }

          // If both fail, ensure a sensible default so UI never hangs
          set({
            userLocation: { lat: 6.5887, lng: 3.3645 },
            locationName: 'Ikeja, Lagos, Nigeria',
            hasLocationSet: true,
            isLocationPromptOpen: false,
          })
          resolve(false)
        }

        return new Promise<boolean>((resolve) => {
          if (!navigator.geolocation) {
            fallbackToIpLocation(resolve)
            return
          }

          let didResolvePromise = false
          const safeResolve = (val: boolean) => {
            if (!didResolvePromise) {
              didResolvePromise = true
              resolve(val)
            }
          }

          // Give browser/device GPS 10 seconds before temporarily falling back to IP location.
          // IMPORTANT: Even if IP fallback runs first, when the real satellite GPS fix arrives,
          // it ALWAYS overwrites the approximate IP tower coordinates and syncs to the backend!
          const timeoutId = setTimeout(() => {
            if (!didResolvePromise) {
              fallbackToIpLocation(safeResolve)
            }
          }, 10000)

          navigator.geolocation.getCurrentPosition(
            async (position) => {
              clearTimeout(timeoutId)

              const lat = position.coords.latitude
              const lng = position.coords.longitude
              const accuracy = Math.round(position.coords.accuracy || 10)
              let name = `${lat.toFixed(4)}°, ${lng.toFixed(4)}°`
              let detectedCurrency: string | null = null

              try {
                // Free OpenStreetMap reverse geocoding to exact street & country
                const res = await fetch(`https://nominatim.openstreetmap.org/reverse?format=json&lat=${lat}&lon=${lng}`, {
                  headers: { 'Accept-Language': 'en' },
                })
                if (res.ok) {
                  const data = await res.json()
                  const road = data.address?.road || data.address?.pedestrian || data.address?.street || ''
                  const houseNumber = data.address?.house_number || ''
                  const suburb = data.address?.suburb || data.address?.neighbourhood || data.address?.quarter || ''
                  const city = data.address?.city || data.address?.town || data.address?.county || data.address?.municipality || ''
                  const state = data.address?.state || ''
                  const country = data.address?.country || ''
                  const countryCode = data.address?.country_code || ''
                  detectedCurrency = countryCodeToCurrency(countryCode, country)

                  const streetPart = road ? (houseNumber ? `${houseNumber} ${road}` : road) : ''
                  const areaPart = suburb || city || state || ''

                  if (streetPart && areaPart) {
                    name = `${streetPart}, ${areaPart}${country ? ` (${country})` : ''}`
                  } else if (suburb && city) {
                    name = `${suburb}, ${city}${country ? ` (${country})` : ''}`
                  } else if (city && country) {
                    name = `${city}, ${country}`
                  } else if (data.display_name) {
                    name = data.display_name.split(',').slice(0, 3).join(', ')
                  }
                }
              } catch {
                // Fallback coordinates
              }

              const nowIso = new Date().toISOString()
              set({
                userLocation: { lat, lng },
                locationName: name,
                ...(detectedCurrency ? { currency: detectedCurrency } : {}),
                hasLocationSet: true,
                isDeviceGps: true,
                gpsAccuracy: accuracy,
                gpsUpdatedAt: nowIso,
                isLocationPromptOpen: false,
              })

              // Sync exact live GPS with user & worker profile on backend if logged in
              if (get().isAuthenticated && get().user) {
                try {
                  const { authApi } = await import('@/lib/api')
                  authApi.updateProfile({
                    latitude: lat,
                    longitude: lng,
                    location_name: name,
                  }).catch(() => {})
                } catch {
                  // Ignore
                }
              }

              safeResolve(true)
            },
            () => {
              clearTimeout(timeoutId)
              if (!didResolvePromise) {
                fallbackToIpLocation(safeResolve)
              }
            },
            { enableHighAccuracy: true, timeout: 15000, maximumAge: 5000 }
          )
        })
      },

      // UI
      isMobileNavOpen: false,
      setMobileNavOpen: (open) => set({ isMobileNavOpen: open }),
      unreadMessages: 0,
      unreadNotifications: 0,
      setUnreadCounts: (messages, notifications) =>
        set({ unreadMessages: messages, unreadNotifications: notifications }),

      // Global AI Assistant Popup
      isAIPopupOpen: false,
      aiPopupSize: 'compact',
      aiInitialPrompt: null,
      openAIPopup: (prompt) =>
        set({
          isAIPopupOpen: true,
          ...(prompt ? { aiInitialPrompt: prompt } : {}),
        }),
      closeAIPopup: () => set({ isAIPopupOpen: false }),
      toggleAIPopupSize: () =>
        set((state) => ({
          aiPopupSize: state.aiPopupSize === 'compact' ? 'expanded' : 'compact',
        })),
      clearAIInitialPrompt: () => set({ aiInitialPrompt: null }),

      // Search
      searchQuery: '',
      setSearchQuery: (q) => set({ searchQuery: q }),
    }),
    {
      name: 'localfix-app',
      partialize: (state) => ({
        theme: state.theme,
        user: state.user,
        accessToken: state.accessToken,
        isAuthenticated: state.isAuthenticated,
        currency: state.currency,
        userLocation: state.userLocation,
        locationName: state.locationName,
        hasLocationSet: state.hasLocationSet,
        isDeviceGps: state.isDeviceGps,
        gpsAccuracy: state.gpsAccuracy,
        gpsUpdatedAt: state.gpsUpdatedAt,
      }),
      onRehydrateStorage: () => (state) => {
        if (state) {
          // Clean up any corrupt, dummy or legacy mock sessions
          const u = state.user as any
          const isDummyUser = u && (
            u.name?.toLowerCase().includes('marcus') ||
            u.name?.toLowerCase().includes('sterling') ||
            u.firstName?.toLowerCase().includes('marcus') ||
            u.email?.includes('demo') ||
            u.email?.includes('example.com')
          )
          if (isDummyUser || (state.accessToken && (!state.accessToken.includes('.') || state.accessToken === 'demo-jwt-token-verified'))) {
            state.accessToken = null
            state.isAuthenticated = false
            state.user = null
            localStorage.removeItem('localfix-refresh')
          }
          // Automatically let device acquire GPS on rehydration
          setTimeout(() => {
            state.requestGPSLocation().catch(() => {})
          }, 300)
          // Apply theme on rehydration
          const root = document.documentElement
          if (state.theme === 'dark') root.classList.add('dark')
          else if (state.theme === 'light') root.classList.remove('dark')
        }
      },
    }
  )
)
