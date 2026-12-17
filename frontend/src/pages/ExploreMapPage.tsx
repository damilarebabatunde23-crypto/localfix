import { useState, useCallback, useRef, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import { MapContainer, TileLayer, Marker, Popup, Circle, useMap } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Search, MapPin, Filter, SlidersHorizontal, CheckCircle,
  Star, MessageSquare, Zap, ChevronRight, Map as MapIcon, List,
  Users, Clock, X, Shield, Crosshair, Layers, Globe
} from 'lucide-react'
import { MOCK_WORKERS, WORLD_HUBS, formatCurrency, formatDistance, normalizeWorker } from '@/lib/utils'
import { useAppStore } from '@/stores/useAppStore'
import { servicesApi } from '@/lib/api'
import type { WorkerProfile } from '@/types'
import { cn } from '@/lib/utils'
import ImageLightbox from '@/components/ui/ImageLightbox'
import toast from 'react-hot-toast'

// Fix leaflet default icon
delete (L.Icon.Default.prototype as unknown as Record<string, unknown>)._getIconUrl
L.Icon.Default.mergeOptions({
  iconRetinaUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon-2x.png',
  iconUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon.png',
  shadowUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-shadow.png',
})

const createWorkerIcon = (worker: WorkerProfile, isActive = false) =>
  L.divIcon({
    className: '',
    html: `<div style="
      width:44px; height:44px; border-radius:50%;
      background:${isActive ? '#2196F3' : '#0D5FA8'};
      border:3px solid ${isActive ? '#F59E0B' : '#2196F3'};
      display:flex; align-items:center; justify-content:center;
      box-shadow:0 6px 20px rgba(0,0,0,0.45);
      position:relative;
      transform:${isActive ? 'scale(1.2)' : 'scale(1)'};
      transition:all 0.2s;
      overflow:hidden;
    ">
      <img src="${worker.avatar || 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=80&h=80&fit=crop'}" style="width:100%; height:100%; object-fit:cover;" />
      <div style="position:absolute; bottom:0; right:0; width:12px; height:12px; border-radius:50%; background:#22C55E; border:2px solid white;"></div>
    </div>`,
    iconSize: [44, 44],
    iconAnchor: [22, 22],
    popupAnchor: [0, -24],
  })

const userLocationIcon = L.divIcon({
  className: '',
  html: `<div style="
    width:22px; height:22px; border-radius:50%;
    background:#1580D8; border:3px solid white;
    box-shadow:0 0 25px rgba(21, 128, 216,1);
    animation:pulse 2s ease-in-out infinite;
  "></div>`,
  iconSize: [22, 22],
  iconAnchor: [11, 11],
})

// Real map tile providers - all served from Esri ArcGIS CDN (same reliable host as Satellite)
const TILE_PROVIDERS = {
  streets: {
    name: 'Real Streets',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
    labelUrl: undefined as string | undefined,
    attribution: 'Tiles &copy; Esri &mdash; World Street Map',
    maxZoom: 19,
  },
  dark: {
    name: 'Night Map',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
    labelUrl: 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
    attribution: 'Tiles &copy; Esri &mdash; Dark Gray Canvas',
    maxZoom: 16,
  },
  satellite: {
    name: 'Real Satellite',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    labelUrl: 'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
    attribution: 'Tiles &copy; Esri &mdash; High-Resolution Satellite Imagery',
    maxZoom: 19,
  },
  light: {
    name: 'Clean Light',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
    labelUrl: 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
    attribution: 'Tiles &copy; Esri &mdash; Light Gray Canvas',
    maxZoom: 16,
  },
}

type TileStyleKey = keyof typeof TILE_PROVIDERS

function MapController({ center, zoom, tileStyle }: { center: [number, number]; zoom?: number; tileStyle: string }) {
  const map = useMap()

  // Invalidate size on mount and on tileStyle change to prevent blank/grey tiles
  useEffect(() => {
    map.invalidateSize()
    const t1 = setTimeout(() => map.invalidateSize(), 80)
    const t2 = setTimeout(() => map.invalidateSize(), 300)
    return () => {
      clearTimeout(t1)
      clearTimeout(t2)
    }
  }, [tileStyle, map])

  // Center update
  useEffect(() => {
    map.setView(center, zoom ?? map.getZoom())
  }, [center, zoom, map])

  // Handle window resize
  useEffect(() => {
    const handleResize = () => map.invalidateSize()
    window.addEventListener('resize', handleResize)
    return () => window.removeEventListener('resize', handleResize)
  }, [map])

  return null
}

const VIEW_MODES = [
  { id: 'split', label: 'Split Discovery', icon: SlidersHorizontal },
  { id: 'map', label: 'Map Only', icon: MapIcon },
  { id: 'list', label: 'Directory', icon: List },
]

export default function ExploreMapPage() {
  const navigate = useNavigate()
  const { isAuthenticated, locationName, userLocation, setUserLocation, requestGPSLocation } = useAppStore()
  const initialCenter: [number, number] = userLocation ? [userLocation.lat, userLocation.lng] : [6.5916, 3.3575]

  const [currentCenter, setCurrentCenter] = useState<[number, number]>(initialCenter)
  const [currentZoom, setCurrentZoom] = useState<number>(initialCenter[0] === 20 && initialCenter[1] === 0 ? 2 : 14)
  const [currentHubName, setCurrentHubName] = useState<string>(locationName || 'Worldwide (Global Overview)')
  const [tileStyle, setTileStyle] = useState<TileStyleKey>('streets')
  const [viewMode, setViewMode] = useState<'split' | 'map' | 'list'>('split')
  const [selectedWorker, setSelectedWorker] = useState<WorkerProfile | null>(null)
  const [fullPhoto, setFullPhoto] = useState<{ src: string; title: string; subtitle?: string } | null>(null)
  const [searchRadius, setSearchRadius] = useState(15)
  const [activeCategories, setActiveCategories] = useState<string[]>([])
  const [searchQuery, setSearchQuery] = useState('')
  const [showVerifiedOnly, setShowVerifiedOnly] = useState(false)
  const [show4Plus, setShow4Plus] = useState(false)
  const [allWorkers, setAllWorkers] = useState<WorkerProfile[]>([])

  const handleSelectHub = (hubName: string) => {
    const hub = WORLD_HUBS.find((h) => h.name === hubName)
    if (!hub) return
    setCurrentHubName(hub.name)
    setCurrentCenter(hub.coords)
    setCurrentZoom(hub.zoom)
    setUserLocation({ lat: hub.coords[0], lng: hub.coords[1] }, hub.name)
    toast.success(`Active Region: ${hub.name}`)
  }

  // Fetch real workers from backend API (only when logged in)
  useEffect(() => {
    if (!isAuthenticated) {
      setAllWorkers([])
      setSelectedWorker(null)
      return
    }
    async function fetchMapWorkers() {
      try {
        const res = await servicesApi.getWorkers({ search: searchQuery })
        const workerList = Array.isArray(res) ? res : (res?.results || [])
        setAllWorkers(workerList.map((w: any) => normalizeWorker(w)))
      } catch (e) {
        setAllWorkers([])
      }
    }
    fetchMapWorkers()
  }, [isAuthenticated, searchQuery])

  const handleLocateUser = async () => {
    toast.loading('Acquiring live device GPS satellite fix...', { id: 'gps' })
    const success = await requestGPSLocation()
    toast.dismiss('gps')
    if (success) {
      const loc = useAppStore.getState().userLocation
      const name = useAppStore.getState().locationName
      if (loc) {
        setCurrentCenter([loc.lat, loc.lng])
        setCurrentZoom(14)
        setCurrentHubName(name)
        toast.success(`Device GPS locked: ${name}!`, { icon: '📍' })
      }
    } else {
      toast.error('Device GPS access was not granted by browser.')
    }
  }

  const toggleCategory = (id: string) => {
    setActiveCategories((prev) =>
      prev.includes(id) ? prev.filter((c) => c !== id) : [...prev, id]
    )
  }

  const availableProfessions = Array.from(
    new Set(allWorkers.map((w) => (w.profession || '').trim()).filter(Boolean))
  )

  const filteredWorkers = allWorkers.filter((w) => {
    if (showVerifiedOnly && !w.isVerified) return false
    if (show4Plus && w.rating < 4.5) return false
    if (activeCategories.length > 0 && !activeCategories.includes((w.profession || '').trim())) return false
    if (searchQuery && !w.displayName.toLowerCase().includes(searchQuery.toLowerCase()) &&
        !w.profession.toLowerCase().includes(searchQuery.toLowerCase())) return false
    return true
  })

  return (
    <div className="min-h-dvh bg-dark-bg pb-20 md:pb-0">
      {/* Sub-header */}
      <div className="px-3 sm:px-4 py-3 flex flex-wrap items-center justify-between gap-2.5"
        style={{ borderBottom: '1px solid rgba(56, 189, 248,0.1)' }}>
        <div className="flex items-center gap-2 min-w-0 max-w-full">
          <button className="flex items-center gap-1.5 text-xs sm:text-sm text-primary-300 min-w-0 max-w-full"
            style={{ background: 'rgba(21, 128, 216,0.1)', border: '1px solid rgba(21, 128, 216,0.2)', borderRadius: '12px', padding: '6px 10px' }}>
            <MapPin className="w-3.5 h-3.5 flex-shrink-0" />
            <span className="truncate max-w-[140px] sm:max-w-[220px]">{locationName}</span>
            <span className="lf-badge-green text-[10px] ml-1 flex-shrink-0 hidden xs:inline-flex">{filteredWorkers.length} {filteredWorkers.length === 1 ? 'Artisan' : 'Artisans'}</span>
          </button>
        </div>

        {/* Search (visible on ALL screen sizes, full width on mobile) */}
        <div className="order-3 md:order-2 w-full md:flex-1 md:max-w-md md:mx-4 relative">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-primary-400" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search technician, trade, or issue (e.g. inverter, AC leak)..."
            className="w-full pl-9 pr-4 py-2 rounded-xl text-sm outline-none"
            style={{ background: 'rgba(27, 33, 46,0.6)', border: '1px solid rgba(56, 189, 248,0.2)', color: '#e2e0ff' }}
          />
        </div>

        {/* View mode toggle */}
        <div className="order-2 md:order-3 flex items-center gap-1 rounded-xl p-1 flex-wrap" style={{ background: 'rgba(27, 33, 46,0.6)', border: '1px solid rgba(56, 189, 248,0.15)' }}>
          {VIEW_MODES.map((mode) => {
            const Icon = mode.icon
            return (
              <button
                key={mode.id}
                onClick={() => setViewMode(mode.id as typeof viewMode)}
                className={cn(
                  'flex items-center gap-1.5 px-2.5 sm:px-3 py-1.5 rounded-lg text-xs font-medium transition-all',
                  viewMode === mode.id ? 'bg-primary-700 text-white' : 'text-gray-400 hover:text-gray-200'
                )}
              >
                <Icon className="w-3.5 h-3.5" />
                <span className="hidden sm:inline">{mode.label}</span>
              </button>
            )
          })}
          <div className="hidden sm:flex items-center gap-1.5 px-2.5 py-1.5 text-xs text-green-400 font-medium">
            <div className="w-1.5 h-1.5 rounded-full bg-green-400 animate-pulse" />
            28 Live Now
          </div>
        </div>
      </div>

      {/* Main content */}
      <div className="flex flex-col md:flex-row md:h-[calc(100dvh-132px)]">
        {/* Left: filters + worker list */}
        {viewMode !== 'map' && (
          <motion.aside
            initial={{ x: -20, opacity: 0 }}
            animate={{ x: 0, opacity: 1 }}
            className="w-full md:w-[340px] lg:w-[360px] flex-shrink-0 md:overflow-y-auto no-scrollbar order-2 md:order-1"
            style={{ borderRight: '1px solid rgba(56, 189, 248,0.1)' }}
          >
            <div className="p-4">
              {/* Distance slider */}
              <div className="glass-panel rounded-xl p-3 mb-3">
                <div className="flex items-center justify-between mb-2">
                  <div className="flex items-center gap-1.5 text-sm font-medium text-white">
                    <Filter className="w-3.5 h-3.5 text-primary-400" />
                    Search Distance Radius
                  </div>
                  <span className="text-primary-300 text-sm font-semibold">Within {searchRadius} km</span>
                </div>
                <div className="flex items-center gap-2 mb-3">
                  <span className="text-gray-500 text-xs">1 km (Hyperlocal)</span>
                  <input
                    type="range" min={1} max={25} value={searchRadius}
                    onChange={(e) => setSearchRadius(Number(e.target.value))}
                    className="flex-1 accent-primary-600"
                  />
                  <span className="text-gray-500 text-xs">25 km+</span>
                </div>

                {/* Dynamic artisan professions */}
                <div className="mb-2">
                  <div className="flex items-center justify-between mb-1.5">
                    <span className="text-gray-400 text-xs font-medium uppercase tracking-wider">Artisan Professions</span>
                    {activeCategories.length > 0 && (
                      <button onClick={() => setActiveCategories([])} className="text-primary-400 text-xs cursor-pointer">
                        Reset
                      </button>
                    )}
                  </div>
                  <div className="flex flex-wrap gap-1.5">
                    {availableProfessions.map((prof) => (
                      <button
                        key={prof}
                        onClick={() => toggleCategory(prof)}
                        className={cn(
                          'px-2.5 py-1 rounded-lg text-xs font-medium transition-all cursor-pointer',
                          activeCategories.includes(prof)
                            ? 'bg-primary-700 text-white'
                            : 'text-gray-400 hover:text-gray-200'
                        )}
                        style={{
                          background: activeCategories.includes(prof)
                            ? 'rgba(21, 128, 216,0.8)'
                            : 'rgba(27, 33, 46,0.5)',
                          border: `1px solid ${activeCategories.includes(prof) ? 'rgba(56, 189, 248,0.5)' : 'rgba(56, 189, 248,0.15)'}`,
                        }}
                      >
                        {prof}
                      </button>
                    ))}
                  </div>
                </div>

                {/* Quick filters */}
                <div className="flex flex-wrap gap-2 mt-2">
                  <button
                    onClick={() => setShowVerifiedOnly(!showVerifiedOnly)}
                    className={cn('flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs transition-all', showVerifiedOnly ? 'text-primary-300' : 'text-gray-400')}
                    style={{ background: showVerifiedOnly ? 'rgba(21, 128, 216,0.25)' : 'rgba(27, 33, 46,0.5)', border: '1px solid rgba(56, 189, 248,0.2)' }}
                  >
                    <div className={cn('w-3 h-3 rounded border', showVerifiedOnly ? 'bg-primary-600 border-primary-500' : 'border-gray-600')} />
                    Verified Trade License
                  </button>
                  <button
                    onClick={() => setShow4Plus(!show4Plus)}
                    className={cn('flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs transition-all', show4Plus ? 'text-yellow-300' : 'text-gray-400')}
                    style={{ background: show4Plus ? 'rgba(234,179,8,0.15)' : 'rgba(27, 33, 46,0.5)', border: '1px solid rgba(56, 189, 248,0.2)' }}
                  >
                    <div className={cn('w-3 h-3 rounded border', show4Plus ? 'bg-yellow-500 border-yellow-400' : 'border-gray-600')} />
                    4.8+ Top Rated
                  </button>
                  <button className="flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs text-gray-400"
                    style={{ background: 'rgba(27, 33, 46,0.5)', border: '1px solid rgba(56, 189, 248,0.2)' }}>
                    <div className="w-3 h-3 rounded border border-gray-600" />
                    Emergency Express (Under 30m)
                  </button>
                </div>
              </div>

              {/* Worker list */}
              <div className="space-y-3">
                {!isAuthenticated ? (
                  <div className="p-6 text-center text-gray-400 glass-panel rounded-2xl">
                    <Shield className="w-8 h-8 text-primary-400 mx-auto mb-2 opacity-80" />
                    <p className="text-sm font-bold text-white">Sign In to View Artisans</p>
                    <p className="text-xs text-gray-400 mt-1">Log in to see verified artisans on the map and book nearby professionals.</p>
                    <button
                      onClick={() => navigate('/login')}
                      className="mt-4 px-4 py-2 rounded-xl bg-[#2196F3] hover:bg-[#1580D8] text-white text-xs font-bold transition-all shadow-md cursor-pointer"
                    >
                      Sign In
                    </button>
                  </div>
                ) : filteredWorkers.length === 0 ? (
                  <div className="p-6 text-center text-gray-400 glass-panel rounded-2xl">
                    <Search className="w-8 h-8 text-primary-400 mx-auto mb-2 opacity-60" />
                    <p className="text-sm font-bold text-white">No Registered Artisans Found</p>
                    <p className="text-xs text-gray-400 mt-1">Be the first verified artisan in this location to join the platform.</p>
                    <button
                      onClick={() => navigate('/auth?tab=register')}
                      className="mt-4 px-4 py-2 rounded-xl bg-[#2196F3] hover:bg-[#1580D8] text-white text-xs font-bold transition-all shadow-md cursor-pointer"
                    >
                      Register as Artisan
                    </button>
                  </div>
                ) : (
                  filteredWorkers.map((worker) => (
                  <motion.div
                    key={worker.id}
                    layout
                    className={cn(
                      'glass-panel rounded-xl p-3 cursor-pointer transition-all duration-200',
                      selectedWorker?.id === worker.id ? 'border-primary-600/50 shadow-glow-sm' : ''
                    )}
                    onClick={() => setSelectedWorker(worker as WorkerProfile)}
                  >
                    {/* Worker row */}
                    <div className="flex items-start gap-3 mb-2">
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation()
                          setFullPhoto({
                            src:
                              worker.avatar ||
                              `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(worker.displayName || 'Artisan')}&backgroundColor=1580D8`,
                            title: worker.displayName,
                            subtitle: worker.profession,
                          })
                        }}
                        title="Click to view full picture"
                        className="relative flex-shrink-0 group cursor-zoom-in rounded-xl focus:outline-none focus:ring-2 focus:ring-primary-500"
                      >
                        <img
                          src={worker.avatar}
                          alt={worker.displayName}
                          className="w-14 h-14 rounded-xl object-cover object-top border border-white/15 group-hover:border-primary-400 transition-all"
                        />
                        {worker.isOnline && (
                          <div className="absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full bg-green-400 border-2 border-dark-bg" />
                        )}
                      </button>
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center gap-1.5 mb-0.5">
                          <span className="text-white text-sm font-semibold truncate">{worker.displayName}</span>
                          <span className="lf-badge-purple text-[10px]">✓ {worker.verificationBadge}</span>
                        </div>
                        <p className="text-gray-400 text-xs line-clamp-1">{worker.profession}</p>
                        <div className="flex items-center gap-2 mt-0.5">
                          <div className="flex items-center gap-0.5">
                            <Star className="w-3 h-3 text-yellow-400 fill-yellow-400" />
                            <span className="text-yellow-400 text-xs font-semibold">{worker.rating}</span>
                            <span className="text-gray-600 text-xs">({worker.reviewCount})</span>
                          </div>
                          <span className="text-gray-600 text-xs">·</span>
                          <span className="text-gray-400 text-xs">{worker.completedJobs} Jobs Done</span>
                        </div>
                      </div>
                      <div className="text-primary-300 text-xs font-semibold text-right flex-shrink-0">
                        {formatCurrency(worker.calloutRate ?? 0)}<br />
                        <span className="text-gray-500 font-normal">/ callout</span>
                      </div>
                    </div>

                    {/* Specialisms */}
                    <div className="flex flex-wrap gap-1 mb-2">
                      {worker.specialisms.map((s) => (
                        <span key={s} className="lf-badge-purple text-[10px]">{s}</span>
                      ))}
                    </div>

                    {/* Distance + response + actions */}
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-1 text-gray-500 text-xs">
                        <Clock className="w-3 h-3" />
                        Avg. response: {worker.avgResponseMins} mins
                      </div>
                      <div className="flex gap-2">
                        <button
                          className="px-3 py-1 rounded-lg text-xs font-medium text-primary-300 hover:bg-primary-700/20 transition-colors"
                          style={{ border: '1px solid rgba(21, 128, 216,0.3)' }}
                          onClick={(e) => { e.stopPropagation(); navigate(`/workers/${worker.id}`) }}
                        >
                          Profile
                        </button>
                        <button
                          className="px-3 py-1 rounded-lg text-xs font-semibold text-white"
                          style={{ background: '#1580D8' }}
                          onClick={(e) => { e.stopPropagation(); navigate(`/book/${worker.id}`) }}
                        >
                          Instant Book
                        </button>
                      </div>
                    </div>
                  </motion.div>
                )))}
              </div>
            </div>
          </motion.aside>
        )}

        {/* Right: Map */}
        {viewMode !== 'list' && (
          <div className="w-full md:flex-1 relative h-[52dvh] min-h-[340px] md:h-full order-1 md:order-2 overflow-hidden">
            {/* Real Map Floating Controls */}
            <div className="absolute top-2.5 left-2.5 right-2.5 sm:left-auto sm:top-4 sm:right-4 z-[1000] flex flex-wrap items-center justify-end gap-1.5 sm:gap-2 max-w-full">
              {/* Global City / Region Switcher */}
              <div className="glass-panel rounded-2xl p-1 sm:p-1.5 flex items-center gap-1 shadow-2xl border border-white/20 bg-dark-card/90 backdrop-blur-md max-w-full">
                <div className="flex items-center gap-1 px-1.5 sm:px-2 py-1 text-xs font-semibold text-primary-300 flex-shrink-0">
                  <Globe className="w-3.5 h-3.5 text-primary-400" />
                  <span className="hidden sm:inline">Region:</span>
                </div>
                <select
                  value={currentHubName}
                  onChange={(e) => handleSelectHub(e.target.value)}
                  className="bg-black/50 border border-white/10 rounded-xl px-2 py-1 text-xs font-bold text-white focus:outline-none focus:border-primary-500 cursor-pointer max-w-[175px] sm:max-w-none truncate"
                >
                  {WORLD_HUBS.map((hub) => (
                    <option key={hub.name} value={hub.name} className="bg-gray-900 text-white">
                      {hub.name} {hub.country !== 'Global' ? `(${hub.country})` : ''}
                    </option>
                  ))}
                </select>
              </div>

              {/* Tile Style Picker */}
              <div className="glass-panel rounded-2xl p-1 sm:p-1.5 flex flex-wrap items-center gap-1 shadow-2xl border border-white/20 bg-dark-card/90 backdrop-blur-md max-w-full">
                {(Object.keys(TILE_PROVIDERS) as TileStyleKey[]).map((styleKey) => (
                  <button
                    key={styleKey}
                    onClick={() => setTileStyle(styleKey)}
                    className={cn(
                      'px-2 sm:px-3 py-1 sm:py-1.5 rounded-xl text-[11px] sm:text-xs font-bold transition-all cursor-pointer',
                      tileStyle === styleKey
                        ? 'bg-primary-700 text-white shadow-glow-sm'
                        : 'text-gray-300 hover:text-white hover:bg-white/10'
                    )}
                  >
                    {TILE_PROVIDERS[styleKey].name}
                  </button>
                ))}
              </div>

              {/* Locate Me GPS Button */}
              <button
                type="button"
                onClick={handleLocateUser}
                aria-label="Locate me with GPS"
                className="glass-panel px-2.5 sm:px-3.5 py-2 rounded-xl text-xs font-bold text-white flex items-center gap-2 hover:bg-primary-700/30 transition-all border border-white/20 shadow-lg bg-dark-card/90 backdrop-blur-md cursor-pointer"
              >
                <Crosshair className="w-4 h-4 text-emerald-400 animate-pulse" />
                <span className="hidden min-[420px]:inline">Locate Me (GPS)</span>
              </button>
            </div>

            <MapContainer
              center={currentCenter}
              zoom={currentZoom}
              className="w-full h-full rounded-2xl"
              style={{ background: '#1a1030', height: '100%', width: '100%' }}
            >
              <MapController center={currentCenter} zoom={currentZoom} tileStyle={tileStyle} />
              
              <TileLayer
                key={tileStyle}
                url={TILE_PROVIDERS[tileStyle].url}
                attribution={TILE_PROVIDERS[tileStyle].attribution}
                maxZoom={TILE_PROVIDERS[tileStyle].maxZoom}
              />

              {/* Reference street/place labels overlay for satellite, dark, and light layers */}
              {TILE_PROVIDERS[tileStyle].labelUrl && (
                <TileLayer
                  key={`${tileStyle}-labels`}
                  url={TILE_PROVIDERS[tileStyle].labelUrl!}
                  attribution="&copy; Esri Reference Labels"
                  opacity={0.9}
                  maxZoom={TILE_PROVIDERS[tileStyle].maxZoom}
                />
              )}

              {/* Service radius circle */}
              <Circle
                center={currentCenter}
                radius={searchRadius * 1000}
                pathOptions={{ color: '#2196F3', fillColor: '#1580D8', fillOpacity: 0.08, weight: 2 }}
              />

              {/* User location */}
              <Marker position={currentCenter} icon={userLocationIcon}>
                <Popup>
                  <div className="text-xs p-1 text-gray-900">
                    <strong className="block text-primary-700 font-bold">Your Live Position</strong>
                    <span>{locationName}</span>
                  </div>
                </Popup>
              </Marker>

              {/* Worker markers */}
              {filteredWorkers.map((worker) => (
                <Marker
                  key={worker.id}
                  position={[worker.location.lat, worker.location.lng]}
                  icon={createWorkerIcon(worker as WorkerProfile, selectedWorker?.id === worker.id)}
                  eventHandlers={{
                    click: () => setSelectedWorker(worker as WorkerProfile),
                  }}
                >
                  <Popup>
                    <div className="text-xs min-w-[190px] p-1 text-gray-900">
                      <div className="flex items-center gap-2 mb-1.5">
                        <img src={worker.avatar} alt={worker.displayName} className="w-8 h-8 rounded-full object-cover" />
                        <div>
                          <div className="font-bold text-gray-900 leading-tight">{worker.displayName}</div>
                          <span className="text-[10px] text-primary-700 font-semibold">{worker.profession}</span>
                        </div>
                      </div>
                      <div className="flex items-center justify-between text-[11px] mb-2 text-gray-600">
                        <span className="flex items-center gap-0.5 text-amber-500 font-bold">
                          ★ {worker.rating} <span className="text-gray-400 font-normal">({worker.reviewCount})</span>
                        </span>
                        <span className="font-bold text-primary-700">{formatCurrency(worker.calloutRate ?? 0)}/callout</span>
                      </div>
                      <div className="flex gap-1.5 pt-1 border-t border-gray-200">
                        <button
                          onClick={() => navigate(`/book/${worker.id}`)}
                          className="flex-1 py-1 rounded bg-primary-700 text-white font-bold text-[10px] text-center"
                        >
                          Book Now
                        </button>
                        <button
                          onClick={() => navigate(`/workers/${worker.id}`)}
                          className="px-2 py-1 rounded bg-gray-100 hover:bg-gray-200 text-gray-700 font-medium text-[10px]"
                        >
                          Profile
                        </button>
                      </div>
                    </div>
                  </Popup>
                </Marker>
              ))}
            </MapContainer>

            {/* Floating worker panel on map */}
            <AnimatePresence>
              {selectedWorker && viewMode === 'map' && (
                <motion.div
                  initial={{ y: 20, opacity: 0 }}
                  animate={{ y: 0, opacity: 1 }}
                  exit={{ y: 20, opacity: 0 }}
                  className="absolute bottom-6 left-2.5 right-2.5 sm:left-4 sm:right-4 z-[1000]"
                  style={{ maxWidth: '440px', margin: '0 auto' }}
                >
                  <div className="glass-panel rounded-2xl p-4">
                    <div className="flex items-start gap-3">
                      <button
                        type="button"
                        onClick={() =>
                          setFullPhoto({
                            src:
                              selectedWorker.avatar ||
                              `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(selectedWorker.displayName || 'Artisan')}&backgroundColor=1580D8`,
                            title: selectedWorker.displayName,
                            subtitle: selectedWorker.profession,
                          })
                        }
                        title="Click to view full picture"
                        className="flex-shrink-0 cursor-zoom-in rounded-xl focus:outline-none focus:ring-2 focus:ring-primary-500"
                      >
                        <img
                          src={selectedWorker.avatar}
                          alt={selectedWorker.displayName}
                          className="w-16 h-16 rounded-xl object-cover object-top border border-white/15 hover:border-primary-400 transition-all"
                        />
                      </button>
                      <div className="flex-1">
                        <div className="flex items-center gap-1.5 mb-0.5">
                          <span className="text-white font-bold">{selectedWorker.displayName}</span>
                          <div className="verified-badge text-[10px]">✓ {selectedWorker.verificationBadge}</div>
                        </div>
                        <div className="flex items-center gap-2 mb-1">
                          <Star className="w-3.5 h-3.5 text-yellow-400 fill-yellow-400" />
                          <span className="text-yellow-300 text-sm font-bold">{selectedWorker.rating}</span>
                          <span className="text-gray-500 text-xs">({selectedWorker.reviewCount})</span>
                        </div>
                        <p className="text-gray-400 text-xs">{selectedWorker.profession}</p>
                      </div>
                      <button onClick={() => setSelectedWorker(null)} className="text-gray-500 hover:text-white p-1">
                        <X className="w-4 h-4" />
                      </button>
                    </div>
                    <div className="flex gap-3 mt-3">
                      <button className="flex-1 py-2.5 rounded-xl text-sm font-semibold text-primary-300 flex items-center justify-center gap-1.5"
                        style={{ border: '1px solid rgba(21, 128, 216,0.4)' }}>
                        <MessageSquare className="w-4 h-4" />Chat Pro
                      </button>
                      <button className="flex-1 py-2.5 rounded-xl text-sm font-bold text-white flex items-center justify-center gap-1.5"
                        style={{ background: '#1580D8', boxShadow: '0 4px 16px rgba(21, 128, 216,0.4)' }}
                        onClick={() => navigate(`/book/${selectedWorker.id}`)}>
                        <Zap className="w-4 h-4" />
                        Book Immediate ({formatCurrency(selectedWorker.calloutRate ?? 0)})
                      </button>
                    </div>
                  </div>
                </motion.div>
              )}
            </AnimatePresence>

            {/* Zone notification */}
            <div className="hidden md:block absolute top-4 left-4 z-[1000]">
              <div className="flex items-center gap-2 px-3 py-2 rounded-xl text-xs text-white font-medium"
                style={{ background: 'rgba(18, 22, 31,0.85)', backdropFilter: 'blur(12px)', border: '1px solid rgba(56, 189, 248,0.2)' }}>
                <div className="flex -space-x-1">
                  {['TH', 'NG', 'IM'].map((s) => (
                    <div key={s} className="w-5 h-5 rounded-full bg-primary-700 border border-dark-bg flex items-center justify-center text-[8px] font-bold">
                      {s}
                    </div>
                  ))}
                </div>
                Verified Artisans Ready Worldwide
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Bottom Escrow guarantee bar */}
      <div className="px-4 py-3"
        style={{ borderTop: '1px solid rgba(56, 189, 248,0.1)', background: 'rgba(18, 22, 31,0.6)' }}>
        <div className="max-w-[1400px] mx-auto flex flex-wrap items-center gap-x-3 gap-y-2">
          <div className="w-8 h-8 rounded-full bg-primary-700/30 flex items-center justify-center flex-shrink-0">
            <Shield className="w-4 h-4 text-primary-400" />
          </div>
          <div className="flex-1 min-w-[200px]">
            <div className="text-white text-sm font-semibold">LocalFix 100% Escrow & Neighborhood Guarantee</div>
            <div className="text-gray-400 text-xs">Funds are only released to technicians once your work inspection checklist is signed off.</div>
          </div>
          <div className="md:ml-auto flex flex-wrap items-center gap-x-3 gap-y-1 pl-11 md:pl-0">
            <span className="text-gray-500 text-xs">Identity Verified with NIM & Trade Union Registry</span>
            <button className="text-primary-400 text-xs font-medium hover:text-primary-300">Learn More →</button>
          </div>
        </div>
      </div>

      {/* Full-screen Uncropped Artisan Photo Viewer */}
      <ImageLightbox
        src={fullPhoto?.src ?? null}
        title={fullPhoto?.title}
        subtitle={fullPhoto?.subtitle}
        onClose={() => setFullPhoto(null)}
      />
    </div>
  )
}
