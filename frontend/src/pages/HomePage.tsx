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
} from 'lucide-react'
import { formatDistance, calculateDistanceKm, normalizeWorker } from '@/lib/utils'
import { useAppStore } from '@/stores/useAppStore'
import { servicesApi } from '@/lib/api'
import toast from 'react-hot-toast'

const TRENDING_SEARCHES = ['Fix AC', 'Plumber', 'Electrician', 'Inverter', 'Generator']

export default function HomePage() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const {
    theme,
    locationName,
    user,
    userLocation,
    openAIPopup,
  } = useAppStore()
  const isDark = theme === 'dark'

  const [searchQuery, setSearchQuery] = useState(searchParams.get('q') || '')
  const [selectedProfession, setSelectedProfession] = useState<string | null>(null)
  const [sortByNearby, setSortByNearby] = useState(true)
  const [allProfessions, setAllProfessions] = useState<{ name: string; count: number }[]>([])
  const [workers, setWorkers] = useState<any[]>([])
  const [isLoadingWorkers, setIsLoadingWorkers] = useState(false)

  useEffect(() => {
    const q = searchParams.get('q')
    if (q !== null) setSearchQuery(q)
  }, [searchParams])

  // Fetch / Filter Workers
  useEffect(() => {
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
  }, [searchQuery, selectedProfession])

  const activeWorkerCount = workers.filter((w) => w.isOnline).length || workers.length

  const displayWorkers = workers
    .filter((w) => {
      if (
        user?.id &&
        (String(w.userId) === String(user.id) ||
          String(w.id) === String((user as any).workerProfileId))
      ) {
        return false
      }
      return true
    })
    .map((w) => {
      const lat = w.latitude || w.location?.lat || 6.6018
      const lng = w.longitude || w.location?.lng || 3.3515
      const distanceKm = userLocation
        ? calculateDistanceKm(userLocation.lat, userLocation.lng, lat, lng)
        : w.distanceKm ?? 1.5
      return {
        ...w,
        calculatedDistance: distanceKm,
      }
    })
    .sort((a, b) => {
      if (sortByNearby) return a.calculatedDistance - b.calculatedDistance
      return Number(b.rating || 0) - Number(a.rating || 0)
    })

  const cityLabel = locationName.split(',')[0] || 'Your Area'

  return (
    <div
      className={`min-h-dvh pt-20 pb-16 transition-colors ${
        isDark ? 'bg-[#12161F] text-white' : 'bg-[#F8FAFC] text-slate-900'
      }`}
    >
      <div className="max-w-6xl mx-auto px-4 sm:px-6 space-y-10">
        {/* ── 1. Landing Hero Section (Text + Landing Image) ── */}
        <section
          className={`rounded-3xl p-6 sm:p-10 border transition-colors ${
            isDark
              ? 'bg-[#1B212E] border-[#2D3648]'
              : 'bg-white border-slate-200 shadow-sm'
          }`}
        >
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-center">
            {/* Left: Landing Headline & Search */}
            <div className="lg:col-span-7 space-y-5">
              <div className="flex flex-wrap items-center gap-2.5 text-xs font-semibold">
                <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-emerald-500/10 text-emerald-600 dark:text-emerald-400">
                  <span className="w-2 h-2 rounded-full bg-emerald-500" />
                  {activeWorkerCount} Artisans Ready in {cityLabel}
                </span>
                <span
                  className={`inline-flex items-center gap-1 px-3 py-1 rounded-full ${
                    isDark ? 'bg-[#242B3A] text-slate-300' : 'bg-slate-100 text-slate-600'
                  }`}
                >
                  <ShieldCheck className="w-3.5 h-3.5 text-[#1580D8]" />
                  Escrow Protected
                </span>
              </div>

              <h1
                className={`font-black tracking-tight leading-[1.1] ${
                  isDark ? 'text-white' : 'text-slate-900'
                }`}
                style={{ fontSize: 'clamp(1.85rem, 1.25rem + 2.3vw, 3rem)' }}
              >
                <span className="text-[#1580D8]">LocalFix</span> — Find the best artisan{' '}
                <span>anywhere, anytime.</span>
              </h1>

              <p className={`text-sm sm:text-base leading-relaxed max-w-xl ${isDark ? 'text-slate-300' : 'text-slate-600'}`}>
                Connect with verified electricians, plumbers, mechanics, and skilled technicians near you with safe escrow protection.
              </p>

              {/* Search Bar */}
              <div
                className={`p-1.5 rounded-2xl border flex flex-col sm:flex-row sm:items-center gap-2 ${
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
                    placeholder="Search a trade (e.g. AC repair, plumber, inverter)..."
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
                  className={`hidden sm:flex items-center gap-1.5 px-3 py-2 text-xs font-semibold rounded-xl transition-colors cursor-pointer flex-shrink-0 ${
                    isDark
                      ? 'text-slate-300 hover:bg-[#242B3A]'
                      : 'text-slate-600 hover:bg-slate-200/70'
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
                  className="on-brand w-full sm:w-auto px-5 py-2.5 rounded-xl text-sm font-bold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer flex-shrink-0"
                >
                  Find Pro
                </button>
              </div>

              {/* Quick Search Chips + AI Shortcut */}
              <div className="flex flex-wrap items-center gap-2 pt-1">
                <span className={`text-xs font-medium ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                  Popular:
                </span>
                {TRENDING_SEARCHES.map((term) => (
                  <button
                    key={term}
                    type="button"
                    onClick={() => setSearchQuery(term)}
                    className={`px-3 py-1 rounded-full text-xs font-medium border transition-colors cursor-pointer ${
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
                  className="inline-flex items-center gap-1 px-3 py-1 rounded-full text-xs font-semibold bg-[#1580D8]/12 text-[#1580D8] hover:bg-[#1580D8]/20 transition-colors cursor-pointer"
                >
                  <Sparkles className="w-3 h-3" />
                  Ask AI Copilot
                </button>
              </div>
            </div>

            {/* Right: Clean Landing Showcase Image */}
            <div className="lg:col-span-5">
              <div
                className={`relative rounded-2xl overflow-hidden border aspect-[4/3] ${
                  isDark ? 'border-[#2D3648]' : 'border-slate-200'
                }`}
              >
                <img
                  src="/hero-bg.jpg"
                  alt="LocalFix — Find the best artisan anywhere, anytime"
                  className="w-full h-full object-cover"
                />
              </div>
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
                Verified Artisans Near {cityLabel}
              </h2>
              <p className={`text-xs mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                ID-verified professionals sorted by distance to your device.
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

          {isLoadingWorkers ? (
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
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
              {displayWorkers.map((worker) => (
                <div
                  key={worker.id}
                  className={`rounded-2xl p-5 border flex flex-col justify-between gap-4 transition-colors ${
                    isDark
                      ? 'bg-[#1B212E] border-[#2D3648] hover:border-[#1580D8]/60'
                      : 'bg-white border-slate-200 hover:border-[#1580D8]/60 shadow-xs'
                  }`}
                >
                  <div
                    onClick={() => navigate(`/workers/${worker.id}`)}
                    className="flex items-center gap-3.5 cursor-pointer"
                  >
                    <div className="relative flex-shrink-0">
                      <img
                        src={worker.avatar}
                        alt={worker.displayName}
                        className="w-13 h-13 rounded-2xl object-cover border border-slate-200 dark:border-[#2D3648]"
                      />
                      {worker.isOnline && (
                        <span
                          className={`absolute -bottom-0.5 -right-0.5 w-3.5 h-3.5 rounded-full bg-emerald-500 border-2 ${
                            isDark ? 'border-[#1B212E]' : 'border-white'
                          }`}
                        />
                      )}
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-1.5">
                        <h3 className={`text-sm font-bold truncate ${isDark ? 'text-white' : 'text-slate-900'}`}>
                          {worker.displayName}
                        </h3>
                        <CheckCircle className="w-3.5 h-3.5 text-[#1580D8] flex-shrink-0" />
                      </div>
                      <p className={`text-xs truncate mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                        {worker.profession}
                      </p>
                      <div className="flex items-center gap-2 mt-1.5 text-xs">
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
                  </div>

                  <div className="grid grid-cols-2 gap-2.5 pt-2 border-t border-slate-100 dark:border-[#2D3648]">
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
                      onClick={() => navigate(`/book/${worker.id}`)}
                      className="on-brand py-2 rounded-xl text-xs font-semibold bg-[#1580D8] hover:bg-[#0D6EBF] text-white transition-colors cursor-pointer"
                    >
                      Book Now
                    </button>
                  </div>
                </div>
              ))}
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
    </div>
  )
}
