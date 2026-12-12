import { useState, useEffect, useRef } from 'react'
import { useNavigate, useLocation } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Send,
  Bot,
  User,
  Shield,
  CheckCircle,
  ArrowRight,
  Camera,
  X,
  Maximize2,
  Minimize2,
  ArrowUpRight,
  Sparkles,
} from 'lucide-react'
import { assistantApi, uploadApi } from '@/lib/api'
import { useAppStore } from '@/stores/useAppStore'
import toast from 'react-hot-toast'

const QUICK_PROMPTS = [
  'AC is blowing warm air — what could be wrong?',
  '5kVA inverter tripping on pump load',
  'How does LocalFix Escrow protection work?',
  'Pipe leak under kitchen sink — quick estimate',
]

interface Message {
  id: string
  role: 'user' | 'assistant'
  content: string
  photoUrl?: string
  timestamp: Date
  metadata?: {
    category?: string
    recommended_workers?: Array<{
      id: string
      name: string
      avatar: string
      profession: string
      rating: number
      callout_rate: string
    }>
    diagnostic_checks?: string[]
    estimated_cost_range?: string
    suggested_questions?: string[]
    action_links?: Array<{
      label: string
      url: string
    }>
  }
}

export default function AIAssistantPopup() {
  const navigate = useNavigate()
  const location = useLocation()
  const {
    theme,
    currency,
    locationName,
    isAIPopupOpen,
    aiPopupSize,
    aiInitialPrompt,
    openAIPopup,
    closeAIPopup,
    toggleAIPopupSize,
    clearAIInitialPrompt,
  } = useAppStore()

  const isDark = theme === 'dark'
  const isExpanded = aiPopupSize === 'expanded'

  const [messages, setMessages] = useState<Message[]>([
    {
      id: 'm0',
      role: 'assistant',
      content: `Hi! I'm **LocalFix AI** 🛠️\n\nDescribe any repair issue, attach a photo, or ask for an estimate in **${currency}**. I'll diagnose the problem and match you with vetted artisans near **${locationName || 'you'}**.`,
      timestamp: new Date(),
    },
  ])

  const [input, setInput] = useState('')
  const [loading, setLoading] = useState(false)
  const [sessionId, setSessionId] = useState<string | undefined>()
  const [selectedPhoto, setSelectedPhoto] = useState<File | null>(null)
  const [photoPreview, setPhotoPreview] = useState<string>('')
  const [isUploadingPhoto, setIsUploadingPhoto] = useState(false)

  const messagesEndRef = useRef<HTMLDivElement>(null)
  const fileInputRef = useRef<HTMLInputElement>(null)
  const dragAreaRef = useRef<HTMLDivElement>(null)
  const wasDraggedRef = useRef(false)

  useEffect(() => {
    if (isAIPopupOpen) {
      messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' })
    }
  }, [messages, loading, isAIPopupOpen, aiPopupSize])

  // Auto-send initial prompt if triggered from a button elsewhere
  useEffect(() => {
    if (isAIPopupOpen && aiInitialPrompt) {
      const prompt = aiInitialPrompt
      clearAIInitialPrompt()
      sendMessage(prompt)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isAIPopupOpen, aiInitialPrompt])

  // Hide floating launcher button on auth or full-screen chat pages (popup still opens if user clicks a trigger)
  const hideLauncher =
    location.pathname.startsWith('/login') ||
    location.pathname.startsWith('/register') ||
    location.pathname.startsWith('/messages') ||
    location.pathname.startsWith('/chat')

  const handlePhotoSelect = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    if (file.size > 15 * 1024 * 1024) {
      toast.error('Photo size must be under 15MB')
      return
    }
    setSelectedPhoto(file)
    const reader = new FileReader()
    reader.onload = () => setPhotoPreview(reader.result as string)
    reader.readAsDataURL(file)
    toast.success('Photo attached! Press Send to diagnose.')
  }

  const handleRemovePhoto = () => {
    setSelectedPhoto(null)
    setPhotoPreview('')
    if (fileInputRef.current) fileInputRef.current.value = ''
  }

  const sendMessage = async (text = input) => {
    if (!text.trim() && !selectedPhoto) return

    let uploadedPhotoUrl = ''
    if (selectedPhoto) {
      setIsUploadingPhoto(true)
      toast.loading('Uploading photo...', { id: 'ai-popup-upload' })
      try {
        const uploadRes = await uploadApi.uploadFile(selectedPhoto)
        uploadedPhotoUrl = uploadRes.full_url || uploadRes.url
      } catch {
        uploadedPhotoUrl = photoPreview
      } finally {
        setIsUploadingPhoto(false)
        toast.dismiss('ai-popup-upload')
      }
    }

    const currentPhotoUrl = uploadedPhotoUrl || (selectedPhoto ? photoPreview : undefined)
    const currentImageBase64 = selectedPhoto && photoPreview ? photoPreview : undefined
    const promptText = text.trim() || 'Please inspect this attached photo and diagnose the problem.'

    const userMsg: Message = {
      id: Date.now().toString(),
      role: 'user',
      content: promptText,
      photoUrl: currentPhotoUrl,
      timestamp: new Date(),
    }

    setMessages((prev) => [...prev, userMsg])
    setInput('')
    handleRemovePhoto()
    setLoading(true)

    try {
      let data: any = null
      try {
        data = await assistantApi.sendChat(
          promptText,
          sessionId,
          currency,
          locationName,
          currentPhotoUrl,
          currentImageBase64
        )
      } catch {
        data = null
      }

      // If web backend is unavailable or returned an empty reply, use the same live Gemini AI endpoint as Mobile!
      let replyText = (data?.reply || data?.answer || data?.message || '').toString().trim()
      let recommendedWorkers = data?.recommended_workers || []

      if (!replyText) {
        try {
          const cleanB64 = currentImageBase64?.includes(',')
            ? currentImageBase64.split(',')[1]
            : currentImageBase64
          const mobileRes = await fetch('https://localfix-app-backend.onrender.com/api/ai/ask/', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              question: promptText,
              message: promptText,
              city: locationName || 'Worldwide',
              currency: currency || 'USD',
              role: useAppStore.getState().user?.role || 'customer',
              user_name: useAppStore.getState().user?.firstName || 'Guest',
              ...(cleanB64 ? { image_base64: cleanB64 } : {}),
            }),
          })
          if (mobileRes.ok) {
            const mobileJson = await mobileRes.json()
            replyText = (mobileJson?.answer || mobileJson?.reply || '').toString().trim()
            if (Array.isArray(mobileJson?.recommended_workers) && mobileJson.recommended_workers.length > 0) {
              recommendedWorkers = mobileJson.recommended_workers
            }
          }
        } catch {
          // fall through to helpful built-in guidance
        }
      }

      if (data?.session_id) setSessionId(data.session_id)

      if (!replyText) {
        replyText = `Here is a quick LocalFix triage for **"${promptText}"**:\n\n• **Safety First:** Turn off the main breaker, water valve, or fuel supply before inspecting.\n• **Next Step:** Browse verified local technicians on the Home page or Nearby Map and book with **Escrow Protection** so funds are released only after you inspect and approve the fix.`
      }

      setMessages((prev) => [
        ...prev,
        {
          id: (Date.now() + 1).toString(),
          role: 'assistant',
          content: replyText,
          timestamp: new Date(),
          metadata: {
            category: data?.category,
            recommended_workers: recommendedWorkers,
            diagnostic_checks: data?.diagnostic_checks,
            estimated_cost_range: data?.estimated_cost_range,
            suggested_questions: data?.suggested_questions,
            action_links: data?.action_links,
          },
        },
      ])
    } catch {
      setMessages((prev) => [
        ...prev,
        {
          id: (Date.now() + 1).toString(),
          role: 'assistant',
          content:
            'I could not reach the diagnostic server right now. You can browse verified artisans directly on the Home page or Nearby Map.',
          timestamp: new Date(),
        },
      ])
    } finally {
      setLoading(false)
    }
  }

  return (
    <>
      {/* Backdrop when expanded so user can focus or click outside to close */}
      <AnimatePresence>
        {isAIPopupOpen && isExpanded && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={closeAIPopup}
            className="fixed inset-0 z-[75] bg-black/45 backdrop-blur-xs"
            aria-hidden="true"
          />
        )}
      </AnimatePresence>

      {/* Viewport drag bounds for movable LocalFix AI launcher button */}
      <div
        ref={dragAreaRef}
        aria-hidden="true"
        className="fixed inset-3 bottom-20 md:bottom-5 pointer-events-none z-[59]"
      />

      {/* Movable Floating AI Launcher Button (drag anywhere on screen, tap to open popup) */}
      <AnimatePresence>
        {!isAIPopupOpen && !hideLauncher && (
          <motion.button
            type="button"
            drag
            dragConstraints={dragAreaRef}
            dragElastic={0.08}
            dragMomentum={false}
            onDragStart={() => {
              wasDraggedRef.current = true
            }}
            onDragEnd={() => {
              setTimeout(() => {
                wasDraggedRef.current = false
              }, 120)
            }}
            initial={{ opacity: 0, scale: 0.85, y: 12 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.85, y: 12 }}
            whileHover={{ scale: 1.04 }}
            whileTap={{ scale: 0.96 }}
            whileDrag={{ scale: 1.08, cursor: 'grabbing' }}
            onClick={() => {
              if (wasDraggedRef.current) return
              openAIPopup()
            }}
            aria-label="Open LocalFix AI Copilot (drag to move)"
            title="Ask LocalFix AI (drag to move)"
            className="on-brand fixed bottom-20 md:bottom-5 right-4 sm:right-6 z-[60] flex items-center gap-2.5 pl-2.5 pr-4 py-2 rounded-full font-bold text-xs shadow-xl cursor-grab active:cursor-grabbing touch-none select-none border border-white/20"
            style={{
              background: '#1580D8',
              color: '#FFFFFF',
            }}
          >
            <span className="relative w-8 h-8 rounded-full bg-white flex items-center justify-center overflow-hidden flex-shrink-0 p-0.5">
              <img src="/logo-icon.png" alt="LocalFix AI" className="w-full h-full object-contain" />
              <span className="absolute -top-0.5 -right-0.5 w-2.5 h-2.5 rounded-full bg-emerald-400 border-2 border-[#1580D8]" />
            </span>
            <span className="hidden sm:inline text-white font-bold">Ask LocalFix AI</span>
          </motion.button>
        )}
      </AnimatePresence>

      {/* Resizable AI Popup Window (wrapped in flex container so expand never shifts/disfigures page) */}
      <AnimatePresence>
        {isAIPopupOpen && (
          <div
            className={`fixed inset-0 z-[80] pointer-events-none flex ${
              isExpanded
                ? 'items-center justify-center p-3 sm:p-6'
                : 'items-end justify-end p-3 sm:p-5 pb-20 md:pb-5'
            }`}
          >
            <motion.div
              role="dialog"
              aria-label="LocalFix AI Copilot"
              initial={{ opacity: 0, y: 16, scale: 0.97 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: 16, scale: 0.97 }}
              transition={{ duration: 0.18 }}
              className={`pointer-events-auto flex flex-col overflow-hidden rounded-2xl shadow-2xl border ${
                isExpanded
                  ? 'w-full max-w-[840px] h-[min(84dvh,760px)]'
                  : 'w-full max-w-[400px] h-[520px] max-h-[76dvh]'
              } ${
                isDark
                  ? 'bg-[#1B212E] border-[#2D3648] text-white'
                  : 'bg-white border-slate-200 text-slate-900'
              }`}
            >
            {/* Header */}
            <div
              className={`px-4 py-3 flex items-center justify-between gap-2 border-b flex-shrink-0 ${
                isDark ? 'bg-[#12161F] border-[#2D3648]' : 'bg-slate-50 border-slate-200'
              }`}
            >
              <div className="flex items-center gap-2.5 min-w-0">
                <div className="w-8 h-8 rounded-xl bg-white border border-slate-200 flex items-center justify-center p-0.5 flex-shrink-0">
                  <img src="/logo-icon.png" alt="LocalFix AI" className="w-full h-full object-contain" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-1.5">
                    <span className={`font-bold text-sm truncate ${isDark ? 'text-white' : 'text-slate-900'}`}>
                      LocalFix AI
                    </span>
                    <span className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded-full text-[10px] font-semibold bg-[#1580D8]/15 text-[#1580D8]">
                      <Sparkles className="w-2.5 h-2.5" /> Copilot
                    </span>
                  </div>
                  <p className={`text-[11px] truncate ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                    Repair diagnosis &amp; pricing in {currency}
                  </p>
                </div>
              </div>

              <div className="flex items-center gap-1 flex-shrink-0">
                <button
                  type="button"
                  onClick={toggleAIPopupSize}
                  title={isExpanded ? 'Shrink popup' : 'Expand popup'}
                  aria-label={isExpanded ? 'Shrink AI popup' : 'Expand AI popup'}
                  className={`p-2 rounded-xl transition-colors cursor-pointer ${
                    isDark
                      ? 'text-slate-300 hover:text-white hover:bg-[#242B3A]'
                      : 'text-slate-600 hover:text-slate-900 hover:bg-slate-200/70'
                  }`}
                >
                  {isExpanded ? <Minimize2 className="w-4 h-4" /> : <Maximize2 className="w-4 h-4" />}
                </button>
                <button
                  type="button"
                  onClick={closeAIPopup}
                  title="Close AI Copilot"
                  aria-label="Close AI Copilot"
                  className={`p-2 rounded-xl transition-colors cursor-pointer ${
                    isDark
                      ? 'text-slate-300 hover:text-white hover:bg-[#242B3A]'
                      : 'text-slate-600 hover:text-slate-900 hover:bg-slate-200/70'
                  }`}
                >
                  <X className="w-4 h-4" />
                </button>
              </div>
            </div>

            {/* Messages */}
            <div className="flex-1 overflow-y-auto px-4 py-4 space-y-3.5">
              {messages.length === 1 && (
                <div className="space-y-2">
                  <div className={`text-[11px] font-semibold uppercase tracking-wider ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                    Quick questions
                  </div>
                  <div className={`grid gap-2 ${isExpanded ? 'grid-cols-1 sm:grid-cols-2' : 'grid-cols-1'}`}>
                    {QUICK_PROMPTS.map((p) => (
                      <button
                        key={p}
                        type="button"
                        onClick={() => sendMessage(p)}
                        className={`p-2.5 rounded-xl text-xs text-left transition-colors flex items-center justify-between gap-2 cursor-pointer border ${
                          isDark
                            ? 'bg-[#242B3A] hover:bg-[#2D3648] border-[#2D3648] text-slate-200'
                            : 'bg-slate-50 hover:bg-blue-50/70 border-slate-200 text-slate-700'
                        }`}
                      >
                        <span className="line-clamp-2">{p}</span>
                        <ArrowRight className="w-3.5 h-3.5 text-[#1580D8] flex-shrink-0" />
                      </button>
                    ))}
                  </div>
                </div>
              )}

              {messages.map((msg) => {
                const isUser = msg.role === 'user'
                return (
                  <div
                    key={msg.id}
                    className={`flex items-start gap-2.5 ${isUser ? 'flex-row-reverse' : ''}`}
                  >
                    <div
                      className={`w-7 h-7 rounded-xl overflow-hidden flex items-center justify-center flex-shrink-0 ${
                        isUser
                          ? 'bg-[#1580D8] text-white'
                          : 'bg-white border border-slate-200 p-0.5'
                      }`}
                    >
                      {isUser ? (
                        <User className="w-3.5 h-3.5 text-white" />
                      ) : (
                        <img src="/logo-icon.png" alt="AI" className="w-full h-full object-contain" />
                      )}
                    </div>

                    <div
                      className={`max-w-[84%] rounded-2xl px-3.5 py-2.5 text-xs sm:text-sm leading-relaxed ${
                        isUser
                          ? 'on-brand bg-[#1580D8] text-white rounded-tr-sm'
                          : isDark
                          ? 'bg-[#242B3A] border border-[#2D3648] text-slate-100 rounded-tl-sm'
                          : 'bg-slate-100 border border-slate-200 text-slate-900 rounded-tl-sm'
                      }`}
                    >
                      {msg.photoUrl && (
                        <div className="mb-2 rounded-xl overflow-hidden border border-black/10 max-w-xs">
                          <img src={msg.photoUrl} alt="Uploaded issue" className="w-full max-h-48 object-cover" />
                        </div>
                      )}

                      <div className="whitespace-pre-wrap break-words">{msg.content}</div>

                      {msg.metadata?.estimated_cost_range && (
                        <div className="mt-2 pt-2 border-t border-current/10 text-[11px] font-semibold text-emerald-500">
                          Estimated range: {msg.metadata.estimated_cost_range}
                        </div>
                      )}

                      {msg.metadata?.action_links && msg.metadata.action_links.length > 0 && (
                        <div className="flex flex-wrap gap-1.5 mt-2.5 pt-2 border-t border-current/10">
                          {msg.metadata.action_links.map((link, idx) => (
                            <button
                              key={idx}
                              type="button"
                              onClick={() => {
                                closeAIPopup()
                                navigate(link.url)
                              }}
                              className="px-2.5 py-1 rounded-lg text-[11px] font-semibold bg-[#1580D8]/15 text-[#1580D8] hover:bg-[#1580D8] hover:text-white transition-colors flex items-center gap-1 cursor-pointer"
                            >
                              <span>{link.label}</span>
                              <ArrowUpRight className="w-3 h-3" />
                            </button>
                          ))}
                        </div>
                      )}

                      {msg.metadata?.recommended_workers && msg.metadata.recommended_workers.length > 0 && (
                        <div className="mt-3 pt-2.5 border-t border-current/10 space-y-2">
                          <div className="text-[10px] font-bold uppercase tracking-wider text-[#1580D8]">
                            Matched Artisans Nearby
                          </div>
                          <div className="space-y-1.5">
                            {msg.metadata.recommended_workers.map((w) => (
                              <div
                                key={w.id}
                                className={`p-2 rounded-xl border flex items-center justify-between gap-2 ${
                                  isDark
                                    ? 'bg-[#1B212E] border-[#2D3648]'
                                    : 'bg-white border-slate-200'
                                }`}
                              >
                                <div className="flex items-center gap-2 min-w-0">
                                  <img
                                    src={w.avatar}
                                    alt={w.name}
                                    className="w-8 h-8 rounded-lg object-cover flex-shrink-0"
                                  />
                                  <div className="min-w-0">
                                    <div className={`text-xs font-bold truncate ${isDark ? 'text-white' : 'text-slate-900'}`}>
                                      {w.name}
                                    </div>
                                    <div className={`text-[10px] truncate ${isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                                      {w.profession} · {w.callout_rate}
                                    </div>
                                  </div>
                                </div>
                                <button
                                  type="button"
                                  onClick={() => {
                                    closeAIPopup()
                                    navigate(`/book/${w.id}`)
                                  }}
                                  className="on-brand px-2.5 py-1 rounded-lg text-[11px] font-bold bg-[#1580D8] text-white flex-shrink-0 cursor-pointer"
                                >
                                  Book
                                </button>
                              </div>
                            ))}
                          </div>
                        </div>
                      )}

                      {msg.metadata?.diagnostic_checks && msg.metadata.diagnostic_checks.length > 0 && (
                        <div className="mt-2.5 pt-2 border-t border-current/10">
                          <div className="text-[10px] font-bold mb-1 flex items-center gap-1 opacity-80">
                            <Shield className="w-3 h-3 text-[#1580D8]" /> Diagnostic Checks
                          </div>
                          <ul className="space-y-1 text-[11px]">
                            {msg.metadata.diagnostic_checks.map((chk, idx) => (
                              <li key={idx} className="flex items-start gap-1.5">
                                <CheckCircle className="w-3 h-3 text-emerald-500 flex-shrink-0 mt-0.5" />
                                <span>{chk}</span>
                              </li>
                            ))}
                          </ul>
                        </div>
                      )}

                      <div className={`text-[10px] mt-1.5 text-right ${isUser ? 'text-white/75' : isDark ? 'text-slate-400' : 'text-slate-500'}`}>
                        {msg.timestamp.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </div>
                    </div>
                  </div>
                )
              })}

              {loading && (
                <div className="flex items-start gap-2.5">
                  <div className="w-7 h-7 rounded-xl bg-[#1580D8] flex items-center justify-center flex-shrink-0">
                    <Bot className="w-3.5 h-3.5 text-white" />
                  </div>
                  <div
                    className={`rounded-2xl rounded-tl-sm px-3.5 py-2.5 text-xs border ${
                      isDark ? 'bg-[#242B3A] border-[#2D3648] text-slate-300' : 'bg-slate-100 border-slate-200 text-slate-600'
                    }`}
                  >
                    Diagnosing &amp; checking nearby artisans...
                  </div>
                </div>
              )}

              <div ref={messagesEndRef} />
            </div>

            {/* Input Bar */}
            <div
              className={`p-3 border-t flex-shrink-0 ${
                isDark ? 'bg-[#12161F] border-[#2D3648]' : 'bg-slate-50 border-slate-200'
              }`}
            >
              {photoPreview && (
                <div
                  className={`mb-2 p-2 rounded-xl border flex items-center justify-between gap-2 ${
                    isDark ? 'bg-[#242B3A] border-[#2D3648]' : 'bg-white border-slate-200'
                  }`}
                >
                  <div className="flex items-center gap-2 min-w-0">
                    <img src={photoPreview} alt="Preview" className="w-8 h-8 rounded-lg object-cover" />
                    <span className={`text-xs font-semibold truncate ${isDark ? 'text-white' : 'text-slate-800'}`}>
                      Photo attached
                    </span>
                  </div>
                  <button
                    type="button"
                    onClick={handleRemovePhoto}
                    className="p-1 text-slate-400 hover:text-red-500 cursor-pointer"
                    aria-label="Remove photo"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                </div>
              )}

              <div className="flex items-center gap-2">
                <input
                  type="file"
                  ref={fileInputRef}
                  onChange={handlePhotoSelect}
                  accept="image/*"
                  className="hidden"
                />
                <button
                  type="button"
                  onClick={() => fileInputRef.current?.click()}
                  title="Attach fault photo"
                  className={`w-10 h-10 rounded-xl border flex items-center justify-center flex-shrink-0 transition-colors cursor-pointer ${
                    isDark
                      ? 'bg-[#242B3A] border-[#2D3648] text-slate-300 hover:text-white'
                      : 'bg-white border-slate-200 text-slate-600 hover:text-slate-900'
                  }`}
                >
                  <Camera className="w-4 h-4" />
                </button>
                <input
                  type="text"
                  value={input}
                  onChange={(e) => setInput(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault()
                      sendMessage()
                    }
                  }}
                  placeholder="Describe your repair issue..."
                  className={`flex-1 h-10 px-3.5 rounded-xl text-xs sm:text-sm outline-none border transition-colors ${
                    isDark
                      ? 'bg-[#242B3A] border-[#2D3648] text-white placeholder-slate-400 focus:border-[#1580D8]'
                      : 'bg-white border-slate-200 text-slate-900 placeholder-slate-400 focus:border-[#1580D8]'
                  }`}
                />
                <button
                  type="button"
                  onClick={() => sendMessage()}
                  disabled={(!input.trim() && !selectedPhoto) || loading || isUploadingPhoto}
                  className="on-brand w-10 h-10 rounded-xl bg-[#1580D8] hover:bg-[#0D6EBF] text-white flex items-center justify-center flex-shrink-0 transition-colors disabled:opacity-40 cursor-pointer"
                  aria-label="Send message"
                >
                  <Send className="w-4 h-4" />
                </button>
              </div>
            </div>
          </motion.div>
          </div>
        )}
      </AnimatePresence>
    </>
  )
}
