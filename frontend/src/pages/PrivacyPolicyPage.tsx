import { Link } from 'react-router-dom'
import { ShieldCheck, Lock, Mail, ArrowLeft } from 'lucide-react'
import { useAppStore } from '@/stores/useAppStore'

export default function PrivacyPolicyPage() {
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
              <ShieldCheck className="w-6 h-6" />
            </div>
            <div>
              <h1 className="text-2xl sm:text-3xl font-black tracking-tight">
                LocalFix Services — Privacy Policy
              </h1>
              <p className={`text-xs sm:text-sm mt-0.5 ${isDark ? 'text-slate-400' : 'text-slate-600'}`}>
                How LocalFix collects, uses, and protects your personal information.
              </p>
            </div>
          </div>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">1. Information We Collect</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              When you sign in to LocalFix Services using Google OAuth or create a profile, we collect only the basic account details needed to operate the platform:
            </p>
            <ul className={`list-disc pl-5 space-y-1 ${isDark ? 'text-slate-300' : 'text-slate-700'}`}>
              <li><strong>Google Account Information:</strong> your full name, email address, and profile photo (via Google Sign-In scopes: <code>openid</code>, <code>email</code>, and <code>profile</code>).</li>
              <li><strong>Profile &amp; Trade Details:</strong> your chosen role (Client or Artisan), trade/profession, phone number, bio, and optional photos you upload.</li>
              <li><strong>Location Information:</strong> approximate or GPS location (only when granted by you) to connect you with nearby verified artisans and display live dispatch maps.</li>
              <li><strong>Bookings &amp; Messages:</strong> service requests, escrow/payment status, reviews, and in-app chat messages between clients and artisans.</li>
            </ul>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">2. How We Use Your Information</h2>
            <ul className={`list-disc pl-5 space-y-1 ${isDark ? 'text-slate-300' : 'text-slate-700'}`}>
              <li>Authenticate your account securely with Google Sign-In.</li>
              <li>Display artisan profiles, ratings, and skills so clients can find and book trusted professionals.</li>
              <li>Facilitate job bookings, real-time messaging, escrow protection, and dispute mediation.</li>
              <li>Send booking, message, and account security notifications.</li>
            </ul>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              LocalFix Services <strong>never sells</strong> your personal data or Google user data to third parties, and we do not use Google user data for third-party advertising.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">3. Data Storage, Security &amp; Retention</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              All data is transmitted over HTTPS/TLS encryption. Account records are stored in a secured PostgreSQL database, and uploaded media is stored using encrypted cloud storage. We retain your data only as long as your account remains active or as required to resolve active escrow bookings or legal obligations.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">4. Google API Services User Data Policy</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              LocalFix Services&apos; use and transfer of information received from Google APIs adheres to the{' '}
              <a
                href="https://developers.google.com/terms/api-services-user-data-policy"
                target="_blank"
                rel="noopener noreferrer"
                className="text-[#1580D8] hover:underline font-medium"
              >
                Google API Services User Data Policy
              </a>
              , including the Limited Use requirements.
            </p>
          </section>

          <section className="space-y-2 text-sm leading-relaxed">
            <h2 className="text-base font-bold">5. Your Rights &amp; Data Deletion</h2>
            <p className={isDark ? 'text-slate-300' : 'text-slate-700'}>
              You can update your profile information at any time from your{' '}
              <Link to="/profile" className="text-[#1580D8] hover:underline font-medium">
                Profile page
              </Link>
              , revoke Google OAuth access from your Google Account security settings, or request complete deletion of your account and personal data by contacting us.
            </p>
          </section>

          <section
            className={`rounded-xl p-4 border flex flex-col sm:flex-row sm:items-center justify-between gap-3 ${
              isDark ? 'bg-[#12161F] border-[#2D3648]' : 'bg-slate-50 border-slate-200'
            }`}
          >
            <div className="flex items-center gap-2.5 text-sm">
              <Mail className="w-4 h-4 text-[#1580D8] flex-shrink-0" />
              <span>
                Privacy inquiries:{' '}
                <a href="mailto:localfixservice493@gmail.com" className="font-bold text-[#1580D8] hover:underline">
                  localfixservice493@gmail.com
                </a>
              </span>
            </div>
            <div className="flex items-center gap-3 text-xs font-semibold">
              <Link to="/terms" className="text-[#1580D8] hover:underline">
                Terms of Service
              </Link>
              <Link to="/contact" className="text-[#1580D8] hover:underline flex items-center gap-1">
                <Lock className="w-3.5 h-3.5" /> Contact Support
              </Link>
            </div>
          </section>
        </div>
      </div>
    </div>
  )
}
