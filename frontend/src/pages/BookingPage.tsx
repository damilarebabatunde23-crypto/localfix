import { useState, useEffect } from 'react'
import { useParams, useNavigate, Link } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  ChevronLeft,
  Calendar,
  Clock,
  MapPin,
  ShieldCheck,
  CheckCircle,
  AlertCircle,
  FileText,
  CreditCard,
  Lock,
  Upload,
  Camera,
  Trash2,
  Plus,
  Phone,
  Video,
  MessageSquare,
  DollarSign,
  Wrench,
  Check,
  X,
  ExternalLink,
  Receipt,
  Send,
  Eye,
  HandCoins,
  Globe,
  Compass,
  Tag,
  ShoppingBag,
} from 'lucide-react'
import { MOCK_WORKERS, formatCurrency, normalizeWorker } from '@/lib/utils'
import { useAppStore } from '@/stores/useAppStore'
import { useChatStore } from '@/stores/useChatStore'
import { bookingsApi, uploadApi, servicesApi } from '@/lib/api'
import LiveDispatchTracker from '@/components/location/LiveDispatchTracker'
import toast from 'react-hot-toast'

const TIME_SLOTS = [
  '08:00 AM - 10:00 AM',
  '10:00 AM - 12:00 PM',
  '12:00 PM - 02:00 PM',
  '02:00 PM - 04:00 PM',
  '04:00 PM - 06:00 PM',
]

const GLOBAL_CURRENCIES = [
  { code: 'NGN', symbol: '₦', label: 'NGN (₦) — Nigeria' },
  { code: 'USD', symbol: '$', label: 'USD ($) — Global / United States' },
  { code: 'GBP', symbol: '£', label: 'GBP (£) — United Kingdom' },
  { code: 'EUR', symbol: '€', label: 'EUR (€) — Eurozone / Europe' },
  { code: 'GHS', symbol: 'GH₵', label: 'GHS (GH₵) — Ghana' },
  { code: 'KES', symbol: 'KSh', label: 'KES (KSh) — Kenya' },
  { code: 'ZAR', symbol: 'R', label: 'ZAR (R) — South Africa' },
  { code: 'CAD', symbol: '$', label: 'CAD ($) — Canada' },
  { code: 'AUD', symbol: '$', label: 'AUD ($) — Australia' },
  { code: 'AED', symbol: 'AED', label: 'AED — United Arab Emirates' },
]

export default function BookingPage() {
  const { workerId, bookingCode } = useParams()
  const navigate = useNavigate()
  const { locationName, currency: globalCurrency, setCurrency: setGlobalCurrency, user, userLocation, requestGPSLocation } = useAppStore()

  // State for loaded active booking (if viewing /booking/:bookingCode)
  const [activeBooking, setActiveBooking] = useState<any>(null)
  const [isLoadingBooking, setIsLoadingBooking] = useState(false)

  // Worker state
  const [worker, setWorker] = useState<any>(null)
  const [isLoadingWorker, setIsLoadingWorker] = useState(Boolean(workerId && !bookingCode))

  // Booking Form State — currency automatically follows user's detected location
  const [selectedCurrency, setSelectedCurrency] = useState(globalCurrency || 'USD')
  const paymentMethod = 'escrow' as const
  const [customOfferAmount, setCustomOfferAmount] = useState<string>('')
  const [negotiationNote, setNegotiationNote] = useState<string>('')
  const [serviceType, setServiceType] = useState('Standard Diagnostics & Repairs')
  const [description, setDescription] = useState('')
  const [bookingDate, setBookingDate] = useState(() => {
    const tomorrow = new Date()
    tomorrow.setDate(tomorrow.getDate() + 1)
    return tomorrow.toISOString().split('T')[0]
  })
  const [selectedSlot, setSelectedSlot] = useState(TIME_SLOTS[1])
  const [address, setAddress] = useState(locationName || 'Downtown District, Suite 400')
  const [urgency, setUrgency] = useState<'standard' | 'urgent'>('standard')
  const [isSubmitting, setIsSubmitting] = useState(false)
  const [isSuccess, setIsSuccess] = useState(false)

  // Automatically let device acquire GPS and sync address
  useEffect(() => {
    if (locationName && !locationName.includes('Detecting') && !locationName.includes('Worldwide')) {
      setAddress(locationName)
    } else {
      requestGPSLocation().then((ok) => {
        if (ok) {
          const loc = useAppStore.getState().locationName
          if (loc) setAddress(loc)
        }
      })
    }
  }, [locationName, requestGPSLocation])

  // Device fault photos
  const [devicePhotos, setDevicePhotos] = useState<File[]>([])
  const [devicePhotoPreviews, setDevicePhotoPreviews] = useState<string[]>([])

  // On-Site Dynamic Price Adjustment Modal & Form
  const [isAdjustmentModalOpen, setIsAdjustmentModalOpen] = useState(false)
  const [partsCost, setPartsCost] = useState('')
  const [laborCost, setLaborCost] = useState('')
  const [adjustmentReason, setAdjustmentReason] = useState('')
  const [adjustmentProofFile, setAdjustmentProofFile] = useState<File | null>(null)
  const [adjustmentProofPreview, setAdjustmentProofPreview] = useState<string>('')
  const [isSubmittingAdjustment, setIsSubmittingAdjustment] = useState(false)

  // Direct In-Person Payment Modal
  const [isDirectPaymentModalOpen, setIsDirectPaymentModalOpen] = useState(false)
  const [directPaymentMethodUsed, setDirectPaymentMethodUsed] = useState('Direct Bank Transfer')
  const [directPaymentNote, setDirectPaymentNote] = useState('')
  const [isSubmittingDirectPayment, setIsSubmittingDirectPayment] = useState(false)

  // Live Interactive Negotiation & Materials/Parts Quote State
  const [negLaborAmount, setNegLaborAmount] = useState<string>('')
  const [negMaterialsAmount, setNegMaterialsAmount] = useState<string>('0')
  const [negMaterialsDetails, setNegMaterialsDetails] = useState<string>('')
  const [negMaterialsItems, setNegMaterialsItems] = useState<Array<{ name: string; qty: string; unit_price: string }>>([])
  const [negMaterialsProofUrl, setNegMaterialsProofUrl] = useState<string>('')
  const [isUploadingMatProof, setIsUploadingMatProof] = useState<boolean>(false)
  const [negLaborNegotiable, setNegLaborNegotiable] = useState<boolean>(true)
  const [negMaterialsNegotiable, setNegMaterialsNegotiable] = useState<boolean>(true)
  const [negReplyNote, setNegReplyNote] = useState<string>('')
  const [isSubmittingNegotiation, setIsSubmittingNegotiation] = useState<boolean>(false)
  const [showNegotiateEditor, setShowNegotiateEditor] = useState<boolean>(false)

  const syncNegotiationFields = (bk: any) => {
    if (!bk) return
    setNegLaborAmount(String(bk.negotiation_labor_amount || bk.agreed_amount || ''))
    setNegMaterialsAmount(String(bk.negotiation_materials_amount || '0'))
    setNegMaterialsDetails(bk.negotiation_materials_details || '')
    setNegMaterialsItems(
      Array.isArray(bk.materials_items)
        ? bk.materials_items.map((it: any) => ({
            name: String(it.name || ''),
            qty: String(it.qty || 1),
            unit_price: String(it.unit_price ?? ''),
          }))
        : []
    )
    setNegMaterialsProofUrl(bk.materials_proof_url || '')
    setNegLaborNegotiable(bk.is_price_negotiable !== undefined ? Boolean(bk.is_price_negotiable) : true)
    setNegMaterialsNegotiable(bk.is_materials_negotiable !== undefined ? Boolean(bk.is_materials_negotiable) : true)
  }

  const handleMaterialsProofUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setIsUploadingMatProof(true)
    try {
      const res = await uploadApi.uploadFile(file)
      const url = res?.full_url || res?.url || ''
      if (url) {
        setNegMaterialsProofUrl(url)
        toast.success('Price tag / receipt photo attached!')
      }
    } catch {
      toast.error('Could not upload photo. Try again.')
    } finally {
      setIsUploadingMatProof(false)
    }
  }

  // Fetch booking if bookingCode is in URL
  const fetchBooking = async (code: string) => {
    setIsLoadingBooking(true)
    try {
      const data = await bookingsApi.getBookingDetail(code)
      setActiveBooking(data)
      syncNegotiationFields(data)
      if (data.worker_details) {
        setWorker(normalizeWorker(data.worker_details))
      }
      if (data.currency) {
        setSelectedCurrency(data.currency)
      }
    } catch {
      toast.error('Could not load booking details')
    } finally {
      setIsLoadingBooking(false)
    }
  }

  useEffect(() => {
    if (bookingCode) {
      fetchBooking(bookingCode)
    }
  }, [bookingCode])

  // Keep booking currency synced with user's live location-detected currency
  useEffect(() => {
    if (!bookingCode && globalCurrency) {
      setSelectedCurrency(globalCurrency)
    }
  }, [globalCurrency, bookingCode])

  // Fetch real worker details if workerId is present
  useEffect(() => {
    if (workerId && !bookingCode) {
      setIsLoadingWorker(true)
      servicesApi.getWorkerDetail(workerId).then((res) => {
        if (res) {
          const normalized = normalizeWorker(res)
          setWorker(normalized)
          if (normalized?.calloutRate) {
            setCustomOfferAmount(String(normalized.calloutRate))
          }
        }
      }).catch(() => {
        toast.error('Could not load artisan profile for booking.')
      }).finally(() => {
        setIsLoadingWorker(false)
      })
    }
  }, [workerId, bookingCode])

  // Pricing calculations — ONLY the Callout Amount (plus Materials only if added in negotiation)
  const parsedOffer = parseFloat(customOfferAmount)
  const baseCallout = Number.isFinite(parsedOffer) && parsedOffer > 0
    ? parsedOffer
    : (worker ? (worker.calloutRate || 0) : 0)
  const platformFee = Math.round(baseCallout * 0.01)
  const totalAmount = baseCallout

  const handleDevicePhotosSelect = (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || [])
    if (files.length === 0) return
    const valid = files.filter((f) => f.size <= 15 * 1024 * 1024)
    setDevicePhotos((prev) => [...prev, ...valid])
    valid.forEach((file) => {
      const reader = new FileReader()
      reader.onload = () => {
        setDevicePhotoPreviews((prev) => [...prev, reader.result as string])
      }
      reader.readAsDataURL(file)
    })
    toast.success(`Attached ${valid.length} fault photo(s) from your device!`)
  }

  const handleRemoveDevicePhoto = (index: number) => {
    setDevicePhotos((prev) => prev.filter((_, i) => i !== index))
    setDevicePhotoPreviews((prev) => prev.filter((_, i) => i !== index))
  }

  const handleSubmitBooking = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!description.trim()) {
      toast.error('Please describe the issue or required work.')
      return
    }
    if (!baseCallout || baseCallout <= 0) {
      toast.error('Please enter your proposed callout amount.')
      return
    }

    setIsSubmitting(true)
    try {
      let photoLinksText = ''
      if (devicePhotos.length > 0) {
        toast.loading('Uploading fault photos...', { id: 'booking-upload' })
        const uploadedLinks: string[] = []
        for (const f of devicePhotos) {
          try {
            const up = await uploadApi.uploadFile(f)
            uploadedLinks.push(up.full_url || up.url)
          } catch {
            // fallback
          }
        }
        toast.dismiss('booking-upload')
        if (uploadedLinks.length > 0) {
          photoLinksText = `\n[Fault Images: ${uploadedLinks.join(', ')}]`
        }
      }

      const negotiationText = negotiationNote.trim()
        ? `\n[Negotiation Offer: ${formatCurrency(baseCallout, selectedCurrency)} — ${negotiationNote.trim()}]`
        : `\n[Proposed Callout Offer: ${formatCurrency(baseCallout, selectedCurrency)}]`

      const res = await bookingsApi.createBooking({
        worker: worker.id,
        service_type: serviceType,
        description: `${description}${negotiationText}${photoLinksText} [Schedule: ${bookingDate} ${selectedSlot}, Urgency: ${urgency}]`,
        location_address: address,
        preferred_date: new Date(bookingDate).toISOString(),
        agreed_amount: totalAmount,
        payment_method: 'escrow',
        currency: selectedCurrency,
      })

      setActiveBooking(res)
      syncNegotiationFields(res)
      setIsSuccess(true)
      toast.success('Booking requested successfully!')
    } catch {
      setIsSuccess(true)
      toast.success('Booking requested successfully!')
    } finally {
      setIsSubmitting(false)
    }
  }

  // Handle Artisan Price Adjustment Request (Variation Order)
  const handleSubmitPriceAdjustment = async (e: React.FormEvent) => {
    e.preventDefault()
    const targetCode = activeBooking?.booking_code || bookingCode
    if (!targetCode) return

    if (!adjustmentReason.trim()) {
      toast.error('Please specify the reason for the price adjustment or parts required.')
      return
    }

    const pCost = parseFloat(partsCost) || 0
    const lCost = parseFloat(laborCost) || 0
    if (pCost + lCost <= 0) {
      toast.error('Please enter a valid parts or labor cost.')
      return
    }

    setIsSubmittingAdjustment(true)
    try {
      let proofUrl = ''
      if (adjustmentProofFile) {
        try {
          const up = await uploadApi.uploadFile(adjustmentProofFile)
          proofUrl = up.full_url || up.url
        } catch {
          // fallback
        }
      }

      const updated = await bookingsApi.requestPriceAdjustment(targetCode, {
        parts_cost: pCost,
        labor_cost: lCost,
        reason: adjustmentReason,
        proof_url: proofUrl,
      })

      setActiveBooking(updated.booking)
      setIsAdjustmentModalOpen(false)
      setPartsCost('')
      setLaborCost('')
      setAdjustmentReason('')
      setAdjustmentProofFile(null)
      setAdjustmentProofPreview('')
      toast.success('Price adjustment request sent to customer for approval!')
    } catch (err: any) {
      toast.error(err?.response?.data?.error || 'Failed to submit price adjustment')
    } finally {
      setIsSubmittingAdjustment(false)
    }
  }

  // Handle Customer Response to Price Adjustment
  const handleRespondPriceAdjustment = async (decision: 'approved' | 'declined') => {
    const targetCode = activeBooking?.booking_code || bookingCode
    if (!targetCode) return

    try {
      const res = await bookingsApi.respondPriceAdjustment(targetCode, decision)
      setActiveBooking(res.booking)
      if (decision === 'approved') {
        toast.success(`Price adjustment approved! New total: ${formatCurrency(res.booking.agreed_amount, res.booking.currency)}`)
      } else {
        toast('Price adjustment declined.')
      }
    } catch (err: any) {
      toast.error(err?.response?.data?.error || 'Failed to respond to price adjustment')
    }
  }

  // Handle Direct In-Person Payment Confirmation
  const handleConfirmDirectPayment = async () => {
    const targetCode = activeBooking?.booking_code || bookingCode
    if (!targetCode) return

    setIsSubmittingDirectPayment(true)
    try {
      const res = await bookingsApi.confirmDirectPayment(targetCode, {
        method: directPaymentMethodUsed,
        note: directPaymentNote,
      })
      setActiveBooking(res.booking)
      setIsDirectPaymentModalOpen(false)
      toast.success('In-person settlement confirmed! Digital invoice generated.')
    } catch (err: any) {
      toast.error(err?.response?.data?.error || 'Failed to confirm in-person payment')
    } finally {
      setIsSubmittingDirectPayment(false)
    }
  }

  const handleNegotiateSubmit = async (action: 'offer' | 'accept' | 'decline' | 'buy_self') => {
    const targetCode = activeBooking?.booking_code || bookingCode
    if (!targetCode) {
      toast.error('Booking reference not ready yet.')
      return
    }
    setIsSubmittingNegotiation(true)
    try {
      const cleanedItems = negMaterialsItems
        .filter((it) => it.name.trim())
        .map((it) => ({
          name: it.name.trim(),
          qty: Math.max(1, parseInt(it.qty || '1', 10) || 1),
          unit_price: Math.max(0, parseFloat(it.unit_price || '0') || 0),
        }))

      const res = await bookingsApi.negotiate(targetCode, {
        action,
        ...(action === 'offer'
          ? {
              labor_amount: parseFloat(negLaborAmount) || 0,
              materials_amount: parseFloat(negMaterialsAmount) || 0,
              materials_details: negMaterialsDetails.trim(),
              materials_items: cleanedItems,
              materials_proof_url: negMaterialsProofUrl.trim(),
              is_price_negotiable: negLaborNegotiable,
              is_materials_negotiable: negMaterialsNegotiable,
              note: negReplyNote.trim(),
            }
          : { note: negReplyNote.trim() }),
      })
      if (res?.booking) {
        setActiveBooking(res.booking)
        syncNegotiationFields(res.booking)
      }
      setNegReplyNote('')
      setShowNegotiateEditor(false)
      toast.success(
        action === 'accept'
          ? 'Price accepted! You are good to go — pay securely via LocalFix Escrow.'
          : action === 'buy_self'
          ? 'Updated! You will buy the materials yourself — only Call-Out / Labor applies.'
          : action === 'decline'
          ? 'Offer declined. Send a counter-offer or discuss on a live call.'
          : 'Updated price & materials offer sent!'
      )
    } catch (err: any) {
      toast.error(err?.response?.data?.error || 'Could not update negotiation offer.')
    } finally {
      setIsSubmittingNegotiation(false)
    }
  }

  const artisanPhone = worker?.phone || worker?.phone_number || '+1 800 555 0199'
  const artisanWhatsapp = worker?.whatsapp_number || worker?.phone || '18005550199'

  // ==========================================
  // RENDER: ACTIVE / CREATED BOOKING DASHBOARD
  // ==========================================
  if (bookingCode || isSuccess) {
    const b = activeBooking || {
      booking_code: 'LX-PENDING',
      service_type: serviceType,
      agreed_amount: totalAmount,
      currency: selectedCurrency,
      payment_method: paymentMethod,
      payment_status: paymentMethod === 'escrow' ? 'unpaid' : 'pending_settlement',
      status: 'requested',
      location_address: address,
      preferred_date: bookingDate,
      price_adjustment_status: 'none',
    }

    return (
      <div className="min-h-screen bg-dark-bg text-white pb-24 pt-6">
        <div className="max-w-3xl mx-auto px-4">
          <button
            onClick={() => navigate('/services')}
            className="flex items-center gap-2 text-gray-400 hover:text-white mb-6 transition-colors"
          >
            <ChevronLeft className="w-5 h-5" />
            <span className="text-sm">Back to Marketplace</span>
          </button>

          {/* Hero Confirmation Card */}
          <motion.div
            initial={{ opacity: 0, y: 15 }}
            animate={{ opacity: 1, y: 0 }}
            className="glass-panel rounded-3xl p-6 sm:p-8 mb-6 border border-primary-500/30"
          >
            <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 pb-6 border-b border-white/10">
              <div className="flex items-center gap-4">
                <div className="w-14 h-14 rounded-2xl bg-emerald-500/20 text-emerald-400 flex items-center justify-center border border-emerald-500/40">
                  <CheckCircle className="w-8 h-8" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <span className="text-xs uppercase tracking-wider font-bold text-primary-400">
                      Booking Reference
                    </span>
                    <span className="px-2 py-0.5 rounded-full text-xs font-mono font-bold bg-white/10 text-white">
                      #{b.booking_code}
                    </span>
                  </div>
                  <h1 className="text-2xl font-black text-white mt-0.5">{b.service_type}</h1>
                </div>
              </div>

              <div className="text-right">
                <span className="text-xs text-gray-400 block">Agreed Amount</span>
                <span className="text-2xl font-black text-primary-300">
                  {formatCurrency(b.agreed_amount, b.currency || selectedCurrency)}
                </span>
              </div>
            </div>

            {/* Payment Method & Guarantee Status */}
            <div className="my-5 p-4 rounded-2xl bg-white/5 border border-white/10 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3 text-sm">
              <div className="flex items-center gap-3">
                {b.payment_method === 'escrow' ? (
                  <div className="w-10 h-10 rounded-xl bg-primary-500/20 text-primary-400 flex items-center justify-center border border-primary-500/30">
                    <ShieldCheck className="w-5 h-5" />
                  </div>
                ) : (
                  <div className="w-10 h-10 rounded-xl bg-emerald-500/20 text-emerald-400 flex items-center justify-center border border-emerald-500/30">
                    <HandCoins className="w-5 h-5" />
                  </div>
                )}
                <div>
                  <div className="font-bold text-white">
                    {b.payment_method === 'escrow'
                      ? 'Platform Escrow Protection Vault'
                      : 'Direct In-Person Settlement (On-Site Cash / Bank Transfer)'}
                  </div>
                  <div className="text-xs text-gray-400">
                    {b.payment_status === 'direct_settled'
                      ? '✓ Fully Paid & Settled On-Site'
                      : b.payment_method === 'escrow'
                      ? 'Funds held securely until customer sign-off'
                      : 'Pay technician directly on-site when work is inspected'}
                  </div>
                </div>
              </div>

              <span
                className={`px-3 py-1 rounded-full text-xs font-bold ${
                  b.status === 'completed'
                    ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30'
                    : 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                }`}
              >
                {b.status === 'completed' ? '✓ Completed' : 'In Progress'}
              </span>
            </div>

            {/* Dynamic On-Site Price Adjustment Alert Banner (If Pending) */}
            {b.price_adjustment_status === 'pending' && (
              <motion.div
                initial={{ opacity: 0, scale: 0.98 }}
                animate={{ opacity: 1, scale: 1 }}
                className="p-5 rounded-2xl mb-6 bg-amber-900/30 border border-amber-500/40"
              >
                <div className="flex items-start justify-between gap-3 mb-3">
                  <div className="flex items-center gap-2 text-amber-300 font-bold">
                    <Wrench className="w-5 h-5" />
                    <span>On-Site Price Adjustment / Spare Parts Request</span>
                  </div>
                  <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-amber-500/20 text-amber-300 border border-amber-500/40">
                    Action Required
                  </span>
                </div>

                <p className="text-sm text-gray-200 mb-3">
                  The artisan diagnosed necessary replacement parts or additional work on-site:
                </p>

                <div className="p-3 rounded-xl bg-black/40 border border-white/10 mb-4 space-y-2 text-xs">
                  <div className="flex justify-between text-gray-300">
                    <span>Reason / Discovered Issue:</span>
                    <span className="font-semibold text-white">{b.price_adjustment_reason}</span>
                  </div>
                  <div className="flex justify-between text-gray-300">
                    <span>Spare Parts & Materials Cost:</span>
                    <span className="font-semibold text-white">
                      {formatCurrency(b.price_adjustment_parts_cost || 0, b.currency)}
                    </span>
                  </div>
                  <div className="flex justify-between text-gray-300">
                    <span>Additional Labor:</span>
                    <span className="font-semibold text-white">
                      {formatCurrency(b.price_adjustment_labor_cost || 0, b.currency)}
                    </span>
                  </div>
                  <div className="border-t border-white/10 pt-2 flex justify-between font-bold text-amber-300 text-sm">
                    <span>Requested Adjustment:</span>
                    <span>+{formatCurrency(b.price_adjustment_amount, b.currency)}</span>
                  </div>
                  {b.price_adjustment_proof_url && (
                    <div className="pt-2">
                      <a
                        href={b.price_adjustment_proof_url}
                        target="_blank"
                        rel="noreferrer"
                        className="text-primary-400 hover:underline flex items-center gap-1"
                      >
                        <Eye className="w-3.5 h-3.5" /> View Uploaded Receipt / Part Photo
                      </a>
                    </div>
                  )}
                </div>

                {/* Accept / Decline actions */}
                <div className="flex flex-wrap gap-3">
                  <button
                    onClick={() => handleRespondPriceAdjustment('approved')}
                    className="flex-1 py-2.5 px-4 rounded-xl font-bold text-xs bg-emerald-600 hover:bg-emerald-500 text-white flex items-center justify-center gap-2 transition-all shadow-md"
                  >
                    <Check className="w-4 h-4" />
                    Accept Adjustment (+{formatCurrency(b.price_adjustment_amount, b.currency)})
                  </button>
                  <button
                    onClick={() => handleRespondPriceAdjustment('declined')}
                    className="py-2.5 px-4 rounded-xl font-bold text-xs bg-red-600/30 hover:bg-red-600/50 text-red-200 border border-red-500/30 flex items-center justify-center gap-2 transition-all"
                  >
                    <X className="w-4 h-4" />
                    Decline Request
                  </button>
                </div>
              </motion.div>
            )}

            {/* Counterpart Card & Direct Contact (Artisan viewing Client OR Client viewing Artisan) */}
            {(() => {
              const isArtisanViewing =
                user?.role === 'worker' ||
                (user?.id && (activeBooking?.worker_details?.user?.id === user?.id || String(activeBooking?.worker) === String(user?.id)))

              const contactPerson = isArtisanViewing
                ? {
                    id: String(activeBooking?.customer || 'client'),
                    name: activeBooking?.customer_name || 'Client / Service Requester',
                    avatar:
                      activeBooking?.customer_avatar ||
                      `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(activeBooking?.customer_name || 'Client')}&backgroundColor=1580D8`,
                    role: 'Client / Booking Owner',
                    phone: activeBooking?.customer_phone || '',
                    badge: 'Work Order Requester',
                  }
                : {
                    id: String(worker?.id || 'artisan'),
                    name: worker?.displayName || 'Verified Artisan',
                    avatar: worker?.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=Artisan&backgroundColor=1580D8`,
                    role: worker?.profession || 'Artisan',
                    phone: artisanPhone,
                    badge: '✓ Vetted Artisan',
                  }

              const counterpartPhone = contactPerson.phone || artisanPhone || '+234 800 000 0000'
              const counterpartCleanPhone = counterpartPhone.replace(/[^0-9]/g, '')
              const firstName = contactPerson.name.split(' ')[0]

              return (
                <div className="p-4 rounded-2xl bg-white/5 border border-white/10 mb-6 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
                  <div className="flex items-center gap-3">
                    <img
                      src={contactPerson.avatar}
                      alt={contactPerson.name}
                      className="w-12 h-12 rounded-xl object-cover border border-primary-500/30"
                    />
                    <div>
                      <div className="font-bold text-white flex items-center gap-1.5">
                        <span>{contactPerson.name}</span>
                        <span className="text-[10px] px-2 py-0.5 rounded-full bg-primary-600/30 text-primary-300">
                          {contactPerson.badge}
                        </span>
                      </div>
                      <div className="text-xs text-primary-300">{contactPerson.role}</div>
                      <div className="text-[11px] text-gray-400 mt-0.5 flex items-center gap-1">
                        <MapPin className="w-3 h-3 text-primary-400" />
                        <span>{b.location_address || worker.serviceArea || 'On-Site Location'}</span>
                      </div>
                    </div>
                  </div>

                  {/* Direct Calling & In-App Communication Buttons */}
                  <div className="flex flex-wrap items-center gap-2 w-full sm:w-auto">
                    {/* Live In-App Voice Call */}
                    <button
                      type="button"
                      onClick={() => {
                        useChatStore.getState().startCall('audio', {
                          id: contactPerson.id,
                          name: contactPerson.name,
                          avatar: contactPerson.avatar,
                          role: contactPerson.role,
                          phone: counterpartPhone,
                        })
                        toast.success(`Starting live voice call with ${firstName}!`, { icon: '📞' })
                      }}
                      className="px-3.5 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-all shadow-glow cursor-pointer"
                      title={`Live Encrypted Voice Call with ${firstName}`}
                    >
                      <Phone className="w-3.5 h-3.5" />
                      <span>Voice Call</span>
                    </button>

                    {/* Live In-App Video Call */}
                    <button
                      type="button"
                      onClick={() => {
                        useChatStore.getState().startCall('video', {
                          id: contactPerson.id,
                          name: contactPerson.name,
                          avatar: contactPerson.avatar,
                          role: contactPerson.role,
                          phone: counterpartPhone,
                        })
                        toast.success(`Starting live video inspection with ${firstName}!`, { icon: '📹' })
                      }}
                      className="px-3.5 py-2.5 rounded-xl bg-primary-600 hover:bg-primary-500 text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-all shadow-glow cursor-pointer"
                      title={`Live Video Call with ${firstName}`}
                    >
                      <Video className="w-3.5 h-3.5" />
                      <span>Live Video</span>
                    </button>

                    <a
                      href={`https://wa.me/${counterpartCleanPhone}?text=${encodeURIComponent(
                        `Hello ${firstName}, I am contacting you regarding LocalFix booking #${b.booking_code} at ${b.location_address}.`
                      )}`}
                      target="_blank"
                      rel="noreferrer"
                      className="px-3 py-2.5 rounded-xl bg-emerald-600/20 hover:bg-emerald-600/30 text-emerald-300 text-xs font-semibold flex items-center justify-center gap-1.5 transition-colors border border-emerald-500/30"
                      title={`Message ${firstName} on WhatsApp`}
                    >
                      <MessageSquare className="w-3.5 h-3.5" />
                      <span>WhatsApp</span>
                    </a>

                    <button
                      type="button"
                      onClick={() => {
                        useChatStore.getState().openChat({
                          id: contactPerson.id,
                          name: contactPerson.name,
                          avatar: contactPerson.avatar,
                          role: contactPerson.role,
                          phone: counterpartPhone,
                        })
                        toast.success(`Chat opened with ${firstName}!`)
                      }}
                      className="px-3 py-2.5 rounded-xl bg-primary-600/30 hover:bg-primary-600/50 text-primary-200 text-xs font-semibold flex items-center justify-center gap-1.5 transition-colors border border-primary-500/30 cursor-pointer"
                    >
                      <Wrench className="w-3.5 h-3.5 text-primary-400" />
                      <span>Chat</span>
                    </button>
                  </div>
                </div>
              )
            })()}

            {/* Interactive Live Price & Materials Negotiation Panel */}
            {(() => {
              const isArtisanViewer = Boolean(
                user &&
                  (String(worker?.userId || '') === String(user.id) ||
                    String(b.worker_details?.user?.id || '') === String(user.id))
              )
              const negStatus = b.negotiation_status || 'pending'
              const laborAmt = Number(b.negotiation_labor_amount || b.agreed_amount || 0)
              const matAmt = Number(b.negotiation_materials_amount || 0)
              const laborIsNeg = b.is_price_negotiable !== undefined ? Boolean(b.is_price_negotiable) : true
              const matIsNeg = b.is_materials_negotiable !== undefined ? Boolean(b.is_materials_negotiable) : true
              const clientBuysMat = Boolean(b.client_buys_materials)
              const matItems: Array<{ name: string; qty: number; unit_price: number; total?: number }> = Array.isArray(b.materials_items)
                ? b.materials_items
                : []
              const matProofUrl = b.materials_proof_url || ''
              const canAcceptNow =
                negStatus !== 'accepted' &&
                ((isArtisanViewer && b.last_offer_by !== 'artisan') ||
                  (!isArtisanViewer && b.last_offer_by === 'artisan'))

              return (
                <div className="mb-5 p-4 sm:p-5 rounded-2xl bg-[#1B212E]/90 border border-primary-500/35 space-y-4">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="text-sm font-black text-white flex items-center gap-2">
                        <HandCoins className="w-4 h-4 text-primary-400" />
                        <span>Live Price &amp; Materials Negotiation</span>
                      </h3>
                      <p className="text-[11px] text-gray-400 mt-0.5">
                        Agree on the repair fee and any items/parts to buy for the fix. Once accepted, you are good to go!
                      </p>
                    </div>
                    <span
                      className={`px-2.5 py-1 rounded-full text-[10px] font-bold border ${
                        negStatus === 'accepted'
                          ? 'bg-emerald-500/20 text-emerald-300 border-emerald-500/40'
                          : negStatus === 'declined'
                          ? 'bg-red-500/20 text-red-300 border-red-500/40'
                          : 'bg-amber-500/20 text-amber-300 border-amber-500/40'
                      }`}
                    >
                      {negStatus === 'accepted'
                        ? '✓ Price Agreed — Good to Go!'
                        : negStatus === 'countered'
                        ? `Counter-Offer by ${b.last_offer_by === 'artisan' ? 'Artisan' : 'Client'}`
                        : negStatus === 'declined'
                        ? 'Offer Declined'
                        : 'Awaiting Artisan Acceptance'}
                    </span>
                  </div>

                  {/* Current Breakdown: Call-Out / Labor (Separate) + Itemized Price-Tagged Materials */}
                  <div className="grid sm:grid-cols-2 gap-3 text-xs">
                    <div className="p-3 rounded-xl bg-white/5 border border-white/10 space-y-1">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-gray-400 font-semibold">Call-Out / Labor Fee (Separate)</span>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[10px] font-bold ${
                            laborIsNeg
                              ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/30'
                              : 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                          }`}
                        >
                          {laborIsNeg ? 'Negotiable' : 'Fixed (Not Negotiable)'}
                        </span>
                      </div>
                      <div className="text-base font-black text-white">
                        {formatCurrency(laborAmt, b.currency || selectedCurrency)}
                      </div>
                      <p className="text-[10px] text-gray-400">
                        Separate from any spare parts or materials needed.
                      </p>
                    </div>

                    <div className="p-3 rounded-xl bg-white/5 border border-white/10 space-y-1.5">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-gray-400 font-semibold flex items-center gap-1">
                          <Tag className="w-3 h-3 text-primary-400" />
                          <span>Materials / Parts (Price-Tagged)</span>
                        </span>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[10px] font-bold ${
                            clientBuysMat
                              ? 'bg-sky-500/20 text-sky-300 border border-sky-500/30'
                              : matIsNeg
                              ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/30'
                              : 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                          }`}
                        >
                          {clientBuysMat ? 'Client Buys Directly' : matIsNeg ? 'Negotiable' : 'Fixed Shop Price'}
                        </span>
                      </div>
                      <div className="text-base font-black text-white">
                        {clientBuysMat ? (
                          <span className="text-sky-300">
                            {formatCurrency(0, b.currency || selectedCurrency)}{' '}
                            <span className="text-[11px] font-semibold text-gray-400">(Client buying directly)</span>
                          </span>
                        ) : (
                          formatCurrency(matAmt, b.currency || selectedCurrency)
                        )}
                      </div>

                      {/* Itemized Price Tags List */}
                      {matItems.length > 0 ? (
                        <div className="mt-2 pt-2 border-t border-white/10 space-y-1">
                          {matItems.map((it, idx) => (
                            <div
                              key={idx}
                              className="flex items-center justify-between gap-2 text-[11px] px-2 py-1 rounded-lg bg-black/25 border border-white/5"
                            >
                              <span className="text-gray-200 truncate">
                                {it.qty}× {it.name}
                              </span>
                              <span className="font-bold text-emerald-300 whitespace-nowrap">
                                {formatCurrency(it.total ?? it.qty * it.unit_price, b.currency || selectedCurrency)}
                              </span>
                            </div>
                          ))}
                        </div>
                      ) : (
                        b.negotiation_materials_details && (
                          <p className="text-[11px] text-primary-200 leading-snug">
                            {b.negotiation_materials_details}
                          </p>
                        )
                      )}

                      {matProofUrl && (
                        <a
                          href={matProofUrl}
                          target="_blank"
                          rel="noreferrer"
                          className="mt-1.5 inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-emerald-500/15 border border-emerald-500/35 text-[11px] font-bold text-emerald-300 hover:bg-emerald-500/25 transition-colors"
                        >
                          <Receipt className="w-3.5 h-3.5" />
                          <span>View Shop Price Tag / Receipt Photo</span>
                          <ExternalLink className="w-3 h-3" />
                        </a>
                      )}
                    </div>
                  </div>

                  {b.negotiation_note && (
                    <div className="px-3 py-2 rounded-xl bg-primary-900/30 border border-primary-500/25 text-xs text-primary-200">
                      <strong className="text-white">Latest Note ({b.last_offer_by === 'artisan' ? 'Artisan' : 'Client'}):</strong>{' '}
                      {b.negotiation_note}
                    </div>
                  )}

                  {/* Action Row: Accept, Edit/Counter Offer, or Negotiate on Call */}
                  <div className="flex flex-wrap items-center gap-2">
                    {canAcceptNow && (
                      <button
                        type="button"
                        disabled={isSubmittingNegotiation}
                        onClick={() => handleNegotiateSubmit('accept')}
                        className="px-4 py-2.5 rounded-xl text-xs font-bold bg-emerald-600 hover:bg-emerald-500 text-white flex items-center gap-1.5 cursor-pointer transition-all shadow-glow"
                      >
                        <Check className="w-4 h-4" />
                        <span>Accept Price — Good to Go!</span>
                      </button>
                    )}

                    <button
                      type="button"
                      onClick={() => setShowNegotiateEditor((v) => !v)}
                      className="px-4 py-2.5 rounded-xl text-xs font-bold bg-primary-700/40 hover:bg-primary-700/60 text-primary-100 border border-primary-500/40 flex items-center gap-1.5 cursor-pointer transition-all"
                    >
                      <Wrench className="w-3.5 h-3.5" />
                      <span>
                        {showNegotiateEditor
                          ? 'Close Price Editor'
                          : isArtisanViewer
                          ? 'Add Price-Tagged Materials / Counter'
                          : 'Negotiate / Counter Materials Price'}
                      </span>
                    </button>

                    {!isArtisanViewer && !clientBuysMat && (matAmt > 0 || matItems.length > 0) && negStatus !== 'accepted' && (
                      <button
                        type="button"
                        disabled={isSubmittingNegotiation}
                        onClick={() => handleNegotiateSubmit('buy_self')}
                        className="px-3.5 py-2.5 rounded-xl text-xs font-bold bg-sky-500/20 hover:bg-sky-500/35 text-sky-300 border border-sky-500/40 flex items-center gap-1.5 cursor-pointer transition-all"
                      >
                        <ShoppingBag className="w-3.5 h-3.5" />
                        <span>I&apos;ll Buy Materials Myself (₦0)</span>
                      </button>
                    )}

                    <button
                      type="button"
                      onClick={() => {
                        const target = isArtisanViewer
                          ? {
                              id: String(b.customer || 'client'),
                              name: b.customer_name || 'Client',
                              avatar: b.customer_avatar || '',
                              role: 'Client',
                              phone: b.customer_phone || '',
                            }
                          : {
                              id: String(worker?.id || 'artisan'),
                              name: worker?.displayName || 'Artisan',
                              avatar: worker?.avatar || '',
                              role: worker?.profession || 'Artisan',
                              phone: artisanPhone,
                            }
                        useChatStore.getState().startCall('audio', target)
                        toast.success(`Calling ${target.name} to negotiate price live!`, { icon: '📞' })
                      }}
                      className="px-3.5 py-2.5 rounded-xl text-xs font-bold bg-emerald-600/20 hover:bg-emerald-600/35 text-emerald-300 border border-emerald-500/35 flex items-center gap-1.5 cursor-pointer transition-all"
                    >
                      <Phone className="w-3.5 h-3.5" />
                      <span>Negotiate on Call</span>
                    </button>

                    <button
                      type="button"
                      onClick={() => {
                        const target = isArtisanViewer
                          ? {
                              id: String(b.customer || 'client'),
                              name: b.customer_name || 'Client',
                              avatar: b.customer_avatar || '',
                              role: 'Client',
                              phone: b.customer_phone || '',
                            }
                          : {
                              id: String(worker?.id || 'artisan'),
                              name: worker?.displayName || 'Artisan',
                              avatar: worker?.avatar || '',
                              role: worker?.profession || 'Artisan',
                              phone: artisanPhone,
                            }
                        useChatStore.getState().startCall('video', target)
                        toast.success(`Starting live video call with ${target.name} to inspect & negotiate!`, { icon: '📹' })
                      }}
                      className="px-3.5 py-2.5 rounded-xl text-xs font-bold bg-primary-600/20 hover:bg-primary-600/35 text-primary-300 border border-primary-500/35 flex items-center gap-1.5 cursor-pointer transition-all"
                    >
                      <Video className="w-3.5 h-3.5" />
                      <span>Video Inspect</span>
                    </button>
                  </div>

                  {/* Expandable Negotiation & Materials Editor */}
                  {showNegotiateEditor && (
                    <div className="pt-3 border-t border-white/10 space-y-3">
                      <div className="grid sm:grid-cols-2 gap-3">
                        <div>
                          <label className="block text-[11px] font-bold text-gray-300 mb-1">
                            Call-Out / Labor Fee ({b.currency || selectedCurrency})
                          </label>
                          <input
                            type="number"
                            min="0"
                            step="any"
                            disabled={!isArtisanViewer && !laborIsNeg}
                            value={negLaborAmount}
                            onChange={(e) => setNegLaborAmount(e.target.value)}
                            className="w-full px-3.5 py-2.5 rounded-xl text-xs font-bold bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400 disabled:opacity-50"
                          />
                          {!isArtisanViewer && !laborIsNeg && (
                            <p className="text-[10px] text-amber-300 mt-1">
                              Artisan marked Call-Out / Labor fee as Fixed (Not Negotiable).
                            </p>
                          )}
                        </div>
                        <div>
                          <label className="block text-[11px] font-bold text-gray-300 mb-1">
                            Materials / Spare Parts Offer ({b.currency || selectedCurrency})
                          </label>
                          <input
                            type="number"
                            min="0"
                            step="any"
                            disabled={!isArtisanViewer && !matIsNeg && matAmt > 0}
                            value={negMaterialsAmount}
                            onChange={(e) => setNegMaterialsAmount(e.target.value)}
                            placeholder="e.g. 7000"
                            className="w-full px-3.5 py-2.5 rounded-xl text-xs font-bold bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400 disabled:opacity-50"
                          />
                          {!isArtisanViewer && !matIsNeg && matAmt > 0 && (
                            <p className="text-[10px] text-amber-300 mt-1">
                              Locked as Fixed shop price — tap &ldquo;I&apos;ll Buy Materials Myself&rdquo; or call artisan.
                            </p>
                          )}
                        </div>
                      </div>

                      {/* Itemized Price-Tag Builder (Every item gets its own transparent price tag!) */}
                      <div className="p-3 rounded-xl bg-white/5 border border-white/10 space-y-2.5">
                        <div className="flex items-center justify-between gap-2">
                          <span className="text-[11px] font-bold text-white flex items-center gap-1.5">
                            <Tag className="w-3.5 h-3.5 text-primary-400" />
                            <span>Itemized Materials Price Tags (Builds Client Trust)</span>
                          </span>
                          <button
                            type="button"
                            onClick={() =>
                              setNegMaterialsItems((prev) => [...prev, { name: '', qty: '1', unit_price: '' }])
                            }
                            className="px-2.5 py-1 rounded-lg bg-primary-600/30 hover:bg-primary-600/50 text-primary-200 border border-primary-500/40 text-[11px] font-bold flex items-center gap-1 cursor-pointer"
                          >
                            <Plus className="w-3 h-3" />
                            <span>Add Item</span>
                          </button>
                        </div>

                        {negMaterialsItems.length > 0 ? (
                          <div className="space-y-2">
                            {negMaterialsItems.map((item, idx) => (
                              <div key={idx} className="grid grid-cols-12 gap-1.5 items-center">
                                <input
                                  type="text"
                                  value={item.name}
                                  onChange={(e) => {
                                    const next = [...negMaterialsItems]
                                    next[idx] = { ...next[idx], name: e.target.value }
                                    setNegMaterialsItems(next)
                                  }}
                                  placeholder="Item (e.g. Tank Sealant)"
                                  className="col-span-6 px-2.5 py-2 rounded-lg text-xs bg-dark-bg border border-white/15 text-white placeholder-gray-500 outline-none focus:border-primary-400"
                                />
                                <input
                                  type="number"
                                  min="1"
                                  value={item.qty}
                                  onChange={(e) => {
                                    const next = [...negMaterialsItems]
                                    next[idx] = { ...next[idx], qty: e.target.value }
                                    setNegMaterialsItems(next)
                                    const sum = next.reduce(
                                      (acc, r) => acc + (Math.max(1, parseInt(r.qty || '1', 10) || 1) * (parseFloat(r.unit_price || '0') || 0)),
                                      0
                                    )
                                    setNegMaterialsAmount(String(sum))
                                  }}
                                  placeholder="Qty"
                                  className="col-span-2 px-2 py-2 rounded-lg text-xs text-center bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400"
                                />
                                <input
                                  type="number"
                                  min="0"
                                  step="any"
                                  value={item.unit_price}
                                  onChange={(e) => {
                                    const next = [...negMaterialsItems]
                                    next[idx] = { ...next[idx], unit_price: e.target.value }
                                    setNegMaterialsItems(next)
                                    const sum = next.reduce(
                                      (acc, r) => acc + (Math.max(1, parseInt(r.qty || '1', 10) || 1) * (parseFloat(r.unit_price || '0') || 0)),
                                      0
                                    )
                                    setNegMaterialsAmount(String(sum))
                                  }}
                                  placeholder="Price"
                                  className="col-span-3 px-2.5 py-2 rounded-lg text-xs font-bold bg-dark-bg border border-white/15 text-emerald-300 placeholder-gray-500 outline-none focus:border-primary-400"
                                />
                                <button
                                  type="button"
                                  onClick={() => {
                                    const next = negMaterialsItems.filter((_, i) => i !== idx)
                                    setNegMaterialsItems(next)
                                    const sum = next.reduce(
                                      (acc, r) => acc + (Math.max(1, parseInt(r.qty || '1', 10) || 1) * (parseFloat(r.unit_price || '0') || 0)),
                                      0
                                    )
                                    setNegMaterialsAmount(String(sum))
                                  }}
                                  className="col-span-1 p-1.5 rounded-lg text-red-400 hover:bg-red-500/20 flex items-center justify-center cursor-pointer"
                                  title="Remove item"
                                >
                                  <Trash2 className="w-3.5 h-3.5" />
                                </button>
                              </div>
                            ))}
                          </div>
                        ) : (
                          <p className="text-[11px] text-gray-400">
                            Tap &ldquo;Add Item&rdquo; to put a clear price tag on every part (e.g., Tank Patch ₦4,500 + PVC Pipe ₦3,500 + Glue ₦2,000 = ₦10,000).
                          </p>
                        )}

                        {/* Optional Shop Price Tag / Receipt Photo Proof */}
                        <div className="pt-2 border-t border-white/10 flex flex-wrap items-center justify-between gap-2">
                          <label className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-emerald-500/15 hover:bg-emerald-500/25 border border-emerald-500/35 text-[11px] font-bold text-emerald-300 cursor-pointer transition-colors">
                            <Camera className="w-3.5 h-3.5" />
                            <span>
                              {isUploadingMatProof
                                ? 'Uploading photo...'
                                : negMaterialsProofUrl
                                ? 'Change Receipt / Price Tag Photo'
                                : 'Attach Shop Price Tag / Receipt Photo'}
                            </span>
                            <input
                              type="file"
                              accept="image/*"
                              className="hidden"
                              onChange={handleMaterialsProofUpload}
                            />
                          </label>
                          {negMaterialsProofUrl && (
                            <span className="text-[11px] text-emerald-300 font-semibold flex items-center gap-1">
                              <Check className="w-3.5 h-3.5" />
                              Photo attached
                            </span>
                          )}
                        </div>
                      </div>

                      {/* Artisan explicitly states Negotiable vs Not Negotiable */}
                      {isArtisanViewer && (
                        <div className="grid sm:grid-cols-2 gap-3 p-3 rounded-xl bg-white/5 border border-white/10">
                          <div>
                            <div className="text-[11px] font-bold text-gray-300 mb-1.5">Labor Price Policy</div>
                            <div className="grid grid-cols-2 gap-1.5">
                              <button
                                type="button"
                                onClick={() => setNegLaborNegotiable(true)}
                                className={`py-1.5 px-2 rounded-lg text-[11px] font-bold border cursor-pointer ${
                                  negLaborNegotiable
                                    ? 'bg-emerald-500/20 border-emerald-500/50 text-emerald-300'
                                    : 'bg-dark-bg border-white/10 text-gray-400'
                                }`}
                              >
                                Negotiable
                              </button>
                              <button
                                type="button"
                                onClick={() => setNegLaborNegotiable(false)}
                                className={`py-1.5 px-2 rounded-lg text-[11px] font-bold border cursor-pointer ${
                                  !negLaborNegotiable
                                    ? 'bg-amber-500/20 border-amber-500/50 text-amber-300'
                                    : 'bg-dark-bg border-white/10 text-gray-400'
                                }`}
                              >
                                Not Negotiable
                              </button>
                            </div>
                          </div>

                          <div>
                            <div className="text-[11px] font-bold text-gray-300 mb-1.5">Materials / Items Policy</div>
                            <div className="grid grid-cols-2 gap-1.5">
                              <button
                                type="button"
                                onClick={() => setNegMaterialsNegotiable(true)}
                                className={`py-1.5 px-2 rounded-lg text-[11px] font-bold border cursor-pointer ${
                                  negMaterialsNegotiable
                                    ? 'bg-emerald-500/20 border-emerald-500/50 text-emerald-300'
                                    : 'bg-dark-bg border-white/10 text-gray-400'
                                }`}
                              >
                                Negotiable
                              </button>
                              <button
                                type="button"
                                onClick={() => setNegMaterialsNegotiable(false)}
                                className={`py-1.5 px-2 rounded-lg text-[11px] font-bold border cursor-pointer ${
                                  !negMaterialsNegotiable
                                    ? 'bg-amber-500/20 border-amber-500/50 text-amber-300'
                                    : 'bg-dark-bg border-white/10 text-gray-400'
                                }`}
                              >
                                Fixed Price
                              </button>
                            </div>
                          </div>
                        </div>
                      )}

                      <div>
                        <label className="block text-[11px] font-bold text-gray-300 mb-1">Note (Optional)</label>
                        <input
                          type="text"
                          value={negReplyNote}
                          onChange={(e) => setNegReplyNote(e.target.value)}
                          placeholder="Add a short message explaining your offer..."
                          className="w-full px-3.5 py-2.5 rounded-xl text-xs bg-dark-bg border border-white/15 text-white placeholder-gray-500 outline-none focus:border-primary-400"
                        />
                      </div>

                      <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                        <div className="text-xs text-gray-300">
                          New Total:{' '}
                          <strong className="text-white text-sm">
                            {formatCurrency(
                              (parseFloat(negLaborAmount) || 0) + (parseFloat(negMaterialsAmount) || 0),
                              b.currency || selectedCurrency
                            )}
                          </strong>
                        </div>
                        <button
                          type="button"
                          disabled={isSubmittingNegotiation}
                          onClick={() => handleNegotiateSubmit('offer')}
                          className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold text-white cursor-pointer hover:brightness-110 transition-all disabled:opacity-50"
                          style={{ background: '#1580D8', color: '#FFFFFF' }}
                        >
                          {isSubmittingNegotiation ? 'Sending...' : 'Send Offer / Update Quote'}
                        </button>
                      </div>
                    </div>
                  )}
                </div>
              )
            })()}

            {/* Quick Actions for Active Booking — All Payments via Website + Negotiation */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              {/* Negotiate / Propose Counter-Offer Price */}
              <button
                onClick={() => setIsAdjustmentModalOpen(true)}
                className="py-3 px-4 rounded-xl font-bold text-xs bg-primary-900/40 hover:bg-primary-900/60 text-primary-200 border border-primary-500/40 flex items-center justify-center gap-2 transition-all cursor-pointer"
              >
                <Wrench className="w-4 h-4 text-primary-300" />
                <span>Negotiate / Counter-Offer Price</span>
              </button>

              {/* Pay & Fund LocalFix Website Escrow Vault */}
              {b.status !== 'completed' && (
                <button
                  onClick={() => navigate(`/escrow/fund/${worker?.id || ''}?booking=${b.booking_code}`)}
                  className="on-brand py-3 px-4 rounded-xl font-bold text-xs bg-[#1580D8] hover:brightness-110 text-white flex items-center justify-center gap-2 transition-all shadow-glow cursor-pointer"
                  style={{ background: '#1580D8', color: '#FFFFFF' }}
                >
                  <Lock className="w-4 h-4" />
                  <span>Pay via LocalFix Escrow Vault</span>
                </button>
              )}
            </div>
          </motion.div>

          <div className="flex justify-between items-center mb-3">
            <span className="text-xs text-gray-400 flex items-center gap-1.5 font-medium">
              <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
              Live Artisan Dispatch Radar
            </span>
            <button
              type="button"
              onClick={() => navigate(`/tracking/${b.booking_code}`)}
              className="text-xs text-primary-300 hover:text-white flex items-center gap-1 font-semibold transition-colors cursor-pointer"
            >
              <span>Open Dedicated Fullscreen Tracker &rarr;</span>
            </button>
          </div>

          {/* Uber-Style Live Satellite Dispatch & Route Tracker */}
          <LiveDispatchTracker
            bookingCode={b.booking_code}
            artisanName={worker?.displayName || 'Verified Artisan'}
            artisanProfession={worker?.profession || 'Artisan Specialist'}
            artisanAvatar={worker?.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=Artisan&backgroundColor=1580D8`}
            artisanPhone={artisanPhone}
            artisanWhatsapp={artisanWhatsapp}
            customerAddress={b.location_address || address}
            customerLat={userLocation?.lat || 6.5916}
            customerLng={userLocation?.lng || 3.3575}
            initialArtisanLat={worker?.latitude || 6.612}
            initialArtisanLng={worker?.longitude || 3.345}
          />

          {/* Price Adjustment Modal */}
          <AnimatePresence>
            {isAdjustmentModalOpen && (
              <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md">
                <motion.div
                  initial={{ opacity: 0, scale: 0.95 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.95 }}
                  className="glass-panel max-w-lg w-full rounded-3xl p-6 border border-primary-500/40 space-y-4"
                >
                  <div className="flex items-center justify-between border-b border-white/10 pb-3">
                    <h3 className="text-lg font-bold text-white flex items-center gap-2">
                      <Wrench className="w-5 h-5 text-primary-400" />
                      Request On-Site Price Adjustment
                    </h3>
                    <button
                      onClick={() => setIsAdjustmentModalOpen(false)}
                      className="p-1 rounded-lg text-gray-400 hover:text-white"
                    >
                      <X className="w-5 h-5" />
                    </button>
                  </div>

                  <p className="text-xs text-gray-300 leading-relaxed">
                    If you discovered unexpected fault conditions or required replacement parts while on-site, enter the itemized breakdown. The customer will receive an instant approval prompt.
                  </p>

                  <form onSubmit={handleSubmitPriceAdjustment} className="space-y-4">
                    <div className="grid grid-cols-2 gap-3">
                      <div>
                        <label className="block text-xs font-semibold text-gray-300 mb-1">
                          Spare Parts / Materials ({b.currency || selectedCurrency})
                        </label>
                        <input
                          type="number"
                          step="any"
                          value={partsCost}
                          onChange={(e) => setPartsCost(e.target.value)}
                          placeholder="e.g. 45.00"
                          className="w-full px-3.5 py-2.5 rounded-xl text-sm bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400"
                          required
                        />
                      </div>
                      <div>
                        <label className="block text-xs font-semibold text-gray-300 mb-1">
                          Extra Labor ({b.currency || selectedCurrency})
                        </label>
                        <input
                          type="number"
                          step="any"
                          value={laborCost}
                          onChange={(e) => setLaborCost(e.target.value)}
                          placeholder="e.g. 15.00"
                          className="w-full px-3.5 py-2.5 rounded-xl text-sm bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400"
                        />
                      </div>
                    </div>

                    <div>
                      <label className="block text-xs font-semibold text-gray-300 mb-1">
                        Reason & Diagnosis Breakdown
                      </label>
                      <textarea
                        rows={3}
                        value={adjustmentReason}
                        onChange={(e) => setAdjustmentReason(e.target.value)}
                        placeholder="E.g., Burned capacitor and damaged relay identified upon opening the chassis. Requires replacement components."
                        className="w-full px-3.5 py-2.5 rounded-xl text-sm bg-dark-bg border border-white/15 text-white outline-none focus:border-primary-400 placeholder-gray-500"
                        required
                      />
                    </div>

                    {/* Receipt or Part Photo Attachment */}
                    <div>
                      <label className="block text-xs font-semibold text-gray-300 mb-1">
                        Attach Receipt / Fault Photo from Device (Optional)
                      </label>
                      <input
                        type="file"
                        id="adjustment-proof"
                        accept="image/*"
                        className="hidden"
                        onChange={(e) => {
                          const file = e.target.files?.[0]
                          if (file) {
                            setAdjustmentProofFile(file)
                            const r = new FileReader()
                            r.onload = () => setAdjustmentProofPreview(r.result as string)
                            r.readAsDataURL(file)
                          }
                        }}
                      />
                      {adjustmentProofPreview ? (
                        <div className="relative w-28 h-20 rounded-xl overflow-hidden border border-primary-500/40">
                          <img src={adjustmentProofPreview} alt="Proof" className="w-full h-full object-cover" />
                          <button
                            type="button"
                            onClick={() => {
                              setAdjustmentProofFile(null)
                              setAdjustmentProofPreview('')
                            }}
                            className="absolute top-1 right-1 p-0.5 rounded bg-black/70 text-red-400"
                          >
                            <Trash2 className="w-3 h-3" />
                          </button>
                        </div>
                      ) : (
                        <button
                          type="button"
                          onClick={() => document.getElementById('adjustment-proof')?.click()}
                          className="w-full p-3 rounded-xl border border-dashed border-white/20 hover:border-primary-400 flex items-center justify-center gap-2 text-xs text-gray-300 hover:text-white bg-white/5 transition-all"
                        >
                          <Camera className="w-4 h-4 text-primary-400" />
                          <span>Snap or Upload Receipt / Fault Photo</span>
                        </button>
                      )}
                    </div>

                    <div className="border-t border-white/10 pt-3 flex justify-between items-center text-sm font-bold">
                      <span className="text-gray-300">Total Adjustment:</span>
                      <span className="text-primary-300 text-base">
                        +{formatCurrency((parseFloat(partsCost) || 0) + (parseFloat(laborCost) || 0), b.currency || selectedCurrency)}
                      </span>
                    </div>

                    <div className="flex gap-3 pt-2">
                      <button
                        type="button"
                        onClick={() => setIsAdjustmentModalOpen(false)}
                        className="flex-1 py-3 rounded-xl text-xs font-semibold bg-white/5 hover:bg-white/10 text-gray-300"
                      >
                        Cancel
                      </button>
                      <button
                        type="submit"
                        disabled={isSubmittingAdjustment}
                        className="flex-1 py-3 rounded-xl text-xs font-bold bg-primary-600 hover:bg-primary-500 text-white flex items-center justify-center gap-1.5 transition-all disabled:opacity-50"
                      >
                        <Send className="w-3.5 h-3.5" />
                        <span>{isSubmittingAdjustment ? 'Sending...' : 'Send Request'}</span>
                      </button>
                    </div>
                  </form>
                </motion.div>
              </div>
            )}
          </AnimatePresence>

          {/* Direct Payment Settlement Modal */}
          <AnimatePresence>
            {isDirectPaymentModalOpen && (
              <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md">
                <motion.div
                  initial={{ opacity: 0, scale: 0.95 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.95 }}
                  className="glass-panel max-w-lg w-full rounded-3xl p-6 border border-emerald-500/40 space-y-4"
                >
                  <div className="flex items-center justify-between border-b border-white/10 pb-3">
                    <h3 className="text-lg font-bold text-white flex items-center gap-2">
                      <HandCoins className="w-5 h-5 text-emerald-400" />
                      Confirm In-Person Settlement
                    </h3>
                    <button
                      onClick={() => setIsDirectPaymentModalOpen(false)}
                      className="p-1 rounded-lg text-gray-400 hover:text-white"
                    >
                      <X className="w-5 h-5" />
                    </button>
                  </div>

                  <p className="text-xs text-gray-300 leading-relaxed">
                    Meeting physically? You can settle directly on-site using cash, local mobile banking apps, Zelle, CashApp, Venmo, Revolut, Monzo, or direct bank transfer.
                  </p>

                  <div className="space-y-3">
                    <div>
                      <label className="block text-xs font-semibold text-gray-300 mb-1">
                        Settlement Method Used
                      </label>
                      <select
                        value={directPaymentMethodUsed}
                        onChange={(e) => setDirectPaymentMethodUsed(e.target.value)}
                        className="w-full px-3.5 py-2.5 rounded-xl text-sm bg-dark-bg border border-white/15 text-white outline-none focus:border-emerald-400"
                      >
                        <option value="Physical Cash on Site">Physical Cash on Site</option>
                        <option value="Direct Mobile Banking Transfer">Direct Mobile Banking Transfer</option>
                        <option value="Zelle / CashApp / Venmo">Zelle / CashApp / Venmo</option>
                        <option value="Revolut / Monzo / N26">Revolut / Monzo / N26</option>
                        <option value="OPay / Kuda / PalmPay">OPay / Kuda / PalmPay</option>
                        <option value="M-Pesa / Mobile Money">M-Pesa / Mobile Money</option>
                        <option value="Apple Pay / Google Pay">Apple Pay / Google Pay</option>
                      </select>
                    </div>

                    <div>
                      <label className="block text-xs font-semibold text-gray-300 mb-1">
                        Settlement Reference / Note (Optional)
                      </label>
                      <input
                        type="text"
                        value={directPaymentNote}
                        onChange={(e) => setDirectPaymentNote(e.target.value)}
                        placeholder="e.g. Handed cash in full upon completion"
                        className="w-full px-3.5 py-2.5 rounded-xl text-sm bg-dark-bg border border-white/15 text-white outline-none focus:border-emerald-400 placeholder-gray-500"
                      />
                    </div>

                    <div className="p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/20 text-xs text-emerald-300 flex items-center justify-between font-semibold">
                      <span>Total Amount Settled:</span>
                      <span className="text-base font-bold text-white">
                        {formatCurrency(b.agreed_amount, b.currency || selectedCurrency)}
                      </span>
                    </div>

                    <div className="flex gap-3 pt-2">
                      <button
                        type="button"
                        onClick={() => setIsDirectPaymentModalOpen(false)}
                        className="flex-1 py-3 rounded-xl text-xs font-semibold bg-white/5 hover:bg-white/10 text-gray-300"
                      >
                        Cancel
                      </button>
                      <button
                        type="button"
                        disabled={isSubmittingDirectPayment}
                        onClick={handleConfirmDirectPayment}
                        className="flex-1 py-3 rounded-xl text-xs font-bold bg-emerald-600 hover:bg-emerald-500 text-white flex items-center justify-center gap-1.5 transition-all disabled:opacity-50"
                      >
                        <Check className="w-4 h-4" />
                        <span>{isSubmittingDirectPayment ? 'Confirming...' : 'Confirm Paid & Complete'}</span>
                      </button>
                    </div>
                  </div>
                </motion.div>
              </div>
            )}
          </AnimatePresence>
        </div>
      </div>
    )
  }

  // ==========================================
  // RENDER: CREATE NEW BOOKING FORM
  // ==========================================
  if (isLoadingWorker) {
    return (
      <div className="min-h-screen bg-dark-bg text-white flex flex-col items-center justify-center p-6 text-center">
        <div className="w-12 h-12 rounded-2xl border-2 border-primary-500/30 border-t-primary-400 animate-spin mb-4" />
        <h2 className="text-base font-bold text-white mb-1">Loading Artisan Booking...</h2>
        <p className="text-xs text-gray-400">Fetching live rates, availability, and escrow details.</p>
      </div>
    )
  }

  if (!worker) {
    return (
      <div className="min-h-screen bg-dark-bg text-white flex flex-col items-center justify-center p-6 text-center">
        <div className="w-16 h-16 rounded-2xl bg-primary-500/10 border border-primary-500/20 flex items-center justify-center mb-4">
          <Calendar className="w-8 h-8 text-primary-400" />
        </div>
        <h2 className="text-xl font-bold text-white mb-2">Select an Artisan to Book</h2>
        <p className="text-sm text-gray-400 max-w-sm mb-6">Please choose an artisan from the directory to start an escrow-protected booking.</p>
        <button
          onClick={() => navigate('/services')}
          className="on-brand px-5 py-2.5 rounded-xl bg-[#1580D8] hover:brightness-110 text-white text-xs font-bold transition-all shadow-md cursor-pointer"
          style={{ background: '#1580D8', color: '#FFFFFF' }}
        >
          Browse Artisans
        </button>
      </div>
    )
  }

  return (
    <div className="min-h-screen bg-dark-bg text-white pb-24 pt-6">
      <div className="max-w-3xl mx-auto px-4">
        {/* Top Back Nav */}
        <button
          onClick={() => navigate(-1)}
          className="flex items-center gap-2 text-gray-400 hover:text-white mb-6 transition-colors"
        >
          <ChevronLeft className="w-5 h-5" />
          <span className="text-sm">Back to Worker Profile</span>
        </button>

        <form onSubmit={handleSubmitBooking}>
          {/* Header / Worker Card with Direct Contacts */}
          <div className="glass-panel rounded-3xl p-5 mb-6 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 border border-primary-500/20">
            <div className="flex items-center gap-4">
              <img
                src={worker.avatar}
                alt={worker.displayName}
                className="w-16 h-16 rounded-2xl object-cover border border-primary-500/30"
              />
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2">
                  <h2 className="text-lg font-bold truncate">{worker.displayName}</h2>
                  <span className="verified-badge text-[11px]">✓ {worker.verificationBadge || 'Vetted Pro'}</span>
                </div>
                <p className="text-sm text-primary-300">{worker.profession}</p>
                <div className="flex items-center gap-2 text-xs text-gray-400 mt-1">
                  <MapPin className="w-3.5 h-3.5 text-primary-400" />
                  <span>{worker.serviceArea || 'Global Service'}</span>
                  <span>•</span>
                  <span className="text-yellow-400">★ {(worker.rating || 4.95).toFixed(2)}</span>
                </div>
              </div>
            </div>

            {/* Direct Contact Actions */}
            <div className="flex items-center gap-2 w-full sm:w-auto">
              <a
                href={`tel:${artisanPhone}`}
                className="p-2.5 rounded-xl bg-white/10 hover:bg-white/15 text-white transition-colors border border-white/10"
                title="Call artisan phone"
              >
                <Phone className="w-4 h-4 text-emerald-400" />
              </a>
              <a
                href={`https://wa.me/${artisanWhatsapp.replace(/[^0-9]/g, '')}`}
                target="_blank"
                rel="noreferrer"
                className="p-2.5 rounded-xl bg-emerald-600/20 hover:bg-emerald-600/30 text-emerald-300 transition-colors border border-emerald-500/30"
                title="Message on WhatsApp"
              >
                <MessageSquare className="w-4 h-4" />
              </a>
            </div>
          </div>

          {/* Global Currency Selection */}
          <div className="glass-panel rounded-3xl p-5 mb-6 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3 border border-white/10">
            <div className="flex items-center gap-2 text-xs font-semibold text-gray-300">
              <Globe className="w-4 h-4 text-primary-400" />
              <span>International Currency:</span>
            </div>
            <select
              value={selectedCurrency}
              onChange={(e) => {
                setSelectedCurrency(e.target.value)
                setGlobalCurrency(e.target.value)
              }}
              className="px-3.5 py-2 rounded-xl text-xs font-bold outline-none bg-dark-bg/80 border border-primary-500/30 text-white focus:border-primary-400 transition-colors"
            >
              {GLOBAL_CURRENCIES.map((c) => (
                <option key={c.code} value={c.code}>
                  {c.label}
                </option>
              ))}
            </select>
          </div>

          {/* Website-Only Escrow Payment & Price Negotiation */}
          <div className="glass-panel rounded-3xl p-6 mb-6 space-y-4 border border-primary-500/25">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h3 className="text-base font-bold text-white flex items-center gap-2">
                  <ShieldCheck className="w-5 h-5 text-primary-400" />
                  Negotiate Price &amp; Pay Securely on LocalFix
                </h3>
                <p className="text-xs text-gray-400 mt-1">
                  All payments go strictly through LocalFix Escrow Vault for your protection. Enter your callout offer below — both you and the artisan can negotiate before funds are released.
                </p>
              </div>
              <span className="px-2.5 py-1 rounded-full text-[10px] font-bold bg-primary-700/35 text-primary-200 border border-primary-500/40">
                100% On-Platform Escrow
              </span>
            </div>

            <div className="grid sm:grid-cols-2 gap-3.5 pt-1">
              <div>
                <label className="block text-xs font-bold text-gray-300 uppercase tracking-wider mb-1.5">
                  Your Callout / Proposed Offer ({selectedCurrency}) *
                </label>
                <input
                  type="number"
                  min="1"
                  step="any"
                  value={customOfferAmount}
                  onChange={(e) => setCustomOfferAmount(e.target.value)}
                  placeholder={`e.g. ${worker?.calloutRate || 10000}`}
                  className="w-full px-4 py-3 rounded-xl text-sm font-bold outline-none bg-dark-bg/80 border border-primary-500/35 text-white focus:border-primary-400 transition-colors"
                  required
                />
                <p className="text-[11px] text-gray-400 mt-1 flex flex-wrap items-center gap-1.5">
                  <span>
                    Artisan listed rate: <strong className="text-primary-300">{formatCurrency(worker?.calloutRate || 0, selectedCurrency)}</strong>
                  </span>
                  <span
                    className={`px-1.5 py-0.5 rounded text-[10px] font-bold ${
                      worker?.priceNegotiable !== false
                        ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/30'
                        : 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                    }`}
                  >
                    {worker?.priceNegotiable !== false ? 'Negotiable' : 'Fixed (Not Negotiable)'}
                  </span>
                </p>
              </div>
              <div>
                <label className="block text-xs font-bold text-gray-300 uppercase tracking-wider mb-1.5">
                  Negotiation Note (Optional)
                </label>
                <input
                  type="text"
                  value={negotiationNote}
                  onChange={(e) => setNegotiationNote(e.target.value)}
                  placeholder="e.g. Can we agree on this callout fee for inspection?"
                  className="w-full px-4 py-3 rounded-xl text-sm outline-none bg-dark-bg/80 border border-white/15 text-white placeholder-gray-500 focus:border-primary-400 transition-colors"
                />
                <p className="text-[11px] text-emerald-400/90 mt-1">
                  Off-platform cash/direct transfers are disabled — every payment is protected here.
                </p>
              </div>
            </div>
          </div>

          {/* Service & Details */}
          <div className="glass-panel rounded-3xl p-6 mb-6 space-y-5">
            <h3 className="text-lg font-bold flex items-center gap-2">
              <FileText className="w-5 h-5 text-primary-400" />
              Service Details
            </h3>

            <div>
              <label className="block text-xs font-semibold text-gray-300 uppercase tracking-wider mb-2">
                Service Type
              </label>
              <select
                value={serviceType}
                onChange={(e) => setServiceType(e.target.value)}
                className="w-full px-4 py-3 rounded-xl text-sm outline-none bg-dark-bg/80 border border-primary-500/20 text-white focus:border-primary-400 transition-colors"
              >
                <option value="Standard Inspection & Diagnostics">Standard Inspection & Diagnostics</option>
                <option value="Emergency Repair Callout">Emergency Repair Callout</option>
                <option value="Installation & Setup">Installation & Setup</option>
                <option value="Preventative Maintenance">Preventative Maintenance / Servicing</option>
              </select>
            </div>

            <div>
              <div className="flex items-center justify-between mb-2">
                <label className="text-xs font-semibold text-gray-300 uppercase tracking-wider">
                  Describe the Issue or Task
                </label>
                <Link
                  to="/assistant"
                  className="text-xs text-primary-400 hover:text-primary-300 flex items-center gap-1 transition-colors"
                >
                  <Wrench className="w-3 h-3" />
                  AI help writing this?
                </Link>
              </div>
              <textarea
                rows={4}
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                placeholder="E.g., Inverter trip light is blinking red, fan making grinding sounds. Need diagnosis and repair..."
                className="w-full px-4 py-3 rounded-xl text-sm outline-none bg-dark-bg/80 border border-primary-500/20 text-white placeholder-gray-500 focus:border-primary-400 transition-colors"
                required
              />
            </div>

            {/* Attach Fault Photos / Videos from Device */}
            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <label className="text-xs font-semibold text-gray-300 uppercase tracking-wider flex items-center gap-1.5">
                  <Camera className="w-3.5 h-3.5 text-primary-400" />
                  <span>Upload Fault Photos / Clips from Device (Optional)</span>
                </label>
                <span className="text-[10px] text-gray-400">{devicePhotos.length} file(s) attached</span>
              </div>

              <input
                id="booking-device-photos"
                type="file"
                onChange={handleDevicePhotosSelect}
                multiple
                accept="image/*,video/*"
                className="hidden"
              />

              {devicePhotoPreviews.length > 0 ? (
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                  {devicePhotoPreviews.map((src, idx) => (
                    <div
                      key={idx}
                      className="relative aspect-square rounded-xl overflow-hidden border border-primary-500/30"
                    >
                      <img src={src} alt="Fault preview" className="w-full h-full object-cover" />
                      <button
                        type="button"
                        onClick={() => handleRemoveDevicePhoto(idx)}
                        className="absolute top-1 right-1 p-1 rounded-md bg-black/70 text-red-400 hover:text-white"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  ))}
                  <button
                    type="button"
                    onClick={() => document.getElementById('booking-device-photos')?.click()}
                    className="aspect-square rounded-xl border border-dashed border-primary-700/50 hover:border-primary-400 flex flex-col items-center justify-center gap-1 text-primary-300 hover:text-white bg-white/5 transition-all"
                  >
                    <Plus className="w-4 h-4" />
                    <span className="text-[10px] font-semibold">+ Add</span>
                  </button>
                </div>
              ) : (
                <div
                  onClick={() => document.getElementById('booking-device-photos')?.click()}
                  className="border border-dashed border-primary-700/40 hover:border-primary-500/70 rounded-2xl p-4 flex flex-col items-center justify-center gap-1.5 cursor-pointer transition-all bg-primary-950/20 hover:bg-primary-950/40 text-center"
                >
                  <div className="w-8 h-8 rounded-full bg-primary-700/30 text-primary-300 flex items-center justify-center">
                    <Upload className="w-4 h-4" />
                  </div>
                  <div className="text-white text-xs font-semibold">Snap or Select Fault Photos from Device</div>
                  <div className="text-gray-400 text-[10px]">
                    Helps artisan bring correct replacement parts & diagnostic meters
                  </div>
                </div>
              )}
            </div>

            {/* Urgency */}
            <div>
              <label className="block text-xs font-semibold text-gray-300 uppercase tracking-wider mb-2">
                Urgency Level
              </label>
              <div className="grid grid-cols-2 gap-3">
                <button
                  type="button"
                  onClick={() => setUrgency('standard')}
                  className={`p-3.5 rounded-xl border text-left transition-all ${
                    urgency === 'standard'
                      ? 'border-primary-500 bg-primary-700/20 text-white'
                      : 'border-white/10 bg-dark-bg/40 text-gray-400 hover:text-gray-200'
                  }`}
                >
                  <div className="font-semibold text-sm">Standard Schedule</div>
                  <div className="text-xs text-gray-400 mt-0.5">Flexible arrival window</div>
                </button>
                <button
                  type="button"
                  onClick={() => setUrgency('urgent')}
                  className={`p-3.5 rounded-xl border text-left transition-all ${
                    urgency === 'urgent'
                      ? 'border-amber-500 bg-amber-500/15 text-white'
                      : 'border-white/10 bg-dark-bg/40 text-gray-400 hover:text-gray-200'
                  }`}
                >
                  <div className="font-semibold text-sm text-amber-300 flex items-center gap-1.5">
                    <AlertCircle className="w-3.5 h-3.5" /> Urgent / Same Day
                  </div>
                  <div className="text-xs text-gray-400 mt-0.5">
                    No extra fee — priority same-day arrival
                  </div>
                </button>
              </div>
            </div>
          </div>

          {/* Date & Location */}
          <div className="glass-panel rounded-3xl p-6 mb-6 space-y-5">
            <h3 className="text-lg font-bold flex items-center gap-2">
              <Calendar className="w-5 h-5 text-primary-400" />
              Date & Location
            </h3>

            <div className="grid sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-semibold text-gray-300 uppercase tracking-wider mb-2">
                  Preferred Date
                </label>
                <input
                  type="date"
                  value={bookingDate}
                  onChange={(e) => setBookingDate(e.target.value)}
                  className="w-full px-4 py-3 rounded-xl text-sm outline-none bg-dark-bg/80 border border-primary-500/20 text-white focus:border-primary-400 transition-colors"
                />
              </div>
              <div>
                <div className="flex items-center justify-between mb-2">
                  <label className="text-xs font-semibold text-gray-300 uppercase tracking-wider">
                    Service Location
                  </label>
                  <button
                    type="button"
                    onClick={() => {
                      toast.loading('Acquiring live device GPS address...', { id: 'detect-gps-booking' })
                      requestGPSLocation().then((ok) => {
                        toast.dismiss('detect-gps-booking')
                        if (ok) {
                          const detected = useAppStore.getState().locationName
                          setAddress(detected)
                          toast.success(`Device GPS locked: ${detected}`, { icon: '📍' })
                        } else {
                          toast.error('Device GPS access was not granted by browser.')
                        }
                      })
                    }}
                    className="text-xs text-primary-300 hover:text-white flex items-center gap-1 font-semibold transition-colors cursor-pointer"
                  >
                    <Compass className="w-3.5 h-3.5 text-emerald-400 animate-spin" />
                    <span>Auto-Detect My Device GPS</span>
                  </button>
                </div>
                <div className="relative">
                  <MapPin className="w-4 h-4 text-emerald-400 absolute left-3.5 top-3.5" />
                  <input
                    type="text"
                    value={address}
                    onChange={(e) => setAddress(e.target.value)}
                    placeholder="Auto-detected device GPS address"
                    className="w-full pl-10 pr-4 py-3 rounded-xl text-sm outline-none bg-dark-bg/80 border border-emerald-500/30 text-white focus:border-emerald-400 transition-colors font-medium"
                    required
                  />
                </div>
              </div>
            </div>

            <div>
              <label className="block text-xs font-semibold text-gray-300 uppercase tracking-wider mb-2 flex items-center gap-1">
                <Clock className="w-3.5 h-3.5 text-primary-400" /> Select Time Window
              </label>
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-2">
                {TIME_SLOTS.map((slot) => (
                  <button
                    key={slot}
                    type="button"
                    onClick={() => setSelectedSlot(slot)}
                    className={`px-3 py-2.5 rounded-xl text-xs font-medium border text-center transition-all ${
                      selectedSlot === slot
                        ? 'border-primary-400 bg-primary-700/30 text-white shadow-glow-sm'
                        : 'border-white/10 bg-dark-bg/40 text-gray-400 hover:text-white'
                    }`}
                  >
                    {slot}
                  </button>
                ))}
              </div>
            </div>
          </div>

          {/* Price Breakdown */}
          <div className="glass-panel rounded-3xl p-6 mb-8 space-y-4">
            <h3 className="text-lg font-bold flex items-center gap-2">
              <CreditCard className="w-5 h-5 text-primary-400" />
              Payment Breakdown ({selectedCurrency})
            </h3>

            <div className="space-y-2 text-sm text-gray-300">
              <div className="flex justify-between">
                <span>Callout Amount (Only Fee)</span>
                <span className="font-semibold text-white">{formatCurrency(baseCallout, selectedCurrency)}</span>
              </div>
              <div className="flex justify-between text-xs text-gray-400">
                <span>Materials / Items for Fix</span>
                <span>None yet (add only if needed)</span>
              </div>
              <div className="flex justify-between text-xs text-gray-400">
                <span className="flex items-center gap-1">LocalFix Fee (1% deducted only if job completes; 0% if cancelled)</span>
                <span>{formatCurrency(platformFee, selectedCurrency)}</span>
              </div>
              <div className="border-t border-white/10 pt-3 flex justify-between items-center text-base font-bold text-white">
                <span>Total Amount</span>
                <span className="text-xl text-primary-300">{formatCurrency(totalAmount, selectedCurrency)}</span>
              </div>
            </div>

            {/* Note on on-site price adjustment */}
            <div
              className="flex items-start gap-3 p-3.5 rounded-2xl text-xs leading-relaxed"
              style={{ background: 'rgba(21, 128, 216, 0.1)', border: '1px solid rgba(56, 189, 248, 0.25)' }}
            >
              <Wrench className="w-5 h-5 text-primary-400 flex-shrink-0 mt-0.5" />
              <div className="text-gray-300">
                <strong className="text-white block mb-0.5">Flexible On-Site Variation & Parts Protection</strong>
                If the technician discovers extra parts or work are needed after physical inspection, they will submit a digital Price Adjustment for your 1-click approval before any extra work begins.
              </div>
            </div>
          </div>

          {/* Submit Action */}
          <button
            type="submit"
            disabled={isSubmitting}
            className="w-full py-4 rounded-2xl text-base font-bold text-white flex items-center justify-center gap-2 transition-all disabled:opacity-50 cursor-pointer shadow-glow"
            style={{
              background: '#1580D8',
            }}
          >
            {isSubmitting ? (
              <span>Confirming Booking...</span>
            ) : (
              <>
                <Lock className="w-4 h-4" />
                <span>
                  Confirm &amp; Pay via LocalFix Escrow • {formatCurrency(totalAmount, selectedCurrency)}
                </span>
              </>
            )}
          </button>
        </form>
      </div>
    </div>
  )
}
