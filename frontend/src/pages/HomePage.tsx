import { useState, useEffect, useRef } from 'react'
import { useNavigate } from 'react-router-dom'
import { motion, useScroll, useTransform, useReducedMotion } from 'framer-motion'
import ScrollReveal, { ScrollRevealItem } from '@/components/ui/ScrollReveal'
import AdBanner from '@/components/ui/AdBanner'
import {
  Search,
  MapPin,
  AlertTriangle,
  ChevronRight,
  Star,
  Users,
  Play,
  ShoppingBag,
  Zap,
  Map,
  CheckCircle,
  Clock,
  TrendingUp,
  Wrench,
  Bot,
  X,
  RefreshCw,
  Navigation,
  Radio,
} from 'lucide-react'
import {
  formatCurrency, formatDistance, calculateDistanceKm, normalizeWorker
} from '@/lib/utils'
import { cn } from '@/lib/utils'
import { useAppStore } from '@/stores/useAppStore'
import { servicesApi, feedApi, marketplaceApi } from '@/lib/api'
import toast from 'react-hot-toast'

const TRENDING_SEARCHES = ['Fix AC', 'Water Pump Machine', 'Inverter Tripping', 'Distribution Board', 'Generator Mechanic', 'Roof Leaking']

export default function HomePage() {
  const navigate = useNavigate()
  const prefersReduced = useReducedMotion()
  const heroRef = useRef<HTMLElement>(null)
  const dragAreaRef = useRef<HTMLDivElement>(null)
  const aiWasDraggedRef = useRef(false)
  const { scrollYProgress: heroScroll } = useScroll({
    target: heroRef,
    offset: ['start start', 'end start'],
  })
  const heroBgY = useTransform(heroScroll, [0, 1], ['0%', '18%'])
  const heroBgScale = useTransform(heroScroll, [0, 1], [1.02, 1.1])
  const { locationName, user, userLocation, hasLocationSet, isDeviceGps, setLocationPromptOpen } = useAppStore()
  const [searchQuery, setSearchQuery] = useState('')
  const [selectedProfession, setSelectedProfession] = useState<string | null>(null)
  const [sortByNearby, setSortByNearby] = useState(true)

  // Dynamic Backend State
  const [allProfessions, setAllProfessions] = useState<{ name: string; count: number }[]>([])
  const [workers, setWorkers] = useState<any[]>([])
  const [neighborhoodVideos, setNeighborhoodVideos] = useState<any[]>([])
  const [toolRentals, setToolRentals] = useState<any[]>([])
  const [isLoadingWorkers, setIsLoadingWorkers] = useState(false)

  // Fetch Videos and Tools once
  useEffect(() => {
    async function loadInitialData() {

      try {
        const feedRes = await feedApi.getVideos()
        if (feedRes && feedRes.length > 0) {
          setNeighborhoodVideos(
            feedRes.slice(0, 4).map((v: any) => ({
              id: String(v.id),
              title: v.title,
              thumbnail: v.thumbnail_url || 'https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=300&h=200&fit=crop',
              views: `${(v.views_count ? v.views_count / 1000 : 4.2).toFixed(1)}k`,
              creator: v.creator_handle || `@${(v.creator_name || 'Artisan').replace(/\s+/g, '')}`,
              duration: `${Math.floor((v.duration_seconds || 60) / 60)}:${String((v.duration_seconds || 60) % 60).padStart(2, '0')}`,
            }))
          )
        }
      } catch (err) {
        console.warn('Using fallback feed', err)
      }

      try {
        const marketRes = await marketplaceApi.getItems()
        if (marketRes && marketRes.length > 0) {
          setToolRentals(
            marketRes.slice(0, 5).map((m: any) => ({
              id: String(m.id),
              name: m.title,
              price: Number(m.price),
              per: 'item',
              condition: m.condition === 'brand_new' ? 'Brand New' : 'Available',
              icon: m.category?.toLowerCase().includes('drill') ? '🔨' : '⚙️',
            }))
          )
        }
      } catch (err) {
        console.warn('Using fallback tools', err)
      }
    }

    loadInitialData()
  }, [])

  // Fetch / Filter Workers based on search & custom profession
  useEffect(() => {
    let isCancelled = false
    async function fetchWorkers() {
      setIsLoadingWorkers(true)
      try {
        const params: any = {}
        if (searchQuery.trim()) params.search = searchQuery.trim()
        if (selectedProfession) params.profession = selectedProfession

        const res = await servicesApi.getWorkers(params)
        const workerList = Array.isArray(res) ? res : (res?.results || [])
        if (!isCancelled) {
          const normalized = workerList.map((w: any) => normalizeWorker(w))
          setWorkers(normalized)
          // Build dynamic profession list from unfiltered results so chips never vanish
          if (!searchQuery.trim() && !selectedProfession) {
            const counts: Record<string, number> = {}
            normalized.forEach((w: any) => {
              const p = (w.profession || '').trim()
              if (p) counts[p] = (counts[p] || 0) + 1
            })
            setAllProfessions(
              Object.entries(counts)
                .map(([name, count]) => ({ name, count }))
                .sort((a, b) => b.count - a.count)
            )
          }
        }
      } catch (err) {
        if (!isCancelled) {
          setWorkers([])
        }
      } finally {
        if (!isCancelled) setIsLoadingWorkers(false)
      }
    }

    const timer = setTimeout(() => {
      fetchWorkers()
    }, 250)

    return () => {
      isCancelled = true
      clearTimeout(timer)
    }
  }, [searchQuery, selectedProfession])

  const greeting = (() => {
    const h = new Date().getHours()
    if (h < 12) return 'Good morning'
    if (h < 17) return 'Good afternoon'
    return 'Good evening'
  })()

  const userName = user ? `, ${user.firstName}` : ''

  const activeWorkerCount = workers.filter((w) => w.isOnline).length || workers.length

  const displayWorkers = workers
    .filter((w) => {
      // Do not show an artisan their own card in the hireable list so they cannot book themselves
      if (user?.id && (String(w.userId) === String(user.id) || String(w.id) === String((user as any).workerProfileId))) {
        return false
      }
      return true
    })
    .map((w) => {
      const lat = w.latitude || w.location?.lat || 6.6018
      const lng = w.longitude || w.location?.lng || 3.3515
      const distanceKm = userLocation
        ? calculateDistanceKm(userLocation.lat, userLocation.lng, lat, lng)
        : (w.distanceKm ?? 1.5)
      return {
        ...w,
        calculatedDistance: distanceKm,
      }
    })
    .sort((a, b) => {
      if (sortByNearby) return a.calculatedDistance - b.calculatedDistance
      return Number(b.rating || 0) - Number(a.rating || 0)
    })

  return (
    <div className="min-h-dvh bg-light-bg dark:bg-dark-bg">
      {/* Emergency banner */}
      <div
        className="w-full py-2 px-3 sm:px-4 flex items-center justify-between text-xs"
        style={{ background: 'rgba(239,68,68,0.15)', borderBottom: '1px solid rgba(239,68,68,0.2)' }}
      >
        <div className="flex flex-wrap items-center gap-x-2.5 gap-y-1 max-w-[1400px] mx-auto w-full">
          <div className="flex items-center gap-2 min-w-0">
            <AlertTriangle className="w-3.5 h-3.5 text-red-400 flex-shrink-0" />
            <span className="text-red-300">
              <strong>Emergency Repairs Available 24/7</strong> — Electricians, Gas &amp; Plumbers on standby in {locationName.split(',')[0]}
            </span>
          </div>
          <div className="sm:ml-auto flex items-center gap-3 flex-shrink-0">
            <button
              onClick={() => navigate('/map')}
              className="text-primary-300 cursor-pointer hover:text-primary-200 font-semibold"
            >
              Instant Locate
            </button>
            <span className="text-green-400 font-semibold flex items-center gap-1">
              <span className="w-2 h-2 rounded-full bg-green-400 animate-pulse inline-block" />
              {activeWorkerCount} LIVE NOW
            </span>
          </div>
        </div>
      </div>

      <div className="max-w-[1400px] mx-auto px-3 sm:px-6">
        {/* ── Hero Section with Background Image & Subtle Parallax ── */}
        <section
          ref={heroRef}
          className="hero-banner relative rounded-2xl sm:rounded-3xl overflow-hidden mb-4 mt-4 mx-0 border border-primary-500/30 bg-[#12161F]"
          style={{ backgroundColor: '#12161F' }}
        >
          {/* Background image with parallax on scroll */}
          <motion.div
            className="absolute inset-0 z-0 will-change-transform"
            style={{
              backgroundImage: 'url(/hero-bg.jpg)',
              backgroundSize: 'cover',
              backgroundPosition: 'center 35%',
              filter: 'contrast(1.08) brightness(0.92)',
              y: prefersReduced ? 0 : heroBgY,
              scale: prefersReduced ? 1 : heroBgScale,
            }}
          />
          {/* Rich cinematic vignette overlay */}
          <div
            className="absolute inset-0 z-0"
            style={{
              background: 'linear-gradient(135deg, rgba(18, 22, 31,0.82) 0%, rgba(20,14,38,0.68) 45%, rgba(21, 128, 216,0.32) 100%)',
            }}
          />
          {/* Ambient bottom rim lighting */}
          <div
            className="absolute inset-0 z-0"
            style={{
              background: 'linear-gradient(to top, rgba(18, 22, 31,0.75) 0%, transparent 65%)',
            }}
          />

          {/* Content */}
          <div className="relative z-10 px-4 sm:px-8 pt-7 sm:pt-10 pb-6 sm:pb-8 text-white">
            <motion.div initial={{ opacity: 0, y: 20 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5 }}>
              <div className="flex flex-wrap items-center gap-2 mb-2.5">
                <span className="px-2.5 py-1 rounded-full text-[11px] sm:text-xs font-semibold bg-primary-600/60 text-primary-200 border border-primary-400/30 flex items-center gap-1.5">
                  <span className="w-1.5 h-1.5 rounded-full bg-green-400 animate-pulse flex-shrink-0" />
                  Global Hyperlocal Artisan Mesh · Active Worldwide
                </span>
                <span className="text-xs text-gray-300">
                  {greeting}{userName}
                </span>
              </div>

              <h1
                className="font-black tracking-tight text-white mb-3 max-w-2xl leading-tight"
                style={{ fontSize: 'clamp(1.75rem, 1.15rem + 2.6vw, 3rem)' }}
              >
                Vetted Repairs, <br />
                <span className="text-[#2196F3] font-black">
                  Secured by Escrow.
                </span>
              </h1>

              <p className="text-gray-300 text-sm sm:text-base mb-5 sm:mb-6 max-w-xl">
                Connect with verified local electricians, plumbers, and technicians within 3km. Funds held safely until you sign off.
              </p>

              {/* Search Bar */}
              <div className="max-w-2xl bg-dark-bg/80 backdrop-blur-md p-2 rounded-2xl border border-primary-500/40 shadow-purple-lg flex flex-col sm:flex-row sm:items-center gap-2">
                <div className="flex items-center gap-2 px-2.5 sm:px-3 py-1 sm:py-0 flex-1 min-w-0">
                  <Search className="w-5 h-5 text-primary-400 flex-shrink-0" />
                  <input
                    type="text"
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    placeholder="Search by trade (e.g. AC Gas, Inverter, Pipe Leak)..."
                    className="w-full min-w-0 bg-transparent text-sm text-white placeholder-gray-400 outline-none"
                  />
                  {searchQuery && (
                    <button onClick={() => setSearchQuery('')} className="text-gray-400 hover:text-white flex-shrink-0" aria-label="Clear search">
                      <X className="w-4 h-4" />
                    </button>
                  )}
                </div>

                <div className="h-6 w-[1px] bg-white/20 hidden sm:block" />

                <button
                  onClick={() => navigate('/map')}
                  className="hidden sm:flex items-center gap-1.5 px-3 py-2 text-xs font-medium text-gray-300 hover:text-white flex-shrink-0"
                >
                  <MapPin className="w-3.5 h-3.5 text-primary-400" />
                  <span>{locationName.split(',')[0]}</span>
                </button>

                <button
                  onClick={() => {
                    if (searchQuery.trim()) {
                      toast.success(`Found artisans for "${searchQuery}"`)
                    }
                  }}
                  className="w-full sm:w-auto px-5 py-2.5 rounded-xl text-sm font-bold text-white transition-all hover:brightness-110 active:scale-95 flex-shrink-0"
                  style={{ background: '#1580D8', boxShadow: '0 4px 16px rgba(21, 128, 216,0.4)' }}
                >
                  Find Pro
                </button>
              </div>

              {/* Trending searches */}
              <div className="flex items-center gap-2 mt-4 flex-wrap">
                <span className="text-xs text-gray-400">Popular:</span>
                {TRENDING_SEARCHES.map((t) => (
                  <button
                    key={t}
                    onClick={() => setSearchQuery(t)}
                    className="px-2.5 py-1 rounded-lg text-xs text-white hover:bg-white/25 transition-colors font-medium cursor-pointer"
                    style={{ background: 'rgba(255,255,255,0.15)', border: '1px solid rgba(255,255,255,0.25)', backdropFilter: 'blur(8px)' }}
                  >
                    {t}
                  </button>
                ))}
              </div>
            </motion.div>
          </div>
        </section>

        {/* Featured service card */}
        <section className="mb-8">
          <ScrollReveal stagger staggerInterval={0.1} className="grid grid-cols-1 md:grid-cols-3 gap-4">
            {/* AC Installation feature */}
            <ScrollRevealItem className="md:col-span-1">
              <div
                onClick={() => {
                  const target = workers.find((w) => w.profession.toLowerCase().includes('ac') || w.profession.toLowerCase().includes('hvac')) || (workers.length > 0 ? workers[0] : null)
                  if (target) navigate(`/workers/${target.id}`)
                  else navigate('/map')
                }}
                className="h-full glass-panel rounded-2xl p-4 flex items-center gap-3 cursor-pointer hover:border-primary-600/40 hover:-translate-y-0.5 transition-all duration-300"
              >
                <div className="w-12 h-12 rounded-xl bg-primary-500/20 flex items-center justify-center text-2xl flex-shrink-0">⚡</div>
                <div>
                  <div className="flex items-center gap-2 mb-0.5">
                    <span className="text-white text-sm font-semibold">Verified On-Demand Repairs</span>
                    <span className="lf-badge-purple text-[10px]">VERIFIED</span>
                  </div>
                  <div className="text-gray-400 text-xs">
                    Vetted Artisans On Standby · Full Escrow Workmanship Protection
                  </div>
                  <div className="flex items-center gap-3 mt-1.5">
                    <span className="text-green-400 text-xs font-semibold">● Active Network</span>
                    <button className="text-primary-400 text-xs font-medium">Explore Map →</button>
                  </div>
                </div>
              </div>
            </ScrollRevealItem>

            {/* Availability stats */}
            <ScrollRevealItem>
              <div className="h-full glass-panel rounded-2xl p-4 flex items-center justify-between hover:-translate-y-0.5 transition-all duration-300">
                <div>
                  <div className="flex items-center gap-2 mb-1">
                    <div className="w-2 h-2 rounded-full bg-green-400 animate-pulse" />
                    <span className="text-white text-sm font-semibold">Active Neighborhood Standby</span>
                  </div>
                  <div className="text-gray-400 text-xs">{activeWorkerCount} technicians within 5km</div>
                  <div className="text-primary-300 text-xs mt-1">Average response time: 8-15 mins</div>
                </div>
                <button
                  onClick={() => navigate('/map')}
                  className="px-3 py-1.5 rounded-xl text-xs text-white font-medium hover:bg-green-500/30 transition-colors"
                  style={{ background: 'rgba(34,197,94,0.2)', border: '1px solid rgba(34,197,94,0.3)' }}
                >
                  Radar Map →
                </button>
              </div>
            </ScrollRevealItem>

            {/* LocalFix Protection */}
            <ScrollRevealItem>
              <div className="h-full glass-panel rounded-2xl p-4 flex items-center gap-3 hover:-translate-y-0.5 transition-all duration-300">
                <div className="w-10 h-10 rounded-xl bg-primary-700/30 flex items-center justify-center flex-shrink-0">
                  <CheckCircle className="w-5 h-5 text-primary-400" />
                </div>
                <div>
                  <div className="flex items-center gap-2 mb-0.5">
                    <span className="text-white text-sm font-semibold">LocalFix Escrow Shield</span>
                    <span className="lf-badge-green text-[10px]">Secure</span>
                  </div>
                  <p className="text-gray-400 text-xs">Payments released to worker only after your cryptographic sign-off OTP.</p>
                </div>
              </div>
            </ScrollRevealItem>
          </ScrollReveal>
        </section>

        {/* Dynamic Professions Grid (Artisan-Entered Worldwide Trades) */}
        <section className="mb-10">
          <ScrollReveal variant="fade-up" className="flex flex-wrap items-center justify-between gap-2 mb-4">
            <div>
              <h2 className="text-white text-xl font-bold">Explore Professions Worldwide</h2>
              <p className="text-gray-400 text-xs mt-0.5">Every artisan enters their own craft — search any trade or pick an active profession below.</p>
            </div>
            <div className="flex items-center gap-3">
              {selectedProfession && (
                <button
                  onClick={() => setSelectedProfession(null)}
                  className="text-xs text-primary-300 hover:text-white flex items-center gap-1"
                >
                  Clear filter <X className="w-3 h-3" />
                </button>
              )}
              <button
                onClick={() => navigate('/register')}
                className="text-xs font-semibold text-primary-300 hover:text-white px-3 py-1.5 rounded-xl border border-primary-500/40 bg-primary-700/20 transition-colors cursor-pointer"
              >
                + Add Your Profession
              </button>
            </div>
          </ScrollReveal>
          {allProfessions.length > 0 ? (
            <div className="flex flex-wrap gap-2.5">
              {allProfessions.map((prof, i) => {
                const isSelected = selectedProfession === prof.name
                return (
                  <motion.button
                    key={prof.name}
                    initial={prefersReduced ? false : { opacity: 0, y: 16, scale: 0.96 }}
                    whileInView={{ opacity: 1, y: 0, scale: 1 }}
                    viewport={{ once: true, margin: '-40px' }}
                    transition={{ duration: 0.3, delay: Math.min(i * 0.03, 0.3), ease: [0.25, 0.1, 0.25, 1] }}
                    whileHover={prefersReduced ? undefined : { y: -2, scale: 1.02 }}
                    whileTap={prefersReduced ? undefined : { scale: 0.97 }}
                    onClick={() => setSelectedProfession(isSelected ? null : prof.name)}
                    className={cn(
                      'glass-panel rounded-2xl px-4 py-2.5 flex items-center gap-2 cursor-pointer transition-colors duration-200',
                      isSelected ? 'border-primary-500 shadow-glow-sm bg-primary-900/30' : ''
                    )}
                  >
                    <Wrench className="w-3.5 h-3.5 text-primary-400 flex-shrink-0" />
                    <span className="text-white text-xs font-semibold">{prof.name}</span>
                    <span className="text-gray-400 text-[10px] px-1.5 py-0.5 rounded-full bg-white/5">{prof.count}</span>
                  </motion.button>
                )
              })}
            </div>
          ) : (
            <div className="glass-panel rounded-2xl p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <p className="text-gray-400 text-xs">
                Use the search bar above to find any trade worldwide, or register as an artisan to list your own custom profession.
              </p>
              <button
                onClick={() => navigate('/register')}
                className="px-4 py-2 rounded-xl text-xs font-bold text-white bg-primary-700 hover:bg-primary-600 transition-colors flex-shrink-0 cursor-pointer"
              >
                Register Your Profession
              </button>
            </div>
          )}
        </section>

        {/* Verified Craftsmen */}
        <section className="mb-10">
          <ScrollReveal variant="fade-up" className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-4">
            <div>
              <div className="text-gray-400 text-xs uppercase tracking-wider mb-1 flex items-center gap-1.5">
                <Radio className="w-3.5 h-3.5 text-emerald-400 animate-pulse" />
                <span>{hasLocationSet ? `MATCHING PEOPLE NEAR YOUR DEVICE IN ${locationName.toUpperCase()}` : 'TOP RANKED ARTISANS'}</span>
              </div>
              <h2 className="text-white text-xl font-bold">
                {hasLocationSet ? `Verified Artisans Near Your Device (${locationName.split(',')[0]})` : `Verified Craftsmen in ${locationName.split(',')[0]}`}
              </h2>
            </div>
            <div className="flex items-center gap-2">
              <button
                onClick={() => setSortByNearby(!sortByNearby)}
                className={`text-xs px-3 py-1.5 rounded-xl border flex items-center gap-1.5 transition-all cursor-pointer ${
                  sortByNearby
                    ? 'bg-primary-700/40 text-primary-300 border-primary-500/50 shadow-glow-sm font-bold'
                    : 'bg-white/5 text-gray-400 border-white/10 hover:text-white'
                }`}
                title="Sort by proximity to your current device location"
              >
                <Navigation className="w-3.5 h-3.5 text-emerald-400" />
                <span>{sortByNearby ? 'Closest to Device' : 'Sort: Top Rated'}</span>
              </button>
              <button
                onClick={() => navigate('/map')}
                className="clay-btn-ghost text-xs px-3 py-1.5 flex items-center gap-1.5"
              >
                <Map className="w-3.5 h-3.5" /> Open Radar Map
              </button>
            </div>
          </ScrollReveal>

          {isLoadingWorkers ? (
            <div className="py-12 flex flex-col items-center justify-center text-gray-400 gap-2">
              <RefreshCw className="w-6 h-6 animate-spin text-primary-400" />
              <p className="text-xs">Locating nearest craftsmen...</p>
            </div>
          ) : displayWorkers.length === 0 ? (
            <div className="glass-panel rounded-2xl p-8 text-center">
              {searchQuery || selectedProfession ? (
                <>
                  <p className="text-gray-400 text-sm mb-3">
                    No artisans currently match "{searchQuery || selectedProfession}".
                  </p>
                  <button
                    onClick={() => {
                      setSearchQuery('')
                      setSelectedProfession(null)
                    }}
                    className="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-primary-700 hover:bg-primary-600 transition-colors cursor-pointer"
                  >
                    Reset All Filters
                  </button>
                </>
              ) : user?.role === 'worker' && workers.length > 0 ? (
                <>
                  <p className="text-white text-sm font-bold mb-1">Your Artisan profile is live for clients!</p>
                  <p className="text-gray-400 text-xs mb-4">
                    Your own card is hidden here so you don&apos;t accidentally book yourself. Other clients can see and hire you right now.
                  </p>
                  <button
                    onClick={() => navigate('/profile')}
                    className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold text-white cursor-pointer"
                    style={{ background: '#1580D8', color: '#FFFFFF' }}
                  >
                    Manage My Artisan Profile
                  </button>
                </>
              ) : (
                <>
                  <p className="text-white text-sm font-bold mb-1">No artisans registered yet</p>
                  <p className="text-gray-400 text-xs mb-4">
                    Your live database is connected and ready. Register an Artisan account to appear here and on the live map immediately.
                  </p>
                  <button
                    onClick={() => navigate('/register')}
                    className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold text-white cursor-pointer"
                    style={{ background: '#1580D8', color: '#FFFFFF' }}
                  >
                    + Register as First Artisan
                  </button>
                </>
              )}
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
              {displayWorkers.map((worker, i) => (
                <motion.div
                  key={worker.id}
                  initial={prefersReduced ? false : { opacity: 0, y: 18 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ duration: 0.35, delay: Math.min((i % 4) * 0.05, 0.2), ease: [0.25, 0.1, 0.25, 1] }}
                  whileHover={prefersReduced ? undefined : { y: -4 }}
                  className="lf-card group"
                >
                  {/* Worker header */}
                  <div
                    className="flex items-start gap-3 mb-3 cursor-pointer group/header"
                    onClick={() => navigate(`/workers/${worker.id}`)}
                    title="Click to view full verified profile"
                  >
                    <div className="relative flex-shrink-0">
                      <img
                        src={worker.avatar}
                        alt={worker.displayName}
                        className="w-14 h-14 rounded-2xl object-cover border border-primary-500/30 group-hover/header:border-primary-400 group-hover/header:scale-105 transition-all"
                      />
                      {worker.isOnline && (
                        <div className="absolute -bottom-0.5 -right-0.5 w-3.5 h-3.5 rounded-full bg-green-400 border-2 border-dark-bg" />
                      )}
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-1.5 mb-0.5">
                        <span className="text-white font-semibold text-sm truncate group-hover/header:text-primary-300 transition-colors">
                          {worker.displayName}
                        </span>
                        <CheckCircle className="w-3.5 h-3.5 text-primary-400 flex-shrink-0" />
                      </div>
                      <div className="flex items-center gap-1.5 mb-1 flex-wrap">
                        <span className="lf-badge-purple text-[10px] w-fit">{worker.verificationBadge}</span>
                        {(worker.is_sponsored || worker.isSponsored) && (
                          <span className="px-1.5 py-0.5 rounded text-[9px] font-bold uppercase bg-amber-500/20 text-amber-300 border border-amber-500/35">
                            Sponsored
                          </span>
                        )}
                      </div>
                      <p className="text-gray-400 text-xs line-clamp-1">{worker.profession}</p>
                    </div>
                  </div>

                  {/* Stats row */}
                  <div className="grid grid-cols-3 gap-2 mb-3">
                    {[
                      { label: 'Rating', value: Number(worker.rating || 4.9).toFixed(1) },
                      { label: 'Reviews', value: worker.reviewCount || 12 },
                      { label: 'Done', value: worker.completedJobs || 30 },
                    ].map((s) => (
                      <div
                        key={s.label}
                        className="text-center rounded-xl py-2"
                        style={{ background: 'rgba(21, 128, 216,0.12)' }}
                      >
                        <div className="text-white text-sm font-bold">{s.value}</div>
                        <div className="text-gray-500 text-[10px]">{s.label}</div>
                      </div>
                    ))}
                  </div>

                  {/* Price + live device distance */}
                  <div className="flex items-center justify-between mb-3">
                    <div className="text-primary-300 text-sm font-semibold">{worker.price}</div>
                    <div className="flex items-center gap-1 text-xs">
                      <Radio className="w-3 h-3 text-emerald-400 animate-pulse flex-shrink-0" />
                      <span className="text-emerald-400 font-bold">{formatDistance(worker.calculatedDistance)}</span>
                      <span className="text-[10px] text-gray-500">near you</span>
                    </div>
                  </div>

                  {/* Specialisms */}
                  <div className="flex flex-wrap gap-1 mb-4">
                    {(worker.specialisms || []).slice(0, 2).map((s: string) => (
                      <span key={s} className="lf-badge-purple text-[10px]">{s}</span>
                    ))}
                  </div>

                  {/* Action buttons */}
                  <div className="grid grid-cols-2 gap-2">
                    <button
                      onClick={() => navigate(`/workers/${worker.id}`)}
                      className="py-2 rounded-xl text-xs font-semibold text-primary-300 transition-all hover:bg-primary-700/20"
                      style={{ border: '1px solid rgba(21, 128, 216,0.3)' }}
                    >
                      View Profile
                    </button>
                    <button
                      onClick={() => navigate(`/book/${worker.id}`)}
                      className="py-2 rounded-xl text-xs font-semibold text-white transition-all hover:brightness-110 active:scale-95"
                      style={{ background: '#1580D8', boxShadow: '0 4px 12px rgba(21, 128, 216,0.3)' }}
                    >
                      Book Now
                    </button>
                  </div>
                </motion.div>
              ))}
            </div>
          )}
        </section>

        {/* Sponsored Ad / Artisan Boost Banner */}
        <section className="mb-8">
          <AdBanner slot="home-mid" />
        </section>

        {/* Bottom 3-column section */}
        <section className="mb-10 grid grid-cols-1 lg:grid-cols-3 gap-6">
          {/* Neighborhood Fix Feeds */}
          <div className="lg:col-span-2">
            <ScrollReveal variant="fade-up" className="flex items-center justify-between mb-4">
              <h2 className="text-white text-lg font-bold">Neighborhood Fix Feeds</h2>
              <button onClick={() => navigate('/feed')} className="flex items-center gap-1 text-primary-400 text-sm hover:underline">
                Watch All Feeds <ChevronRight className="w-4 h-4" />
              </button>
            </ScrollReveal>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              {neighborhoodVideos.length === 0 ? (
                <ScrollReveal variant="scale-up" className="col-span-full p-8 glass-panel rounded-2xl text-center text-gray-400">
                  <p className="text-sm font-semibold text-white mb-1">No community videos uploaded yet</p>
                  <p className="text-xs text-gray-400 mb-4">Be the first artisan or resident to share an on-site fix or DIY clip.</p>
                  <button onClick={() => navigate('/feed')} className="px-4 py-2 rounded-xl bg-[#2196F3] hover:bg-[#1580D8] text-white text-xs font-bold transition-all shadow-md cursor-pointer">
                    + Share First Video
                  </button>
                </ScrollReveal>
              ) : (
                neighborhoodVideos.map((v, i) => (
                  <motion.div
                    key={v.id}
                    initial={prefersReduced ? false : { opacity: 0, y: 24 }}
                    whileInView={{ opacity: 1, y: 0 }}
                    viewport={{ once: true, margin: '-50px' }}
                    transition={{ duration: 0.45, delay: i * 0.08, ease: [0.25, 0.1, 0.25, 1] }}
                    whileHover={prefersReduced ? undefined : { y: -4 }}
                    className="lf-card cursor-pointer group"
                    onClick={() => navigate('/feed')}
                  >
                    <div className="relative rounded-xl overflow-hidden mb-3">
                      <img
                        src={v.thumbnail}
                        alt={v.title}
                        className="w-full h-40 object-cover group-hover:scale-105 transition-transform duration-300"
                      />
                      <div className="absolute inset-0 bg-black/30 flex items-center justify-center opacity-0 group-hover:opacity-100 transition-opacity">
                        <div className="w-10 h-10 rounded-full bg-white/20 backdrop-blur-sm flex items-center justify-center">
                          <Play className="w-5 h-5 text-white fill-white" />
                        </div>
                      </div>
                      <div
                        className="absolute bottom-2 right-2 px-1.5 py-0.5 rounded-md text-[10px] text-white font-medium"
                        style={{ background: 'rgba(0,0,0,0.7)' }}
                      >
                        {v.duration}
                      </div>
                    </div>
                    <p className="text-white text-xs font-medium line-clamp-2 mb-1">{v.title}</p>
                    <div className="flex items-center justify-between">
                      <span className="text-primary-400 text-[10px]">{v.creator}</span>
                      <span className="text-gray-500 text-[10px]">{v.views} views</span>
                    </div>
                  </motion.div>
                ))
              )}
            </div>
          </div>

          {/* AI Copilot + Live Radar */}
          <ScrollReveal variant="slide-left" stagger staggerInterval={0.12} className="flex flex-col gap-4">
            {/* AI Copilot */}
            <ScrollRevealItem variant="slide-left">
              <div className="glass-panel rounded-2xl p-5 border border-primary-500/20">
                <div className="flex items-center gap-2 mb-3">
                  <img src="/logo.jpg" alt="LocalFix AI" className="w-5 h-5 rounded-md object-cover border border-primary-500/40" />
                  <span className="text-white font-semibold text-sm">LocalFix AI Copilot</span>
                </div>
                <p className="text-gray-400 text-xs mb-4">
                  Describe strange noises, leaks, or tripping breakers. Our AI assistant identifies the repair diagnosis and quotes immediate market rates.
                </p>
                <div className="space-y-2 mb-4">
                  {['"Why is my prepaid meter tripping when AC turns on?"', '"Inverter alarm beeping 4 times consecutively"'].map((q) => (
                    <button
                      key={q}
                      onClick={() => navigate('/assistant')}
                      className="w-full text-left px-3 py-2 rounded-xl text-xs text-primary-300 hover:bg-primary-700/20 transition-colors"
                      style={{ background: 'rgba(21, 128, 216,0.1)', border: '1px solid rgba(21, 128, 216,0.2)' }}
                    >
                      {q}
                    </button>
                  ))}
                </div>
                <button
                  onClick={() => navigate('/assistant')}
                  className="w-full py-2.5 rounded-xl text-sm font-semibold text-white text-center transition-all hover:brightness-110 active:scale-95"
                  style={{ background: '#1580D8', boxShadow: '0 4px 16px rgba(21, 128, 216,0.35)' }}
                >
                  Diagnose with AI →
                </button>
              </div>
            </ScrollRevealItem>

            {/* Live Radar Map preview */}
            <ScrollRevealItem variant="slide-left">
              <div className="glass-panel rounded-2xl p-4">
                <div className="flex items-center justify-between mb-3">
                  <div className="flex items-center gap-2">
                    <div className="w-2 h-2 rounded-full bg-green-400 animate-pulse" />
                    <span className="text-white font-semibold text-sm">{locationName.split(',')[0]} Live Radar</span>
                  </div>
                  <span className="text-green-400 text-xs font-semibold">● ACTIVE</span>
                </div>
                {/* Mini map preview */}
                <div
                  className="h-36 rounded-xl mb-3 relative overflow-hidden border border-primary-500/30 group cursor-pointer shadow-lg"
                  onClick={() => navigate('/map')}
                >
                  <iframe
                    src="https://maps.google.com/maps?q=world&z=2&output=embed"
                    width="100%"
                    height="100%"
                    style={{ border: 0 }}
                    loading="lazy"
                    referrerPolicy="strict-origin-when-cross-origin"
                    className="w-full h-full pointer-events-none"
                    title="Global Map Preview"
                  />
                  <div className="absolute inset-0 bg-black/25 group-hover:bg-transparent transition-colors flex items-center justify-center">
                    <div className="text-white text-xs font-bold bg-primary-700/95 backdrop-blur-md px-3.5 py-1.5 rounded-full shadow-lg flex items-center gap-1.5 border border-white/20">
                      <Map className="w-3.5 h-3.5 text-primary-200" /> Tap to Explore Global Artisan Map
                    </div>
                  </div>
                </div>
                <div className="grid grid-cols-3 gap-2 text-center text-xs">
                  {[
                    { label: 'Verified Artisans', value: `${workers.length}` },
                    { label: 'Avg. Response', value: '11 min' },
                    { label: 'Escrow Success', value: '99.4%' },
                  ].map((s) => (
                    <div key={s.label}>
                      <div className="text-white font-semibold text-sm">{s.value}</div>
                      <div className="text-gray-500 text-[10px]">{s.label}</div>
                    </div>
                  ))}
                </div>
              </div>
            </ScrollRevealItem>
          </ScrollReveal>
        </section>

        {/* P2P Tool Rentals */}
        <section className="mb-10">
          <ScrollReveal variant="fade-up">
            <div className="flex flex-wrap items-center justify-between gap-2 mb-4">
              <h2 className="text-white text-lg font-bold">P2P Tool Rentals &amp; Surplus Hardware</h2>
              <button onClick={() => navigate('/marketplace')} className="flex items-center gap-1 text-primary-400 text-sm hover:underline">
                Explore Marketplace <ChevronRight className="w-4 h-4" />
              </button>
            </div>
            <p className="text-gray-400 text-xs mb-4">Rent heavy diagnostic tools or buy unused renovation materials from vetted neighbors.</p>
          </ScrollReveal>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {(toolRentals.length > 0 ? toolRentals : [
              { id: 't1', name: 'Bosch 800W Hammer Drill Set', price: 4500, per: 'day', condition: 'Available', icon: '🔨' },
              { id: 't2', name: '2.8m Telescopic Ladder', price: 2200, per: 'day', condition: 'Rent', icon: '🪜' },
              { id: 't3', name: 'Kärcher HD High-Pressure Washer', price: 6800, per: 'day', condition: 'Rent Tool', icon: '💦' },
            ]).map((tool, i) => (
              <motion.div
                key={tool.id}
                initial={prefersReduced ? false : { opacity: 0, y: 24 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: '-40px' }}
                transition={{ duration: 0.4, delay: i * 0.08, ease: [0.25, 0.1, 0.25, 1] }}
                whileHover={prefersReduced ? undefined : { y: -4, scale: 1.01 }}
                onClick={() => navigate('/marketplace')}
                className="lf-card cursor-pointer"
              >
                <div className="text-3xl mb-2">{tool.icon}</div>
                <p className="text-white text-xs font-semibold mb-1 line-clamp-2">{tool.name}</p>
                <div className="flex items-center justify-between mt-2">
                  <div>
                    <div className="text-primary-300 font-bold text-sm">{formatCurrency(tool.price)}</div>
                    <div className="text-gray-500 text-[10px]">per {tool.per}</div>
                  </div>
                  <button
                    className="px-3 py-1.5 rounded-xl text-[11px] font-semibold text-white"
                    style={{ background: 'rgba(21, 128, 216,0.4)', border: '1px solid rgba(56, 189, 248,0.3)' }}
                  >
                    {tool.condition}
                  </button>
                </div>
              </motion.div>
            ))}
          </div>
        </section>

        {/* Trust Standard Banner */}
        <section className="mb-8">
          <ScrollReveal variant="scale-up">
            <div className="glass-panel rounded-2xl p-6 flex flex-col sm:flex-row items-center gap-6 border border-primary-500/20">
              <div className="w-12 h-12 rounded-2xl bg-primary-700/30 flex items-center justify-center flex-shrink-0">
                <CheckCircle className="w-6 h-6 text-primary-400" />
              </div>
              <div className="flex-1">
                <div className="flex items-center gap-2 mb-1">
                  <span className="text-white font-bold">LocalFix Trade Trust Standard</span>
                  <span className="lf-badge-purple text-[10px]">PRO</span>
                </div>
                <p className="text-gray-400 text-xs">
                  Every craftsman undergoes biometric ID verification, peer trade screening, and escrow vault audit before serving residents.
                </p>
              </div>
              <div className="flex gap-3">
                <button onClick={() => navigate('/auth')} className="clay-btn-secondary text-xs px-4 py-2">
                  Verify Credentials
                </button>
                <button onClick={() => navigate('/auth')} className="clay-btn-primary text-xs px-4 py-2">
                  Join as Vetted Artisan
                </button>
              </div>
            </div>
          </ScrollReveal>
        </section>
      </div>

      {/* Viewport drag bounds for movable LocalFix AI button */}
      <div
        ref={dragAreaRef}
        aria-hidden="true"
        className="fixed inset-3 bottom-20 sm:bottom-6 pointer-events-none z-50"
      />

      {/* Movable Floating LocalFix AI Icon Button (drag anywhere on Services page, tap to open AI) */}
      <motion.button
        type="button"
        drag
        dragConstraints={dragAreaRef}
        dragElastic={0.08}
        dragMomentum={false}
        onDragStart={() => {
          aiWasDraggedRef.current = true
        }}
        onDragEnd={() => {
          setTimeout(() => {
            aiWasDraggedRef.current = false
          }, 120)
        }}
        onClick={() => {
          if (aiWasDraggedRef.current) return
          navigate('/assistant')
        }}
        aria-label="Open LocalFix AI Copilot (drag to move)"
        title="Ask LocalFix AI (drag to move)"
        initial={prefersReduced ? false : { opacity: 0, scale: 0.8, y: 16 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        transition={{ delay: 0.35, duration: 0.35 }}
        whileHover={prefersReduced ? undefined : { scale: 1.06 }}
        whileDrag={{ scale: 1.08, cursor: 'grabbing' }}
        className="on-brand fixed bottom-20 sm:bottom-6 right-4 sm:right-6 z-50 flex items-center gap-2.5 pl-3 pr-4 py-2.5 rounded-full text-white font-bold text-xs shadow-2xl cursor-grab active:cursor-grabbing touch-none select-none border border-primary-300/40"
        style={{
          background: '#1580D8',
          color: '#FFFFFF',
          boxShadow: '0 10px 28px rgba(21, 128, 216, 0.5)',
        }}
      >
        <span className="relative w-8 h-8 rounded-full overflow-hidden border border-white/30 bg-white/15 flex items-center justify-center flex-shrink-0">
          <img src="/logo.jpg" alt="LocalFix AI" className="w-full h-full object-cover" />
          <span className="absolute -top-0.5 -right-0.5 w-2.5 h-2.5 rounded-full bg-emerald-400 border-2 border-[#1580D8]" />
        </span>
        <span className="hidden sm:inline text-white font-bold">LocalFix AI</span>
      </motion.button>
    </div>
  )
}
