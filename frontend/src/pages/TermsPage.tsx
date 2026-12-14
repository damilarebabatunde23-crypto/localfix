import { Link } from 'react-router-dom'
import { FileText, ArrowLeft } from 'lucide-react'
import { useAppStore } from '@/stores/useAppStore'

export default function TermsPage() {
  const { theme } = useAppStore()
  const isDark = theme === 'dark'

  return (
    <div
      className={`min-h-dvh py-10 px-4 sm:px-6 transition-colors ${
        isDark ? 'bg-[#12161F] text-white' : 'bg-[#F8FAFC] text-slate-900'
      }`}
    >
      <div className="max-w-3xl mx-auto space-y-8">
        <div className="flex items-center justify-between gap-4">
          <Link
            to="/"
            className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#1580D8] hover:underline"
          >
            <ArrowLeft className="w-4 h-4" />
            Back to LocalFix Home
          </Link>
          <span className={`text-xs ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
            Last updated: December 2026
          </span>
        </div>

        <div
          className={`rounded-2xl p-6 sm:p-8 border space-y-6 ${
            isDark ? 'bg-[#1B212E] border-[#2D3648]' : 'bg-white border-slate-200 shadow-sm'
          }`}
        >
          <div className="flex items-center gap-3">
            <div className="w-11 h-11 rounded-xl bg-[#1580D8]/15 text-[#1580D8] flex items-center justify-center flex-shrink-0">
              <FileText className="w-6 h-6" />
            </div>
            <div>
              <h1 className="text-2xl sm:text-3xl font-black tracking-tight">
                LocalFix Services — Terms of Service
              </h1>
              <p className={`text-xs sm:text-sm mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-600'}`}>
                Terms governing use of the LocalFix web and mobile platform.
              </p>
            </div>
          </div>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">1. Platform Overview</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              LocalFix Services connects clients with independent local artisans and repair professionals for home and business maintenance, equipment rentals, and related services.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">2. Accounts &amp; Acceptable Use</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              Users must provide accurate account information, maintain honest trade listings, and refrain from fraudulent bookings, harassment, or off-topic/inappropriate content. LocalFix may suspend accounts that violate platform safety rules.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">3. Bookings, Escrow &amp; Disputes</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              Clients and artisans may agree on service pricing via LocalFix Escrow or direct settlement. Escrow funds are released upon confirmed work completion or resolved through LocalFix&apos;s mediation process if a dispute arises.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">4. Privacy &amp; Contact</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              Your use of LocalFix Services is also governed by our{' '}
              <Link to="/privacy" className="text-[#1580D8] hover:underline font-medium">
                Privacy Policy
              </Link>
              . For questions, email{' '}
              <a href="mailto:localfixservice493@gmail.com" className="text-[#1580D8] hover:underline font-medium">
                localfixservice493@gmail.com
              </a>
              .
            </p>
          </section>
        </div>
      </div>
    </div>
  )
}
