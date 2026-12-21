import { useState, useEffect } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import {
  Search,
  MapPin,
  ChevronRight,
  Star,
  Map,
  CheckCircle,
  Wrench,
  X,
  RefreshCw,
  Navigation,
  ShieldCheck,
  Store,
  Tv,
  Sparkles,
  ZoomIn,
} from 'lucide-react'
import { formatDistance, calculateDistanceKm, normalizeWorker, formatTimeAgo } from '@/lib/utils'
import { useAppStore } from '@/stores/useAppStore'
import { servicesApi } from '@/lib/api'
import ImageLightbox from '@/components/ui/ImageLightbox'
import toast from 'react-hot-toast'

const TRENDING_SEARCHES = ['Fix AC', 'Plumber', 'Electrician', 'Inverter', 'Generator']

export default function HomePage() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const {
    theme,
    locationName,
    user,
    isAuthenticated,
    userLocation,
    openAIPopup,
  } = useAppStore()
  const isDark = theme === 'dark'

  const [searchQuery, setSearchQuery] = useState(searchParams.get('q') || '')
  const [selectedProfession, setSelectedProfession] = useState<string | null>(null)
  const [sortByNearby, setSortByNearby] = useState(false)
  const [allProfessions, setAllProfessions] = useState<{ name: string; count: number }[]>([])
  const [workers, setWorkers] = useState<any[]>([])
  const [isLoadingWorkers, setIsLoadingWorkers] = useState(false)
  const [lightboxImage, setLightboxImage] = useState<{ src: string; title: string; subtitle?: string } | null>(null)

  useEffect(() => {
    const q = searchParams.get('q')
    if (q !== null) setSearchQuery(q)
  }, [searchParams])

  // Fetch / Filter Workers (only when user is logged in)
  useEffect(() => {
    if (!isAuthenticated) {
      setWorkers([])
      setAllProfessions([])
      setIsLoadingWorkers(false)
      return
    }

    let isCancelled = false
    async function fetchWorkers() {
      setIsLoadingWorkers(true)
      try {
        const params: any = {}
        if (searchQuery.trim()) params.search = searchQuery.trim()
        if (selectedProfession) params.profession = selectedProfession

        const res = await servicesApi.getWorkers(params)
        const workerList = Array.isArray(res) ? res : res?.results || []
        if (!isCancelled) {
          const normalized = workerList.map((w: any) => normalizeWorker(w))
          setWorkers(normalized)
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
      } catch {
        if (!isCancelled) setWorkers([])
      } finally {
        if (!isCancelled) setIsLoadingWorkers(false)
      }
    }

    const timer = setTimeout(fetchWorkers, 250)
    return () => {
      isCancelled = true
      clearTimeout(timer)
    }
  }, [isAuthenticated, searchQuery, selectedProfession])

  const activeWorkerCount = workers.filter((w) => w.isOnline).length

  const displayWorkers = workers
    .map((w) => {
      const lat = w.latitude || w.location?.lat || 6.6018
      const lng = w.longitude || w.location?.lng || 3.3515
      const distanceKm = userLocation
        ? calculateDistanceKm(userLocation.lat, userLocation.lng, lat, lng)
        : w.distanceKm ?? 1.5
      const isOwnListing = Boolean(
        user?.id &&
          (String(w.userId) === String(user.id) ||
            String(w.id) === String((user as any).worker_profile_id || (user as any).workerProfileId))
      )
      return {
        ...w,
        calculatedDistance: distanceKm,
        isOwnListing,
      }
    })
    .sort((a, b) => {
      if (sortByNearby) return a.calculatedDistance - b.calculatedDistance
      const ratingDiff = Number(b.rating || 0) - Number(a.rating || 0)
      if (ratingDiff !== 0) return ratingDiff
      return Number(b.reviewCount || 0) - Number(a.reviewCount || 0)
    })

  const isFiltering = Boolean(searchQuery.trim() || selectedProfession)
  const visibleWorkers = isFiltering ? displayWorkers : displayWorkers.slice(0, 8)

  const cityLabel = locationName.split(',')[0] || 'Your Area'

  return (
    <div
      className={`min-h-dvh pb-24 md:pb-16 overflow-x-hidden transition-colors ${
        isDark ? 'bg-[#12161F] text-white' : 'bg-[#F8FAFC] text-slate-900'
      }`}
    >
      {/* ── 1. Responsive Full-Width Landing Hero Banner ── */}
      <section className="relative w-full bg-[#0D1522] overflow-hidden">
        <div className="relative max-w-[1440px] mx-auto">
          {/* High-resolution crisp hero image (2048x1152 HD) */}
          <img
            src="/hero-bg.jpg?v=2"
            alt="LocalFix — Skilled hands and trusted repairs worldwide"
            decoding="sync"
            fetchPriority="high"
            className="w-full aspect-[16/9] md:aspect-auto md:h-[460px] lg:h-[540px] object-cover object-right block contrast-[1.03] saturate-[1.04]"
          />

          {/* Mobile (< md): clean stacked headline band below image so text never overlaps artisans */}
          <div className="on-brand md:hidden px-4 py-5 bg-[#0D1522] text-white space-y-2">
            <h1 className="text-2xl font-black tracking-tight leading-[1.1] uppercase text-white">
              Skilled hands.{' '}
              <span className="text-[#F58220]">Trusted repairs.</span>{' '}
              Wherever you are in the world.
            </h1>
            <p className="text-xs sm:text-sm text-slate-200 leading-relaxed">
              LocalFix connects reliable local artisans with homes and businesses across every country.
            </p>
          </div>

          {/* Tablet & Desktop (md+): left-aligned landing text over the clean dark left canvas */}
          <div className="on-brand hidden md:flex absolute inset-0 items-center">
            <div className="w-full max-w-6xl mx-auto px-8 lg:px-10">
              <div className="max-w-[46%] lg:max-w-[44%] space-y-4 text-white">
                <h1
                  className="font-black tracking-tight leading-[1.08] uppercase text-white"
                  style={{ fontSize: 'clamp(1.85rem, 1rem + 2vw, 3rem)' }}
                >
                  Skilled hands.{' '}
                  <span className="text-[#F58220] block">Trusted repairs.</span>
                  <span className="block">Wherever you are in the world.</span>
                </h1>
                <p
                  className="text-slate-200 leading-relaxed font-medium"
                  style={{ fontSize: 'clamp(0.9rem, 0.7rem + 0.45vw, 1.08rem)' }}
                >
                  LocalFix connects reliable local artisans with homes and businesses across every country.
                </p>
              </div>
            </div>
          </div>
        </div>
      </section>

      <div className="max-w-6xl mx-auto px-3 sm:px-6 pt-5 sm:pt-6 space-y-8 sm:space-y-10">
        {/* ── Compact Search & Quick Actions Strip ── */}
        <section
          className={`rounded-2xl p-4 sm:p-5 border space-y-3.5 transition-colors ${
            isDark
              ? 'bg-[#1B212E] border-[#2D3648]'
              : 'bg-white border-slate-200 shadow-sm'
          }`}
        >
          <div
            className={`p-1.5 rounded-xl border flex flex-col sm:flex-row sm:items-center gap-2 ${
              isDark
                ? 'bg-[#12161F] border-[#2D3648]'
                : 'bg-slate-50 border-slate-200'
            }`}
          >
            <div className="flex items-center gap-2.5 px-3 py-1.5 flex-1 min-w-0">
              <Search className="w-4 h-4 text-[#1580D8] flex-shrink-0" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search a trade (e.g. AC repair, plumber, inverter, electrician)..."
                className={`w-full min-w-0 bg-transparent text-sm outline-none ${
                  isDark
                    ? 'text-white placeholder-slate-400'
                    : 'text-slate-900 placeholder-slate-400'
                }`}
              />
              {searchQuery && (
                <button
                  type="button"
                  onClick={() => setSearchQuery('')}
                  aria-label="Clear search"
                  className={`cursor-pointer ${isDark ? 'text-slate-400 hover:text-white' : 'text-slate-400 hover:text-slate-700'}`}
                >
                  <X className="w-4 h-4" />
                </button>
              )}
            </div>

            <button
              type="button"
              onClick={() => navigate('/map')}
              className={`hidden sm:flex items-center gap-1.5 px-3 py-2 text-xs font-semibold rounded-lg transition-colors cursor-pointer flex-shrink-0 ${
                isDark
                  ? 'text-slate-300 hover:bg-[#242B3A]'
                  : 'text-slate-700 hover:bg-slate-200/70'
              }`}
            >
              <MapPin className="w-3.5 h-3.5 text-[#1580D8]" />
              <span>{cityLabel}</span>
            </button>

            <button
              type="button"
              onClick={() => {
                if (searchQuery.trim()) {
                  toast.success(`Showing artisans for "${searchQuery}"`)
                }
              }}
              className="on-brand w-full sm:w-auto px-5 py-2.5 rounded-lg text-sm font-bold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer flex-shrink-0"
            >
              Find Pro
            </button>
          </div>

          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2.5">
            <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-0.5 sm:flex-wrap sm:overflow-visible">
              <span className={`text-xs font-medium flex-shrink-0 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                Popular:
              </span>
              {TRENDING_SEARCHES.map((term) => (
                <button
                  key={term}
                  type="button"
                  onClick={() => setSearchQuery(term)}
                  className={`flex-shrink-0 px-3 py-1 rounded-full text-xs font-medium border transition-colors cursor-pointer whitespace-nowrap ${
                    isDark
                      ? 'bg-[#242B3A] border-[#2D3648] text-slate-200 hover:border-[#1580D8]'
                      : 'bg-slate-100 border-slate-200 text-slate-700 hover:border-[#1580D8] hover:bg-blue-50'
                  }`}
                >
                  {term}
                </button>
              ))}
              <button
                type="button"
                onClick={() => openAIPopup()}
                className="flex-shrink-0 inline-flex items-center gap-1 px-3 py-1 rounded-full text-xs font-semibold bg-[#1580D8]/12 text-[#1580D8] hover:bg-[#1580D8]/20 transition-colors cursor-pointer whitespace-nowrap"
              >
                <Sparkles className="w-3 h-3" />
                Ask AI Copilot
              </button>
            </div>

            <div className="flex items-center gap-3 text-xs font-semibold">
              <span className="inline-flex items-center gap-1.5 text-emerald-600 dark:text-emerald-400">
                <span className="w-2 h-2 rounded-full bg-emerald-500" />
                {activeWorkerCount} Ready Now
              </span>
              <span className={`inline-flex items-center gap-1 ${isDark ? 'text-slate-300' : 'text-slate-600'}`}>
                <ShieldCheck className="w-3.5 h-3.5 text-[#1580D8]" />
                Escrow Protected
              </span>
            </div>
          </div>
        </section>

        {/* ── 2. Active Trades Filter Strip ── */}
        {allProfessions.length > 0 && (
          <section className="space-y-3">
            <div className="flex items-center justify-between gap-2">
              <h2 className={`text-sm font-bold uppercase tracking-wider ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                Browse by Trade
              </h2>
              {selectedProfession && (
                <button
                  type="button"
                  onClick={() => setSelectedProfession(null)}
                  className="text-xs font-semibold text-[#1580D8] hover:underline flex items-center gap-1 cursor-pointer"
                >
                  Clear filter <X className="w-3 h-3" />
                </button>
              )}
            </div>
            <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
              {allProfessions.map((prof) => {
                const isSelected = selectedProfession === prof.name
                return (
                  <button
                    key={prof.name}
                    type="button"
                    onClick={() => setSelectedProfession(isSelected ? null : prof.name)}
                    className={`flex-shrink-0 inline-flex items-center gap-2 px-3.5 py-2 rounded-xl text-xs font-semibold border transition-colors cursor-pointer ${
                      isSelected
                        ? 'on-brand bg-[#1580D8] border-[#1580D8] text-white'
                        : isDark
                        ? 'bg-[#1B212E] border-[#2D3648] text-slate-200 hover:border-[#1580D8]'
                        : 'bg-white border-slate-200 text-slate-700 hover:border-[#1580D8]'
                    }`}
                  >
                    <Wrench className={`w-3.5 h-3.5 ${isSelected ? 'text-white' : 'text-[#1580D8]'}`} />
                    <span>{prof.name}</span>
                    <span
                      className={`text-[10px] px-1.5 py-0.5 rounded-full ${
                        isSelected
                          ? 'bg-white/20 text-white'
                          : isDark
                          ? 'bg-[#242B3A] text-slate-400'
                          : 'bg-slate-100 text-slate-500'
                      }`}
                    >
                      {prof.count}
                    </span>
                  </button>
                )
              })}
            </div>
          </section>
        )}

        {/* ── 3. Verified Artisans Near You ── */}
        <section className="space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div>
              <h2 className={`text-xl font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>
                {isFiltering
                  ? `Matching Artisans (${displayWorkers.length})`
                  : sortByNearby
                  ? `Closest Verified Artisans Near ${cityLabel}`
                  : 'Top-Rated Verified Artisans'}
              </h2>
              <p className={`text-xs mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                {isFiltering
                  ? 'Showing all matching verified professionals.'
                  : 'Showing the top 8 highest-rated artisans — use the search bar above to find any other repair.'}
              </p>
            </div>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => setSortByNearby(!sortByNearby)}
                className={`text-xs px-3 py-2 rounded-xl border font-semibold flex items-center gap-1.5 transition-colors cursor-pointer ${
                  isDark
                    ? 'bg-[#1B212E] border-[#2D3648] text-slate-200 hover:border-[#1580D8]'
                    : 'bg-white border-slate-200 text-slate-700 hover:border-[#1580D8]'
                }`}
              >
                <Navigation className="w-3.5 h-3.5 text-[#1580D8]" />
                <span>{sortByNearby ? 'Closest First' : 'Top Rated'}</span>
              </button>
              <button
                type="button"
                onClick={() => navigate('/map')}
                className={`text-xs px-3 py-2 rounded-xl border font-semibold flex items-center gap-1.5 transition-colors cursor-pointer ${
                  isDark
                    ? 'bg-[#1B212E] border-[#2D3648] text-slate-200 hover:border-[#1580D8]'
                    : 'bg-white border-slate-200 text-slate-700 hover:border-[#1580D8]'
                }`}
              >
                <Map className="w-3.5 h-3.5 text-[#1580D8]" />
                <span>Map</span>
              </button>
            </div>
          </div>

          {!isAuthenticated ? (
            <div
              className={`rounded-2xl p-8 sm:p-10 text-center border space-y-4 ${
                isDark ? 'bg-[#1B212E] border-[#2D3648]' : 'bg-white border-slate-200 shadow-xs'
              }`}
            >
              <div className="w-12 h-12 rounded-2xl bg-[#1580D8]/15 text-[#1580D8] flex items-center justify-center mx-auto">
                <ShieldCheck className="w-6 h-6" />
              </div>
              <div className="space-y-1 max-w-md mx-auto">
                <h3 className={`text-base sm:text-lg font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>
                  Sign in to view verified artisans
                </h3>
                <p className={`text-xs sm:text-sm ${isDark ? 'text-slate-400' : 'text-slate-600'}`}>
                  Log in or create a free LocalFix account to browse verified artisans, view full profiles, chat directly, and book with Escrow protection.
                </p>
              </div>
              <div className="flex flex-wrap items-center justify-center gap-3 pt-1">
                <button
                  type="button"
                  onClick={() => navigate('/login')}
                  className="on-brand px-6 py-2.5 rounded-xl text-xs sm:text-sm font-bold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer"
                >
                  Sign In
                </button>
                <button
                  type="button"
                  onClick={() => navigate('/register')}
                  className={`px-6 py-2.5 rounded-xl text-xs sm:text-sm font-bold border transition-colors cursor-pointer ${
                    isDark
                      ? 'border-[#2D3648] text-slate-200 hover:border-[#1580D8]'
                      : 'border-slate-300 text-slate-700 hover:border-[#1580D8]'
                  }`}
                >
                  Create Account
                </button>
              </div>
            </div>
          ) : isLoadingWorkers ? (
            <div className={`py-14 flex flex-col items-center justify-center gap-2 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
              <RefreshCw className="w-5 h-5 animate-spin text-[#1580D8]" />
              <p className="text-xs">Finding nearby verified artisans...</p>
            </div>
          ) : displayWorkers.length === 0 ? (
            <div
              className={`rounded-2xl p-8 text-center border ${
                isDark ? 'bg-[#1B212E] border-[#2D3648]' : 'bg-white border-slate-200'
              }`}
            >
              {searchQuery || selectedProfession ? (
                <>
                  <p className={`text-sm mb-3 ${isDark ? 'text-slate-300' : 'text-slate-600'}`}>
                    No artisans matched &ldquo;{searchQuery || selectedProfession}&rdquo;.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery('')
                      setSelectedProfession(null)
                    }}
                    className="on-brand px-4 py-2 rounded-xl text-xs font-bold bg-[#1580D8] text-white cursor-pointer"
                  >
                    Reset Filters
                  </button>
                </>
              ) : user?.role === 'worker' && workers.length > 0 ? (
                <>
                  <p className={`text-sm font-bold mb-1 ${isDark ? 'text-white' : 'text-slate-900'}`}>
                    Your artisan profile is live for clients
                  </p>
                  <p className={`text-xs mb-4 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                    Your own listing is hidden here so you don&apos;t accidentally book yourself.
                  </p>
                  <button
                    type="button"
                    onClick={() => navigate('/profile')}
                    className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold bg-[#1580D8] text-white cursor-pointer"
                  >
                    Manage My Profile
                  </button>
                </>
              ) : (
                <>
                  <p className={`text-sm font-bold mb-1 ${isDark ? 'text-white' : 'text-slate-900'}`}>
                    No artisans listed yet
                  </p>
                  <p className={`text-xs mb-4 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                    Register as a verified artisan to appear here and on the live map immediately.
                  </p>
                  <button
                    type="button"
                    onClick={() => navigate('/register')}
                    className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold bg-[#1580D8] text-white cursor-pointer"
                  >
                    Register as Artisan
                  </button>
                </>
              )}
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
              {visibleWorkers.map((worker) => {
                const workerPhoto =
                  worker.avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(worker.displayName || 'Artisan')}&backgroundColor=1580D8`
                return (
                <div
                  key={worker.id}
                  className={`rounded-2xl overflow-hidden border flex flex-col justify-between transition-colors ${
                    isDark
                      ? 'bg-[#1B212E] border-[#2D3648] hover:border-[#1580D8]/60'
                      : 'bg-white border-slate-200 hover:border-[#1580D8]/60 shadow-xs'
                  }`}
                >
                  {/* Prominent Artisan Photo on Card */}
                  <div className="relative h-44 w-full bg-slate-200 dark:bg-[#242B3A] overflow-hidden group">
                    <img
                      src={workerPhoto}
                      alt={worker.displayName}
                      onError={(e) => {
                        const fallback = `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(worker.displayName || 'Artisan')}&backgroundColor=1580D8`
                        if (e.currentTarget.src !== fallback) {
                          e.currentTarget.src = fallback
                        }
                      }}
                      onClick={() => navigate(`/workers/${worker.id}`)}
                      className="w-full h-full object-cover object-top cursor-pointer group-hover:scale-105 transition-transform duration-300"
                    />
                    {worker.isOnline ? (
                      <span
                        className="on-brand absolute top-2.5 left-2.5 inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-bold shadow-md"
                        style={{ backgroundColor: '#059669', color: '#FFFFFF' }}
                      >
                        <span className="w-2 h-2 rounded-full" style={{ backgroundColor: '#FFFFFF' }} />
                        Online
                      </span>
                    ) : (
                      <span
                        className="on-brand absolute top-2.5 left-2.5 inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-bold shadow-md"
                        style={{
                          backgroundColor: '#0F172A',
                          color: '#FFFFFF',
                          border: '1px solid rgba(255,255,255,0.22)',
                        }}
                      >
                        <span className="w-2 h-2 rounded-full" style={{ backgroundColor: '#94A3B8' }} />
                        {worker.lastSeen ? `Offline · ${formatTimeAgo(worker.lastSeen)}` : 'Offline'}
                      </span>
                    )}
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation()
                        setLightboxImage({
                          src: workerPhoto,
                          title: worker.displayName,
                          subtitle: worker.profession,
                        })
                      }}
                      title="View full picture"
                      aria-label={`View full picture of ${worker.displayName}`}
                      className="on-brand absolute top-2.5 right-2.5 w-8 h-8 rounded-full flex items-center justify-center transition-transform hover:scale-105 cursor-pointer shadow-md"
                      style={{
                        backgroundColor: 'rgba(15, 23, 42, 0.82)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }}
                    >
                      <ZoomIn className="w-4 h-4" style={{ color: '#FFFFFF' }} />
                    </button>
                  </div>

                  <div className="p-4 flex flex-col justify-between flex-1 gap-3.5">
                    <div
                      onClick={() => navigate(`/workers/${worker.id}`)}
                      className="min-w-0 cursor-pointer"
                    >
                      <div className="flex items-center gap-1.5">
                        <h3 className={`text-sm font-bold truncate ${isDark ? 'text-white' : 'text-slate-900'}`}>
                          {worker.displayName}
                        </h3>
                        <CheckCircle className="w-3.5 h-3.5 text-[#1580D8] flex-shrink-0" />
                        {worker.isOwnListing && (
                          <span className="px-1.5 py-0.5 rounded-md text-[10px] font-bold bg-[#1580D8]/15 text-[#1580D8] flex-shrink-0">
                            You
                          </span>
                        )}
                      </div>
                      <p className={`text-xs truncate mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                        {worker.profession}
                      </p>
                      <div className="flex items-center gap-2 mt-2 text-xs">
                        <span className="inline-flex items-center gap-1 font-semibold text-amber-500">
                          <Star className="w-3 h-3 fill-amber-400 text-amber-400" />
                          {Number(worker.rating || 4.9).toFixed(1)}
                        </span>
                        <span className={isDark ? 'text-slate-600' : 'text-slate-300'}>·</span>
                        <span className="text-emerald-600 dark:text-emerald-400 font-semibold">
                          {formatDistance(worker.calculatedDistance)}
                        </span>
                        <span className={isDark ? 'text-slate-600' : 'text-slate-300'}>·</span>
                        <span className="font-bold text-[#1580D8] truncate">{worker.price}</span>
                      </div>
                    </div>

                    <div className="grid grid-cols-2 gap-2 pt-2.5 border-t border-slate-100 dark:border-[#2D3648]">
                      <button
                        type="button"
                        onClick={() => navigate(`/workers/${worker.id}`)}
                        className={`py-2 rounded-xl text-xs font-semibold border transition-colors cursor-pointer ${
                          isDark
                            ? 'border-[#2D3648] text-slate-200 hover:bg-[#242B3A]'
                            : 'border-slate-200 text-slate-700 hover:bg-slate-50'
                        }`}
                      >
                        View Profile
                      </button>
                      <button
                        type="button"
                        onClick={() => navigate(worker.isOwnListing ? '/profile' : `/book/${worker.id}`)}
                        className="on-brand py-2 rounded-xl text-xs font-semibold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer"
                      >
                        {worker.isOwnListing ? 'My Profile' : 'Book Now'}
                      </button>
                    </div>
                  </div>
                </div>
                )
              })}
            </div>
          )}
        </section>

        {/* ── 4. Compact Explore Strip (Clean shortcuts instead of piled-up feeds/iframes) ── */}
        <section className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {[
            {
              icon: Map,
              title: 'Live Radar Map',
              desc: 'Locate verified technicians on an interactive street map.',
              path: '/map',
            },
            {
              icon: Store,
              title: 'Tool Marketplace',
              desc: 'Rent diagnostic tools or buy surplus hardware nearby.',
              path: '/marketplace',
            },
            {
              icon: Tv,
              title: 'Fix Reels & Feeds',
              desc: 'Watch real on-site repair clips from local tradesmen.',
              path: '/feed',
            },
          ].map((item) => {
            const Icon = item.icon
            return (
              <button
                key={item.path}
                type="button"
                onClick={() => navigate(item.path)}
                className={`p-5 rounded-2xl border text-left flex items-start justify-between gap-3 transition-colors cursor-pointer group ${
                  isDark
                    ? 'bg-[#1B212E] border-[#2D3648] hover:border-[#1580D8]'
                    : 'bg-white border-slate-200 hover:border-[#1580D8] shadow-xs'
                }`}
              >
                <div className="space-y-1.5">
                  <div className="w-9 h-9 rounded-xl bg-[#1580D8]/12 text-[#1580D8] flex items-center justify-center">
                    <Icon className="w-4 h-4" />
                  </div>
                  <div className={`text-sm font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>
                    {item.title}
                  </div>
                  <p className={`text-xs leading-relaxed ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                    {item.desc}
                  </p>
                </div>
                <ChevronRight
                  className={`w-4 h-4 flex-shrink-0 mt-1 transition-transform group-hover:translate-x-0.5 ${
                    isDark ? 'text-slate-500' : 'text-slate-400'
                  }`}
                />
              </button>
            )
          })}
        </section>

        {/* ── 5. Simple Artisan Join CTA ── */}
        <section
          className={`rounded-2xl p-6 border flex flex-col sm:flex-row sm:items-center justify-between gap-4 ${
            isDark
              ? 'bg-[#1B212E] border-[#2D3648]'
              : 'bg-white border-slate-200 shadow-xs'
          }`}
        >
          <div className="space-y-1">
            <h3 className={`text-base font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>
              Are you a skilled artisan or technician?
            </h3>
            <p className={`text-xs ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
              List your trade, receive verified local bookings, and get guaranteed escrow payouts.
            </p>
          </div>
          <button
            type="button"
            onClick={() => navigate('/register')}
            className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer flex-shrink-0"
          >
            Join as Verified Artisan
          </button>
        </section>
      </div>

      {/* Full-Screen Artisan Picture Lightbox */}
      <ImageLightbox
        src={lightboxImage?.src || null}
        title={lightboxImage?.title}
        subtitle={lightboxImage?.subtitle}
        onClose={() => setLightboxImage(null)}
      />
    </div>
  )
}
