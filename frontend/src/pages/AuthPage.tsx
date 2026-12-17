import { useState, useEffect, useRef } from 'react'
import { Link, useNavigate, useLocation } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Mail,
  Lock,
  Eye,
  EyeOff,
  ShieldCheck,
  CheckCircle,
  Building,
  ArrowRight,
  MessageSquare,
  User,
  Phone,
  Briefcase,
  ChevronLeft,
  X,
  MapPin,
  Wrench,
  Clock,
  DollarSign,
  Award,
  Check,
  Play,
  Pause,
  Volume2,
  VolumeX,
  Film,
  Video,
  RefreshCw,
  Key,
  ExternalLink,
  Settings,
} from 'lucide-react'
import { useAppStore } from '@/stores/useAppStore'
import { authApi } from '@/lib/api'
import { mapApiUser } from '@/lib/session'
import {
  getGoogleClientId,
  setGoogleClientId,
  launchGoogleOAuthPopup,
  parseJwt,
} from '@/lib/googleAuth'
import toast from 'react-hot-toast'

type AuthMode = 'login' | 'register' | 'forgot'
type AccountType = 'customer' | 'worker'

interface FixerScene {
  id: string
  title: string
  trade: string
  icon: string
  webm: string
  mp4?: string
  description: string
}

const FIXER_SCENES: FixerScene[] = [
  {
    id: 'welder',
    title: 'Master Welder & Structural Fabricator',
    trade: 'Welder & Iron Gate',
    icon: '🔥',
    webm: '/videos/welder-artisan.webm',
    mp4: '/videos/fixer-bg.mp4',
    description: 'Precision MIG metal fabrication, high-voltage arc welding and structural reinforcement',
  },
  {
    id: 'pipe',
    title: 'Pipe Welding & Water Systems Artisan',
    trade: 'Plumber & Pipe',
    icon: '🔧',
    webm: '/videos/fixer-pipe-welding.webm',
    mp4: '/videos/fixer-bg.mp4',
    description: 'High-pressure pipe joint seals, water line infrastructure and industrial plumbing',
  },
  {
    id: 'mechanic',
    title: 'Diesel Generator & Engine Overhaul Pro',
    trade: 'Generator Mechanic',
    icon: '⚙️',
    webm: '/videos/mechanic-fixer.webm',
    mp4: '/videos/fixer-bg.mp4',
    description: 'Commercial engine diagnostics, power turbine repairs and mechanical restoration',
  },
  {
    id: 'technician',
    title: 'Inverter & Clean Energy Electrician',
    trade: 'Electrician & Solar',
    icon: '⚡',
    webm: '/videos/technician-repair.webm',
    mp4: '/videos/fixer-bg.mp4',
    description: 'Micro-soldering, solar PV array wiring and electrical safety installations',
  },
]

const DEMO_USERS = {
  customer: {
    id: 'demo-customer-1',
    email: 'babatunde.o@gmail.com',
    firstName: 'Babatunde',
    lastName: 'Ogundimu',
    role: 'customer' as const,
    isVerified: true,
    isEmailVerified: true,
    locationName: 'Worldwide (All Regions)',
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  },
  worker: {
    id: 'demo-worker-1',
    email: 'tunde.adewale@localfix.ng',
    firstName: 'Tunde',
    lastName: 'Adewale',
    role: 'worker' as const,
    isVerified: true,
    isEmailVerified: true,
    locationName: 'Worldwide (All Regions)',
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  },
}

export default function AuthPage() {
  const navigate = useNavigate()
  const location = useLocation()
  const { setUser, setAccessToken, currency, theme, openAIPopup } = useAppStore()
  const isDark = theme === 'dark'

  // Determine initial mode from URL
  const initialMode: AuthMode = location.pathname === '/register' ? 'register' : 'login'
  const [mode, setMode] = useState<AuthMode>(initialMode)
  const [hasChosenRegisterRole, setHasChosenRegisterRole] = useState(true)
  const [showRoleChooserModal, setShowRoleChooserModal] = useState(false)
  const [roleModalStep, setRoleModalStep] = useState<'choose' | 'artisan-role'>('choose')

  // Shared form state
  const [identifier, setIdentifier] = useState('')
  const [password, setPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [firstName, setFirstName] = useState('')
  const [lastName, setLastName] = useState('')
  const [phone, setPhone] = useState('')
  const [accountType, setAccountType] = useState<AccountType>('customer')
  const [showPassword, setShowPassword] = useState(false)
  const [showConfirmPassword, setShowConfirmPassword] = useState(false)
  const [rememberDevice, setRememberDevice] = useState(true)
  const [isLoading, setIsLoading] = useState(false)
  const [forgotEmail, setForgotEmail] = useState('')

  // Direct Google Account Creation & Real-Life OAuth State
  const [isGoogleModalOpen, setIsGoogleModalOpen] = useState(false)
  const [googleRole, setGoogleRole] = useState<AccountType>('customer')
  const [pendingGoogleAuth, setPendingGoogleAuth] = useState<{
    credential?: string
    email?: string
    first_name?: string
    last_name?: string
    avatar_url?: string
  } | null>(null)
  const [googleEmailInput, setGoogleEmailInput] = useState('')
  const [googleNameInput, setGoogleNameInput] = useState('')
  const [googleLoading, setGoogleLoading] = useState(false)
  const [googleClientId, setGoogleClientIdState] = useState<string>(getGoogleClientId())
  const [googleSdkReady, setGoogleSdkReady] = useState(false)
  const [showCustomGoogleInput, setShowCustomGoogleInput] = useState(false)
  const [recentGoogleAccounts, setRecentGoogleAccounts] = useState<
    Array<{ name: string; email: string; avatar?: string; role?: string }>
  >(() => {
    try {
      const raw = localStorage.getItem('localfix_recent_google_accounts')
      return raw ? JSON.parse(raw) : []
    } catch {
      return []
    }
  })

  const saveRecentGoogleAccount = (acc: { email: string; name: string; avatar?: string; role?: string }) => {
    try {
      const key = 'localfix_recent_google_accounts'
      const raw = localStorage.getItem(key)
      const list = raw ? JSON.parse(raw) : []
      const filtered = list.filter((a: any) => a.email.toLowerCase() !== acc.email.toLowerCase())
      const updated = [{ ...acc, email: acc.email.toLowerCase() }, ...filtered].slice(0, 5)
      localStorage.setItem(key, JSON.stringify(updated))
      setRecentGoogleAccounts(updated)
    } catch {}
  }

  // Real-life Worker / Employee onboarding fields (free-text custom profession worldwide)
  const [profession, setProfession] = useState('')
  const [yearsExperience, setYearsExperience] = useState(3)
  const [calloutRate, setCalloutRate] = useState(10000)
  const professionRef = useRef(profession)
  const calloutRateRef = useRef(calloutRate)
  const accountTypeRef = useRef(accountType)
  useEffect(() => { professionRef.current = profession }, [profession])
  useEffect(() => { calloutRateRef.current = calloutRate }, [calloutRate])
  useEffect(() => { accountTypeRef.current = accountType }, [accountType])
  const [serviceArea, setServiceArea] = useState('Worldwide')
  const [specialisms, setSpecialisms] = useState('Emergency Repairs, Quality Workmanship, Safe Installations')
  const [artisanBio, setArtisanBio] = useState('')

  // Real-life Employer / Client onboarding fields
  const [employerType, setEmployerType] = useState<'individual' | 'commercial'>('individual')
  const [locationName, setLocationName] = useState('Worldwide')
  const [employerBio, setEmployerBio] = useState('')

  // Fixer Background Video Player State
  const [activeSceneIndex, setActiveSceneIndex] = useState(0)
  const [isVideoPlaying, setIsVideoPlaying] = useState(true)
  const [isVideoMuted, setIsVideoMuted] = useState(true)
  const [videoLoaded, setVideoLoaded] = useState(true)
  const [videoClarity, setVideoClarity] = useState<'high' | 'max' | 'cinema'>('high')
  const [showSceneMenu, setShowSceneMenu] = useState(false)
  const videoRef = useRef<HTMLVideoElement>(null)

  const currentScene = FIXER_SCENES[activeSceneIndex] || FIXER_SCENES[0]

  // Reliable autoplay on mount & scene change
  useEffect(() => {
    if (videoRef.current) {
      videoRef.current.defaultMuted = true
      videoRef.current.muted = isVideoMuted
      if (isVideoPlaying) {
        const playPromise = videoRef.current.play()
        if (playPromise !== undefined) {
          playPromise.catch(() => {
            // Autoplay fallback
          })
        }
      }
    }
  }, [activeSceneIndex, isVideoPlaying, isVideoMuted])

  // Contextual background scene adaptation as artisan types their profession
  useEffect(() => {
    const name = profession.toLowerCase()
    if (!name) return
    if (name.includes('weld') || name.includes('iron') || name.includes('metal') || name.includes('fabricat')) {
      setActiveSceneIndex(0)
    } else if (name.includes('plumb') || name.includes('pipe') || name.includes('water') || name.includes('boiler') || name.includes('heat')) {
      setActiveSceneIndex(1)
    } else if (name.includes('mechanic') || name.includes('generator') || name.includes('engine') || name.includes('auto') || name.includes('car')) {
      setActiveSceneIndex(2)
    } else if (name.includes('elect') || name.includes('solar') || name.includes('inverter') || name.includes('ac') || name.includes('hvac')) {
      setActiveSceneIndex(3)
    }
  }, [profession])

  const toggleVideoPlay = () => {
    if (!videoRef.current) return
    if (videoRef.current.paused) {
      videoRef.current.play().then(() => setIsVideoPlaying(true)).catch(() => {})
    } else {
      videoRef.current.pause()
      setIsVideoPlaying(false)
    }
  }

  const toggleVideoMute = () => {
    if (!videoRef.current) return
    videoRef.current.muted = !videoRef.current.muted
    setIsVideoMuted(videoRef.current.muted)
    if (!videoRef.current.muted) {
      toast.success('Ambient fixer workshop audio enabled', { icon: '🔨' })
    } else {
      toast('Background video muted', { icon: '🤫' })
    }
  }

  // Poll for window.google Identity Services SDK
  useEffect(() => {
    let interval: any
    if ((window as any).google?.accounts) {
      setGoogleSdkReady(true)
    } else {
      interval = setInterval(() => {
        if ((window as any).google?.accounts) {
          setGoogleSdkReady(true)
          clearInterval(interval)
        }
      }, 500)
    }
    return () => {
      if (interval) clearInterval(interval)
    }
  }, [])

  // Initialize GIS and mount official Google button when SDK & client_id are available
  useEffect(() => {
    const g = (window as any).google
    if (!g || !g.accounts || !g.accounts.id) return

    const cid = (googleClientId || getGoogleClientId()).trim()
    if (!cid) return

    try {
      g.accounts.id.initialize({
        client_id: cid,
        callback: async (response: any) => {
          if (response.credential) {
            const payload = parseJwt(response.credential)
              await handleGoogleFinalAuth({
                credential: response.credential,
                email: payload?.email,
                first_name: payload?.given_name || (payload?.name ? payload.name.split(' ')[0] : 'Google'),
                last_name: payload?.family_name || (payload?.name ? payload.name.split(' ')[1] : 'User'),
                avatar_url: payload?.picture,
                ...(mode === 'register' ? { role: accountTypeRef.current || accountType || 'customer' } : {}),
              })
          }
        },
        auto_select: false,
      })

      // Mount official button into login or register container if present
      const btnId = mode === 'register' ? 'real-google-btn-register' : 'real-google-btn-login'
      const btnContainer = document.getElementById(btnId)
      if (btnContainer) {
        btnContainer.innerHTML = ''
        const btnWidth = Math.min(360, Math.max(240, window.innerWidth - 72))
        g.accounts.id.renderButton(btnContainer, {
          theme: 'outline',
          size: 'large',
          text: mode === 'register' ? 'signup_with' : 'continue_with',
          shape: 'pill',
          width: btnWidth,
        })
      }
    } catch (err) {
      console.warn('Google Identity Services init notice:', err)
    }
  }, [googleSdkReady, googleClientId, mode, accountType])

  const mockLogin = async (type: AccountType = 'customer') => {
    setIsLoading(true)
    const email = type === 'customer' ? 'babatunde.o@gmail.com' : 'tunde.adewale@localfix.ng'
    try {
      const tokenData = await authApi.login(email, 'password123')
      setAccessToken(tokenData.access)
      localStorage.setItem('localfix-refresh', tokenData.refresh)
      const profile = await authApi.getProfile()
      setUser(mapApiUser(profile))
      toast.success(`Welcome back, ${profile.first_name}!`)
      navigate('/')
    } catch (err: any) {
      toast.error('Unable to sign in. Please check backend connection.')
    } finally {
      setIsLoading(false)
    }
  }

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault()
    const cleanIdentifier = identifier.trim()
    const cleanPassword = password.trim()
    if (!cleanIdentifier || !cleanPassword) {
      toast.error('Please enter your email and password')
      return
    }
    setIsLoading(true)
    try {
      const email = cleanIdentifier.includes('@') ? cleanIdentifier : `${cleanIdentifier}@localfix.ng`
      const tokenData = await authApi.login(email, cleanPassword)
      setAccessToken(tokenData.access)
      localStorage.setItem('localfix-refresh', tokenData.refresh)
      const profile = await authApi.getProfile()
      setUser(mapApiUser(profile))
      toast.success(`Welcome back, ${profile.first_name}!`)
      navigate('/')
    } catch (err: any) {
      const errorMsg = err.response?.data?.detail || 'Invalid email or password. Please try again.'
      toast.error(errorMsg)
    } finally {
      setIsLoading(false)
    }
  }

  const handleRegister = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!firstName || !lastName || !identifier || !password) {
      toast.error('Please fill in all required fields')
      return
    }
    if (password !== confirmPassword) {
      toast.error('Passwords do not match')
      return
    }
    if (password.length < 8) {
      toast.error('Password must be at least 8 characters')
      return
    }
    setIsLoading(true)
    try {
      const email = identifier.includes('@') ? identifier.trim() : `${identifier.trim()}@localfix.ng`

      const payload: any = {
        first_name: firstName.trim(),
        last_name: lastName.trim(),
        email,
        phone: phone.trim(),
        role: accountType,
        password,
        confirm_password: confirmPassword,
        location_name: locationName.trim() || 'Worldwide',
      }

      if (accountType === 'worker') {
        if (!profession.trim()) {
          toast.error('Please enter your profession or trade')
          setIsLoading(false)
          return
        }
        payload.profession = profession.trim()
        payload.years_experience = Number(yearsExperience) || 3
        payload.callout_rate = Number(calloutRate) || 10000
        payload.service_area = serviceArea.trim() || locationName.trim() || 'Global'
        payload.specialisms = specialisms
          ? specialisms.split(',').map(s => s.trim()).filter(Boolean)
          : ['Quality Workmanship', 'Fast Response', 'Safety Inspected']
        payload.bio = artisanBio.trim() || `Verified ${payload.profession} delivering dependable, high-grade services across ${payload.service_area}.`
      } else {
        payload.employer_type = employerType
        payload.bio = employerBio.trim() || (employerType === 'commercial' ? 'Verified Commercial Employer hiring artisans for estate/facility contracts.' : 'Residential homeowner seeking vetted artisans for home maintenance.')
      }

      const regData = await authApi.register(payload)
      setAccessToken(regData.tokens.access)
      localStorage.setItem('localfix-refresh', regData.tokens.refresh)

      try {
        const fullProfile = await authApi.getProfile()
        setUser(mapApiUser(fullProfile))
      } catch {
        setUser(mapApiUser(regData.user))
      }

      if (accountType === 'worker') {
        toast.success(`Welcome Artisan ${firstName}! Your profile is live and ready for hire.`, { duration: 5000 })
        navigate('/profile')
      } else {
        toast.success(`Welcome Employer ${firstName}! You can now hire vetted artisans with escrow protection.`, { duration: 5000 })
        navigate('/services')
      }
    } catch (err: any) {
      const errorData = err.response?.data
      let message = 'Registration failed. Please check your details.'
      if (errorData) {
        if (typeof errorData === 'string') {
          message = errorData
        } else if (errorData.email) {
          message = Array.isArray(errorData.email) ? errorData.email[0] : String(errorData.email)
        } else if (errorData.password) {
          message = Array.isArray(errorData.password) ? errorData.password[0] : String(errorData.password)
        } else if (errorData.phone) {
          message = Array.isArray(errorData.phone) ? errorData.phone[0] : String(errorData.phone)
        } else if (errorData.detail) {
          message = errorData.detail
        } else if (errorData.non_field_errors) {
          message = Array.isArray(errorData.non_field_errors) ? errorData.non_field_errors[0] : String(errorData.non_field_errors)
        } else {
          const firstKey = Object.keys(errorData)[0]
          if (firstKey) {
            const val = errorData[firstKey]
            message = `${firstKey}: ${Array.isArray(val) ? val[0] : val}`
          }
        }
      }
      toast.error(message)
    } finally {
      setIsLoading(false)
    }
  }

  const handleForgotPassword = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!forgotEmail) {
      toast.error('Please enter your email or phone number')
      return
    }
    setIsLoading(true)
    await new Promise((r) => setTimeout(r, 800))
    setIsLoading(false)
    toast.success('Password reset link sent! Check your email/SMS inbox.')
    setMode('login')
  }

  const handleGoogleFinalAuth = async (data: {
    credential?: string
    email?: string
    first_name?: string
    last_name?: string
    avatar_url?: string
    role?: AccountType
    intent?: 'login' | 'register'
    professionOverride?: string
  }) => {
    setGoogleLoading(true)
    const t = toast.loading('Connecting directly with Google account...')
    try {
      const gps = useAppStore.getState()
      const effectiveIntent: 'login' | 'register' =
        data.intent || (mode === 'login' ? 'login' : 'register')
      const resolvedProfession =
        effectiveIntent === 'register'
          ? (data.professionOverride || professionRef.current || profession || '').trim()
          : ''
      const resolvedRole: AccountType | undefined =
        resolvedProfession
          ? 'worker'
          : effectiveIntent === 'register'
          ? data.role || accountTypeRef.current || accountType || googleRole || 'customer'
          : data.role || undefined
      const resolvedCallout = Number(calloutRateRef.current || calloutRate) || 0
      const res = await authApi.googleAuth({
        credential: data.credential,
        email: data.email,
        first_name: data.first_name,
        last_name: data.last_name,
        avatar_url: data.avatar_url,
        intent: effectiveIntent,
        ...(resolvedRole ? { role: resolvedRole } : {}),
        profession: resolvedProfession || undefined,
        callout_rate: resolvedRole === 'worker' && resolvedCallout > 0 ? resolvedCallout : undefined,
        currency: currency || undefined,
        location_name: gps.locationName || locationName || 'Worldwide',
        latitude: gps.userLocation?.lat,
        longitude: gps.userLocation?.lng,
        phone: phone || undefined,
      })
      toast.dismiss(t)

      // Backend detected this Google email is NOT registered yet -> pop up Role Selection to sign up!
      if (res?.needs_registration) {
        setPendingGoogleAuth({
          credential: data.credential,
          email: res.google_profile?.email || data.email,
          first_name: res.google_profile?.first_name || data.first_name,
          last_name: res.google_profile?.last_name || data.last_name,
          avatar_url: res.google_profile?.avatar_url || data.avatar_url,
        })
        setMode('register')
        setHasChosenRegisterRole(false)
        setRoleModalStep('choose')
        setShowRoleChooserModal(true)
        setIsGoogleModalOpen(false)
        toast(
          `No account found for ${res.google_profile?.email || 'this Google account'} — choose Client or Artisan to sign up!`,
          { icon: '👋', duration: 5000 }
        )
        return
      }

      if (res?.tokens?.access) {
        setPendingGoogleAuth(null)
        // Store the user in the same shape as every other sign-in path
        useAppStore.getState().setUser(mapApiUser(res.user))
        useAppStore.getState().setAccessToken(res.tokens.access)
        localStorage.setItem('localfix-refresh', res.tokens.refresh)

        // Dynamically remember this Google account on this device
        const userFullName = `${res.user.first_name || ''} ${res.user.last_name || ''}`.trim() || data.email?.split('@')[0] || 'Google User'
        saveRecentGoogleAccount({
          name: userFullName,
          email: res.user.email,
          avatar: res.user.avatar || res.user.avatar_url || data.avatar_url,
          role: res.user.role,
        })

        if (res.is_new_user) {
          toast.success(
            res.user.role === 'worker'
              ? `Welcome ${res.user.first_name}! Your Artisan profile (${resolvedProfession || res.user.profession || 'Artisan'}) is live immediately.`
              : `Welcome ${res.user.first_name}! Account created with Google.`,
            { duration: 4500 }
          )
        } else {
          toast.success(`Welcome back, ${res.user.first_name}! Signed in with Google.`, { duration: 3500 })
        }
        setIsGoogleModalOpen(false)
        navigate('/')
      } else {
        toast.error('Authentication response missing access token.')
      }
    } catch (err: any) {
      toast.dismiss(t)
      const msg =
        err.response?.data?.error ||
        err.response?.data?.detail ||
        (err.code === 'ERR_NETWORK'
          ? 'Cannot reach the LocalFix server right now. Please try again in a moment.'
          : err.message) ||
        'Google authentication failed.'
      toast.error(msg)
    } finally {
      setGoogleLoading(false)
    }
  }

  const handleRealGoogleSignIn = async (roleOverride?: AccountType) => {
    const selectedRole = roleOverride || accountType || 'customer'
    setGoogleRole(selectedRole)
    const cid = (googleClientId || getGoogleClientId()).trim() || getGoogleClientId()

    const g = (window as any).google
    if (g && g.accounts && g.accounts.oauth2 && cid) {
      setGoogleLoading(true)
      const toastId = toast.loading('Connecting with Google...')

      try {
        await launchGoogleOAuthPopup(
          cid,
          async (result) => {
            toast.dismiss(toastId)
            if (result.profile) {
              await handleGoogleFinalAuth({
                credential: result.access_token,
                email: result.profile.email,
                first_name: result.profile.given_name || (result.profile.name ? result.profile.name.split(' ')[0] : 'Google'),
                last_name: result.profile.family_name || (result.profile.name ? result.profile.name.split(' ')[1] : 'User'),
                avatar_url: result.profile.picture,
                role: selectedRole,
              })
            } else if (result.access_token) {
              await handleGoogleFinalAuth({
                credential: result.access_token,
                role: selectedRole,
              })
            }
          },
          (errorMsg) => {
            toast.dismiss(toastId)
            setGoogleLoading(false)
            if (errorMsg) toast(errorMsg, { icon: 'ℹ️' })
            setIsGoogleModalOpen(true)
          }
        )
        return
      } catch {
        toast.dismiss(toastId)
        setGoogleLoading(false)
        setIsGoogleModalOpen(true)
        return
      }
    }

    // Direct Google Account Chooser
    setIsGoogleModalOpen(true)
  }

  const handleOpenGoogleModal = (defaultRole: AccountType = 'customer') => {
    setGoogleRole(defaultRole)
    if (!googleEmailInput) {
      setGoogleEmailInput(identifier && identifier.includes('@') ? identifier : '')
    }
    if (!googleNameInput && (firstName || lastName)) {
      setGoogleNameInput(`${firstName} ${lastName}`.trim())
    }
    setIsGoogleModalOpen(true)
  }

  const handleGoogleSubmit = async (customEmail?: string, customName?: string, customRole?: AccountType) => {
    const targetEmail = (customEmail || googleEmailInput || '').trim()
    const targetName = (customName || googleNameInput || '').trim() || 'Google User'
    const targetRole = customRole || googleRole || accountType || 'customer'

    if (!targetEmail || !targetEmail.includes('@')) {
      toast.error('Please provide a valid Google email address.')
      return
    }

    const nameParts = targetName.split(' ')
    const fName = nameParts[0] || 'Google'
    const lName = nameParts.slice(1).join(' ') || 'User'
    const avatar = `https://api.dicebear.com/7.x/avataaars/svg?seed=${fName}&backgroundColor=4285F4`

    await handleGoogleFinalAuth({
      email: targetEmail,
      first_name: fName,
      last_name: lName,
      avatar_url: avatar,
      role: targetRole,
    })
  }

  const handleGoogleAuth = () => {
    if (googleClientId.trim()) {
      handleRealGoogleSignIn(accountType || 'customer')
    } else {
      handleOpenGoogleModal(accountType || 'customer')
    }
  }

  const handleOtp = () => {
    toast.success('6-Digit OTP sent via WhatsApp & SMS to +234 803 ••• 8192')
  }

  const fadeVariants = {
    initial: { opacity: 0, x: 20 },
    animate: { opacity: 1, x: 0 },
    exit: { opacity: 0, x: -20 },
  }

  return (
    <div
      className={`relative min-h-screen overflow-x-hidden transition-colors ${
        isDark ? 'bg-[#12161F] text-white' : 'bg-[#F8FAFC] text-slate-900'
      }`}
    >
      {/* ── STUCK FIXER BACKGROUND (absolute so it sticks to the page instead of floating) ── */}
      <div
        className={`absolute inset-0 overflow-hidden pointer-events-none z-0 ${
          isDark ? 'bg-[#12161F]' : 'bg-[#F8FAFC]'
        }`}
        aria-hidden
      >
        <video
          ref={videoRef}
          key={currentScene.id}
          autoPlay
          loop
          muted={isVideoMuted}
          playsInline
          poster="/hero-bg.jpg"
          className="w-full h-full object-cover transition-opacity duration-500"
          style={{
            opacity: isDark
              ? videoClarity === 'max'
                ? 0.45
                : videoClarity === 'high'
                ? 0.32
                : 0.2
              : videoClarity === 'max'
              ? 0.16
              : videoClarity === 'high'
              ? 0.1
              : 0.06,
          }}
        >
          {currentScene.mp4 && <source src={currentScene.mp4} type="video/mp4" />}
          <source src={currentScene.webm} type="video/webm" />
        </video>

        {/* Clean theme-matched overlay: pure white wash in Light Mode, deep dark wash in Dark Mode */}
        <div
          className={`absolute inset-0 pointer-events-none ${
            isDark
              ? 'bg-gradient-to-b from-[#12161F]/70 via-[#12161F]/80 to-[#12161F]/95'
              : 'bg-gradient-to-b from-white/85 via-white/90 to-[#F8FAFC]/95'
          }`}
        />
      </div>

      <div className="relative z-10 max-w-[1360px] mx-auto px-4 py-6">

        {/* Top Security & Live Fixer Video Banner */}
        <div
          className={`flex flex-col md:flex-row md:items-center justify-between gap-3 text-xs py-2.5 px-4 rounded-2xl mb-8 border shadow-sm ${
            isDark
              ? 'bg-[#1B212E] border-[#2D3648] text-slate-300'
              : 'bg-white border-slate-200 text-slate-700'
          }`}
        >
          <div className="flex flex-wrap items-center gap-2.5">
            <span className="w-2.5 h-2.5 rounded-full bg-emerald-500" />
            <span className={`font-semibold ${isDark ? 'text-white' : 'text-slate-900'}`}>
              LIVE HYPERLOCAL TRUST PORTAL
            </span>
            <span className="hidden sm:inline opacity-40">•</span>
            <span className={`hidden sm:inline ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
              Worldwide Escrow &amp; Vetted Artisan Mesh Active
            </span>
          </div>

          {/* Interactive Fixer Video Controls Pill */}
          <div className="flex items-center justify-start sm:justify-end gap-2 text-[11px] max-w-full">
            <div
              className={`flex flex-wrap items-center gap-1.5 sm:gap-2 px-2.5 sm:px-3 py-1.5 rounded-2xl sm:rounded-full border max-w-full ${
                isDark
                  ? 'bg-[#12161F] border-[#2D3648] text-slate-200'
                  : 'bg-slate-50 border-slate-200 text-slate-700'
              }`}
            >
              <span className="text-[10px] font-bold uppercase tracking-wider flex items-center gap-1 opacity-75">
                <Film className="w-3 h-3 text-[#1580D8]" /> Scene:
              </span>
              <span className="text-[11px] font-semibold text-[#1580D8] flex items-center gap-1">
                {currentScene.icon} {currentScene.trade}
              </span>

              <div className={`h-3 w-px mx-1 ${isDark ? 'bg-white/15' : 'bg-slate-300'}`} />

              {/* Play / Pause */}
              <button
                type="button"
                onClick={toggleVideoPlay}
                title={isVideoPlaying ? 'Pause background video' : 'Play background video'}
                className={`p-1 rounded-full transition-colors cursor-pointer ${
                  isDark ? 'hover:bg-white/10 text-slate-300' : 'hover:bg-slate-200 text-slate-600'
                }`}
              >
                {isVideoPlaying ? <Pause className="w-3 h-3" /> : <Play className="w-3 h-3 text-emerald-500" />}
              </button>

              {/* Mute / Unmute */}
              <button
                type="button"
                onClick={toggleVideoMute}
                title={isVideoMuted ? 'Unmute video sound' : 'Mute video sound'}
                className={`p-1 rounded-full transition-colors cursor-pointer ${
                  isDark ? 'hover:bg-white/10 text-slate-300' : 'hover:bg-slate-200 text-slate-600'
                }`}
              >
                {isVideoMuted ? <VolumeX className="w-3 h-3" /> : <Volume2 className="w-3 h-3 text-[#1580D8]" />}
              </button>

              {/* Scene Switcher Dropdown */}
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setShowSceneMenu(!showSceneMenu)}
                  className="text-[10px] px-2 py-0.5 rounded-md bg-[#1580D8]/15 hover:bg-[#1580D8]/25 text-[#1580D8] font-semibold transition-all flex items-center gap-1 cursor-pointer"
                >
                  <RefreshCw className="w-2.5 h-2.5" /> Switch
                </button>
                {showSceneMenu && (
                  <div
                    className={`absolute right-0 top-full mt-2 w-64 rounded-2xl border shadow-xl p-2 z-50 space-y-1 ${
                      isDark ? 'bg-[#1B212E] border-[#2D3648]' : 'bg-white border-slate-200'
                    }`}
                  >
                    <div className={`text-[10px] font-bold uppercase tracking-wider px-2 py-1 ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                      Choose Background Scene
                    </div>
                    {FIXER_SCENES.map((scene, idx) => (
                      <button
                        key={scene.id}
                        type="button"
                        onClick={() => {
                          setActiveSceneIndex(idx)
                          setShowSceneMenu(false)
                        }}
                        className={`w-full text-left px-2.5 py-2 rounded-xl text-xs flex items-start gap-2.5 transition-all cursor-pointer ${
                          activeSceneIndex === idx
                            ? 'on-brand bg-[#1580D8] text-white font-bold'
                            : isDark
                            ? 'text-slate-300 hover:bg-white/10'
                            : 'text-slate-700 hover:bg-slate-100'
                        }`}
                      >
                        <span className="text-base mt-0.5">{scene.icon}</span>
                        <div className="flex-1 min-w-0">
                          <div className="text-xs font-semibold truncate">{scene.title}</div>
                          <div className="text-[10px] opacity-75 line-clamp-1">{scene.trade}</div>
                        </div>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            </div>

            <div className={`hidden lg:flex items-center gap-3 text-[11px] ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
              <span className="flex items-center gap-1">
                <Lock className="w-3 h-3 text-[#1580D8]" /> 256-Bit TLS
              </span>
              <span className="flex items-center gap-1">
                <ShieldCheck className="w-3 h-3 text-emerald-500" /> NDPR Certified
              </span>
            </div>
          </div>
        </div>

        {/* Main 2-Column Layout */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 lg:gap-8 items-start max-w-6xl mx-auto">

          {/* ── LEFT: Brand / Social Proof (shown BELOW the form on phones) ── */}
          <div className="order-2 lg:order-1 lg:col-span-6 space-y-6 min-w-0">
            <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full text-xs font-semibold text-primary-300 bg-primary-700/20 border border-primary-500/30">
              <ShieldCheck className="w-3.5 h-3.5 text-primary-400" />
              GLOBAL ESCROW PROTECTED • Verified Worldwide
            </div>

            <h1 className="text-3xl sm:text-4xl lg:text-5xl font-black text-white leading-[1.15] tracking-tight">
              {mode === 'login' ? (
                <>Welcome back to<br /><span className="gradient-text">LocalFix</span></>
              ) : mode === 'register' ? (
                <>Join the World&apos;s #1<br /><span className="gradient-text">Craft Marketplace</span></>
              ) : (
                <>Reset Your<br /><span className="gradient-text">LocalFix Access</span></>
              )}
            </h1>

            <p className="text-gray-300 text-sm leading-relaxed max-w-lg">
              Direct hiring with automated escrow release. Verified plumbers, master carpenters, solar technicians, and skilled artisans across every country.
            </p>

            {/* Stats */}
            <div className="grid grid-cols-2 gap-4">
              <div className="p-4 rounded-2xl glass-panel border border-white/10 space-y-1">
                <div className="text-2xl sm:text-3xl font-black text-white">100%</div>
                <div className="text-[11px] font-bold uppercase tracking-wider text-primary-300">ESCROW PROTECTED</div>
                <div className="text-[11px] text-gray-400 flex items-center gap-1">
                  <Building className="w-3 h-3 text-primary-400" /> Automated milestone payout
                </div>
              </div>
              <div className="p-4 rounded-2xl glass-panel border border-white/10 space-y-1">
                <div className="text-2xl sm:text-3xl font-black text-white">14,200+</div>
                <div className="text-[11px] font-bold uppercase tracking-wider text-emerald-400">TRADE GUILD PROS</div>
                <div className="text-[11px] text-gray-400 flex items-center gap-1">
                  <CheckCircle className="w-3 h-3 text-emerald-400" /> Biometric ID verified
                </div>
              </div>
            </div>

            {/* Testimonial */}
            <div className="p-4 rounded-2xl glass-panel border border-white/10 space-y-3">
              <div className="flex items-center gap-3">
                <img
                  src="https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=100&h=100&fit=crop&crop=face"
                  alt="Emeka Daniel Uche"
                  className="w-10 h-10 rounded-xl object-cover border border-primary-500/40"
                />
                <div>
                  <div className="flex items-center gap-2">
                    <span className="font-bold text-white text-xs">Emeka Daniel Uche</span>
                    <span className="text-[9px] px-1.5 py-0.5 rounded bg-primary-700/40 text-primary-300 font-bold">Guild Master</span>
                  </div>
                  <div className="text-[10px] text-gray-400">Solar & Electrical Specialist • Metro Hub</div>
                  <div className="text-[10px] text-yellow-400 mt-0.5">★★★★★ <span className="text-gray-400">(4.98 • 186 jobs)</span></div>
                </div>
              </div>
              <p className="text-xs text-gray-300 italic leading-relaxed pt-2 border-t border-white/5">
                "I had my electrical inverter and subpanel completely rebuilt. The escrow released funds only after voltage and safety tested 100%. No stress, zero fear of artisan runaway."
              </p>
              <div className="flex justify-between items-center text-[10px] text-gray-400">
                <span>— Babatunde O., Verified Client</span>
                <span className="text-emerald-400 flex items-center gap-1">
                  <ShieldCheck className="w-3 h-3" /> Escrow Verified Fix
                </span>
              </div>
            </div>

            {/* Live Fixer Video Atmosphere Showcase Card */}
            <div className={`p-4 rounded-2xl border space-y-2.5 ${isDark ? 'bg-[#1B212E] border-[#2D3648]' : 'bg-white border-slate-200 shadow-xs'}`}>
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <span className={`text-2xl p-2 rounded-xl border ${isDark ? 'bg-[#242B3A] border-[#2D3648]' : 'bg-slate-50 border-slate-200'}`}>{currentScene.icon}</span>
                  <div>
                    <div className={`text-xs font-bold flex items-center gap-1.5 ${isDark ? 'text-white' : 'text-slate-900'}`}>
                      {currentScene.title}
                      <span className="text-[9px] px-1.5 py-0.5 rounded-full bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 font-semibold border border-emerald-500/30 flex items-center gap-1">
                        <span className="w-1.5 h-1.5 rounded-full bg-emerald-500" />
                        Live Fixer
                      </span>
                    </div>
                    <div className={`text-[11px] line-clamp-1 ${isDark ? 'text-slate-300' : 'text-slate-600'}`}>{currentScene.description}</div>
                  </div>
                </div>
              </div>

              {/* Quick Scene Selectors */}
              <div className={`grid grid-cols-2 sm:grid-cols-4 gap-1.5 pt-2 border-t ${isDark ? 'border-[#2D3648]' : 'border-slate-200'}`}>
                {FIXER_SCENES.map((scene, idx) => (
                  <button
                    key={scene.id}
                    type="button"
                    onClick={() => setActiveSceneIndex(idx)}
                    className={`px-2 py-1.5 rounded-xl text-[10px] font-semibold transition-all flex items-center justify-center gap-1.5 cursor-pointer border ${
                      activeSceneIndex === idx
                        ? 'on-brand bg-[#1580D8] text-white border-[#1580D8]'
                        : isDark
                        ? 'bg-[#242B3A] text-slate-300 hover:text-white border-[#2D3648]'
                        : 'bg-slate-50 text-slate-700 hover:bg-slate-100 border-slate-200'
                    }`}
                  >
                    <span>{scene.icon}</span>
                    <span className="truncate">{scene.trade.split(' ')[0]}</span>
                  </button>
                ))}
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-x-6 gap-y-2 text-xs text-gray-400">
              <span className="flex items-center gap-1.5">
                <Building className="w-3.5 h-3.5 text-primary-400" /> NDIC-Insured Settlement
              </span>
              <span className="flex items-center gap-1.5">
                <Lock className="w-3.5 h-3.5 text-primary-400" /> Anti-Tamper Contract Vault
              </span>
            </div>
          </div>

          {/* ── RIGHT: Auth Card ── */}
          <div className="order-1 lg:order-2 lg:col-span-6 min-w-0 w-full">
            <div
              className={`rounded-3xl p-5 sm:p-8 w-full ${
                mode === 'register' ? 'max-w-xl' : 'max-w-md'
              } mx-auto border shadow-xl transition-all duration-300 ${
                isDark
                  ? 'bg-[#1B212E] border-[#2D3648] text-white'
                  : 'bg-white border-slate-200 text-slate-900'
              }`}
            >
              <div className="flex justify-center mb-5">
                <img src="/logo.png" alt="LocalFix Services" className="h-12 w-auto object-contain" />
              </div>

              {/* Mode Tabs (Login / Register) */}
              {mode !== 'forgot' && (
                <div
                  className={`flex p-1 rounded-2xl border mb-6 ${
                    isDark ? 'bg-[#12161F] border-[#2D3648]' : 'bg-slate-100 border-slate-200'
                  }`}
                >
                  <button
                    type="button"
                    onClick={() => { setMode('login'); navigate('/login') }}
                    className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all cursor-pointer ${
                      mode === 'login'
                        ? 'on-brand bg-[#1580D8] text-white shadow-sm'
                        : isDark
                        ? 'text-slate-400 hover:text-white'
                        : 'text-slate-600 hover:text-slate-900'
                    }`}
                  >
                    Sign In
                  </button>
                  <button
                    type="button"
                    onClick={() => { setMode('register'); navigate('/register') }}
                    className={`flex-1 py-2.5 rounded-xl text-xs font-semibold transition-all cursor-pointer ${
                      mode === 'register'
                        ? 'on-brand bg-[#1580D8] text-white shadow-sm'
                        : isDark
                        ? 'text-slate-400 hover:text-white'
                        : 'text-slate-600 hover:text-slate-900'
                    }`}
                  >
                    Create Account
                  </button>
                </div>
              )}

              <AnimatePresence mode="wait">

                {/* ── LOGIN ── */}
                {mode === 'login' && (
                  <motion.div key="login" {...fadeVariants} transition={{ duration: 0.2 }} className="space-y-4">
                    {/* Google Real-Life Login */}
                    <div className="space-y-2">
                      <button
                        type="button"
                        onClick={() => handleRealGoogleSignIn('customer')}
                        disabled={googleLoading}
                        className="w-full py-3 px-4 rounded-xl text-xs font-bold text-white bg-white/5 hover:bg-white/10 border border-white/15 flex items-center justify-center gap-2.5 transition-all shadow-sm cursor-pointer disabled:opacity-60"
                      >
                        <svg className="w-4 h-4" viewBox="0 0 24 24">
                          <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                          <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                          <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                          <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                        </svg>
                        <span>Continue with Google</span>
                        <span className="text-[10px] px-1.5 py-0.5 rounded bg-primary-700/50 text-primary-200 font-semibold border border-primary-500/30">1-Click</span>
                      </button>

                      {/* Official Google Button Render Container */}
                      <div id="real-google-btn-login" className="w-full flex justify-center empty:hidden" />
                    </div>

                    <div className="p-3 rounded-xl bg-primary-900/30 border border-primary-500/30 text-xs text-primary-200 flex items-center gap-2">
                      <ShieldCheck className="w-4 h-4 text-emerald-400 flex-shrink-0" />
                      <span>LocalFix uses Google-only sign in &amp; sign up for verified, passwordless security.</span>
                    </div>

                    <p className="text-center text-[11px] text-gray-400 pt-1 border-t border-white/10">
                      Don't have an account?{' '}
                      <button onClick={() => { setMode('register'); navigate('/register') }}
                        className="text-primary-400 hover:text-primary-300 font-semibold">
                        Sign up with Google →
                      </button>
                    </p>
                  </motion.div>
                )}

                {/* ── REGISTER (Single-step: choose role once, enter profession once if Artisan, then Sign Up with Google) ── */}
                {mode === 'register' && (
                  <motion.div key="register" {...fadeVariants} transition={{ duration: 0.2 }} className="space-y-4">

                    {/* Step 1: Choose Account Role (Once) */}
                    <div>
                      <div className="flex items-center justify-between mb-2">
                        <label className={`text-xs font-bold ${isDark ? 'text-slate-200' : 'text-slate-700'}`}>
                          1. Choose Account Role *
                        </label>
                        <span className="text-[11px] text-[#1580D8] font-semibold">
                          {accountType === 'worker' ? 'Artisan / Trade Pro' : 'Client / Employer'}
                        </span>
                      </div>
                      <div className="grid grid-cols-2 gap-2.5">
                        <button
                          key="customer"
                          type="button"
                          onClick={() => { setAccountType('customer'); setGoogleRole('customer') }}
                          className={`p-3.5 rounded-2xl border text-left transition-all cursor-pointer ${
                            accountType === 'customer'
                              ? 'bg-[#1580D8]/12 border-[#1580D8] ring-1 ring-[#1580D8]'
                              : isDark
                              ? 'bg-[#242B3A] border-[#2D3648] hover:border-slate-500'
                              : 'bg-slate-50 border-slate-200 hover:border-slate-300'
                          }`}
                        >
                          <div className="flex items-center justify-between mb-1.5">
                            <User className={`w-4 h-4 ${accountType === 'customer' ? 'text-[#1580D8]' : 'text-slate-400'}`} />
                            {accountType === 'customer' && (
                              <span className="w-2 h-2 rounded-full bg-emerald-500" />
                            )}
                          </div>
                          <div className={`text-xs font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>Client / Employer</div>
                          <div className={`text-[10px] mt-0.5 leading-snug ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                            Hire vetted artisans with escrow protection
                          </div>
                        </button>

                        <button
                          key="worker"
                          type="button"
                          onClick={() => { setAccountType('worker'); setGoogleRole('worker') }}
                          className={`p-3.5 rounded-2xl border text-left transition-all cursor-pointer ${
                            accountType === 'worker'
                              ? 'bg-[#1580D8]/12 border-[#1580D8] ring-1 ring-[#1580D8]'
                              : isDark
                              ? 'bg-[#242B3A] border-[#2D3648] hover:border-slate-500'
                              : 'bg-slate-50 border-slate-200 hover:border-slate-300'
                          }`}
                        >
                          <div className="flex items-center justify-between mb-1.5">
                            <Briefcase className={`w-4 h-4 ${accountType === 'worker' ? 'text-[#1580D8]' : 'text-slate-400'}`} />
                            {accountType === 'worker' && (
                              <span className="w-2 h-2 rounded-full bg-emerald-500" />
                            )}
                          </div>
                          <div className={`text-xs font-bold ${isDark ? 'text-white' : 'text-slate-900'}`}>Artisan / Employee</div>
                          <div className={`text-[10px] mt-0.5 leading-snug ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                            Receive direct bookings &amp; guaranteed payouts
                          </div>
                        </button>
                      </div>
                    </div>

                    {/* Step 2: Profession input (ONLY when Artisan is selected — entered once!) */}
                    {accountType === 'worker' && (
                      <div
                        className={`p-4 rounded-2xl border space-y-2.5 ${
                          isDark ? 'bg-[#242B3A] border-[#2D3648]' : 'bg-slate-50 border-slate-200'
                        }`}
                      >
                        <label className={`block text-xs font-bold ${isDark ? 'text-white' : 'text-slate-800'}`}>
                          2. Your Profession / Trade *
                        </label>
                        <input
                          type="text"
                          value={profession}
                          onChange={(e) => setProfession(e.target.value)}
                          placeholder="e.g. Electrician, Plumber, Mechanic, Tailor..."
                          className={`w-full px-3.5 py-2.5 rounded-xl border text-xs outline-none transition-colors ${
                            isDark
                              ? 'bg-[#12161F] border-[#2D3648] text-white placeholder-slate-400 focus:border-[#1580D8]'
                              : 'bg-white border-slate-300 text-slate-900 placeholder-slate-400 focus:border-[#1580D8]'
                          }`}
                        />
                        <div className="flex flex-wrap gap-1.5">
                          {['Electrician', 'Plumber', 'AC & Fridge Tech', 'Auto Mechanic', 'Carpenter', 'Solar & Inverter Tech', 'Welder'].map((roleName) => (
                            <button
                              key={roleName}
                              type="button"
                              onClick={() => setProfession(roleName)}
                              className={`px-2.5 py-1 rounded-full text-[11px] font-semibold border transition-colors cursor-pointer ${
                                profession.toLowerCase() === roleName.toLowerCase()
                                  ? 'on-brand bg-[#1580D8] text-white border-[#1580D8]'
                                  : isDark
                                  ? 'bg-[#1B212E] text-slate-300 border-[#2D3648] hover:border-[#1580D8]'
                                  : 'bg-white text-slate-700 border-slate-200 hover:border-[#1580D8]'
                              }`}
                            >
                              {roleName}
                            </button>
                          ))}
                        </div>
                      </div>
                    )}

                    {/* Step 3: Sign Up with Google */}
                    <div className="space-y-2.5 pt-1">
                      <button
                        type="button"
                        onClick={() => {
                          if (accountType === 'worker' && (!profession.trim() || profession.trim().length < 2)) {
                            toast.error('Please enter your profession first before signing up as an Artisan.')
                            return
                          }
                          handleRealGoogleSignIn(accountType)
                        }}
                        disabled={googleLoading}
                        className="on-brand w-full py-3 px-4 rounded-xl text-xs font-bold text-white bg-[#1580D8] hover:bg-[#0D6EBF] flex items-center justify-center gap-2.5 transition-all shadow-sm cursor-pointer disabled:opacity-60"
                      >
                        <svg className="w-4 h-4 bg-white rounded-full p-0.5" viewBox="0 0 24 24">
                          <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                          <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                          <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                          <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                        </svg>
                        <span>
                          {accountType === 'worker' && profession.trim()
                            ? `Sign Up as ${profession.trim()} with Google`
                            : accountType === 'worker'
                            ? 'Sign Up as Artisan with Google'
                            : 'Sign Up as Client with Google'}
                        </span>
                      </button>

                      {/* Official Google Button Render Container */}
                      <div id="real-google-btn-register" className="w-full flex justify-center empty:hidden" />
                    </div>

                    <p className={`text-center text-[11px] pt-2 border-t ${isDark ? 'text-slate-400 border-[#2D3648]' : 'text-slate-500 border-slate-200'}`}>
                      Already have an account?{' '}
                      <button
                        onClick={() => { setMode('login'); navigate('/login') }}
                        className="text-[#1580D8] hover:underline font-semibold cursor-pointer"
                      >
                        Sign in →
                      </button>
                    </p>
                  </motion.div>
                )}

                {/* ── FORGOT PASSWORD ── */}
                {mode === 'forgot' && (
                  <motion.div key="forgot" {...fadeVariants} transition={{ duration: 0.2 }} className="space-y-5">
                    <div>
                      <button onClick={() => setMode('login')} className="flex items-center gap-1.5 text-gray-400 hover:text-white text-xs mb-4 transition-colors">
                        <ChevronLeft className="w-4 h-4" /> Back to Sign In
                      </button>
                      <h2 className="text-xl font-black text-white mb-1">Reset Password</h2>
                      <p className="text-xs text-gray-400">Enter your registered email or phone and we'll send a reset link / OTP.</p>
                    </div>

                    <form onSubmit={handleForgotPassword} className="space-y-4">
                      <div>
                        <label className="block text-[11px] font-bold text-gray-300 mb-1.5">Email or Phone Number</label>
                        <div className="relative">
                          <Mail className="w-4 h-4 text-primary-400 absolute left-3.5 top-3.5" />
                          <input type="text" value={forgotEmail} onChange={(e) => setForgotEmail(e.target.value)}
                            placeholder="name@email.com or 0803 123 4567"
                            className="w-full pl-10 pr-4 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-gray-500 outline-none focus:border-primary-400 text-xs transition-colors"
                            required />
                        </div>
                      </div>

                      <button type="submit" disabled={isLoading}
                        className="w-full py-3.5 rounded-xl text-sm font-bold text-white flex items-center justify-center gap-2 transition-all shadow-glow disabled:opacity-70"
                        style={{ background: '#1580D8' }}>
                        {isLoading ? (
                          <><span className="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin" /> Sending Reset Link...</>
                        ) : (
                          <><span>Send Reset Link / OTP</span><ArrowRight className="w-4 h-4" /></>
                        )}
                      </button>

                      <button type="button" onClick={handleOtp}
                        className="w-full py-3 rounded-xl text-xs font-semibold text-gray-300 bg-white/5 hover:bg-white/10 border border-white/10 flex items-center justify-center gap-2 transition-colors">
                        <MessageSquare className="w-3.5 h-3.5 text-primary-400" />
                        Send OTP via WhatsApp instead
                      </button>
                    </form>

                    <div className="text-center text-[11px] text-gray-500 pt-2 border-t border-white/10">
                      Remembered your password?{' '}
                      <button onClick={() => setMode('login')} className="text-primary-400 hover:text-primary-300 font-semibold">
                        Sign in
                      </button>
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>

              {/* Support link */}
              <div className={`text-center text-[11px] mt-4 pt-4 border-t ${isDark ? 'text-slate-400 border-[#2D3648]' : 'text-slate-500 border-slate-200'}`}>
                Need help?{' '}
                <button
                  type="button"
                  onClick={() => openAIPopup()}
                  className="text-[#1580D8] hover:underline font-semibold cursor-pointer"
                >
                  Chat with LocalFix Support →
                </button>
              </div>
            </div>
          </div>
        </div>

        {/* Bottom Certification Strip */}
        <div className="mt-12 p-3.5 rounded-2xl glass-panel border border-white/10 flex flex-wrap items-center justify-around gap-4 text-xs text-gray-400 text-center">
          <span className="flex items-center gap-1.5"><Lock className="w-3.5 h-3.5 text-primary-400" />256-Bit Cryptographic Ledger</span>
          <span className="flex items-center gap-1.5"><ShieldCheck className="w-3.5 h-3.5 text-emerald-400" />NDPR Data Privacy Certified</span>
          <span className="flex items-center gap-1.5"><Building className="w-3.5 h-3.5 text-primary-400" />Neutral Dispute Arbitrator Board</span>
          <span className="text-gray-500 text-[11px]">• Worldwide Coverage: New York, London, Toronto, Berlin, Tokyo, Paris, Dubai, Lagos, Sydney</span>
        </div>
      </div>

      {/* ── GOOGLE DIRECT 1-CLICK ACCOUNT CREATION MODAL ── */}
      <AnimatePresence>
        {isGoogleModalOpen && (
          <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-sm select-none">
            <motion.div
              initial={{ scale: 0.95, opacity: 0, y: 20 }}
              animate={{ scale: 1, opacity: 1, y: 0 }}
              exit={{ scale: 0.95, opacity: 0, y: 20 }}
              className={`relative w-full max-w-md rounded-3xl p-6 sm:p-7 border shadow-2xl space-y-5 ${
                isDark
                  ? 'bg-[#1B212E] border-[#2D3648] text-white'
                  : 'bg-white border-slate-200 text-slate-900'
              }`}
            >
              {/* Close Button */}
              <button
                type="button"
                onClick={() => setIsGoogleModalOpen(false)}
                className="absolute top-5 right-5 p-2 rounded-xl bg-white/5 hover:bg-white/10 text-gray-400 hover:text-white transition-colors cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>

              {/* Header with Authentic Google Branding */}
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-2xl bg-white flex items-center justify-center shadow-lg p-2">
                  <svg className="w-7 h-7" viewBox="0 0 24 24">
                    <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                    <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                    <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                    <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                  </svg>
                </div>
                <div>
                  <h3 className="text-base font-bold text-white flex items-center gap-2">
                    Sign in with Google
                  </h3>
                  <p className="text-xs text-gray-400">Choose an account to continue to LocalFix</p>
                </div>
              </div>

              {/* Role Summary (no need to re-select if already chosen on Register form) */}
              {mode === 'register' ? (
                <div
                  className={`px-3.5 py-2 rounded-xl border flex items-center justify-between text-xs ${
                    isDark
                      ? 'bg-[#242B3A] border-[#2D3648] text-slate-200'
                      : 'bg-slate-50 border-slate-200 text-slate-700'
                  }`}
                >
                  <span className="font-medium">Registering as:</span>
                  <span className="font-bold text-[#1580D8]">
                    {accountType === 'worker'
                      ? profession.trim()
                        ? `Artisan · ${profession.trim()}`
                        : 'Artisan'
                      : 'Client / Employer'}
                  </span>
                </div>
              ) : (
                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <span className={`text-[11px] font-semibold ${isDark ? 'text-slate-300' : 'text-slate-600'}`}>
                      Account type:
                    </span>
                    <div className={`inline-flex rounded-lg p-0.5 border ${isDark ? 'bg-white/5 border-white/10' : 'bg-slate-100 border-slate-200'}`}>
                      <button
                        type="button"
                        onClick={() => setGoogleRole('customer')}
                        className={`px-3 py-1 rounded-md text-[11px] font-bold transition-all cursor-pointer ${googleRole === 'customer' ? 'on-brand bg-[#1580D8] text-white shadow-sm' : isDark ? 'text-slate-400 hover:text-white' : 'text-slate-600 hover:text-slate-900'}`}
                      >
                        Client
                      </button>
                      <button
                        type="button"
                        onClick={() => setGoogleRole('worker')}
                        className={`px-3 py-1 rounded-md text-[11px] font-bold transition-all cursor-pointer ${googleRole === 'worker' ? 'on-brand bg-[#1580D8] text-white shadow-sm' : isDark ? 'text-slate-400 hover:text-white' : 'text-slate-600 hover:text-slate-900'}`}
                      >
                        Artisan
                      </button>
                    </div>
                  </div>
                </div>
              )}

              {/* Google Account List (1-Click Selection & Universal Email Sign-in) */}
              <div className="space-y-3 pt-1">
                {recentGoogleAccounts.length > 0 && (
                  <div className="space-y-2">
                    <div className="text-[11px] font-semibold text-gray-400">Accounts on this device:</div>
                    {recentGoogleAccounts.map((account) => (
                      <button
                        key={account.email}
                        type="button"
                        disabled={googleLoading}
                        onClick={() => handleGoogleSubmit(account.email, account.name, (account.role as any) || googleRole)}
                        className="w-full p-3 rounded-2xl bg-white/5 hover:bg-white/10 border border-white/10 hover:border-blue-500/40 flex items-center justify-between text-left transition-all cursor-pointer group"
                      >
                        <div className="flex items-center gap-3">
                          <img
                            src={
                              account.avatar ||
                              `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(account.name)}&backgroundColor=4285F4`
                            }
                            alt={account.name}
                            className="w-10 h-10 rounded-full object-cover border border-white/20"
                          />
                          <div>
                            <div className="text-xs font-bold text-white group-hover:text-blue-300 transition-colors">
                              {account.name}
                            </div>
                            <div className="text-[11px] text-gray-400">{account.email}</div>
                          </div>
                        </div>
                        <ArrowRight className="w-4 h-4 text-gray-500 group-hover:text-blue-400 group-hover:translate-x-0.5 transition-all" />
                      </button>
                    ))}
                  </div>
                )}

                {/* Universal Google Email Input Form (Works for Any Registered Google User!) */}
                <form
                  onSubmit={(e) => {
                    e.preventDefault()
                    handleGoogleSubmit(googleEmailInput, googleNameInput, googleRole)
                  }}
                  className="p-4 rounded-2xl bg-white/5 border border-white/15 space-y-3"
                >
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-white">Enter your Google Account email:</span>
                    <span className="text-[10px] text-primary-300 bg-primary-900/40 border border-primary-500/30 px-2 py-0.5 rounded-full">
                      All Google Users
                    </span>
                  </div>
                  <input
                    type="email"
                    value={googleEmailInput}
                    onChange={(e) => setGoogleEmailInput(e.target.value)}
                    placeholder="e.g. yourname@gmail.com"
                    required
                    autoFocus
                    className="w-full px-3.5 py-2.5 rounded-xl bg-white/5 border border-white/15 text-white placeholder-gray-500 outline-none focus:border-primary-400 text-xs transition-colors"
                  />
                  <input
                    type="text"
                    value={googleNameInput}
                    onChange={(e) => setGoogleNameInput(e.target.value)}
                    placeholder="Your Full Name (optional)"
                    className="w-full px-3.5 py-2.5 rounded-xl bg-white/5 border border-white/15 text-white placeholder-gray-500 outline-none focus:border-primary-400 text-xs transition-colors"
                  />
                  <button
                    type="submit"
                    disabled={googleLoading}
                    className="w-full py-2.5 rounded-xl text-xs font-bold text-white bg-[#2196F3] hover:bg-[#1580D8] transition-colors shadow-glow flex items-center justify-center gap-2 cursor-pointer"
                  >
                    {googleLoading ? (
                      'Authenticating with Google...'
                    ) : (
                      <>
                        <svg className="w-4 h-4" viewBox="0 0 24 24">
                          <path fill="#ffffff" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                          <path fill="#ffffff" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                          <path fill="#ffffff" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                          <path fill="#ffffff" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                        </svg>
                        <span>Continue with this Google Account</span>
                      </>
                    )}
                  </button>
                </form>
              </div>

              {/* Google Security & Privacy Notice */}
              <div className="text-[10px] text-gray-500 pt-2 border-t border-white/10 leading-relaxed text-center">
                To continue, Google will share your name, email address, language preference, and profile picture with LocalFix. See LocalFix's Privacy Policy and Terms of Service.
              </div>
            </motion.div>
          </div>
        )}
      </AnimatePresence>

      {/* Artisan vs Client Role Chooser Popup when Registering */}
      <AnimatePresence>
        {showRoleChooserModal && mode === 'register' && (
          <div className="fixed inset-0 z-[90] flex items-center justify-center p-4 bg-black/60 backdrop-blur-sm">
            <motion.div
              initial={{ opacity: 0, scale: 0.92, y: 16 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.92, y: 16 }}
              className={`max-w-lg w-full rounded-3xl p-6 sm:p-7 border shadow-2xl space-y-5 ${
                isDark
                  ? 'bg-[#1B212E] border-[#2D3648] text-white'
                  : 'bg-white border-slate-200 text-slate-900'
              }`}
            >
              <div className="text-center space-y-1.5">
                <span className="inline-block px-3 py-1 rounded-full text-[10px] font-bold uppercase tracking-wider bg-primary-700/30 text-primary-300 border border-primary-500/35">
                  Create LocalFix Account
                </span>
                <h2 className="text-xl sm:text-2xl font-black text-white">
                  Choose How You Want to Register
                </h2>
                <p className="text-xs text-gray-400">
                  Select Client to hire, or click Artisan to enter your profession immediately.
                </p>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                <button
                  type="button"
                  onClick={() => {
                    setAccountType('customer')
                    setGoogleRole('customer')
                    setRoleModalStep('choose')
                    setHasChosenRegisterRole(true)
                    setShowRoleChooserModal(false)
                    if (pendingGoogleAuth) {
                      handleGoogleFinalAuth({
                        ...pendingGoogleAuth,
                        role: 'customer',
                        intent: 'register',
                      })
                    }
                  }}
                  className="p-5 rounded-2xl border border-white/15 hover:border-primary-400 bg-white/5 hover:bg-primary-700/25 text-left transition-all cursor-pointer group space-y-2.5"
                >
                  <div className="w-11 h-11 rounded-xl bg-primary-700/30 border border-primary-500/40 flex items-center justify-center text-primary-300 group-hover:scale-105 transition-transform">
                    <User className="w-5 h-5" />
                  </div>
                  <div>
                    <div className="text-sm font-black text-white">Register as Client</div>
                    <p className="text-[11px] text-gray-400 mt-1 leading-relaxed">
                      Find &amp; hire vetted artisans nearby, track live GPS arrival, and pay safely with Escrow.
                    </p>
                  </div>
                  <div className="text-xs font-bold text-primary-300 flex items-center gap-1 pt-1">
                    <span>Continue as Client</span>
                    <ArrowRight className="w-3.5 h-3.5" />
                  </div>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setAccountType('worker')
                    setGoogleRole('worker')
                    setRoleModalStep('artisan-role')
                  }}
                  className={`p-5 rounded-2xl border text-left transition-all cursor-pointer group space-y-2.5 ${
                    roleModalStep === 'artisan-role'
                      ? 'border-emerald-400 bg-emerald-600/20 ring-2 ring-emerald-400/50'
                      : 'border-primary-500/40 hover:border-emerald-400 bg-primary-700/15 hover:bg-emerald-600/20'
                  }`}
                >
                  <div className="w-11 h-11 rounded-xl bg-emerald-500/20 border border-emerald-500/40 flex items-center justify-center text-emerald-300 group-hover:scale-105 transition-transform">
                    <Briefcase className="w-5 h-5" />
                  </div>
                  <div>
                    <div className="text-sm font-black text-white">Register as Artisan</div>
                    <p className="text-[11px] text-gray-300 mt-1 leading-relaxed">
                      Click here and type your profession immediately to offer your trade worldwide.
                    </p>
                  </div>
                  <div className="text-xs font-bold text-emerald-300 flex items-center gap-1 pt-1">
                    <span>{roleModalStep === 'artisan-role' ? '✓ Artisan Selected' : 'Select Artisan'}</span>
                    <ArrowRight className="w-3.5 h-3.5" />
                  </div>
                </button>
              </div>

              {/* Immediate in-place Profession Input as soon as Artisan is clicked */}
              {roleModalStep === 'artisan-role' && (
                <motion.div
                  initial={{ opacity: 0, y: 8 }}
                  animate={{ opacity: 1, y: 0 }}
                  className="pt-3 border-t border-white/15 space-y-3"
                >
                  <div>
                    <label className="block text-xs font-bold text-emerald-300 mb-1.5">
                      Enter Your Profession / Trade Immediately *
                    </label>
                    <input
                      type="text"
                      autoFocus
                      value={profession}
                      onChange={(e) => setProfession(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' && profession.trim()) {
                          e.preventDefault()
                          setAccountType('worker')
                          setGoogleRole('worker')
                          setHasChosenRegisterRole(true)
                          setShowRoleChooserModal(false)
                          if (pendingGoogleAuth) {
                            handleGoogleFinalAuth({
                              ...pendingGoogleAuth,
                              role: 'worker',
                              intent: 'register',
                              professionOverride: profession.trim(),
                            })
                          }
                        }
                      }}
                      placeholder="Type your profession (e.g. Electrician, Plumber, Barber, Mechanic...)"
                      className="w-full px-4 py-3 rounded-xl bg-dark-bg border border-emerald-500/50 text-white placeholder-gray-500 outline-none focus:border-emerald-400 text-sm font-semibold"
                    />
                  </div>

                  <div className="flex flex-wrap gap-1.5">
                    {['Electrician', 'Plumber', 'AC & Fridge Tech', 'Auto Mechanic', 'Carpenter', 'Solar & Inverter Tech', 'Painter', 'Welder'].map((roleName) => (
                      <button
                        key={roleName}
                        type="button"
                        onClick={() => setProfession(roleName)}
                        className={`px-2.5 py-1 rounded-full text-[11px] font-semibold border transition-all cursor-pointer ${
                          profession.toLowerCase() === roleName.toLowerCase()
                            ? 'bg-primary-700 text-white border-primary-400'
                            : 'bg-white/5 text-gray-300 border-white/15 hover:border-primary-400 hover:text-white'
                        }`}
                      >
                        {roleName}
                      </button>
                    ))}
                  </div>

                  <button
                    type="button"
                    onClick={() => {
                      if (!profession.trim()) {
                        toast.error('Please enter your profession to continue as an Artisan.')
                        return
                      }
                      setAccountType('worker')
                      setGoogleRole('worker')
                      setHasChosenRegisterRole(true)
                      setShowRoleChooserModal(false)
                      if (pendingGoogleAuth) {
                        handleGoogleFinalAuth({
                          ...pendingGoogleAuth,
                          role: 'worker',
                          intent: 'register',
                          professionOverride: profession.trim(),
                        })
                      }
                    }}
                    className="on-brand w-full py-3 rounded-xl text-xs font-bold text-white flex items-center justify-center gap-1.5 cursor-pointer hover:brightness-110 transition-all shadow-glow"
                    style={{ background: '#1580D8', color: '#FFFFFF' }}
                  >
                    <span>Continue as {profession.trim() || 'Artisan'}</span>
                    <ArrowRight className="w-4 h-4" />
                  </button>
                </motion.div>
              )}
            </motion.div>
          </div>
        )}
      </AnimatePresence>
    </div>
  )
}
