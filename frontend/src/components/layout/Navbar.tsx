import { Link, useLocation, useNavigate } from 'react-router-dom'
import {
  Bell,
  MessageSquare,
  MapPin,
  Bot,
  Menu,
  X,
  Moon,
  Sun,
  ChevronDown,
  ChevronRight,
  LogOut,
  User,
  Settings,
  ShieldCheck,
  CheckCheck,
  Briefcase,
  AlertTriangle,
} from 'lucide-react'
import { useState, useRef, useEffect, useCallback } from 'react'
import { motion, AnimatePresence } from 'framer-motion'
import { useAppStore } from '@/stores/useAppStore'
import { useChatStore } from '@/stores/useChatStore'
import { authApi, chatApi } from '@/lib/api'
import { resolveNotificationTarget, showSystemNotification } from '@/lib/notifications'
import { cn, formatTimeAgo } from '@/lib/utils'
import toast from 'react-hot-toast'

// Primary nav items always visible on desktop
const PRIMARY_NAV = [
  { label: 'Services', path: '/services' },
  { label: 'Map', path: '/map' },
  { label: 'Live Tracker', path: '/tracking' },
  { label: 'Feed', path: '/feed' },
  { label: 'Live', path: '/live' },
  { label: 'Marketplace', path: '/marketplace' },
]

// Secondary nav items shown in "More" dropdown
const MORE_NAV = [
  { label: 'AI Trade Copilot', path: '/assistant' },
  { label: 'Get the App', path: '/app' },
  { label: 'Contact Support', path: '/contact' },
  { label: 'Post a Job', path: '/post-job' },
  { label: 'Mediation Room', path: '/mediation' },
  { label: 'Dispute History', path: '/profile?tab=disputes' },
]

const ALL_NAV = [...PRIMARY_NAV, ...MORE_NAV]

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
  const [mobileOpen, setMobileOpen] = useState(false)
  const [moreOpen, setMoreOpen] = useState(false)
  const [profileOpen, setProfileOpen] = useState(false)
  const [notifOpen, setNotifOpen] = useState(false)
  const [notifications, setNotifications] = useState<any[]>([])
  const moreRef = useRef<HTMLDivElement>(null)
  const profileRef = useRef<HTMLDivElement>(null)
  const notifRef = useRef<HTMLDivElement>(null)

  const toggleTheme = () => setTheme(theme === 'dark' ? 'light' : 'dark')
  const isDark = theme === 'dark'
  const currentPath = location.pathname

  // Load real notifications & real unread messages from backend (never show fake/read counts)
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
          // Trigger WhatsApp-style OS push notification for any brand-new unread alert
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

  // Close dropdowns when clicking outside
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (moreRef.current && !moreRef.current.contains(e.target as Node)) {
        setMoreOpen(false)
      }
      if (profileRef.current && !profileRef.current.contains(e.target as Node)) {
        setProfileOpen(false)
      }
      if (notifRef.current && !notifRef.current.contains(e.target as Node)) {
        setNotifOpen(false)
      }
    }
    document.addEventListener('mousedown', handler)
    return () => document.removeEventListener('mousedown', handler)
  }, [])

  const navbarBg = isDark
    ? 'rgba(14,10,26,0.92)'
    : 'rgba(255,255,255,0.92)'
  const navbarBorder = isDark
    ? '1px solid rgba(56, 189, 248,0.12)'
    : '1px solid rgba(21, 128, 216,0.12)'
  const navbarShadow = isDark
    ? '0 2px 20px rgba(21, 128, 216,0.15)'
    : '0 2px 20px rgba(21, 128, 216,0.08)'

  return (
    <>
      <header className="fixed top-0 left-0 right-0 z-50 safe-top">
        <div
          className="px-2.5 sm:px-4"
          style={{
            background: navbarBg,
            backdropFilter: 'blur(20px) saturate(180%)',
            WebkitBackdropFilter: 'blur(20px) saturate(180%)',
            borderBottom: navbarBorder,
            boxShadow: navbarShadow,
          }}
        >
          <div className="max-w-[1400px] mx-auto h-[60px] flex items-center gap-1.5 sm:gap-2">

            {/* ── Logo ── */}
            <Link to="/" className="flex items-center gap-2 flex-shrink-0 group mr-1 sm:mr-2">
              <div className={cn(
                'w-9 h-9 rounded-xl overflow-hidden border-[1.5px] bg-transparent flex-shrink-0',
                isDark ? 'border-white/35' : 'border-primary-500/50'
              )}>
                <img src="/logo.jpg" alt="LocalFix" className="w-full h-full object-cover group-hover:scale-105 transition-transform" />
              </div>
              <div className="hidden sm:block leading-none">
                <span className={cn('font-black text-base tracking-tight block', isDark ? 'text-white' : 'text-gray-900')}>LocalFix</span>
                <span className="text-[9px] text-primary-400 font-semibold uppercase tracking-widest">Services</span>
              </div>
            </Link>

            {/* ── Desktop Primary Nav ── */}
            <nav className="hidden lg:flex items-center gap-0.5">
              {PRIMARY_NAV.map((link) => {
                const isActive = currentPath === link.path || currentPath.startsWith(link.path + '/')
                return (
                  <Link
                    key={link.path}
                    to={link.path}
                    className={cn(
                      'px-3 py-1.5 rounded-lg text-sm font-medium transition-all duration-150',
                      isActive
                        ? 'bg-primary-700 text-white'
                        : isDark
                          ? 'text-gray-300 hover:text-white hover:bg-white/8'
                          : 'text-gray-600 hover:text-gray-900 hover:bg-gray-100'
                    )}
                  >
                    {link.label}
                  </Link>
                )
              })}

              {/* More dropdown */}
              <div className="relative" ref={moreRef}>
                <button
                  onClick={() => setMoreOpen(!moreOpen)}
                  className={cn(
                    'flex items-center gap-1 px-3 py-1.5 rounded-lg text-sm font-medium transition-all duration-150',
                    isDark ? 'text-gray-300 hover:text-white hover:bg-white/8' : 'text-gray-600 hover:text-gray-900 hover:bg-gray-100'
                  )}
                >
                  More <ChevronDown className={cn('w-3.5 h-3.5 transition-transform', moreOpen && 'rotate-180')} />
                </button>
                <AnimatePresence>
                  {moreOpen && (
                    <motion.div
                      initial={{ opacity: 0, y: -6, scale: 0.97 }}
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={{ opacity: 0, y: -6, scale: 0.97 }}
                      transition={{ duration: 0.15 }}
                      className="absolute top-full left-0 mt-1.5 w-48 rounded-xl overflow-hidden z-50"
                      style={{
                        background: isDark ? 'rgba(30,22,54,0.98)' : 'rgba(255,255,255,0.98)',
                        border: isDark ? '1px solid rgba(56, 189, 248,0.18)' : '1px solid rgba(21, 128, 216,0.15)',
                        boxShadow: isDark ? '0 16px 40px rgba(0,0,0,0.4)' : '0 16px 40px rgba(21, 128, 216,0.12)',
                      }}
                    >
                      {MORE_NAV.map((link) => (
                        <Link
                          key={link.path}
                          to={link.path}
                          onClick={() => setMoreOpen(false)}
                          className={cn(
                            'block px-4 py-2.5 text-sm font-medium transition-colors',
                            currentPath === link.path
                              ? 'bg-primary-700/20 text-primary-300'
                              : isDark
                                ? 'text-gray-300 hover:bg-white/6 hover:text-white'
                                : 'text-gray-700 hover:bg-gray-50 hover:text-gray-900'
                          )}
                        >
                          {link.label}
                        </Link>
                      ))}
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>
            </nav>

            {/* ── Spacer ── */}
            <div className="flex-1" />

            {/* ── Global Currency Switcher ── */}
            <div className="relative hidden lg:block">
              <select
                value={currency || 'USD'}
                onChange={(e) => {
                  setCurrency(e.target.value)
                  toast.success(`Currency switched to ${e.target.value}`)
                }}
                className={cn(
                  'px-2.5 py-1.5 rounded-xl text-xs font-bold transition-all outline-none cursor-pointer',
                  isDark
                    ? 'text-gray-300 hover:text-white bg-primary-700/15 border border-primary-500/20'
                    : 'text-gray-600 hover:text-gray-900 bg-primary-50 border border-primary-200'
                )}
                title="Change Global Currency"
              >
                <option value="USD" className="bg-[#242B3A] text-white">$ USD</option>
                <option value="EUR" className="bg-[#242B3A] text-white">€ EUR</option>
                <option value="GBP" className="bg-[#242B3A] text-white">£ GBP</option>
                <option value="NGN" className="bg-[#242B3A] text-white">₦ NGN</option>
                <option value="GHS" className="bg-[#242B3A] text-white">GH₵ GHS</option>
                <option value="KES" className="bg-[#242B3A] text-white">KSh KES</option>
                <option value="ZAR" className="bg-[#242B3A] text-white">R ZAR</option>
                <option value="CAD" className="bg-[#242B3A] text-white">$ CAD</option>
                <option value="AUD" className="bg-[#242B3A] text-white">$ AUD</option>
                <option value="AED" className="bg-[#242B3A] text-white">AED</option>
              </select>
            </div>

            {/* ── Location pill (md+) ── */}
            <button
              onClick={() => {
                toast.loading('Locking device GPS satellite position...', { id: 'nav-gps-sync' })
                requestGPSLocation().then((ok) => {
                  toast.dismiss('nav-gps-sync')
                  if (ok) {
                    toast.success(`Device location locked: ${useAppStore.getState().locationName}`, { icon: '📍' })
                  } else {
                    toast.error('Device GPS access was not granted. Please allow location permissions in browser settings.')
                  }
                })
              }}
              title={hasLocationSet ? `Location detected by device: ${locationName}. Click to refresh GPS.` : 'Click to detect device GPS'}
              className={cn(
                'hidden md:flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold transition-all hover:scale-105 cursor-pointer',
                !hasLocationSet
                  ? 'bg-amber-500/20 text-amber-300 border border-amber-500/40 animate-pulse shadow-[0_0_15px_rgba(245,158,11,0.3)]'
                  : isDark
                  ? 'text-gray-300 hover:text-white bg-primary-700/15 border border-primary-500/20'
                  : 'text-gray-600 hover:text-gray-900 bg-primary-50 border border-primary-200'
              )}
            >
              <MapPin className={cn('w-3.5 h-3.5 flex-shrink-0', !hasLocationSet ? 'text-amber-400 animate-bounce' : 'text-primary-400 animate-pulse')} />
              <span className="max-w-[130px] truncate">{!hasLocationSet ? 'Detecting GPS...' : locationName.split(',')[0]}</span>
            </button>

            {/* ── AI Copilot Button ── */}
            <Link
              to="/assistant"
              className={cn(
                'hidden md:flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-bold transition-all shadow-glow-sm cursor-pointer flex-shrink-0',
                isDark
                  ? 'bg-primary-700/25 hover:bg-primary-700 text-primary-300 hover:text-white border border-primary-500/30'
                  : 'bg-primary-50 hover:bg-primary-600 text-primary-700 hover:text-white border border-primary-200'
              )}
              title="Open AI Technical Diagnostic Copilot"
            >
              <img src="/logo.jpg" alt="LocalFix AI" className="w-4 h-4 rounded object-cover" />
              <span>AI Copilot</span>
            </Link>

            {/* ── Compact icon group ── */}
            <div className={cn(
              'flex items-center rounded-xl divide-x flex-shrink-0',
              isDark ? 'divide-white/8 bg-white/5 border border-white/8' : 'divide-gray-200 bg-gray-50 border border-gray-200'
            )}>
              {/* Theme toggle */}
              <button
                onClick={toggleTheme}
                aria-label={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                className={cn('p-2 rounded-l-xl transition-colors flex items-center justify-center', isDark ? 'text-gray-400 hover:text-white hover:bg-white/8' : 'text-gray-500 hover:text-gray-900 hover:bg-gray-100')}
                title={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
              >
                {isDark ? <Sun className="w-4 h-4" aria-hidden="true" /> : <Moon className="w-4 h-4" aria-hidden="true" />}
              </button>

              {/* Notifications Dropdown */}
              <div className="relative" ref={notifRef}>
                <button
                  onClick={() => {
                    if (!isAuthenticated) {
                      navigate('/login')
                      return
                    }
                    setNotifOpen((prev) => !prev)
                    fetchNotifications()
                  }}
                  aria-label="View Notifications"
                  title="View Notifications"
                  className={cn('relative p-2 transition-colors cursor-pointer flex items-center justify-center', isDark ? 'text-gray-400 hover:text-white hover:bg-white/8' : 'text-gray-500 hover:text-gray-900 hover:bg-gray-100')}
                >
                  <Bell className="w-4 h-4" aria-hidden="true" />
                  {unreadNotifications > 0 && (
                    <span className="absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full bg-red-500 text-white text-[9px] font-bold flex items-center justify-center">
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
                      className="fixed left-3 right-3 top-[66px] sm:absolute sm:left-auto sm:right-0 sm:top-full sm:mt-2 sm:w-[370px] rounded-2xl overflow-hidden z-[70]"
                      style={{
                        background: isDark ? '#1B212E' : '#FFFFFF',
                        border: isDark ? '1px solid #312654' : '1px solid #E5E7EB',
                        boxShadow: isDark ? '0 20px 50px rgba(0,0,0,0.65)' : '0 20px 50px rgba(15,23,42,0.14)',
                      }}
                    >
                      {/* Header */}
                      <div
                        className={cn(
                          'px-4 py-3.5 flex items-center justify-between border-b',
                          isDark ? 'border-[#312654] bg-[#140E26]' : 'border-gray-100 bg-gray-50/80'
                        )}
                      >
                        <div className="flex items-center gap-2">
                          <Bell className="w-4 h-4 text-primary-500" />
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
                            className="text-xs font-semibold text-primary-400 hover:text-primary-300 flex items-center gap-1 cursor-pointer"
                          >
                            <CheckCheck className="w-3.5 h-3.5" />
                            <span>Mark all read</span>
                          </button>
                        )}
                      </div>

                      {/* Notification items */}
                      <div className={cn('max-h-[65vh] sm:max-h-96 overflow-y-auto divide-y', isDark ? 'divide-[#312654]/60' : 'divide-gray-100')}>
                        {notifications.length === 0 ? (
                          <div className="px-6 py-10 text-center">
                            <div
                              className={cn(
                                'w-11 h-11 rounded-2xl mx-auto mb-3 flex items-center justify-center',
                                isDark ? 'bg-[#261B44] text-gray-400' : 'bg-gray-100 text-gray-400'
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
                              ? 'bg-primary-500/15 text-primary-400'
                              : nType === 'security'
                              ? 'bg-red-500/15 text-red-400'
                              : 'bg-primary-500/15 text-primary-400'

                            return (
                              <button
                                key={n.id}
                                onClick={() => handleMarkNotificationRead(n)}
                                className={cn(
                                  'w-full text-left px-4 py-3.5 transition-colors flex items-start gap-3 cursor-pointer group',
                                  !n.is_read
                                    ? isDark
                                      ? 'bg-primary-700/15 hover:bg-primary-700/25'
                                      : 'bg-primary-50/70 hover:bg-primary-50'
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
                                      <span className="w-2 h-2 rounded-full bg-primary-500 flex-shrink-0 mt-1" />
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
                                <ChevronRight className={cn('w-4 h-4 flex-shrink-0 mt-2 opacity-40 group-hover:opacity-100 group-hover:translate-x-0.5 transition-all', isDark ? 'text-gray-300' : 'text-gray-500')} />
                              </button>
                            )
                          })
                        )}
                      </div>

                      {/* Footer */}
                      <div className={cn('px-4 py-3 border-t text-center', isDark ? 'border-[#312654] bg-[#140E26]' : 'border-gray-100 bg-gray-50/80')}>
                        <button
                          onClick={() => {
                            setNotifOpen(false)
                            navigate('/profile?tab=notifications')
                          }}
                          className="text-xs font-bold text-primary-500 hover:text-primary-400 cursor-pointer"
                        >
                          View All Notifications →
                        </button>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>

              {/* Messages - Facebook Style Quick Dock Toggle */}
              <button
                onClick={() => {
                  if (location.pathname.startsWith('/messages') || location.pathname.startsWith('/chat')) {
                    navigate('/messages')
                    return
                  }
                  const chatStore = useChatStore.getState()
                  if (!chatStore.isOpen) {
                    chatStore.openChat()
                  } else {
                    chatStore.toggleMinimize()
                  }
                }}
                aria-label="Open Messenger Chat Box"
                title="Open Messenger Chat Box"
                className={cn('relative p-2 rounded-r-xl transition-colors cursor-pointer flex items-center justify-center', isDark ? 'text-gray-400 hover:text-white hover:bg-white/8' : 'text-gray-500 hover:text-gray-900 hover:bg-gray-100')}
              >
                <MessageSquare className="w-4 h-4" aria-hidden="true" />
                {unreadMessages > 0 && (
                  <span className="absolute -top-0.5 -right-0.5 w-4 h-4 rounded-full bg-[#2196F3] text-white text-[9px] font-bold flex items-center justify-center animate-pulse">
                    {unreadMessages}
                  </span>
                )}
              </button>
            </div>

            {/* ── Profile / Auth area ── */}
            {isAuthenticated && user ? (
              /* Logged-in: avatar + dropdown */
              <div className="relative" ref={profileRef}>
                <button
                  onClick={() => setProfileOpen(!profileOpen)}
                  className={cn(
                    'flex items-center gap-1.5 pl-1 pr-2.5 py-1 rounded-xl transition-all duration-200 border',
                    isDark
                      ? 'border-primary-500/40 hover:border-primary-400'
                      : 'border-primary-300 hover:border-primary-500 bg-primary-50'
                  )}
                  style={isDark ? { background: 'rgba(21, 128, 216,0.6)' } : {}}
                >
                  <img
                    src={user.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=${user.firstName}&backgroundColor=6D28D9`}
                    alt={user.firstName}
                    className="w-7 h-7 rounded-full object-cover border border-white/20"
                  />
                  <span className={cn('text-xs font-bold hidden sm:block', isDark ? 'text-white' : 'text-primary-700')}>
                    {user.firstName}
                  </span>
                  <ChevronDown className={cn('w-3 h-3 transition-transform', isDark ? 'text-white/70' : 'text-primary-600', profileOpen && 'rotate-180')} />
                </button>

                <AnimatePresence>
                  {profileOpen && (
                    <motion.div
                      initial={{ opacity: 0, y: -6, scale: 0.97 }}
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={{ opacity: 0, y: -6, scale: 0.97 }}
                      transition={{ duration: 0.15 }}
                      className="absolute top-full right-0 mt-1.5 w-56 rounded-2xl overflow-hidden z-50"
                      style={{
                        background: isDark ? 'rgba(30,22,54,0.98)' : 'rgba(255,255,255,0.98)',
                        border: isDark ? '1px solid rgba(56, 189, 248,0.18)' : '1px solid rgba(21, 128, 216,0.15)',
                        boxShadow: isDark ? '0 16px 40px rgba(0,0,0,0.5)' : '0 16px 40px rgba(21, 128, 216,0.12)',
                      }}
                    >
                      {/* User info header */}
                      <div className={cn('px-4 py-3 border-b', isDark ? 'border-white/8' : 'border-gray-100')}>
                        <div className={cn('text-xs font-bold', isDark ? 'text-white' : 'text-gray-900')}>
                          {user.firstName} {user.lastName}
                        </div>
                        <div className={cn('text-[10px] mt-0.5', isDark ? 'text-gray-400' : 'text-gray-500')}>{user.email}</div>
                        {user.isVerified && (
                          <div className="flex items-center gap-1 mt-1 text-[10px] text-emerald-400">
                            <ShieldCheck className="w-3 h-3" /> Verified Account
                          </div>
                        )}
                      </div>

                      {/* Menu items */}
                      {[
                        { icon: User, label: 'My Profile', path: '/profile' },
                        { icon: Settings, label: 'Settings', path: '/profile?tab=settings' },
                      ].map(({ icon: Icon, label, path }) => (
                        <Link
                          key={path}
                          to={path}
                          onClick={() => setProfileOpen(false)}
                          className={cn(
                            'flex items-center gap-3 px-4 py-2.5 text-sm transition-colors',
                            isDark ? 'text-gray-300 hover:bg-white/6 hover:text-white' : 'text-gray-700 hover:bg-gray-50 hover:text-gray-900'
                          )}
                        >
                          <Icon className="w-4 h-4" />
                          {label}
                        </Link>
                      ))}

                      <div className={cn('h-px mx-4', isDark ? 'bg-white/8' : 'bg-gray-100')} />

                      {/* Logout */}
                      <button
                        onClick={() => {
                          logout()
                          setProfileOpen(false)
                          toast.success('You have been logged out')
                          navigate('/login')
                        }}
                        className="w-full flex items-center gap-3 px-4 py-2.5 text-sm text-red-400 hover:text-red-300 hover:bg-red-500/8 transition-colors"
                      >
                        <LogOut className="w-4 h-4" />
                        Log Out
                      </button>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>
            ) : (
              /* Logged-out: Sign In + Register buttons */
              <div className="flex items-center gap-2">
                <Link
                  to="/login"
                  className={cn(
                    'px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors',
                    isDark ? 'text-gray-300 hover:text-white hover:bg-white/8' : 'text-gray-700 hover:text-gray-900 hover:bg-gray-100'
                  )}
                >
                  Sign In
                </Link>
                <Link
                  to="/register"
                  className="hidden sm:flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold text-white transition-all"
                  style={{ background: '#1580D8' }}
                >
                  Get Started
                </Link>
              </div>
            )}

            {/* ── Mobile hamburger ── */}
            <button
              aria-label={mobileOpen ? 'Close navigation menu' : 'Open navigation menu'}
              aria-expanded={mobileOpen}
              className={cn('lg:hidden p-2 rounded-xl transition-colors flex items-center justify-center flex-shrink-0', isDark ? 'text-gray-400 hover:text-white' : 'text-gray-600 hover:text-gray-900')}
              onClick={() => setMobileOpen(!mobileOpen)}
            >
              {mobileOpen ? <X className="w-5 h-5" aria-hidden="true" /> : <Menu className="w-5 h-5" aria-hidden="true" />}
            </button>
          </div>
        </div>

        {/* ── Mobile menu ── */}
        <AnimatePresence>
          {mobileOpen && (
            <motion.div
              initial={{ opacity: 0, height: 0 }}
              animate={{ opacity: 1, height: 'auto' }}
              exit={{ opacity: 0, height: 0 }}
              className="lg:hidden overflow-y-auto overscroll-contain max-h-[calc(100dvh-60px)]"
              style={{
                background: isDark ? 'rgba(14,10,26,0.98)' : 'rgba(255,255,255,0.98)',
                backdropFilter: 'blur(20px)',
                borderBottom: isDark ? '1px solid rgba(56, 189, 248,0.12)' : '1px solid rgba(21, 128, 216,0.1)',
              }}
            >
              <nav aria-label="Mobile navigation" className="max-w-[1400px] mx-auto px-4 pt-3 pb-8 flex flex-col gap-1">
                {ALL_NAV.map((link) => (
                  <Link
                    key={link.path}
                    to={link.path}
                    onClick={() => setMobileOpen(false)}
                    className={cn(
                      'px-4 py-3 rounded-xl text-sm font-medium transition-colors',
                      currentPath === link.path
                        ? 'bg-primary-700 text-white'
                        : isDark
                          ? 'text-gray-300 hover:bg-white/8 hover:text-white'
                          : 'text-gray-700 hover:bg-gray-100 hover:text-gray-900'
                    )}
                  >
                    {link.label}
                  </Link>
                ))}
                <div className={cn('h-px my-1', isDark ? 'bg-white/8' : 'bg-gray-100')} />
                {/* Mobile Currency Switcher */}
                <div className="flex items-center justify-between gap-3 px-4 py-2">
                  <span className={cn('text-xs font-semibold', isDark ? 'text-gray-400' : 'text-gray-600')}>Currency</span>
                  <select
                    value={currency || 'USD'}
                    onChange={(e) => {
                      setCurrency(e.target.value)
                      toast.success(`Currency switched to ${e.target.value}`)
                    }}
                    className={cn(
                      'px-3 py-1.5 rounded-xl text-xs font-bold outline-none cursor-pointer',
                      isDark
                        ? 'text-white bg-primary-700/20 border border-primary-500/30'
                        : 'text-gray-900 bg-primary-50 border border-primary-200'
                    )}
                    aria-label="Change Global Currency"
                  >
                    <option value="USD" className="bg-[#242B3A] text-white">$ USD</option>
                    <option value="EUR" className="bg-[#242B3A] text-white">€ EUR</option>
                    <option value="GBP" className="bg-[#242B3A] text-white">£ GBP</option>
                    <option value="NGN" className="bg-[#242B3A] text-white">₦ NGN</option>
                    <option value="CAD" className="bg-[#242B3A] text-white">$ CAD</option>
                    <option value="AUD" className="bg-[#242B3A] text-white">$ AUD</option>
                    <option value="KES" className="bg-[#242B3A] text-white">KSh KES</option>
                  </select>
                </div>
                <button
                  onClick={() => {
                    setMobileOpen(false)
                    setLocationPromptOpen(true)
                  }}
                  className={cn(
                    'w-full flex items-center justify-between px-4 py-2.5 rounded-xl text-sm font-semibold transition-all cursor-pointer',
                    !hasLocationSet
                      ? 'text-amber-300 bg-amber-500/20 border border-amber-500/40 animate-pulse'
                      : isDark
                      ? 'text-primary-300 bg-primary-700/15 border border-primary-500/20'
                      : 'text-primary-700 bg-primary-50 border border-primary-200'
                  )}
                >
                  <div className="flex items-center gap-2 truncate">
                    <MapPin className={cn("w-4 h-4 flex-shrink-0", !hasLocationSet ? "text-amber-400 animate-bounce" : "text-primary-400")} />
                    <span className="truncate">{!hasLocationSet ? 'Turn On Location' : locationName}</span>
                  </div>
                  <span className="text-xs text-primary-400 font-normal">Change</span>
                </button>
                {/* Auth links in mobile menu */}
                <div className={cn('h-px my-1', isDark ? 'bg-white/8' : 'bg-gray-100')} />
                {isAuthenticated && user ? (
                  <button
                    onClick={() => {
                      logout()
                      setMobileOpen(false)
                      toast.success('You have been logged out')
                      navigate('/login')
                    }}
                    className="flex items-center gap-2 px-4 py-3 rounded-xl text-sm text-red-400 hover:bg-red-500/10 transition-colors"
                  >
                    <LogOut className="w-4 h-4" />
                    Log Out
                  </button>
                ) : (
                  <div className="flex flex-col gap-2 pt-1">
                    <Link to="/login" onClick={() => setMobileOpen(false)}
                      className={cn('px-4 py-3 rounded-xl text-sm font-medium text-center transition-colors',
                        isDark ? 'text-gray-300 bg-white/5 hover:bg-white/10' : 'text-gray-700 bg-gray-100 hover:bg-gray-200')}>
                      Sign In
                    </Link>
                    <Link to="/register" onClick={() => setMobileOpen(false)}
                      className="px-4 py-3 rounded-xl text-sm font-bold text-white text-center"
                      style={{ background: '#1580D8' }}>
                      Create Free Account
                    </Link>
                  </div>
                )}
              </nav>
            </motion.div>
          )}
        </AnimatePresence>
      </header>

      {/* Spacer for fixed header */}
      <div className="h-[60px]" />
    </>
  )
}
