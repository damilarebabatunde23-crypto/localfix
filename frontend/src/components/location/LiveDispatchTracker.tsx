import { useState, useEffect, useRef } from 'react'
import { MapContainer, TileLayer, Marker, Popup, Polyline, Circle, useMap } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Navigation,
  Phone,
  Video,
  MessageSquare,
  ShieldCheck,
  Clock,
  Compass,
  CheckCircle,
  MapPin,
  Car,
  Bike,
  Footprints,
  Users,
  Wrench,
  Layers,
  Locate,
  Radio,
  Eye,
  Maximize2,
  Volume2,
  VolumeX,
  ChevronRight,
} from 'lucide-react'
import { useChatStore } from '@/stores/useChatStore'
import { useAppStore } from '@/stores/useAppStore'
import { formatDistance, calculateDistanceKm } from '@/lib/utils'
import { bookingsApi } from '@/lib/api'
import toast from 'react-hot-toast'

export type TransportMode = 'car' | 'bike' | 'leg'

export interface CommunityMember {
  id: string
  name: string
  profession: string
  avatar: string
  lat: number
  lng: number
  phone?: string
  rating?: number
  isOnline?: boolean
}

export const TRANSPORT_CONFIG: Record<
  TransportMode,
  { label: string; emoji: string; osrmProfile: string; avgSpeedKmh: number; routeColor: string }
> = {
  car: { label: 'Car', emoji: '🚗', osrmProfile: 'driving', avgSpeedKmh: 38, routeColor: '#10B981' },
  bike: { label: 'Bike', emoji: '🏍️', osrmProfile: 'cycling', avgSpeedKmh: 18, routeColor: '#F59E0B' },
  leg: { label: 'Leg (Walk)', emoji: '🚶', osrmProfile: 'foot', avgSpeedKmh: 5, routeColor: '#3B82F6' },
}

export function formatEtaDuration(totalMins: number): string {
  if (!Number.isFinite(totalMins) || totalMins <= 0) return 'Arriving now'
  const rounded = Math.max(1, Math.round(totalMins))
  if (rounded < 60) {
    return `${rounded} ${rounded === 1 ? 'min' : 'mins'}`
  }
  const hrs = Math.floor(rounded / 60)
  const mins = rounded % 60
  const hrLabel = `${hrs} ${hrs === 1 ? 'hr' : 'hrs'}`
  if (mins === 0) return hrLabel
  return `${hrLabel} ${mins} ${mins === 1 ? 'min' : 'mins'}`
}

export function estimateEtaMins(distanceKm: number, mode: TransportMode): number {
  if (!distanceKm || distanceKm <= 0.05) return 0
  const speed = TRANSPORT_CONFIG[mode].avgSpeedKmh
  return Math.max(1, Math.round((distanceKm / speed) * 60))
}

interface LiveDispatchTrackerProps {
  bookingCode: string
  artisanName: string
  artisanProfession: string
  artisanAvatar: string
  artisanPhone?: string
  artisanWhatsapp?: string
  customerAddress: string
  customerLat?: number
  customerLng?: number
  initialArtisanLat?: number
  initialArtisanLng?: number
  initialTransportMode?: TransportMode
  isWorkerMode?: boolean
  communityUsers?: CommunityMember[]
  onSelectCommunityUser?: (member: CommunityMember) => void
}

type MapLayerType = 'satellite' | 'streets' | 'dark'

// Helper component to auto-pan map to moving vehicle if auto-follow is enabled
function AutoFollowController({
  position,
  isFollowing,
}: {
  position: [number, number]
  isFollowing: boolean
}) {
  const map = useMap()
  useEffect(() => {
    if (isFollowing) {
      map.panTo(position, { animate: true, duration: 1.2 })
    }
  }, [position, isFollowing, map])
  return null
}

// Helper component to fit BOTH Client and Artisan markers cleanly into view
function FitRouteBounds({
  coords,
  clientPos,
  artisanPos,
  fitTrigger,
}: {
  coords: [number, number][]
  clientPos: [number, number]
  artisanPos: [number, number]
  fitTrigger: number
}) {
  const map = useMap()
  const lastFitKeyRef = useRef<string>('')

  useEffect(() => {
    const key = `${clientPos[0].toFixed(3)},${clientPos[1].toFixed(3)}|${artisanPos[0].toFixed(3)},${artisanPos[1].toFixed(3)}|${fitTrigger}`
    if (lastFitKeyRef.current === key) return
    lastFitKeyRef.current = key

    const points: [number, number][] = [clientPos, artisanPos]
    if (coords.length >= 2) {
      points.push(coords[0], coords[coords.length - 1])
    }
    const bounds = L.latLngBounds(points)
    map.fitBounds(bounds, { padding: [70, 70], maxZoom: 15, animate: true })
  }, [coords, clientPos, artisanPos, fitTrigger, map])
  return null
}

// Invalidate Leaflet map size on layer change or fullscreen toggle
function MapResizer({ mapLayer, isFullscreen }: { mapLayer: string; isFullscreen: boolean }) {
  const map = useMap()
  useEffect(() => {
    map.invalidateSize()
    const t1 = setTimeout(() => map.invalidateSize(), 80)
    const t2 = setTimeout(() => map.invalidateSize(), 300)
    return () => {
      clearTimeout(t1)
      clearTimeout(t2)
    }
  }, [mapLayer, isFullscreen, map])

  useEffect(() => {
    const handleResize = () => map.invalidateSize()
    window.addEventListener('resize', handleResize)
    return () => window.removeEventListener('resize', handleResize)
  }, [map])

  return null
}

export default function LiveDispatchTracker({
  bookingCode,
  artisanName,
  artisanProfession,
  artisanAvatar,
  artisanPhone = '+1 800 555 0199',
  artisanWhatsapp = '18005550199',
  customerAddress,
  customerLat = 6.5916,
  customerLng = 3.3575,
  initialArtisanLat = 6.612,
  initialArtisanLng = 3.345,
  initialTransportMode = 'car',
  isWorkerMode = false,
  communityUsers = [],
  onSelectCommunityUser,
}: LiveDispatchTrackerProps) {
  // Map Layer selection: satellite (real photo) vs streets vs dark radar
  const [mapLayer, setMapLayer] = useState<MapLayerType>('satellite')
  const [transportMode, setTransportMode] = useState<TransportMode>(initialTransportMode)
  const [showCommunity, setShowCommunity] = useState(true)
  const [isFollowingVehicle, setIsFollowingVehicle] = useState(false)
  const [fitTrigger, setFitTrigger] = useState(0)
  const [isFullscreen, setIsFullscreen] = useState(false)

  // Live moving client location (NO permanent location — updates wherever client goes)
  const [liveCustomerLat, setLiveCustomerLat] = useState(customerLat)
  const [liveCustomerLng, setLiveCustomerLng] = useState(customerLng)
  const [isClientGpsLocked, setIsClientGpsLocked] = useState(false)

  // Real road route geometry from OSRM engine (car / bike / leg)
  const [roadCoordinates, setRoadCoordinates] = useState<[number, number][]>([])
  const [routeSteps, setRouteSteps] = useState<string[]>([])
  const [currentStepText, setCurrentStepText] = useState('Navigating along route')
  const [totalRoadDistanceKm, setTotalRoadDistanceKm] = useState(3.5)

  // Real-time telemetry
  const [currentWaypointIndex, setCurrentWaypointIndex] = useState(0)
  const [currentLat, setCurrentLat] = useState(initialArtisanLat)
  const [currentLng, setCurrentLng] = useState(initialArtisanLng)
  const [headingDeg, setHeadingDeg] = useState(0)
  const [speedKmh, setSpeedKmh] = useState(TRANSPORT_CONFIG[initialTransportMode].avgSpeedKmh)
  const [etaMins, setEtaMins] = useState(12)
  const [transitStatus, setTransitStatus] = useState<'dispatched' | 'en_route' | 'arriving' | 'arrived'>('en_route')

  // Real device phone GPS streaming state
  const [isLivePhoneGpsActive, setIsLivePhoneGpsActive] = useState(false)
  const watchIdRef = useRef<number | null>(null)
  const clientWatchIdRef = useRef<number | null>(null)

  // Sync if props change (e.g. initial GPS lock arrives or artisan selection changes)
  useEffect(() => {
    setLiveCustomerLat(customerLat)
    setLiveCustomerLng(customerLng)
  }, [customerLat, customerLng])

  useEffect(() => {
    setCurrentLat(initialArtisanLat)
    setCurrentLng(initialArtisanLng)
    setCurrentWaypointIndex(0)
  }, [initialArtisanLat, initialArtisanLng])

  useEffect(() => {
    if (initialTransportMode) setTransportMode(initialTransportMode)
  }, [initialTransportMode])

  const handleSelectTransportMode = (mode: TransportMode) => {
    setTransportMode(mode)
    const cfg = TRANSPORT_CONFIG[mode]
    setSpeedKmh(cfg.avgSpeedKmh)
    const dist = calculateDistanceKm(currentLat, currentLng, liveCustomerLat, liveCustomerLng)
    setEtaMins(estimateEtaMins(dist, mode))
    setCurrentStepText(
      mode === 'car'
        ? 'Tracking live Car route'
        : mode === 'bike'
        ? 'Tracking live Bike route'
        : 'Tracking live Walking (Leg) route'
    )
    if (bookingCode && bookingCode !== 'LX-PENDING' && bookingCode !== 'DISPATCH') {
      bookingsApi
        .updateLiveLocation(bookingCode, {
          latitude: currentLat,
          longitude: currentLng,
          transport_mode: mode,
          speed: cfg.avgSpeedKmh,
          heading: headingDeg,
          transit_status: transitStatus === 'arrived' ? 'arrived' : 'en_route',
        })
        .catch(() => {})
    }
    toast.success(
      isWorkerMode
        ? `Transport set to ${cfg.label} ${cfg.emoji}`
        : `Tracking artisan via ${cfg.label} ${cfg.emoji}`
    )
  }

  // 0. Continuous Client Live GPS Watch (no permanent location — tracks client wherever they move)
  useEffect(() => {
    if (isWorkerMode || !navigator.geolocation) return

    const id = navigator.geolocation.watchPosition(
      (pos) => {
        const lat = pos.coords.latitude
        const lng = pos.coords.longitude
        setLiveCustomerLat(lat)
        setLiveCustomerLng(lng)
        setIsClientGpsLocked(true)
        useAppStore.getState().setUserLocation({ lat, lng }, useAppStore.getState().locationName || 'Live GPS Location')

        if (bookingCode && bookingCode !== 'LX-PENDING' && bookingCode !== 'DISPATCH') {
          bookingsApi
            .updateLiveLocation(bookingCode, {
              client_latitude: lat,
              client_longitude: lng,
            })
            .catch(() => {})
        }
      },
      () => {
        // Silent fallback if browser denies geolocation
      },
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 5000 }
    )
    clientWatchIdRef.current = id

    return () => {
      if (clientWatchIdRef.current !== null) {
        navigator.geolocation.clearWatch(clientWatchIdRef.current)
        clientWatchIdRef.current = null
      }
    }
  }, [isWorkerMode, bookingCode])

  // 0b. Client View: Poll backend every 5s for artisan's real live GPS & transport_mode
  useEffect(() => {
    if (isWorkerMode || !bookingCode || bookingCode === 'DISPATCH' || bookingCode === 'LX-PENDING') return
    const poll = setInterval(async () => {
      try {
        const data = await bookingsApi.getBookingDetail(bookingCode)
        if (data?.worker_current_latitude && data?.worker_current_longitude) {
          setCurrentLat(Number(data.worker_current_latitude))
          setCurrentLng(Number(data.worker_current_longitude))
        }
        if (data?.transport_mode && ['car', 'bike', 'leg'].includes(data.transport_mode)) {
          setTransportMode(data.transport_mode)
        }
      } catch {
        // ignore transient errors
      }
    }, 5000)
    return () => clearInterval(poll)
  }, [isWorkerMode, bookingCode])

  // 1. Fetch real route geometry from OSRM for the selected transport mode (Car / Bike / Leg)
  useEffect(() => {
    let isMounted = true
    const cfg = TRANSPORT_CONFIG[transportMode]

    async function fetchRealRoadRoute() {
      try {
        const url = `https://router.project-osrm.org/route/v1/${cfg.osrmProfile}/${initialArtisanLng},${initialArtisanLat};${liveCustomerLng},${liveCustomerLat}?overview=full&geometries=geojson&steps=true`
        const res = await fetch(url)
        if (res.ok) {
          const data = await res.json()
          if (data.routes && data.routes.length > 0 && isMounted) {
            const route = data.routes[0]
            const coords: [number, number][] = route.geometry.coordinates.map(
              (c: [number, number]) => [c[1], c[0]]
            )

            setRoadCoordinates(coords)
            const distKm = parseFloat((route.distance / 1000).toFixed(2))
            setTotalRoadDistanceKm(distKm)
            setEtaMins(estimateEtaMins(distKm, transportMode))

            if (route.legs && route.legs[0]?.steps) {
              const steps = route.legs[0].steps
                .map((s: any) => s.name || s.maneuver?.type)
                .filter(Boolean)
              if (steps.length > 0) {
                setRouteSteps(steps)
                const verb = transportMode === 'car' ? 'Driving' : transportMode === 'bike' ? 'Riding' : 'Walking'
                setCurrentStepText(`${verb} via ${steps[0] || 'nearest route'}`)
              }
            }
            return
          }
        }
      } catch {
        // fallback to smooth interpolation if offline
      }

      if (isMounted) {
        const fallback: [number, number][] = []
        const steps = 30
        for (let i = 0; i <= steps; i++) {
          const r = i / steps
          const lat = initialArtisanLat + (liveCustomerLat - initialArtisanLat) * r
          const lng = initialArtisanLng + (liveCustomerLng - initialArtisanLng) * r
          fallback.push([lat, lng])
        }
        setRoadCoordinates(fallback)
        const distKm = calculateDistanceKm(initialArtisanLat, initialArtisanLng, liveCustomerLat, liveCustomerLng)
        setTotalRoadDistanceKm(distKm)
        setEtaMins(estimateEtaMins(distKm, transportMode))
      }
    }

    fetchRealRoadRoute()
    return () => {
      isMounted = false
    }
  }, [initialArtisanLat, initialArtisanLng, liveCustomerLat, liveCustomerLng, transportMode])

  // 2. Real-time Uber-Style movement along the real road network
  useEffect(() => {
    if (roadCoordinates.length === 0 || isLivePhoneGpsActive) return

    const interval = setInterval(() => {
      setCurrentWaypointIndex((prevIndex) => {
        if (prevIndex >= roadCoordinates.length - 1) {
          setTransitStatus('arrived')
          setEtaMins(0)
          setSpeedKmh(0)
          setCurrentStepText('Arrived at customer doorstep!')
          return prevIndex
        }

        const nextIndex = prevIndex + 1
        const pt = roadCoordinates[nextIndex]
        const prevPt = roadCoordinates[prevIndex]

        // Calculate vehicle bearing / heading angle
        const dLng = pt[1] - prevPt[1]
        const dLat = pt[0] - prevPt[0]
        const angle = (Math.atan2(dLng, dLat) * 180) / Math.PI
        setHeadingDeg(Math.round(angle >= 0 ? angle : 360 + angle))

        setCurrentLat(pt[0])
        setCurrentLng(pt[1])

        const remainingSteps = roadCoordinates.length - nextIndex
        const progressRatio = nextIndex / roadCoordinates.length

        if (progressRatio >= 0.88) {
          setTransitStatus('arriving')
          setCurrentStepText('Approaching destination entrance')
        } else if (progressRatio >= 0.05) {
          setTransitStatus('en_route')
          if (routeSteps.length > 0) {
            const stepIdx = Math.min(
              routeSteps.length - 1,
              Math.floor(progressRatio * routeSteps.length)
            )
            setCurrentStepText(`Turn via ${routeSteps[stepIdx] || 'Main Route'}`)
          }
        }

        const remKm = calculateDistanceKm(pt[0], pt[1], liveCustomerLat, liveCustomerLng)
        const cfg = TRANSPORT_CONFIG[transportMode]
        setEtaMins(estimateEtaMins(remKm, transportMode))
        setSpeedKmh(Math.max(3, Math.round(cfg.avgSpeedKmh * (0.85 + Math.random() * 0.3))))

        // Periodically broadcast telemetry to backend
        if (nextIndex % 4 === 0 && bookingCode && bookingCode !== 'LX-PENDING' && bookingCode !== 'DISPATCH') {
          bookingsApi.updateLiveLocation(bookingCode, {
            latitude: pt[0],
            longitude: pt[1],
            transport_mode: transportMode,
            speed: cfg.avgSpeedKmh,
            heading: angle,
            transit_status: progressRatio >= 0.88 ? 'arrived' : 'en_route',
          }).catch(() => {})
        }

        return nextIndex
      })
    }, 2800)

    return () => clearInterval(interval)
  }, [roadCoordinates, isLivePhoneGpsActive, routeSteps, bookingCode, liveCustomerLat, liveCustomerLng, transportMode])

  // 3. Worker real device phone GPS streaming (watchPosition)
  const toggleLivePhoneGps = () => {
    if (isLivePhoneGpsActive) {
      if (watchIdRef.current !== null) {
        navigator.geolocation.clearWatch(watchIdRef.current)
        watchIdRef.current = null
      }
      setIsLivePhoneGpsActive(false)
      toast('Live phone GPS streaming paused')
    } else {
      if (!navigator.geolocation) {
        toast.error('Geolocation is not supported by your browser')
        return
      }

      toast.loading('Connecting to device satellite GPS...', { id: 'gps-connect' })
      const id = navigator.geolocation.watchPosition(
        (pos) => {
          toast.dismiss('gps-connect')
          const lat = pos.coords.latitude
          const lng = pos.coords.longitude
          const spd = pos.coords.speed ? Math.round(pos.coords.speed * 3.6) : 32
          const hdg = pos.coords.heading || 0

          setCurrentLat(lat)
          setCurrentLng(lng)
          setSpeedKmh(spd)
          setHeadingDeg(hdg)
          setIsLivePhoneGpsActive(true)

          if (bookingCode && bookingCode !== 'LX-PENDING' && bookingCode !== 'DISPATCH') {
            bookingsApi.updateLiveLocation(bookingCode, {
              latitude: lat,
              longitude: lng,
              transport_mode: transportMode,
              speed: spd,
              heading: hdg,
              transit_status: 'en_route',
            }).catch(() => {})
          }
          const liveDist = calculateDistanceKm(lat, lng, liveCustomerLat, liveCustomerLng)
          setEtaMins(estimateEtaMins(liveDist, transportMode))
        },
        (err) => {
          toast.dismiss('gps-connect')
          toast.error(`GPS error: ${err.message}`)
        },
        { enableHighAccuracy: true, timeout: 15000, maximumAge: 3000 }
      )
      watchIdRef.current = id
      toast.success('Streaming real device GPS live to employer!')
    }
  }

  // Cleanup GPS watcher on unmount
  useEffect(() => {
    return () => {
      if (watchIdRef.current !== null) {
        navigator.geolocation.clearWatch(watchIdRef.current)
      }
    }
  }, [])

  // Custom Markers with bold always-visible labels for Client and Artisan
  const customerDestinationIcon = L.divIcon({
    className: '',
    html: `
      <div style="display:flex; flex-direction:column; align-items:center; transform:translate(-50%,-50%); pointer-events:auto;">
        <div style="background:#1580D8; color:#FFFFFF; font-size:10px; font-weight:800; padding:2px 8px; border-radius:999px; border:1.5px solid #FFFFFF; box-shadow:0 3px 10px rgba(0,0,0,0.65); white-space:nowrap; margin-bottom:4px; letter-spacing:0.3px;">
          CLIENT (YOU)
        </div>
        <div style="width:42px; height:42px; border-radius:50%; background:#1580D8; border:3px solid #FFFFFF; display:flex; align-items:center; justify-content:center; box-shadow:0 6px 20px rgba(21, 128, 216,0.9); color:#FFFFFF; font-size:18px;">
          📍
        </div>
      </div>
    `,
    iconSize: [110, 68],
    iconAnchor: [0, 0],
  })

  // Dynamic artisan marker showing photo + transport mode (Car / Bike / Leg) + visible name pill
  const safeArtisanShort = (artisanName || 'Artisan').split(' ')[0].replace(/[<>"'&]/g, '')
  const artisanVehicleIcon = L.divIcon({
    className: '',
    html: `
      <div style="display:flex; flex-direction:column; align-items:center; transform:translate(-50%,-50%); pointer-events:auto;">
        <div style="background:${TRANSPORT_CONFIG[transportMode].routeColor}; color:#FFFFFF; font-size:10px; font-weight:800; padding:2px 8px; border-radius:999px; border:1.5px solid #FFFFFF; box-shadow:0 3px 10px rgba(0,0,0,0.65); white-space:nowrap; margin-bottom:4px; letter-spacing:0.3px;">
          ${TRANSPORT_CONFIG[transportMode].emoji} ${safeArtisanShort} · ARTISAN
        </div>
        <div style="position:relative; width:48px; height:48px; display:flex; align-items:center; justify-content:center;">
          <div style="width:46px; height:46px; border-radius:50%; overflow:hidden; border:3px solid ${TRANSPORT_CONFIG[transportMode].routeColor}; box-shadow:0 6px 22px rgba(0,0,0,0.85); background:#1F1635; z-index:2;">
            <img src="${artisanAvatar}" style="width:100%; height:100%; object-fit:cover;" />
          </div>
          <div style="position:absolute; bottom:-5px; right:-5px; width:24px; height:24px; border-radius:50%; background:${TRANSPORT_CONFIG[transportMode].routeColor}; border:2px solid #FFFFFF; display:flex; align-items:center; justify-content:center; color:#FFFFFF; font-size:12px; z-index:3; box-shadow:0 2px 8px rgba(0,0,0,0.6);">
            ${TRANSPORT_CONFIG[transportMode].emoji}
          </div>
        </div>
      </div>
    `,
    iconSize: [130, 76],
    iconAnchor: [0, 0],
  })

  const createCommunityIcon = (member: CommunityMember) =>
    L.divIcon({
      className: '',
      html: `
        <div style="position:relative; width:38px; height:38px; display:flex; align-items:center; justify-content:center;">
          <div style="width:34px; height:34px; border-radius:50%; overflow:hidden; border:2.5px solid #2196F3; box-shadow:0 3px 12px rgba(0,0,0,0.55); background:#1B212E;">
            <img src="${member.avatar}" style="width:100%; height:100%; object-fit:cover;" />
          </div>
          ${member.isOnline ? '<span style="position:absolute; bottom:0; right:0; width:10px; height:10px; border-radius:50%; background:#22C55E; border:2px solid #1B212E;"></span>' : ''}
        </div>
      `,
      iconSize: [38, 38],
      iconAnchor: [19, 19],
    })

  const distanceRemainingKm = calculateDistanceKm(currentLat, currentLng, liveCustomerLat, liveCustomerLng)
  const displayEtaText = formatEtaDuration(etaMins > 0 ? etaMins : estimateEtaMins(distanceRemainingKm, transportMode))

  // Sort community members around the client's current live location
  const nearbyCommunity = communityUsers
    .map((m) => {
      const distKm = calculateDistanceKm(liveCustomerLat, liveCustomerLng, m.lat, m.lng)
      return {
        ...m,
        distanceKm: distKm,
        etaMins: estimateEtaMins(distKm, transportMode),
      }
    })
    .sort((a, b) => a.distanceKm - b.distanceKm)

  return (
    <div
      className={`glass-panel rounded-3xl overflow-hidden border border-primary-500/30 mb-6 shadow-2xl transition-all ${
        isFullscreen ? 'fixed inset-4 z-50 rounded-3xl' : 'relative'
      }`}
    >
      {/* ── Top Uber/InDrive Telemetry HUD ── */}
      <div className="p-4 sm:p-5 bg-dark-surface border-b border-white/10">
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3 mb-3">
          {/* Worker Info */}
          <div className="flex items-center gap-3">
            <div className="relative">
              <img
                src={artisanAvatar}
                alt={artisanName}
                className="w-13 h-13 rounded-2xl object-cover border-2 border-emerald-400 shadow-md"
              />
              <span className="absolute -bottom-1 -right-1 w-4 h-4 rounded-full bg-emerald-500 border-2 border-dark-bg flex items-center justify-center">
                <span className="w-1.5 h-1.5 rounded-full bg-white animate-ping" />
              </span>
            </div>

            <div>
              <div className="flex items-center gap-2">
                <h3 className="font-bold text-white text-base">{artisanName}</h3>
                <span
                  className={`px-2.5 py-0.5 rounded-full text-[10px] font-bold border ${
                    transitStatus === 'arrived'
                      ? 'bg-emerald-500/20 text-emerald-300 border-emerald-500/50 animate-pulse'
                      : 'bg-primary-500/20 text-primary-300 border-primary-500/40'
                  }`}
                >
                  {transitStatus === 'arrived'
                    ? '✓ Arrived on Site'
                    : isLivePhoneGpsActive
                    ? '● Live Phone GPS'
                    : 'En Route (Live Telemetry)'}
                </span>
              </div>
              <p className="text-xs text-primary-300">{artisanProfession}</p>
            </div>
          </div>

          {/* Real-time ETA (minutes or hours) & Speed Dial */}
          <div className="flex items-center gap-3 bg-[#242B3A] text-white px-4 py-2.5 rounded-2xl border border-white/15">
            <div className="text-right">
              <div className="text-[10px] uppercase font-bold text-gray-300">
                ETA ({TRANSPORT_CONFIG[transportMode].label})
              </div>
              <div className="text-base font-black text-white">
                {transitStatus === 'arrived' ? (
                  <span className="text-emerald-300">At Your Location!</span>
                ) : (
                  <span>~{displayEtaText} ({distanceRemainingKm.toFixed(1)} km)</span>
                )}
              </div>
            </div>
            <div className="w-px h-8 bg-white/15" />
            <div className="text-center min-w-[56px]">
              <div className="text-[10px] uppercase font-bold text-gray-300">Speed</div>
              <div className="text-sm font-black text-emerald-300">{speedKmh} km/h</div>
            </div>
          </div>
        </div>

        {/* Transportation Mode Selector: Car / Bike / Leg (Walking) */}
        <div className="flex flex-wrap items-center justify-between gap-2 mb-3 p-2.5 rounded-2xl bg-white/5 border border-white/10">
          <div className="flex items-center gap-2 text-xs">
            <span className="font-bold text-gray-300">
              {isWorkerMode ? 'Choose Your Transport:' : 'Track Artisan by Transport:'}
            </span>
            <span className="text-[11px] text-primary-300 font-semibold hidden sm:inline">
              {TRANSPORT_CONFIG[transportMode].emoji} {TRANSPORT_CONFIG[transportMode].label} · {displayEtaText}
            </span>
          </div>
          <div className="flex items-center gap-1.5">
            {(
              [
                { id: 'car' as TransportMode, label: 'Car', Icon: Car },
                { id: 'bike' as TransportMode, label: 'Bike', Icon: Bike },
                { id: 'leg' as TransportMode, label: 'Leg', Icon: Footprints },
              ]
            ).map(({ id, label, Icon }) => {
              const active = transportMode === id
              return (
                <button
                  key={id}
                  type="button"
                  onClick={() => handleSelectTransportMode(id)}
                  className={`px-3 py-1.5 rounded-xl text-xs font-bold flex items-center gap-1.5 transition-all cursor-pointer border ${
                    active
                      ? 'bg-[#1580D8] text-white border-primary-400 shadow-glow-sm'
                      : 'bg-white/5 text-gray-300 border-white/10 hover:text-white hover:bg-white/10'
                  }`}
                >
                  <Icon className="w-3.5 h-3.5" />
                  <span>{label}</span>
                </button>
              )
            })}
          </div>
        </div>

        {/* Turn-by-Turn Street Status Banner */}
        <div className="p-2.5 rounded-xl bg-[#242B3A] text-white border border-white/10 flex items-center justify-between gap-2 text-xs">
          <div className="flex items-center gap-2 text-gray-200 truncate">
            <Compass className="w-4 h-4 text-emerald-300 flex-shrink-0" />
            <span className="font-medium text-white truncate">{currentStepText}</span>
          </div>
          <div className="flex items-center gap-2 flex-shrink-0">
            <span className="text-[11px] text-emerald-300 font-semibold">
              {isClientGpsLocked ? '● Client Live GPS' : 'Live Route'}
            </span>
            <span className="text-[11px] text-primary-200 font-semibold">
              {totalRoadDistanceKm.toFixed(1)} km
            </span>
          </div>
        </div>
      </div>

      {/* ── Interactive Map Canvas ── */}
      <div className={`w-full relative ${isFullscreen ? 'h-[calc(100%-140px)]' : 'h-[360px] sm:h-[420px]'}`}>
        <MapContainer
          center={[currentLat, currentLng]}
          zoom={15}
          scrollWheelZoom={true}
          className="h-full w-full"
        >
          <MapResizer mapLayer={mapLayer} isFullscreen={isFullscreen} />

          {/* Layer 1: REAL-LIFE SATELLITE PHOTOGRAPHY (Esri World Imagery) */}
          {mapLayer === 'satellite' && (
            <>
              <TileLayer
                key="satellite"
                attribution='Tiles &copy; Esri &mdash; High-Resolution Satellite'
                url="https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
                maxZoom={19}
              />
              {/* Overlay roads & city street names onto satellite imagery */}
              <TileLayer
                key="satellite-roads"
                attribution='&copy; Esri Boundaries & Places'
                url="https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}"
                maxZoom={19}
                opacity={0.85}
              />
            </>
          )}

          {/* Layer 2: DETAILED REAL STREETS VIEW (Esri World Street Map) */}
          {mapLayer === 'streets' && (
            <TileLayer
              key="streets"
              attribution='Tiles &copy; Esri &mdash; World Street Map'
              url="https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}"
              maxZoom={19}
            />
          )}

          {/* Layer 3: CYBER DARK RADAR / NIGHT MAP VIEW (Esri Dark Gray Canvas + Labels) */}
          {mapLayer === 'dark' && (
            <>
              <TileLayer
                key="dark"
                attribution='Tiles &copy; Esri &mdash; Dark Gray Canvas'
                url="https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}"
                maxZoom={16}
              />
              <TileLayer
                key="dark-labels"
                attribution='&copy; Esri Reference Labels'
                url="https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}"
                maxZoom={16}
                opacity={0.9}
              />
            </>
          )}

          <FitRouteBounds
            coords={roadCoordinates}
            clientPos={[liveCustomerLat, liveCustomerLng]}
            artisanPos={[currentLat, currentLng]}
            fitTrigger={fitTrigger}
          />
          <AutoFollowController position={[currentLat, currentLng]} isFollowing={isFollowingVehicle} />

          {/* Real road/bike/foot path polyline */}
          {roadCoordinates.length > 0 && (
            <Polyline
              positions={roadCoordinates}
              color={TRANSPORT_CONFIG[transportMode].routeColor}
              weight={5}
              opacity={0.9}
              dashArray="6, 8"
            />
          )}

          {/* Community radius ring around client's live location */}
          {showCommunity && (
            <Circle
              center={[liveCustomerLat, liveCustomerLng]}
              radius={5000}
              pathOptions={{
                color: '#2196F3',
                fillColor: '#1580D8',
                fillOpacity: 0.06,
                weight: 1.5,
                dashArray: '4, 6',
              }}
            />
          )}

          {/* Nearby Community Artisans around Client's Live Location */}
          {showCommunity &&
            nearbyCommunity.map((member) => (
              <Marker
                key={member.id}
                position={[member.lat, member.lng]}
                icon={createCommunityIcon(member)}
              >
                <Popup>
                  <div className="p-1 min-w-[175px] text-gray-900">
                    <div className="font-bold text-xs">{member.name}</div>
                    <div className="text-[11px] text-primary-700 font-semibold">{member.profession}</div>
                    <div className="text-[11px] text-gray-600 mt-1">
                      {formatDistance(member.distanceKm)} · ~{formatEtaDuration(member.etaMins)} by {TRANSPORT_CONFIG[transportMode].label}
                    </div>
                    {onSelectCommunityUser && (
                      <button
                        type="button"
                        onClick={() => onSelectCommunityUser(member)}
                        className="mt-2 w-full py-1 px-2 rounded-lg text-[11px] font-bold text-white cursor-pointer"
                        style={{ background: '#1580D8' }}
                      >
                        Track This Artisan
                      </button>
                    )}
                  </div>
                </Popup>
              </Marker>
            ))}

          {/* Moving Artisan Marker (shows Car / Bike / Leg icon) */}
          <Marker position={[currentLat, currentLng]} icon={artisanVehicleIcon} zIndexOffset={1100}>
            <Popup>
              <div className="p-1 text-gray-900">
                <div className="font-bold text-xs">{artisanName}</div>
                <div className="text-[11px] text-primary-700">{artisanProfession}</div>
                <div className="text-[11px] text-gray-600 mt-0.5">
                  {TRANSPORT_CONFIG[transportMode].emoji} {TRANSPORT_CONFIG[transportMode].label} · ~{displayEtaText}
                </div>
              </div>
            </Popup>
          </Marker>

          {/* Client Live Moving Location Marker (no permanent location) */}
          <Marker position={[liveCustomerLat, liveCustomerLng]} icon={customerDestinationIcon} zIndexOffset={1200}>
            <Popup>
              <div className="p-1 text-gray-900">
                <div className="font-bold text-xs">Area Location</div>
                <div className="text-[11px] text-gray-700 font-medium">
                  Area: {customerAddress ? customerAddress.split(',').slice(-2).join(',').trim() : 'General Area'}
                </div>
                <div className="text-[11px] text-emerald-700 font-semibold mt-0.5">
                  {formatDistance(totalRoadDistanceKm)} • {formatEtaDuration(etaMins)} away
                </div>
                <div className="text-[10px] text-gray-500 mt-0.5">
                  Exact address hidden for privacy
                </div>
              </div>
            </Popup>
          </Marker>
        </MapContainer>

        {/* ── Top Map Controls Overlay (Satellite / Streets / Dark Toggle) ── */}
        <div className="absolute top-3 left-3 z-[1000] flex flex-wrap items-center gap-1.5 bg-black/80 backdrop-blur-md p-1.5 rounded-2xl border border-white/20 shadow-xl">
          <button
            type="button"
            onClick={() => setMapLayer('satellite')}
            className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5 cursor-pointer ${
              mapLayer === 'satellite'
                ? 'bg-emerald-600 text-white shadow-md'
                : 'text-gray-300 hover:text-white hover:bg-white/10'
            }`}
          >
            <span>Real Satellite</span>
          </button>
          <button
            type="button"
            onClick={() => setMapLayer('streets')}
            className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5 cursor-pointer ${
              mapLayer === 'streets'
                ? 'bg-primary-600 text-white shadow-md'
                : 'text-gray-300 hover:text-white hover:bg-white/10'
            }`}
          >
            <span>Streets</span>
          </button>
          <button
            type="button"
            onClick={() => setMapLayer('dark')}
            className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5 cursor-pointer ${
              mapLayer === 'dark'
                ? 'bg-primary-600 text-white shadow-md'
                : 'text-gray-300 hover:text-white hover:bg-white/10'
            }`}
          >
            <span>Dark Radar</span>
          </button>
        </div>

        {/* ── Map Tool Buttons (Show Both, Auto-Follow & Fullscreen) ── */}
        <div className="absolute top-3 right-3 z-[1000] flex items-center gap-2">
          <button
            type="button"
            onClick={() => {
              setIsFollowingVehicle(false)
              setFitTrigger((n) => n + 1)
            }}
            title="Show Both Client & Artisan on Map"
            className="px-2.5 py-2 rounded-xl bg-[#1580D8] hover:bg-[#0D5FA8] text-white text-[11px] font-bold border border-white/20 shadow-lg flex items-center gap-1 cursor-pointer"
          >
            <Users className="w-3.5 h-3.5" />
            <span className="hidden sm:inline">Show Both</span>
          </button>
          <button
            type="button"
            onClick={() => setIsFollowingVehicle(!isFollowingVehicle)}
            title={isFollowingVehicle ? 'Auto-following vehicle' : 'Click to lock camera on vehicle'}
            className={`p-2 rounded-xl backdrop-blur-md border transition-all cursor-pointer ${
              isFollowingVehicle
                ? 'bg-emerald-600 border-emerald-400 text-white shadow-lg'
                : 'bg-black/75 border-white/20 text-gray-300 hover:text-white'
            }`}
          >
            <Locate className="w-4 h-4" />
          </button>
          <button
            type="button"
            onClick={() => setIsFullscreen(!isFullscreen)}
            className="p-2 rounded-xl bg-black/75 backdrop-blur-md border border-white/20 text-gray-300 hover:text-white transition-all cursor-pointer"
            title="Toggle Fullscreen Map"
          >
            <Maximize2 className="w-4 h-4" />
          </button>
        </div>
      </div>

      {/* ── Community Around Client's Live Location ── */}
      {nearbyCommunity.length > 0 && (
        <div className="px-4 py-3 bg-dark-surface/90 border-t border-white/10">
          <div className="flex items-center justify-between gap-2 mb-2.5">
            <div className="flex items-center gap-2 text-xs font-bold text-white">
              <Users className="w-4 h-4 text-primary-400" />
              <span>Community Around Your Location ({nearbyCommunity.length})</span>
            </div>
            <button
              type="button"
              onClick={() => setShowCommunity((s) => !s)}
              className="text-[11px] font-semibold text-primary-300 hover:text-white cursor-pointer"
            >
              {showCommunity ? 'Hide Pins' : 'Show Pins'}
            </button>
          </div>
          <div className="flex gap-2.5 overflow-x-auto pb-1 no-scrollbar">
            {nearbyCommunity.slice(0, 8).map((member) => (
              <button
                key={member.id}
                type="button"
                onClick={() => onSelectCommunityUser?.(member)}
                className="flex-shrink-0 flex items-center gap-2.5 px-3 py-2 rounded-2xl bg-white/5 hover:bg-primary-700/25 border border-white/10 hover:border-primary-500/40 transition-all text-left cursor-pointer"
              >
                <img
                  src={member.avatar}
                  alt={member.name}
                  className="w-9 h-9 rounded-xl object-cover border border-primary-500/40 flex-shrink-0"
                />
                <div className="min-w-0">
                  <div className="text-xs font-bold text-white truncate max-w-[130px]">{member.name}</div>
                  <div className="text-[10px] text-primary-300 truncate max-w-[130px]">{member.profession}</div>
                  <div className="text-[10px] text-emerald-400 font-semibold mt-0.5">
                    {formatDistance(member.distanceKm)} · ~{formatEtaDuration(member.etaMins)} ({TRANSPORT_CONFIG[transportMode].label})
                  </div>
                </div>
              </button>
            ))}
          </div>
        </div>
      )}

      {/* ── Bottom Controls & Dispatch Communication Dock ── */}
      <div className="p-4 bg-dark-bg/95 border-t border-white/10 flex flex-wrap items-center justify-between gap-3">
        {/* Real Phone GPS streaming button */}
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={toggleLivePhoneGps}
            className={`px-3.5 py-2 rounded-xl text-xs font-bold flex items-center gap-1.5 transition-all border cursor-pointer ${
              isLivePhoneGpsActive
                ? 'bg-emerald-600/30 text-emerald-300 border-emerald-500 animate-pulse'
                : 'bg-white/5 hover:bg-white/10 text-gray-300 border-white/15'
            }`}
          >
            <Radio className="w-3.5 h-3.5" />
            <span>{isLivePhoneGpsActive ? 'Streaming Real Phone GPS' : 'Broadcast Live Phone GPS'}</span>
          </button>
        </div>

        {/* Live Calling Actions */}
        <div className="flex items-center gap-2 w-full sm:w-auto">
          {/* Live In-App Voice Call */}
          <button
            type="button"
            onClick={() => {
              const safeName = artisanName || 'Artisan'
              useChatStore.getState().startCall('audio', {
                id: bookingCode,
                name: safeName,
                avatar: artisanAvatar,
                role: artisanProfession,
                phone: artisanPhone,
              })
              toast.success(`Starting live voice call with ${safeName.split(' ')[0]}!`, { icon: '📞' })
            }}
            className="flex-1 sm:flex-initial px-4 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-all shadow-glow cursor-pointer"
            title="Live Voice Call"
          >
            <Phone className="w-3.5 h-3.5" />
            <span>Voice Call</span>
          </button>

          {/* Live In-App Video Call */}
          <button
            type="button"
            onClick={() => {
              const safeName = artisanName || 'Artisan'
              useChatStore.getState().startCall('video', {
                id: bookingCode,
                name: safeName,
                avatar: artisanAvatar,
                role: artisanProfession,
                phone: artisanPhone,
              })
              toast.success(`Starting live video inspection with ${safeName.split(' ')[0]}!`, { icon: '📹' })
            }}
            className="flex-1 sm:flex-initial px-4 py-2.5 rounded-xl bg-[#1580D8] hover:bg-[#0D5FA8] text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-all cursor-pointer"
            title="Live Video Inspection"
          >
            <Video className="w-3.5 h-3.5" />
            <span>Live Video</span>
          </button>

          {/* Live Chat */}
          <button
            type="button"
            onClick={() => {
              useChatStore.getState().openChat({
                id: bookingCode,
                name: artisanName,
                avatar: artisanAvatar,
                role: artisanProfession,
                phone: artisanPhone,
              })
              toast.success(`Chat opened with ${artisanName.split(' ')[0]}!`)
            }}
            className="flex-1 sm:flex-initial px-4 py-2.5 rounded-xl bg-white/10 hover:bg-white/15 text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-colors border border-white/10 cursor-pointer"
            title="Chat in app"
          >
            <MessageSquare className="w-3.5 h-3.5 text-primary-400" />
            <span>Chat</span>
          </button>
        </div>
      </div>
    </div>
  )
}
