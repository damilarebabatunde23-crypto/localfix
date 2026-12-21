import { Link } from 'react-router-dom'
import {
  Shield,
  ShieldCheck,
  Radio,
  Lock,
  MapPin,
  Globe,
  Phone,
  Video,
  Wrench,
  Navigation,
  CheckCircle,
  ArrowUpRight,
  Headphones,
} from 'lucide-react'
import { useAppStore } from '@/stores/useAppStore'
import { WORLD_HUBS } from '@/lib/utils'
import toast from 'react-hot-toast'

export default function Footer() {
  const { theme, currency, setCurrency, locationName, requestGPSLocation } = useAppStore()
  const isDark = theme === 'dark'

  const handleQuickGps = async () => {
    toast.loading('Acquiring live satellite GPS fix...', { id: 'footer-gps' })
    const ok = await requestGPSLocation()
    toast.dismiss('footer-gps')
    if (ok) {
      toast.success(`Device GPS locked: ${useAppStore.getState().locationName}!`, { icon: '📍' })
    } else {
      toast.error('Device GPS access was not granted by browser.')
    }
  }

  const FOOTER_SECTIONS = [
    {
      title: 'Services & Trades',
      links: [
        { label: 'Electrical, Solar & EV', path: '/services' },
        { label: 'Plumbing & Boreholes', path: '/services' },
        { label: '❄️ HVAC & Air Conditioning', path: '/services' },
        { label: 'Carpentry & Joinery', path: '/services' },
        { label: '⚙️ Generators & Inverters', path: '/services' },
        { label: 'Global Artisan Directory', path: '/map' },
      ],
    },
    {
      title: 'Platform & Dispatch',
      links: [
        { label: 'Live Worker Dispatch Tracker', path: '/tracking', highlight: true },
        { label: 'Mobile & Desktop App', path: '/app' },
        { label: 'P2P Equipment Rentals', path: '/marketplace' },
        { label: 'Encrypted Voice & Video Call', path: '/messages' },
        { label: 'Interactive Neighborhood Map', path: '/map' },
        { label: '24/7 Global Support Desk', path: '/contact' },
      ],
    },
    {
      title: 'Trust, Escrow & Mediation',
      links: [
        { label: 'Platform Escrow Vault', path: '/escrow/fund', highlight: true },
        { label: '⚖️ Neutral Mediation Room', path: '/mediation' },
        { label: 'Independent Audit Chamber', path: '/mediation/audit' },
        { label: 'Vetted Artisan Credentials', path: '/profile' },
        { label: 'In-Person Direct Settlement', path: '/services' },
        { label: '100% Inspection Guarantee', path: '/contact' },
      ],
    },
  ]

  return (
    <footer
      className="mt-16 border-t transition-colors duration-300 pb-24 md:pb-12"
      style={{
        background: isDark ? '#12161F' : '#FFFFFF',
        borderColor: isDark ? '#2D3648' : '#E2E8F0',
      }}
    >
      {/* ── Top Guarantee & Trust Assurance Strip ── */}
      <div
        className="border-b px-4 py-4"
        style={{
          borderColor: isDark ? '#2D3648' : '#E2E8F0',
          background: isDark ? '#1B212E' : '#F8FAFC',
        }}
      >
        <div className="max-w-[1400px] mx-auto flex flex-wrap items-center justify-between gap-3 sm:gap-4 text-xs">
          <div className="flex flex-wrap items-center gap-3 sm:gap-6">
            <div className="flex items-center gap-2">
              <div className="w-6 h-6 rounded-lg bg-emerald-500/20 text-emerald-400 flex items-center justify-center border border-emerald-500/30">
                <ShieldCheck className="w-3.5 h-3.5" />
              </div>
              <span className={isDark ? 'text-gray-200 font-semibold' : 'text-gray-800 font-bold'}>
                100% Escrow Protection Vault
              </span>
            </div>

            <div className="flex items-center gap-2">
              <div className="w-6 h-6 rounded-lg bg-primary-500/20 text-primary-400 flex items-center justify-center border border-primary-500/30">
                <Radio className="w-3.5 h-3.5 text-emerald-400 animate-pulse" />
              </div>
              <span className={isDark ? 'text-gray-200 font-semibold' : 'text-gray-800 font-bold'}>
                Uber-Style Live GPS & Street Tracking
              </span>
            </div>

            <div className="flex items-center gap-2">
              <div className="w-6 h-6 rounded-lg bg-primary-500/20 text-primary-400 flex items-center justify-center border border-primary-500/30">
                <Lock className="w-3.5 h-3.5" />
              </div>
              <span className={isDark ? 'text-gray-200 font-semibold' : 'text-gray-800 font-bold'}>
                Dual Payment: Escrow or Direct In-Person
              </span>
            </div>
          </div>

          {/* Quick Location & Currency Pill */}
          <div className="flex flex-wrap items-center gap-2 sm:ml-auto">
            <button
              type="button"
              onClick={handleQuickGps}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-semibold transition-all cursor-pointer ${
                isDark
                  ? 'bg-black/40 border-white/15 text-gray-200 hover:text-white hover:border-primary-400'
                  : 'bg-white border-primary-200 text-gray-700 hover:text-primary-700 shadow-sm'
              }`}
              title="Click to re-acquire device GPS fix"
            >
              <MapPin className="w-3.5 h-3.5 text-primary-500" />
              <span className="max-w-[140px] truncate">{locationName || 'Detecting GPS...'}</span>
            </button>

            <select
              value={currency}
              onChange={(e) => {
                setCurrency(e.target.value)
                toast.success(`Platform currency set to ${e.target.value}`)
              }}
              className={`px-2.5 py-1.5 rounded-xl text-xs font-bold border transition-colors cursor-pointer focus:outline-none ${
                isDark
                  ? 'bg-black/40 border-white/15 text-white'
                  : 'bg-white border-primary-200 text-gray-800 shadow-sm'
              }`}
            >
              {['USD', 'EUR', 'GBP', 'NGN', 'CAD', 'AUD', 'KES'].map((c) => (
                <option key={c} value={c} className={isDark ? 'bg-[#1B212E] text-white' : 'bg-white text-slate-900'}>
                  {c}
                </option>
              ))}
            </select>
          </div>
        </div>
      </div>

      {/* ── Main Footer Grid ── */}
      <div className="max-w-[1400px] mx-auto px-4 sm:px-6 pt-10 sm:pt-12 pb-10">
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-8">
          {/* Brand & Mission Column */}
          <div className="lg:col-span-2 space-y-4">
            <div className="flex items-center gap-3">
              <img
                src="/logo.png"
                alt="LocalFix Services"
                className="h-12 w-auto object-contain"
              />
            </div>

            <p
              className="text-xs leading-relaxed max-w-md font-normal"
              style={{ color: isDark ? '#d1d5db' : '#4b5563' }}
            >
              The world’s neighborhood service standard. Connecting certified artisans, technicians, and tradesmen directly with residential and commercial clients across the globe. Powered by live device GPS, Uber-style turn-by-turn road dispatch, platform escrow protection, and neutral dispute arbitration.
            </p>

            <div className="flex flex-wrap items-center gap-2 pt-1">
              <span
                className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold border"
                style={{
                  background: isDark ? 'rgba(21, 128, 216,0.2)' : 'rgba(21, 128, 216,0.08)',
                  borderColor: isDark ? 'rgba(56, 189, 248,0.3)' : 'rgba(21, 128, 216,0.2)',
                  color: isDark ? '#e9d5ff' : '#1580D8',
                }}
              >
                <Wrench className="w-3.5 h-3.5 text-primary-400" />
                Verified Trade Guilds & Union Registry
              </span>

              <span
                className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold border"
                style={{
                  background: isDark ? 'rgba(16,185,129,0.18)' : '#DCFCE7',
                  borderColor: isDark ? 'rgba(16,185,129,0.35)' : '#86EFAC',
                  color: isDark ? '#6EE7B7' : '#065F46',
                }}
              >
                <CheckCircle className="w-3.5 h-3.5" />
                256-Bit Encrypted Payments
              </span>
            </div>

            {/* Official LocalFix Global Social Links */}
            <div className="pt-2 space-y-2">
              <div
                className="text-[11px] font-bold uppercase tracking-wider"
                style={{ color: isDark ? '#94A3B8' : '#64748B' }}
              >
                Follow LocalFix Global
              </div>
              <div className="flex flex-wrap items-center gap-2">
                {[
                  {
                    label: 'WhatsApp',
                    href: 'https://whatsapp.com/channel/0029VbEGk75AojZ2NQLDIT33',
                    bg: '#25D366',
                  },
                  {
                    label: 'Instagram',
                    href: 'https://www.instagram.com/localfixservices?gwpx=MWVqeGgxMmh6a2lvcg==',
                    bg: '#E1306C',
                  },
                  {
                    label: 'TikTok',
                    href: 'https://www.tiktok.com/@localfixglobal_software?_r=1&_t=ZS-9CPQn19asdk',
                    bg: isDark ? '#2D3648' : '#0F172A',
                  },
                  {
                    label: 'Facebook',
                    href: 'https://www.facebook.com/share/1H6pMtJAt9/',
                    bg: '#1877F2',
                  },
                  {
                    label: 'X (Twitter)',
                    href: 'https://x.com/Alaoopeyem39075',
                    bg: isDark ? '#334155' : '#111827',
                  },
                ].map((social) => (
                  <a
                    key={social.label}
                    href={social.href}
                    target="_blank"
                    rel="noopener noreferrer"
                    aria-label={`Follow LocalFix on ${social.label}`}
                    className="on-brand inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-[11px] font-bold text-white transition-transform hover:scale-105 shadow-xs"
                    style={{ background: social.bg, color: '#FFFFFF' }}
                  >
                    <span>{social.label}</span>
                    <ArrowUpRight className="w-3 h-3 opacity-90" />
                  </a>
                ))}
              </div>
            </div>
          </div>

          {/* Navigation Link Columns */}
          {FOOTER_SECTIONS.map((section) => (
            <div key={section.title} className="space-y-3">
              <h4
                className="text-xs font-black uppercase tracking-wider"
                style={{ color: isDark ? '#ffffff' : '#111827' }}
              >
                {section.title}
              </h4>
              <ul className="space-y-2.5">
                {section.links.map((link) => (
                  <li key={link.label}>
                    <Link
                      to={link.path}
                      className={`text-xs font-medium inline-flex items-center gap-1 transition-all duration-150 ${
                        link.highlight
                          ? isDark
                            ? 'text-primary-300 hover:text-white font-bold'
                            : 'text-primary-700 hover:text-primary-900 font-bold'
                          : isDark
                          ? 'text-gray-300 hover:text-white hover:translate-x-0.5'
                          : 'text-gray-600 hover:text-primary-700 hover:translate-x-0.5'
                      }`}
                    >
                      <span>{link.label}</span>
                      {link.highlight && <ArrowUpRight className="w-3 h-3 text-primary-400" />}
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>

        {/* ── Worldwide Hubs Strip ── */}
        <div
          className="mt-10 sm:mt-12 pt-6 pb-4 border-t flex flex-col md:flex-row items-start md:items-center justify-between gap-4 text-xs"
          style={{ borderColor: isDark ? 'rgba(56, 189, 248,0.12)' : 'rgba(21, 128, 216,0.12)' }}
        >
          <div className="flex flex-wrap items-center gap-2">
            <Globe className="w-4 h-4 text-primary-400 flex-shrink-0" />
            <span className={isDark ? 'text-gray-400 font-medium' : 'text-gray-600 font-semibold'}>
              Global Coverage:
            </span>
            <div className="flex flex-wrap items-center gap-1.5">
              {WORLD_HUBS.filter((h) => h.country !== 'Global').map((hub) => (
                <span
                  key={hub.name}
                  className={`px-2 py-0.5 rounded-md text-[11px] font-medium border ${
                    isDark
                      ? 'bg-black/40 border-white/10 text-gray-300'
                      : 'bg-white border-primary-100 text-gray-700 shadow-xs'
                  }`}
                >
                  {hub.name}
                </span>
              ))}
            </div>
          </div>

          <div className={`flex items-center gap-2 text-[11px] font-semibold ${isDark ? 'text-emerald-300' : 'text-[#065F46]'}`}>
            <span className="w-2 h-2 rounded-full bg-emerald-500 flex-shrink-0" />
            <span>All Global Telemetry Nodes Operational (100% Uptime)</span>
          </div>
        </div>

        {/* ── Bottom Legal & Copyright Bar ── */}
        <div
          className="pt-4 border-t flex flex-col sm:flex-row items-center justify-between gap-3 text-xs text-center sm:text-left"
          style={{ borderColor: isDark ? 'rgba(56, 189, 248,0.08)' : 'rgba(21, 128, 216,0.08)' }}
        >
          <p style={{ color: isDark ? '#64748B' : '#64748B' }}>
            © 2026 LocalFix Platform Technologies Inc. All rights reserved. Worldwide Multi-Currency &amp; P2P Trade Network.
          </p>

          <div className="flex flex-wrap items-center justify-center gap-x-3 gap-y-1.5" style={{ color: isDark ? '#64748B' : '#64748B' }}>
            <Link to="/privacy" className="hover:underline transition-colors">
              Privacy Policy
            </Link>
            <span>•</span>
            <Link to="/terms" className="hover:underline transition-colors">
              Terms of Service
            </Link>
            <span>•</span>
            <Link to="/mediation" className="hover:underline transition-colors">
              Arbitration Protocol
            </Link>
            <span>•</span>
            <Link to="/contact" className="hover:underline transition-colors">
              Security Compliance
            </Link>
          </div>
        </div>
      </div>
    </footer>
  )
}
