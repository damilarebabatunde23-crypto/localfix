import { Routes, Route, useLocation, Navigate } from 'react-router-dom'
import { useEffect } from 'react'
import { useAppStore } from '@/stores/useAppStore'
import { useChatStore } from '@/stores/useChatStore'
import { authApi } from '@/lib/api'
import { mapApiUser } from '@/lib/session'

// Layout
import Navbar from '@/components/layout/Navbar'
import MobileBottomNav from '@/components/layout/MobileBottomNav'
import Footer from '@/components/layout/Footer'
import FacebookChatDock from '@/components/chat/FacebookChatDock'
import AIAssistantPopup from '@/components/ai/AIAssistantPopup'
import ActiveCallModal from '@/components/chat/ActiveCallModal'
import IncomingCallModal from '@/components/chat/IncomingCallModal'
import LocationPromptModal from '@/components/location/LocationPromptModal'
import PageTransition from '@/components/ui/PageTransition'
import ScrollProgressBar from '@/components/ui/ScrollProgressBar'

// Pages
import HomePage from '@/pages/HomePage'
import ExploreMapPage from '@/pages/ExploreMapPage'
import VideoFeedPage from '@/pages/VideoFeedPage'
import LiveStreamPage from '@/pages/LiveStreamPage'
import { registerNotificationServiceWorker, requestBrowserNotificationPermission } from '@/lib/notifications'
import MarketplacePage from '@/pages/MarketplacePage'
import AuthPage from '@/pages/AuthPage'
import WorkerProfilePage from '@/pages/WorkerProfilePage'
import ChatPage from '@/pages/ChatPage'
import BookingPage from '@/pages/BookingPage'
import TrackingPage from '@/pages/TrackingPage'
import ProfilePage from '@/pages/ProfilePage'
import EscrowFundPage from '@/pages/EscrowFundPage'
import EscrowSettlementPage from '@/pages/EscrowSettlementPage'
import DisputeMediationPage from '@/pages/DisputeMediationPage'
import LiveMediationRoomPage from '@/pages/LiveMediationRoomPage'
import IndependentAuditPage from '@/pages/IndependentAuditPage'
import AppDownloadPage from '@/pages/AppDownloadPage'
import ContactPage from '@/pages/ContactPage'
import PrivacyPolicyPage from '@/pages/PrivacyPolicyPage'
import TermsPage from '@/pages/TermsPage'
import NotFoundPage from '@/pages/NotFoundPage'

// Pages that should NOT render the standard footer
const NO_FOOTER_ROUTES = ['/feed', '/messages', '/chat']
// Full-height pages (no footer, different layout)
const FULL_HEIGHT_ROUTES = ['/messages', '/chat']

function AssistantPopupRedirect() {
  useEffect(() => {
    useAppStore.getState().openAIPopup()
  }, [])
  return <Navigate to="/" replace />
}

function AdminBackendRedirect() {
  useEffect(() => {
    window.location.replace('https://api.localfixglobal.com/admin/')
  }, [])
  return (
    <div className="min-h-dvh flex items-center justify-center p-6 text-center text-sm text-slate-500">
      Redirecting to LocalFix Admin (`https://api.localfixglobal.com/admin/`)...
    </div>
  )
}

export default function App() {
  const { theme } = useAppStore()
  const location = useLocation()

  // Apply theme class on mount & change
  useEffect(() => {
    const root = document.documentElement
    if (theme === 'dark') root.classList.add('dark')
    else root.classList.remove('dark')
  }, [theme])

  // Ensure chat dock & AI popup always start closed on site entry so users land cleanly on Home
  useEffect(() => {
    useChatStore.getState().closeChat()
    useAppStore.getState().closeAIPopup()
    useAppStore.getState().requestGPSLocation().catch(() => {})
    registerNotificationServiceWorker()
    requestBrowserNotificationPermission()
  }, [])

  // Reload the saved profile from the database whenever the site opens, so name,
  // phone, photo, role and location always come from the server (works on any
  // device and after the browser cache is cleared).
  useEffect(() => {
    const { isAuthenticated, accessToken } = useAppStore.getState()
    if (!isAuthenticated || !accessToken) return
    let cancelled = false
    authApi
      .getProfile()
      .then((profile) => {
        if (!cancelled && profile?.id) useAppStore.getState().setUser(mapApiUser(profile))
      })
      .catch(() => {})
    return () => {
      cancelled = true
    }
  }, [])

  // Scroll smoothly to top and keep <link rel="canonical"> in sync on route navigation
  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior })
    const canonical = document.querySelector<HTMLLinkElement>('link[rel="canonical"]')
    if (canonical) {
      const cleanPath = location.pathname === '/' ? '/' : location.pathname.replace(/\/+$/, '')
      canonical.href = `https://localfixglobal.com${cleanPath}`
    }
  }, [location.pathname])

  const showFooter = !NO_FOOTER_ROUTES.some((r) => location.pathname.startsWith(r))
  const isFullHeight = FULL_HEIGHT_ROUTES.some((r) => location.pathname.startsWith(r))
  const isDedicatedChatPage = location.pathname.startsWith('/messages') || location.pathname.startsWith('/chat')
  const isAuthRoute = location.pathname.startsWith('/login') || location.pathname.startsWith('/register')
  const isServicePage = location.pathname === '/' || location.pathname === '/services'

  return (
    <div className={`min-h-screen min-h-[100dvh] w-full max-w-[100vw] overflow-x-clip ${isFullHeight ? 'h-screen h-[100dvh] flex flex-col overflow-hidden' : ''}`}>
      {!isFullHeight && <ScrollProgressBar />}
      <Navbar />

      <main className={isFullHeight ? 'flex-1 min-h-0 overflow-hidden' : !showFooter && !isDedicatedChatPage ? 'pb-20 md:pb-0' : ''}>
        <PageTransition key={location.pathname} className={isFullHeight ? 'h-full' : ''}>
          <Routes location={location}>
          <Route path="/" element={<HomePage />} />
          <Route path="/services" element={<HomePage />} />
          <Route path="/map" element={<ExploreMapPage />} />
          <Route path="/feed" element={<VideoFeedPage />} />
          <Route path="/live" element={<LiveStreamPage />} />
          <Route path="/marketplace" element={<MarketplacePage />} />
          <Route path="/marketplace/:id" element={<MarketplacePage />} />
          <Route path="/login" element={<AuthPage />} />
          <Route path="/register" element={<AuthPage />} />
          <Route path="/workers/:id" element={<WorkerProfilePage />} />
          <Route path="/users/:id" element={<WorkerProfilePage />} />
          <Route path="/book/:workerId" element={<BookingPage />} />
          <Route path="/booking/:bookingCode" element={<BookingPage />} />
          <Route path="/tracking" element={<TrackingPage />} />
          <Route path="/tracking/:bookingCode" element={<TrackingPage />} />
          <Route path="/escrow/fund" element={<EscrowFundPage />} />
          <Route path="/escrow/fund/:id" element={<EscrowFundPage />} />
          <Route path="/escrow/settlement" element={<EscrowSettlementPage />} />
          <Route path="/escrow/settlement/:id" element={<EscrowSettlementPage />} />
          <Route path="/disputes" element={<DisputeMediationPage />} />
          <Route path="/disputes/:id" element={<DisputeMediationPage />} />
          <Route path="/mediation" element={<DisputeMediationPage />} />
          <Route path="/mediation/room" element={<LiveMediationRoomPage />} />
          <Route path="/mediation/room/:id" element={<LiveMediationRoomPage />} />
          <Route path="/mediation/audit" element={<IndependentAuditPage />} />
          <Route path="/disputes/:id/audit" element={<IndependentAuditPage />} />
          <Route path="/messages" element={<ChatPage />} />
          <Route path="/messages/new" element={<ChatPage />} />
          <Route path="/chat" element={<ChatPage />} />
          <Route path="/chat/:id" element={<ChatPage />} />
          <Route path="/assistant" element={<AssistantPopupRedirect />} />
          <Route path="/profile" element={<ProfilePage />} />
          <Route path="/app" element={<AppDownloadPage />} />
          <Route path="/download" element={<AppDownloadPage />} />
          <Route path="/contact" element={<ContactPage />} />
          <Route path="/support" element={<ContactPage />} />
          <Route path="/privacy" element={<PrivacyPolicyPage />} />
          <Route path="/privacy-policy" element={<PrivacyPolicyPage />} />
          <Route path="/terms" element={<TermsPage />} />
          <Route path="/terms-of-service" element={<TermsPage />} />
          <Route path="/post-job" element={<HomePage />} />
          <Route path="/create" element={<VideoFeedPage />} />
          <Route path="/admin" element={<AdminBackendRedirect />} />
          <Route path="/admin/*" element={<AdminBackendRedirect />} />
          <Route path="*" element={<NotFoundPage />} />
          </Routes>
        </PageTransition>
      </main>

      {/* Global Facebook-style Messenger Dock (hidden on dedicated /chat, /messages, auth, and Services page) */}
      {!isDedicatedChatPage && !isAuthRoute && !isServicePage && <FacebookChatDock />}

      {/* Global Resizable LocalFix AI Popup */}
      <AIAssistantPopup />

      {/* Global Interactive Audio & Video Call Modal */}
      <ActiveCallModal />

      {/* Global Incoming Call Alert & Answer Modal */}
      <IncomingCallModal />

      {/* Global Location Activation Modal (prompts every user to turn on location) */}
      <LocationPromptModal />

      {showFooter && <Footer />}
      {!isDedicatedChatPage && <MobileBottomNav />}
    </div>
  )
}
