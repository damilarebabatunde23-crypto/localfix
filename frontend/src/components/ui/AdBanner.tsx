/**
 * AdBanner — dual-mode advertising slot for LocalFix:
 * 1. If `VITE_ADSENSE_CLIENT` is configured, renders a real Google AdSense unit.
 * 2. Otherwise renders a crisp native LocalFix Sponsored Ad / Artisan Boost banner
 *    so artisans can promote their trade to the top of search & map results.
 */
import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { Megaphone, ArrowRight, CheckCircle } from 'lucide-react'
import { useAppStore } from '@/stores/useAppStore'
import { servicesApi } from '@/lib/api'
import toast from 'react-hot-toast'

interface AdBannerProps {
  slot: string
  adSlotId?: string
  className?: string
}

const ADSENSE_CLIENT = (import.meta as any).env?.VITE_ADSENSE_CLIENT || ''

export default function AdBanner({ slot, adSlotId, className = '' }: AdBannerProps) {
  const navigate = useNavigate()
  const { user, isAuthenticated, currency } = useAppStore()
  const [boosting, setBoosting] = useState(false)
  const [boosted, setBoosted] = useState(false)

  useEffect(() => {
    if (!ADSENSE_CLIENT || !adSlotId) return
    try {
      ;((window as any).adsbygoogle = (window as any).adsbygoogle || []).push({})
    } catch {
      // AdSense script not loaded or blocked
    }
  }, [adSlotId])

  if (ADSENSE_CLIENT && adSlotId) {
    return (
      <div className={`my-4 rounded-2xl overflow-hidden border border-white/10 bg-white/5 p-2 text-center ${className}`}>
        <div className="text-[10px] uppercase tracking-wider text-gray-500 mb-1">Sponsored Advertisement</div>
        <ins
          className="adsbygoogle block"
          style={{ display: 'block' }}
          data-ad-client={ADSENSE_CLIENT}
          data-ad-slot={adSlotId}
          data-ad-format="auto"
          data-full-width-responsive="true"
        />
      </div>
    )
  }

  const isArtisan = isAuthenticated && user?.role === 'worker'

  const handleBoost = async () => {
    if (!isAuthenticated) {
      navigate('/register')
      return
    }
    if (!isArtisan) {
      navigate('/register')
      return
    }
    setBoosting(true)
    try {
      const res = await servicesApi.boostProfile(7)
      setBoosted(true)
      toast.success(res.message || 'Your trade listing is now Sponsored for 7 days!')
    } catch (err: any) {
      toast.error(err?.response?.data?.error || 'Could not activate boost right now.')
    } finally {
      setBoosting(false)
    }
  }

  return (
    <div
      data-ad-slot={slot}
      className={`glass-panel rounded-2xl p-4 sm:p-5 border border-primary-500/25 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 ${className}`}
    >
      <div className="flex items-start sm:items-center gap-3.5 min-w-0">
        <div className="w-11 h-11 rounded-xl bg-primary-700/25 border border-primary-500/35 flex items-center justify-center flex-shrink-0">
          <Megaphone className="w-5 h-5 text-primary-400" />
        </div>
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-2 mb-0.5">
            <span className="px-2 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider bg-primary-700/30 text-primary-300 border border-primary-500/30">
              Sponsored · Ad
            </span>
            <span className="text-white text-sm font-bold">
              {isArtisan
                ? 'Boost Your Profession to #1 in Your City'
                : 'Promote Your Business or Trade on LocalFix'}
            </span>
          </div>
          <p className="text-gray-400 text-xs leading-relaxed">
            {isArtisan
              ? `Appear first on Services & Live Map with a Sponsored badge. Worldwide billing in ${currency || 'USD'} via Stripe, Paystack & Flutterwave.`
              : 'Reach verified homeowners & businesses nearby. Artisans can boost their listings or advertisers can feature hardware & services.'}
          </p>
        </div>
      </div>

      <button
        type="button"
        disabled={boosting || boosted}
        onClick={handleBoost}
        className="on-brand w-full sm:w-auto px-4 py-2.5 rounded-xl text-xs font-bold flex items-center justify-center gap-1.5 flex-shrink-0 cursor-pointer transition-all hover:brightness-110 disabled:opacity-70"
        style={{ background: boosted ? '#047857' : '#1580D8', color: '#FFFFFF' }}
      >
        {boosted ? (
          <>
            <CheckCircle className="w-4 h-4" />
            <span>Boost Active (7 Days)</span>
          </>
        ) : (
          <>
            <span>{boosting ? 'Activating...' : isArtisan ? 'Boost My Profile' : 'Advertise on LocalFix'}</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </>
        )}
      </button>
    </div>
  )
}
