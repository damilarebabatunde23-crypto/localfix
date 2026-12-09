import { useState, useEffect } from 'react'
import { useParams, useNavigate, Link } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Navigation,
  MapPin,
  Phone,
  Video,
  MessageSquare,
  ShieldCheck,
  Compass,
  Radio,
  Search,
  CheckCircle,
  Clock,
  ChevronLeft,
  ArrowRight,
  Layers,
  HandCoins,
  Lock,
  Wrench,
} from 'lucide-react'
import LiveDispatchTracker, { type CommunityMember, type TransportMode } from '@/components/location/LiveDispatchTracker'
import { useAppStore } from '@/stores/useAppStore'
import { useChatStore } from '@/stores/useChatStore'
import { bookingsApi, servicesApi } from '@/lib/api'
import { MOCK_WORKERS, formatCurrency, normalizeWorker } from '@/lib/utils'
import toast from 'react-hot-toast'

export default function TrackingPage() {
  const { bookingCode: routeBookingCode } = useParams<{ bookingCode?: string }>()
  const navigate = useNavigate()
  const { user, userLocation, locationName, requestGPSLocation } = useAppStore()

  // Active tracking state
  const [activeCode, setActiveCode] = useState<string>(routeBookingCode || '')
  const [searchInput, setSearchInput] = useState<string>('')
  const [bookingData, setBookingData] = useState<any>(null)
  const [isLoading, setIsLoading] = useState<boolean>(false)
  const [isWorkerMode, setIsWorkerMode] = useState<boolean>(user?.role === 'worker')
  const [worker, setWorker] = useState<any>(null)
  const [communityUsers, setCommunityUsers] = useState<CommunityMember[]>([])

  // Always lock live device GPS on mount (no permanent location)
  useEffect(() => {
    requestGPSLocation().catch(() => {})
  }, [requestGPSLocation])

  // Load real community artisans around the user so client can see & track anyone nearby
  useEffect(() => {
    let mounted = true
    servicesApi
      .getWorkers()
      .then((list: any[]) => {
        if (!mounted || !Array.isArray(list)) return
        const normalized = list.map((w) => normalizeWorker(w))
        const members: CommunityMember[] = normalized.map((w: any, idx: number) => {
          const baseLat = userLocation?.lat ?? 6.5916
          const baseLng = userLocation?.lng ?? 3.3575
          const lat = typeof w.latitude === 'number' && w.latitude !== 0 ? w.latitude : baseLat + ((idx % 5) - 2) * 0.008
          const lng = typeof w.longitude === 'number' && w.longitude !== 0 ? w.longitude : baseLng + (((idx + 2) % 5) - 2) * 0.008
          return {
            id: String(w.id),
            name: w.displayName || 'Verified Artisan',
            profession: w.profession || 'Artisan Specialist',
            avatar: w.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(w.displayName || 'Artisan')}&backgroundColor=1580D8`,
            lat,
            lng,
            phone: w.phone,
            rating: Number(w.rating || 4.8),
            isOnline: Boolean(w.isOnline ?? true),
          }
        })
        setCommunityUsers(members)
        // If no booking worker loaded yet, default to the nearest community artisan
        if (!worker && members.length > 0) {
          setWorker({
            id: members[0].id,
            displayName: members[0].name,
            profession: members[0].profession,
            avatar: members[0].avatar,
            phone: members[0].phone,
            latitude: members[0].lat,
            longitude: members[0].lng,
          })
        }
      })
      .catch(() => {})
    return () => {
      mounted = false
    }
  }, [userLocation?.lat, userLocation?.lng])

  // Load real booking from backend if routeBookingCode or activeCode is present
  useEffect(() => {
    let isMounted = true

    async function loadBooking() {
      if (!activeCode) {
        return
      }

      setIsLoading(true)
      try {
        const res = await bookingsApi.getBookingDetail(activeCode)
        if (res && isMounted) {
          setBookingData(res)
          if (res.worker_details) {
            setWorker(normalizeWorker(res.worker_details))
          }
        }
      } catch {
        // Use demo fallback gracefully
      } finally {
        if (isMounted) setIsLoading(false)
      }
    }

    loadBooking()
    return () => {
      isMounted = false
    }
  }, [activeCode])

  const handleSearchBooking = (e: React.FormEvent) => {
    e.preventDefault()
    if (!searchInput.trim()) return
    const cleaned = searchInput.trim().toUpperCase()
    setActiveCode(cleaned)
    navigate(`/tracking/${cleaned}`)
  }

  // Live coordinates: Client is always their current moving GPS (no permanent location)
  const customerLat = userLocation?.lat || bookingData?.destination_latitude || 6.5887
  const customerLng = userLocation?.lng || bookingData?.destination_longitude || 3.3645
  const customerAddress = locationName || bookingData?.location_address || 'Live Device GPS Location'

  // Artisan starting coordinates: booking live GPS, or selected community artisan's location
  const artisanLat = bookingData?.worker_current_latitude || worker?.latitude || (customerLat + 0.018)
  const artisanLng = bookingData?.worker_current_longitude || worker?.longitude || (customerLng - 0.015)
  const initialTransportMode: TransportMode =
    bookingData?.transport_mode && ['car', 'bike', 'leg'].includes(bookingData.transport_mode)
      ? bookingData.transport_mode
      : 'car'

  const handleSelectCommunityArtisan = (member: CommunityMember) => {
    setWorker({
      id: member.id,
      displayName: member.name,
      profession: member.profession,
      avatar: member.avatar,
      phone: member.phone,
      latitude: member.lat,
      longitude: member.lng,
    })
    toast.success(`Now tracking ${member.name} to your live location!`)
  }

  return (
    <div className="min-h-dvh bg-dark-bg text-white pb-24 pt-6">
      <div className="max-w-5xl mx-auto px-3 sm:px-4">
        {/* Navigation Breadcrumb */}
        <div className="flex flex-wrap items-center justify-between gap-2.5 sm:gap-3 mb-6">
          <button
            onClick={() => navigate(-1)}
            className="flex items-center gap-2 text-gray-400 hover:text-white transition-colors cursor-pointer"
          >
            <ChevronLeft className="w-5 h-5" />
            <span className="text-sm font-semibold">Back</span>
          </button>

          {/* Perspective toggle: Employer Tracking vs Worker GPS Broadcast */}
          <div className="flex items-center gap-2 bg-white/5 border border-white/10 p-1 rounded-2xl">
            <button
              onClick={() => setIsWorkerMode(false)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all cursor-pointer ${
                !isWorkerMode ? 'bg-primary-700 text-white shadow-glow-sm' : 'text-gray-400 hover:text-white'
              }`}
            >
              Employer View
            </button>
            <button
              onClick={() => {
                setIsWorkerMode(true)
                toast.success('Worker Mode: You can broadcast your live device GPS to the employer!')
              }}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all cursor-pointer ${
                isWorkerMode ? 'bg-emerald-600 text-white shadow-glow-sm' : 'text-gray-400 hover:text-white'
              }`}
            >
              Worker Mode (GPS)
            </button>
          </div>
        </div>

        {/* Hero Dispatch Header Banner */}
        <motion.div
          initial={{ opacity: 0, y: 15 }}
          animate={{ opacity: 1, y: 0 }}
          className="glass-panel rounded-3xl p-6 sm:p-7 mb-6 border border-primary-500/30"
        >
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 pb-5 border-b border-white/10">
            <div>
              <div className="flex items-center gap-2 mb-1">
                <span className="lf-badge-purple text-[10px] uppercase tracking-wider font-extrabold flex items-center gap-1">
                  <Radio className="w-3 h-3 text-emerald-400 animate-pulse" />
                  Live GPS Dispatch Radar
                </span>
                <span className="text-xs font-mono font-bold text-gray-400">
                  #{activeCode}
                </span>
              </div>
              <h1 className="text-2xl sm:text-3xl font-black text-white">
                Live Worker Movement & Turn-by-Turn Tracker
              </h1>
              <p className="text-xs text-gray-400 mt-1">
                Real-time road tracking like Uber & InDrive with live street navigation, night radar, and high-resolution satellite imagery.
              </p>
            </div>

            {/* Quick Booking Code Switcher / Search */}
            <form onSubmit={handleSearchBooking} className="flex items-center gap-2 w-full sm:w-auto">
              <div className="relative flex-1 sm:w-56">
                <Search className="w-3.5 h-3.5 text-gray-400 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  type="text"
                  placeholder="Booking Code (e.g. LX-789012)"
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                  className="w-full pl-9 pr-3 py-2 rounded-xl bg-black/40 border border-white/15 text-xs text-white placeholder-gray-500 focus:outline-none focus:border-primary-500"
                />
              </div>
              <button
                type="submit"
                className="px-3.5 py-2 rounded-xl bg-primary-700 hover:bg-primary-600 text-white text-xs font-bold transition-all cursor-pointer"
              >
                Track
              </button>
            </form>
          </div>

          {/* Quick Telemetry Summary Bar */}
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 pt-4 text-xs">
            <div className="p-3 rounded-2xl bg-white/5 border border-white/10">
              <span className="text-[10px] uppercase text-gray-400 font-bold block">Assigned Technician</span>
              <span className="font-bold text-white line-clamp-1">{worker?.displayName || 'Verified Artisan'}</span>
              <span className="text-[10px] text-primary-300 block">{worker?.profession || 'On-Demand Specialist'}</span>
            </div>
            <div className="p-3 rounded-2xl bg-white/5 border border-white/10">
              <span className="text-[10px] uppercase text-gray-400 font-bold block">Customer Doorstep</span>
              <span className="font-bold text-white line-clamp-1">{customerAddress}</span>
              <span className="text-[10px] text-emerald-400 font-mono block">GPS Pin Locked</span>
            </div>
            <div className="p-3 rounded-2xl bg-white/5 border border-white/10">
              <span className="text-[10px] uppercase text-gray-400 font-bold block">Map Engine</span>
              <span className="font-bold text-white block">Real Street / Night Radar</span>
              <span className="text-[10px] text-gray-400 block">OSRM Road Geometry</span>
            </div>
            <div className="p-3 rounded-2xl bg-white/5 border border-white/10">
              <span className="text-[10px] uppercase text-gray-400 font-bold block">Escrow & Guarantee</span>
              <span className="font-bold text-emerald-400 block">100% Protected</span>
              <span className="text-[10px] text-gray-400 block">Funds released upon inspection</span>
            </div>
          </div>
        </motion.div>

        {/* ── LIVE SATELLITE & STREET DISPATCH TRACKER (CAR / BIKE / LEG + COMMUNITY) ── */}
        <LiveDispatchTracker
          bookingCode={activeCode || 'DISPATCH'}
          artisanName={worker?.displayName || 'Verified Artisan'}
          artisanProfession={worker?.profession || 'Artisan Specialist'}
          artisanAvatar={worker?.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=Artisan&backgroundColor=1580D8`}
          artisanPhone={worker?.phone || '+234 800 000 0000'}
          artisanWhatsapp={worker?.whatsapp || '2348000000000'}
          customerAddress={customerAddress}
          customerLat={customerLat}
          customerLng={customerLng}
          initialArtisanLat={artisanLat}
          initialArtisanLng={artisanLng}
          initialTransportMode={initialTransportMode}
          isWorkerMode={isWorkerMode}
          communityUsers={communityUsers}
          onSelectCommunityUser={handleSelectCommunityArtisan}
        />

        {/* ── Feature Highlights & Real-Life Capabilities Grid ── */}
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4 mt-6">
          <div className="glass-panel rounded-2xl p-4 border border-white/10 space-y-2">
            <div className="w-9 h-9 rounded-xl bg-primary-700/30 text-primary-300 flex items-center justify-center">
              <Navigation className="w-5 h-5 text-primary-400" />
            </div>
            <h4 className="font-bold text-white text-sm">Real Road Geometry</h4>
            <p className="text-xs text-gray-400 leading-relaxed">
              No straight imaginary flight lines. The technician's vehicle navigates actual streets, highways, and turns using real-life OSRM routing.
            </p>
          </div>

          <div className="glass-panel rounded-2xl p-4 border border-white/10 space-y-2">
            <div className="w-9 h-9 rounded-xl bg-emerald-700/30 text-emerald-300 flex items-center justify-center">
              <Layers className="w-5 h-5 text-emerald-400" />
            </div>
            <h4 className="font-bold text-white text-sm">3 Real-Life Map Modes</h4>
            <p className="text-xs text-gray-400 leading-relaxed">
              Toggle anytime between <strong>Real Streets</strong> with street names, <strong>Cyber Night Radar</strong>, or <strong>High-Resolution Satellite Photography</strong>.
            </p>
          </div>

          <div className="glass-panel rounded-2xl p-4 border border-white/10 space-y-2">
            <div className="w-9 h-9 rounded-xl bg-primary-700/30 text-primary-300 flex items-center justify-center">
              <ShieldCheck className="w-5 h-5 text-primary-400" />
            </div>
            <h4 className="font-bold text-white text-sm">Escrow & Direct Settlement</h4>
            <p className="text-xs text-gray-400 leading-relaxed">
              Support for platform vault escrow or direct on-site physical cash / transfer payments, with dynamic price adjustments for unexpected spare parts.
            </p>
          </div>
        </div>
      </div>
    </div>
  )
}
