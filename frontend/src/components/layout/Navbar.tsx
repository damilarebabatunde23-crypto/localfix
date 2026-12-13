import { Link, useLocation, useNavigate } from 'react-router-dom'
import {
  Bell,
  MessageSquare,
  MapPin,
  Menu,
  X,
  Moon,
  Sun,
  ChevronRight,
  LogOut,
  User,
  Settings,
  ShieldCheck,
  CheckCheck,
  Briefcase,
  AlertTriangle,
  Home,
  Tv,
  Store,
  Radio,
  Search,
  Wrench,
  Navigation,
  Bot,
  Smartphone,
  Headphones,
  PlusCircle,
  Scale,
  History,
  Globe,
} from 'lucide-react'
import { useState, useRef, useEffect, useCallback } from 'react'
import { motion, AnimatePresence } from 'framer-motion'
import { useAppStore } from '@/stores/useAppStore'
import { authApi, chatApi } from '@/lib/api'
import { resolveNotificationTarget, showSystemNotification } from '@/lib/notifications'
import { cn, formatTimeAgo } from '@/lib/utils'
import toast from 'react-hot-toast'

// 5 core web navigation tabs (Live Streaming stays mobile-first; Web features Live GPS Tracker)
const CENTER_TABS = [
  { label: 'Home', path: '/', icon: Home },
  { label: 'Watch', path: '/feed', icon: Tv },
  { label: 'Marketplace', path: '/marketplace', icon: Store },
  { label: 'Nearby Map', path: '/map', icon: MapPin },
  { label: 'Track Job', path: '/tracking', icon: Navigation },
]

// Everything else neatly organized inside the Hamburger Menu
const HAMBURGER_SHORTCUTS = [
  { label: 'Services Directory', desc: 'Browse verified artisans', path: '/services', icon: Wrench, color: 'text-[#1580D8] bg-[#1580D8]/15' },
  { label: 'Live GPS Tracker', desc: 'Track active dispatches', path: '/tracking', icon: Navigation, color: 'text-[#F58220] bg-[#F58220]/15' },
  { label: 'AI Trade Copilot', desc: 'Instant repair diagnosis', path: '/assistant', icon: Bot, color: 'text-sky-400 bg-sky-500/15' },
  { label: 'Post a Job', desc: 'Hire with Escrow protection', path: '/post-job', icon: PlusCircle, color: 'text-emerald-400 bg-emerald-500/15' },
  { label: 'Mediation Room', desc: 'Live escrow arbitration', path: '/mediation', icon: Scale, color: 'text-amber-400 bg-amber-500/15' },
  { label: 'Dispute History', desc: 'View past resolutions', path: '/profile?tab=disputes', icon: History, color: 'text-rose-400 bg-rose-500/15' },
  { label: 'Get Mobile App', desc: 'Download LocalFix APK', path: '/app', icon: Smartphone, color: 'text-[#1580D8] bg-[#1580D8]/15' },
  { label: 'Contact Support', desc: '24/7 LocalFix helpdesk', path: '/contact', icon: Headphones, color: 'text-teal-400 bg-teal-500/15' },
]

export default function Navbar() {
  const location = useLocation()
  const navigate = useNavigate()
  const {
    locationName,
    hasLocationSet,
    setLocationPromptOpen,
    theme,
    setTheme,
    unreadMessages,
    unreadNotifications,
    setUnreadCounts,
    isAuthenticated,
    user,
    logout,
    currency,
    setCurrency,
    requestGPSLocation,
  } = useAppStore()

  const [menuOpen, setMenuOpen] = useState(false)
  const [profileOpen, setProfileOpen] = useState(false)
  const [notifOpen, setNotifOpen] = useState(false)
  const [searchQuery, setSearchQuery] = useState('')
  const [notifications, setNotifications] = useState<any[]>([])

  const menuRef = useRef<HTMLDivElement>(null)
  const profileRef = useRef<HTMLDivElement>(null)
  const notifRef = useRef<HTMLDivElement>(null)

  const toggleTheme = () => setTheme(theme === 'dark' ? 'light' : 'dark')
  const isDark = theme === 'dark'
  const currentPath = location.pathname

  // Load real notifications & real unread messages from backend
  const fetchNotifications = useCallback(async () => {
    if (!isAuthenticated) {
      setNotifications([])
      setUnreadCounts(0, 0)
      return
    }
    try {
      const [notifRes, convRes] = await Promise.allSettled([
        authApi.getNotifications(),
        chatApi.getConversations(),
      ])

      let unreadNotifs = 0
      if (notifRes.status === 'fulfilled') {
        const list = Array.isArray(notifRes.value) ? notifRes.value : (notifRes.value?.results || [])
        setNotifications((prev) => {
          if (prev.length > 0 && list.length > 0) {
            const knownIds = new Set(prev.map((x: any) => String(x.id)))
            const newest = list.find((n: any) => !n.is_read && !knownIds.has(String(n.id)))
            if (newest) {
              showSystemNotification(
                newest.title || 'LocalFix Notification',
                newest.body || 'You have a new alert on LocalFix.',
                resolveNotificationTarget(newest)
              )
            }
          }
          return list
        })
        unreadNotifs = list.filter((n: any) => !n.is_read).length
      }

      let unreadMsgs = 0
      if (convRes.status === 'fulfilled') {
        const convList = Array.isArray(convRes.value) ? convRes.value : (convRes.value?.results || [])
        unreadMsgs = convList.reduce((sum: number, c: any) => sum + (Number(c?.unread_count) || 0), 0)
      }

      setUnreadCounts(unreadMsgs, unreadNotifs)
    } catch {
      // ignore transient network errors
    }
  }, [isAuthenticated, setUnreadCounts])

  useEffect(() => {
    fetchNotifications()
    if (!isAuthenticated) return
    const timer = setInterval(fetchNotifications, 30000)
    return () => clearInterval(timer)
  }, [fetchNotifications, isAuthenticated, location.pathname])

  const handleMarkNotificationRead = async (n: any) => {
    if (!n.is_read) {
      setNotifications((prev) => prev.map((item) => (item.id === n.id ? { ...item, is_read: true } : item)))
      const nextUnread = Math.max(0, unreadNotifications - 1)
      setUnreadCounts(useAppStore.getState().unreadMessages, nextUnread)
      authApi.markNotificationRead(n.id).catch(() => {})
    }
    setNotifOpen(false)
    navigate(resolveNotificationTarget(n))
  }

  const handleMarkAllRead = async () => {
    setNotifications((prev) => prev.map((item) => ({ ...item, is_read: true })))
    setUnreadCounts(useAppStore.getState().unreadMessages, 0)
    try {
      await authApi.markAllNotificationsRead()
    } catch {
      // ignore
    }
  }

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    const q = searchQuery.trim()
    navigate(q ? `/services?q=${encodeURIComponent(q)}` : '/services')
  }

  // Close dropdowns on route change so menus never get stuck across pages
  useEffect(() => {
    setMenuOpen(false)
    setNotifOpen(false)
    setProfileOpen(false)
  }, [location.pathname, location.search])

  // Close dropdowns when clicking outside or pressing Escape
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setMenuOpen(false)
      }
      if (profileRef.current && !profileRef.current.contains(e.target as Node)) {
        setProfileOpen(false)
      }
      if (notifRef.current && !notifRef.current.contains(e.target as Node)) {
        setNotifOpen(false)
      }
    }
    const keyHandler = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setMenuOpen(false)
        setNotifOpen(false)
        setProfileOpen(false)
      }
    }
    document.addEventListener('mousedown', handler)
    document.addEventListener('keydown', keyHandler)
    return () => {
      document.removeEventListener('mousedown', handler)
      document.removeEventListener('keydown', keyHandler)
    }
  }, [])

  const circleBtnClass = (active: boolean) =>
    cn(
      'relative w-9 h-9 sm:w-10 sm:h-10 rounded-full flex items-center justify-center transition-colors cursor-pointer flex-shrink-0',
      active
        ? 'bg-[#1580D8]/20 text-[#1580D8]'
        : isDark
        ? 'bg-[#242B3A] text-gray-200 hover:bg-[#2D3648]'
        : 'bg-[#E8EEF5] text-gray-800 hover:bg-[#DCE5F0]'
    )

  return (
    <>
      <header className="fixed top-0 left-0 right-0 w-full max-w-[100vw] z-[1200] safe-top">
        <div
          className="px-2 min-[380px]:px-2.5 sm:px-4 w-full"
          style={{
            background: isDark ? 'rgba(27, 33, 46, 0.96)' : 'rgba(255, 255, 255, 0.96)',
            backdropFilter: 'blur(16px)',
            WebkitBackdropFilter: 'blur(16px)',
            borderBottom: isDark ? '1px solid #2D3648' : '1px solid #D5DFEC',
            boxShadow: isDark ? '0 2px 12px rgba(0,0,0,0.35)' : '0 2px 10px rgba(15,23,42,0.06)',
          }}
        >
          <div className="max-w-[1440px] mx-auto h-14 sm:h-[58px] flex items-center justify-between gap-1 min-[380px]:gap-1.5 sm:gap-2 min-w-0">

            {/* ── LEFT ZONE: Hamburger [☰] BEFORE Logo + Compact Search Pill ── */}
            <div className="flex items-center gap-1.5 min-[380px]:gap-2 sm:gap-2.5 flex-shrink-0 min-w-0">
              {/* Hamburger Menu BEFORE Logo (opens all remaining screens + GPS + Currency + Theme) */}
              <div className="relative" ref={menuRef}>
                <button
                  onClick={() => {
                    setMenuOpen((prev) => !prev)
                    setNotifOpen(false)
                    setProfileOpen(false)
                  }}
                  aria-label={menuOpen ? 'Close menu' : 'Open menu'}
                  aria-expanded={menuOpen}
                  title="All Screens & Menu"
                  className={circleBtnClass(menuOpen)}
                >
                  {menuOpen ? <X className="w-5 h-5" /> : <Menu className="w-5 h-5" />}
                </button>

                <AnimatePresence>
                  {menuOpen && (
                    <motion.div
                      initial={{ opacity: 0, y: -8, scale: 0.97 }}
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={{ opacity: 0, y: -8, scale: 0.97 }}
                      transition={{ duration: 0.16 }}
                      className="fixed left-3 right-3 top-[64px] sm:absolute sm:left-0 sm:right-auto sm:top-full sm:mt-2 sm:w-[380px] rounded-2xl overflow-hidden z-[1250] max-h-[82dvh] overflow-y-auto overscroll-contain"
                      style={{
                        background: isDark ? '#1B212E' : '#FFFFFF',
                        border: isDark ? '1px solid #2D3648' : '1px solid #D5DFEC',
                        boxShadow: isDark ? '0 20px 50px rgba(0,0,0,0.65)' : '0 20px 50px rgba(15,23,42,0.16)',
                      }}
                    >
                      <div className="p-4 space-y-4">
                        {/* Menu Header */}
                        <div className="flex items-center justify-between">
                          <h2 className={cn('text-lg font-black', isDark ? 'text-white' : 'text-gray-900')}>
                            Menu
                          </h2>
                          <button
                            onClick={toggleTheme}
                            className={cn(
                              'flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-bold transition-colors cursor-pointer',
                              isDark
                                ? 'bg-[#242B3A] text-amber-300 hover:bg-[#2D3648]'
                                : 'bg-[#E8EEF5] text-gray-800 hover:bg-[#DCE5F0]'
                            )}
                          >
                            {isDark ? <Sun className="w-3.5 h-3.5" /> : <Moon className="w-3.5 h-3.5" />}
                            <span>{isDark ? 'Light Mode' : 'Dark Mode'}</span>
                          </button>
                        </div>

                        {/* Search input for mobile/tablet/laptop screens (< xl) */}
                        <form
                          onSubmit={(e) => {
                            handleSearchSubmit(e)
                            setMenuOpen(false)
                          }}
                          className="xl:hidden relative"
                        >
                          <Search
                            className={cn(
                              'w-4 h-4 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none',
                              isDark ? 'text-gray-400' : 'text-gray-500'
                            )}
                          />
                          <input
                            type="text"
                            value={searchQuery}
                            onChange={(e) => setSearchQuery(e.target.value)}
                            placeholder="Search artisans, repairs, or services..."
                            aria-label="Search LocalFix"
                            className={cn(
                              'w-full h-10 pl-10 pr-4 rounded-xl text-sm outline-none transition-all',
                              isDark
                                ? 'bg-[#242B3A] text-white placeholder-gray-400 focus:ring-2 focus:ring-[#1580D8]'
                                : 'bg-[#F0F3F8] text-gray-900 placeholder-gray-500 focus:ring-2 focus:ring-[#1580D8]'
                            )}
                          />
                        </form>

                        {/* Mobile-only quick access to main 5 tabs */}
                        <div className="grid grid-cols-5 gap-1.5 md:hidden">
                          {CENTER_TABS.map((tab) => {
                            const Icon = tab.icon
                            const isActive = tab.path === '/' ? currentPath === '/' : currentPath.startsWith(tab.path)
                            return (
                              <Link
                                key={tab.path}
                                to={tab.path}
                                onClick={() => setMenuOpen(false)}
                                className={cn(
                                  'flex flex-col items-center justify-center gap-1 py-2.5 rounded-xl text-[10px] font-bold transition-colors',
                                  isActive
                                    ? 'bg-[#1580D8] text-white'
                                    : isDark
                                    ? 'bg-[#242B3A] text-gray-300'
                                    : 'bg-[#F2F5F9] text-gray-700'
                                )}
                              >
                                <Icon className="w-4 h-4" />
                                <span className="truncate max-w-full px-1">{tab.label.split(' ')[0]}</span>
                              </Link>
                            )
                          })}
                        </div>

                        {/* All Remaining Pages Grid (Facebook Menu Style) */}
                        <div>
                          <div className={cn('text-[11px] font-extrabold uppercase tracking-wider mb-2', isDark ? 'text-gray-400' : 'text-gray-500')}>
                            Explore LocalFix
                          </div>
                          <div className="grid grid-cols-2 gap-2">
                            {HAMBURGER_SHORTCUTS.map((item) => {
                              const Icon = item.icon
                              const active = currentPath === item.path
                              const isAI = item.path === '/assistant'
                              const cardClass = cn(
                                'flex items-start gap-2.5 p-2.5 rounded-xl transition-colors border text-left w-full cursor-pointer',
                                active
                                  ? 'border-[#1580D8] bg-[#1580D8]/15'
                                  : isDark
                                  ? 'border-[#2D3648] bg-[#242B3A]/70 hover:bg-[#2D3648]'
                                  : 'border-[#E2E8F0] bg-[#F8FAFC] hover:bg-[#EFF4FA]'
                              )
                              const content = (
                                <>
                                  <div className={cn('w-8 h-8 rounded-lg flex items-center justify-center flex-shrink-0', item.color)}>
                                    <Icon className="w-4 h-4" />
                                  </div>
                                  <div className="min-w-0">
                                    <div className={cn('text-xs font-bold leading-tight truncate', isDark ? 'text-white' : 'text-gray-900')}>
                                      {item.label}
                                    </div>
                                    <div className={cn('text-[10px] mt-0.5 line-clamp-1', isDark ? 'text-gray-400' : 'text-gray-500')}>
                                      {item.desc}
                                    </div>
                                  </div>
                                </>
                              )
                              if (isAI) {
                                return (
                                  <button
                                    key={item.path}
                                    type="button"
                                    onClick={() => {
                                      setMenuOpen(false)
                                      useAppStore.getState().openAIPopup()
                                    }}
                                    className={cardClass}
                                  >
                                    {content}
                                  </button>
                                )
                              }
                              return (
                                <Link
                                  key={item.path}
                                  to={item.path}
                                  onClick={() => setMenuOpen(false)}
                                  className={cardClass}
                                >
                                  {content}
                                </Link>
                              )
                            })}
                          </div>
                        </div>

                        {/* Location & Currency Controls inside Menu */}
                        <div className={cn('pt-3 border-t space-y-2.5', isDark ? 'border-[#2D3648]' : 'border-gray-200')}>
                          <div className={cn('text-[11px] font-extrabold uppercase tracking-wider', isDark ? 'text-gray-400' : 'text-gray-500')}>
                            Location & Currency
                          </div>

                          <button
                            onClick={() => {
                              setMenuOpen(false)
                              toast.loading('Locking device GPS satellite position...', { id: 'nav-gps-sync' })
                              requestGPSLocation().then((ok) => {
                                toast.dismiss('nav-gps-sync')
                                if (ok) {
                                  toast.success(`Location locked: ${useAppStore.getState().locationName}`, { icon: '📍' })
                                } else {
                                  setLocationPromptOpen(true)
                                }
                              })
                            }}
                            className={cn(
                              'w-full flex items-center justify-between px-3 py-2.5 rounded-xl text-xs font-semibold transition-colors cursor-pointer border',
                              !hasLocationSet
                                ? 'bg-[#F58220]/15 text-[#F58220] border-[#F58220]/40'
                                : isDark
                                ? 'bg-[#242B3A] text-gray-200 border-[#2D3648] hover:bg-[#2D3648]'
                                : 'bg-[#F2F5F9] text-gray-800 border-[#D5DFEC] hover:bg-[#E8EEF5]'
                            )}
                          >
                            <div className="flex items-center gap-2 truncate">
                              <MapPin className="w-4 h-4 text-[#1580D8] flex-shrink-0" />
                              <span className="truncate">{!hasLocationSet ? 'Detect My GPS Location' : locationName}</span>
                            </div>
                            <span className="text-[11px] font-bold text-[#1580D8] flex-shrink-0 ml-2">Sync GPS</span>
                          </button>

                          <div className={cn('flex items-center justify-between px-3 py-2 rounded-xl border', isDark ? 'bg-[#242B3A] border-[#2D3648]' : 'bg-[#F2F5F9] border-[#D5DFEC]')}>
                            <div className="flex items-center gap-2">
                              <Globe className="w-4 h-4 text-[#F58220]" />
                              <span className={cn('text-xs font-semibold', isDark ? 'text-gray-200' : 'text-gray-800')}>
                                Currency
                              </span>
                            </div>
                            <select
                              value={currency || 'USD'}
                              onChange={(e) => {
                                setCurrency(e.target.value)
                                toast.success(`Currency switched to ${e.target.value}`)
                              }}
                              aria-label="Change Global Currency"
                              className={cn(
                                'px-2.5 py-1 rounded-lg text-xs font-bold outline-none cursor-pointer',
                                isDark ? 'bg-[#1B212E] text-white border border-[#2D3648]' : 'bg-white text-gray-900 border border-gray-300'
                              )}
                            >
                              <option value="USD">$ USD</option>
                              <option value="EUR">€ EUR</option>
                              <option value="GBP">£ GBP</option>
                              <option value="NGN">₦ NGN</option>
                              <option value="GHS">GH₵ GHS</option>
                              <option value="KES">KSh KES</option>
                              <option value="ZAR">R ZAR</option>
                              <option value="CAD">$ CAD</option>
                              <option value="AUD">$ AUD</option>
                              <option value="AED">AED</option>
                            </select>
                          </div>
                        </div>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>

              <Link to="/" className="flex items-center gap-2 flex-shrink-0 group min-w-0">
                <img
                  src="/logo.png"
                  alt="LocalFix Services"
                  className="h-8 sm:h-10 md:h-11 w-auto max-w-[96px] min-[380px]:max-w-[120px] sm:max-w-[155px] md:max-w-[170px] object-contain group-hover:scale-[1.03] transition-transform"
                />
              </Link>

              <form onSubmit={handleSearchSubmit} className="hidden xl:flex items-center relative">
                <Search
                  className={cn(
                    'w-4 h-4 absolute left-3.5 pointer-events-none',
                    isDark ? 'text-gray-400' : 'text-gray-500'
                  )}
                />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="Search LocalFix"
                  aria-label="Search LocalFix"
                  className={cn(
                    'w-[190px] 2xl:w-[230px] h-10 pl-10 pr-4 rounded-full text-sm outline-none transition-all',
                    isDark
                      ? 'bg-[#242B3A] text-white placeholder-gray-400 focus:ring-2 focus:ring-[#1580D8]'
                      : 'bg-[#F0F3F8] text-gray-900 placeholder-gray-500 focus:ring-2 focus:ring-[#1580D8]'
                  )}
                />
              </form>
            </div>

            {/* ── CENTER ZONE (Exact Facebook 5-Icon Tab Bar) ── */}
            <nav
              aria-label="Primary navigation"
              className="hidden md:flex items-center justify-center flex-1 min-w-0 max-w-[560px] h-full gap-0.5 lg:gap-1"
            >
              {CENTER_TABS.map((tab) => {
                const isActive =
                  tab.path === '/'
                    ? currentPath === '/'
                    : currentPath === tab.path || currentPath.startsWith(tab.path + '/')
                const Icon = tab.icon

                return (
                  <Link
                    key={tab.path}
                    to={tab.path}
                    title={tab.label}
                    aria-label={tab.label}
                    aria-current={isActive ? 'page' : undefined}
                    className={cn(
                      'relative flex-1 min-w-0 h-full max-w-[112px] flex items-center justify-center transition-colors group',
                      !isActive && (isDark ? 'hover:bg-white/5 rounded-xl my-1 h-[48px]' : 'hover:bg-gray-100 rounded-xl my-1 h-[48px]')
                    )}
                  >
                    <div className="relative flex items-center justify-center">
                      <Icon
                        className={cn(
                          'w-5 h-5 lg:w-6 lg:h-6 transition-colors',
                          isActive
                            ? 'text-[#1580D8]'
                            : isDark
                            ? 'text-gray-400 group-hover:text-gray-200'
                            : 'text-gray-500 group-hover:text-gray-800'
                        )}
                        strokeWidth={isActive ? 2.4 : 1.9}
                      />
                    </div>
                    {isActive && (
                      <span className="absolute bottom-0 left-2 right-2 h-[3px] rounded-t-full bg-[#1580D8]" />
                    )}
                  </Link>
                )
              })}
            </nav>

            {/* ── RIGHT ZONE (Theme Toggle, Messenger [md+], Notifications, Profile Avatar) ── */}
            <div className="flex items-center gap-1 min-[380px]:gap-1.5 sm:gap-2 flex-shrink-0">

              {/* 0. Light / Dark Mode Toggle Button */}
              <button
                type="button"
                onClick={toggleTheme}
                aria-label={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                title={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                className={circleBtnClass(false)}
              >
                {isDark ? (
                  <Sun className="w-4 h-4 sm:w-5 sm:h-5 text-amber-300" />
                ) : (
                  <Moon className="w-4 h-4 sm:w-5 sm:h-5 text-slate-700" />
                )}
              </button>

              {/* 1. Messenger Circular Button (hidden on phones since bottom nav has Messages) */}
              <button
                onClick={() => navigate('/messages')}
                aria-label="Messenger"
                title="Messenger"
                className={cn(circleBtnClass(currentPath.startsWith('/messages') || currentPath.startsWith('/chat')), 'hidden md:flex')}
              >
                <MessageSquare className="w-5 h-5" />
                {unreadMessages > 0 && (
                  <span className="absolute -top-0.5 -right-0.5 min-w-[18px] h-[18px] px-1 rounded-full bg-red-500 text-white text-[10px] font-bold flex items-center justify-center">
                    {unreadMessages > 99 ? '99+' : unreadMessages}
                  </span>
                )}
              </button>

              {/* 3. Notifications Circular Button + Dropdown */}
              <div className="relative" ref={notifRef}>
                <button
                  onClick={() => {
                    if (!isAuthenticated) {
                      navigate('/login')
                      return
                    }
                    setNotifOpen((prev) => !prev)
                    setMenuOpen(false)
                    setProfileOpen(false)
                    fetchNotifications()
                  }}
                  aria-label="Notifications"
                  title="Notifications"
                  className={circleBtnClass(notifOpen)}
                >
                  <Bell className="w-5 h-5" />
                  {unreadNotifications > 0 && (
                    <span className="absolute -top-0.5 -right-0.5 min-w-[18px] h-[18px] px-1 rounded-full bg-red-500 text-white text-[10px] font-bold flex items-center justify-center">
                      {unreadNotifications > 99 ? '99+' : unreadNotifications}
                    </span>
                  )}
                </button>

                <AnimatePresence>
                  {notifOpen && (
                    <motion.div
                      initial={{ opacity: 0, y: -8, scale: 0.97 }}
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={{ opacity: 0, y: -8, scale: 0.97 }}
                      transition={{ duration: 0.16 }}
                      className="fixed left-3 right-3 top-[64px] sm:absolute sm:left-auto sm:right-0 sm:top-full sm:mt-2 sm:w-[370px] rounded-2xl overflow-hidden z-[1250]"
                      style={{
                        background: isDark ? '#1B212E' : '#FFFFFF',
                        border: isDark ? '1px solid #2D3648' : '1px solid #D5DFEC',
                        boxShadow: isDark ? '0 20px 50px rgba(0,0,0,0.65)' : '0 20px 50px rgba(15,23,42,0.14)',
                      }}
                    >
                      <div
                        className={cn(
                          'px-4 py-3.5 flex items-center justify-between border-b',
                          isDark ? 'border-[#2D3648] bg-[#12161F]' : 'border-gray-100 bg-gray-50/80'
                        )}
                      >
                        <div className="flex items-center gap-2">
                          <Bell className="w-4 h-4 text-[#1580D8]" />
                          <span className={cn('text-sm font-bold', isDark ? 'text-white' : 'text-gray-900')}>
                            Notifications
                          </span>
                          {unreadNotifications > 0 && (
                            <span
                              className="on-brand px-2 py-0.5 rounded-full text-[10px] font-bold"
                              style={{ background: '#1580D8', color: '#FFFFFF' }}
                            >
                              {unreadNotifications} unread
                            </span>
                          )}
                        </div>
                        {unreadNotifications > 0 && (
                          <button
                            onClick={handleMarkAllRead}
                            className="text-xs font-semibold text-[#38BDF8] hover:underline flex items-center gap-1 cursor-pointer"
                          >
                            <CheckCheck className="w-3.5 h-3.5" />
                            <span>Mark all read</span>
                          </button>
                        )}
                      </div>

                      <div className={cn('max-h-[65vh] sm:max-h-96 overflow-y-auto divide-y', isDark ? 'divide-[#2D3648]' : 'divide-gray-100')}>
                        {notifications.length === 0 ? (
                          <div className="px-6 py-10 text-center">
                            <div
                              className={cn(
                                'w-11 h-11 rounded-2xl mx-auto mb-3 flex items-center justify-center',
                                isDark ? 'bg-[#242B3A] text-gray-400' : 'bg-gray-100 text-gray-400'
                              )}
                            >
                              <Bell className="w-5 h-5" />
                            </div>
                            <p className={cn('text-sm font-semibold', isDark ? 'text-white' : 'text-gray-900')}>
                              All caught up
                            </p>
                            <p className={cn('text-xs mt-1', isDark ? 'text-gray-400' : 'text-gray-500')}>
                              Real updates for bookings, messages, and escrow will appear here.
                            </p>
                          </div>
                        ) : (
                          notifications.slice(0, 10).map((n) => {
                            const nType = String(n.notification_type || '').toLowerCase()
                            const lowerTitle = String(n.title || '').toLowerCase()
                            const isMsg = lowerTitle.includes('message') || lowerTitle.includes('call')
                            const IconComp = isMsg
                              ? MessageSquare
                              : nType === 'escrow'
                              ? ShieldCheck
                              : nType === 'job'
                              ? Briefcase
                              : nType === 'security'
                              ? AlertTriangle
                              : Bell
                            const iconTone = isMsg
                              ? 'bg-blue-500/15 text-blue-400'
                              : nType === 'escrow'
                              ? 'bg-emerald-500/15 text-emerald-400'
                              : nType === 'job'
                              ? 'bg-[#1580D8]/15 text-[#38BDF8]'
                              : nType === 'security'
                              ? 'bg-red-500/15 text-red-400'
                              : 'bg-[#1580D8]/15 text-[#38BDF8]'

                            return (
                              <button
                                key={n.id}
                                onClick={() => handleMarkNotificationRead(n)}
                                className={cn(
                                  'w-full text-left px-4 py-3.5 transition-colors flex items-start gap-3 cursor-pointer group',
                                  !n.is_read
                                    ? isDark
                                      ? 'bg-[#1580D8]/12 hover:bg-[#1580D8]/20'
                                      : 'bg-blue-50/70 hover:bg-blue-50'
                                    : isDark
                                    ? 'hover:bg-white/5'
                                    : 'hover:bg-gray-50'
                                )}
                              >
                                <div className={cn('w-9 h-9 rounded-xl flex items-center justify-center flex-shrink-0 mt-0.5', iconTone)}>
                                  <IconComp className="w-4 h-4" />
                                </div>
                                <div className="min-w-0 flex-1">
                                  <div className="flex items-start justify-between gap-2">
                                    <span className={cn('text-xs font-bold leading-snug line-clamp-1', isDark ? 'text-white' : 'text-gray-900')}>
                                      {n.title}
                                    </span>
                                    {!n.is_read && (
                                      <span className="w-2 h-2 rounded-full bg-[#1580D8] flex-shrink-0 mt-1" />
                                    )}
                                  </div>
                                  <p className={cn('text-xs leading-relaxed line-clamp-2 mt-0.5', isDark ? 'text-gray-300' : 'text-gray-600')}>
                                    {n.body}
                                  </p>
                                  {n.created_at && (
                                    <span className={cn('text-[10px] mt-1.5 block font-medium', isDark ? 'text-gray-400' : 'text-gray-500')}>
                                      {formatTimeAgo(n.created_at)}
                                    </span>
                                  )}
                                </div>
                                <ChevronRight className={cn('w-4 h-4 flex-shrink-0 mt-2 opacity-40 group-hover:opacity-100 transition-all', isDark ? 'text-gray-300' : 'text-gray-500')} />
                              </button>
                            )
                          })
                        )}
                      </div>

                      <div className={cn('px-4 py-3 border-t text-center', isDark ? 'border-[#2D3648] bg-[#12161F]' : 'border-gray-100 bg-gray-50/80')}>
                        <button
                          onClick={() => {
                            setNotifOpen(false)
                            navigate('/profile?tab=notifications')
                          }}
                          className="text-xs font-bold text-[#1580D8] hover:underline cursor-pointer"
                        >
                          View All Notifications →
                        </button>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>

              {/* 4. Profile Avatar Circle (or compact Sign In button) */}
              {isAuthenticated && user ? (
                <div className="relative" ref={profileRef}>
                  <button
                    onClick={() => {
                      setProfileOpen((prev) => !prev)
                      setMenuOpen(false)
                      setNotifOpen(false)
                    }}
                    aria-label="Account"
                    title={`${user.firstName} ${user.lastName}`}
                    className="relative w-9 h-9 sm:w-10 sm:h-10 rounded-full overflow-hidden border-2 border-[#1580D8] flex-shrink-0 cursor-pointer hover:opacity-90 transition-opacity"
                  >
                    <img
                      src={user.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=${user.firstName}&backgroundColor=1580D8`}
                      alt={user.firstName}
                      className="w-full h-full object-cover"
                    />
                  </button>

                  <AnimatePresence>
                    {profileOpen && (
                      <motion.div
                        initial={{ opacity: 0, y: -6, scale: 0.97 }}
                        animate={{ opacity: 1, y: 0, scale: 1 }}
                        exit={{ opacity: 0, y: -6, scale: 0.97 }}
                        transition={{ duration: 0.15 }}
                        className="fixed left-3 right-3 top-[64px] sm:absolute sm:left-auto sm:right-0 sm:top-full sm:mt-2 sm:w-64 rounded-2xl overflow-hidden z-[1250]"
                        style={{
                          background: isDark ? '#1B212E' : '#FFFFFF',
                          border: isDark ? '1px solid #2D3648' : '1px solid #D5DFEC',
                          boxShadow: isDark ? '0 16px 40px rgba(0,0,0,0.55)' : '0 16px 40px rgba(15,23,42,0.14)',
                        }}
                      >
                        <div className={cn('px-4 py-3 border-b', isDark ? 'border-[#2D3648]' : 'border-gray-100')}>
                          <div className={cn('text-sm font-bold', isDark ? 'text-white' : 'text-gray-900')}>
                            {user.firstName} {user.lastName}
                          </div>
                          <div className={cn('text-[11px] mt-0.5 truncate', isDark ? 'text-gray-400' : 'text-gray-500')}>
                            {user.email}
                          </div>
                          {user.isVerified && (
                            <div className="flex items-center gap-1 mt-1 text-[10px] text-emerald-400 font-semibold">
                              <ShieldCheck className="w-3 h-3" /> Verified Account
                            </div>
                          )}
                        </div>

                        {[
                          { icon: User, label: 'My Profile', path: '/profile' },
                          { icon: Settings, label: 'Settings', path: '/profile?tab=settings' },
                        ].map(({ icon: Icon, label, path }) => (
                          <Link
                            key={path}
                            to={path}
                            onClick={() => setProfileOpen(false)}
                            className={cn(
                              'flex items-center gap-3 px-4 py-2.5 text-sm font-medium transition-colors',
                              isDark ? 'text-gray-200 hover:bg-white/6' : 'text-gray-700 hover:bg-gray-50'
                            )}
                          >
                            <Icon className="w-4 h-4" />
                            {label}
                          </Link>
                        ))}

                        <div className={cn('h-px mx-4', isDark ? 'bg-[#2D3648]' : 'bg-gray-100')} />

                        <button
                          onClick={() => {
                            logout()
                            setProfileOpen(false)
                            toast.success('You have been logged out')
                            navigate('/login')
                          }}
                          className="w-full flex items-center gap-3 px-4 py-2.5 text-sm font-semibold text-red-400 hover:bg-red-500/10 transition-colors cursor-pointer"
                        >
                          <LogOut className="w-4 h-4" />
                          Log Out
                        </button>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </div>
              ) : (
                <Link
                  to="/login"
                  className="px-3 sm:px-4 h-9 sm:h-10 rounded-full text-xs font-bold text-white flex items-center justify-center transition-opacity hover:opacity-90 flex-shrink-0 whitespace-nowrap"
                  style={{ background: '#1580D8' }}
                >
                  Sign In
                </Link>
              )}
            </div>
          </div>
        </div>
      </header>

      {/* Spacer for fixed header (matches safe-top + bar height on every page) */}
      <div className="h-14 sm:h-[58px] safe-top" />
    </>
  )
}
