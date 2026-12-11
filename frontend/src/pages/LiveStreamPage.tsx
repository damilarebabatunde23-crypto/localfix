import { useState, useEffect, useRef } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Radio,
  Video,
  VideoOff,
  Mic,
  MicOff,
  Heart,
  Gift,
  Send,
  Users,
  X,
  Sparkles,
  ArrowLeft,
  Coins,
} from 'lucide-react'
import { liveApi } from '@/lib/api'
import { useAppStore } from '@/stores/useAppStore'
import toast from 'react-hot-toast'

const LIVE_GIFTS = [
  { name: 'Tape Measure', emoji: '📏', coins: 50, color: 'from-amber-500 to-orange-600' },
  { name: 'Wrench', emoji: '🔧', coins: 75, color: 'from-primary-600 to-primary-500' },
  { name: 'Hammer', emoji: '🔨', coins: 100, color: 'from-amber-500 to-orange-600' },
  { name: 'Screwdriver', emoji: '🪛', coins: 150, color: 'from-sky-500 to-blue-600' },
  { name: 'Power Saw', emoji: '🪚', coins: 300, color: 'from-rose-500 to-red-600' },
  { name: 'Pro Toolbox', emoji: '🧰', coins: 500, color: 'from-emerald-500 to-teal-600' },
  { name: 'Power Drill', emoji: '⚡', coins: 750, color: 'from-yellow-400 to-amber-600' },
  { name: 'Heavy Crane', emoji: '🏗️', coins: 1500, color: 'from-primary-600 to-amber-500' },
]

const LIKE_EMOJIS = ['❤️', '💖', '💜', '🔥', '👍']

export default function LiveStreamPage() {
  const navigate = useNavigate()
  const [searchParams, setSearchParams] = useSearchParams()
  const { user, isAuthenticated } = useAppStore()

  const [streams, setStreams] = useState<any[]>([])
  const [activeStream, setActiveStream] = useState<any>(null)
  const [isHosting, setIsHosting] = useState(false)
  const [isLoading, setIsLoading] = useState(true)

  // Go Live setup modal
  const [showGoLiveModal, setShowGoLiveModal] = useState(false)
  const [liveTitle, setLiveTitle] = useState('')
  const [liveCategory, setLiveCategory] = useState('Live Fix & Q&A')

  // Host camera/mic state
  const localVideoRef = useRef<HTMLVideoElement>(null)
  const mediaStreamRef = useRef<MediaStream | null>(null)
  const [micMuted, setMicMuted] = useState(false)
  const [camOff, setCamOff] = useState(false)

  // Live Chat, Worker Tool Gifts & TikTok Floating Likes
  const [commentInput, setCommentInput] = useState('')
  const [showGiftTray, setShowGiftTray] = useState(false)
  const [giftBanner, setGiftBanner] = useState<{
    id: number
    sender: string
    emoji: string
    name: string
    coins: number
    combo: number
    color: string
  } | null>(null)
  const giftTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null)
  const [floatingHearts, setFloatingHearts] = useState<Array<{ id: number; emoji: string; drift: number; scale: number }>>([])
  const [doubleTapHeart, setDoubleTapHeart] = useState<number | null>(null)

  const loadStreams = async () => {
    try {
      const list = await liveApi.getStreams()
      setStreams(Array.isArray(list) ? list : [])
    } catch {
      setStreams([])
    } finally {
      setIsLoading(false)
    }
  }

  useEffect(() => {
    loadStreams()
    const streamId = searchParams.get('stream')
    if (streamId) {
      openStream(streamId)
    }
    const timer = setInterval(loadStreams, 12000)
    return () => {
      clearInterval(timer)
      stopCamera()
    }
  }, [])

  // Poll active live stream every 3s for real-time comments, gifts, likes & viewer count
  useEffect(() => {
    if (!activeStream?.id) return
    const timer = setInterval(async () => {
      try {
        const updated = await liveApi.getStreamDetail(activeStream.id, false)
        if (updated) {
          setActiveStream(updated)
          if (!updated.is_live && !isHosting) {
            toast('Host ended this live stream.')
          }
        }
      } catch {
        // ignore transient poll errors
      }
    }, 3000)
    return () => clearInterval(timer)
  }, [activeStream?.id, isHosting])

  const stopCamera = () => {
    if (mediaStreamRef.current) {
      mediaStreamRef.current.getTracks().forEach((t) => t.stop())
      mediaStreamRef.current = null
    }
  }

  const openStream = async (id: string) => {
    try {
      const data = await liveApi.getStreamDetail(id, true)
      setActiveStream(data)
      setIsHosting(Boolean(user?.id && String(data.host_id) === String(user.id)))
      setSearchParams({ stream: id })
    } catch {
      toast.error('Could not open live stream.')
    }
  }

  const handleStartLive = async () => {
    if (!isAuthenticated) {
      toast.error('Please sign in first to go live.')
      navigate('/login')
      return
    }
    const title = liveTitle.trim() || `Live Repair & Q&A with ${user?.firstName || 'LocalFix'}`
    try {
      const media = await navigator.mediaDevices.getUserMedia({ video: true, audio: true })
      mediaStreamRef.current = media

      const created = await liveApi.startLive({ title, category: liveCategory })
      setActiveStream(created)
      setIsHosting(true)
      setShowGoLiveModal(false)
      setLiveTitle('')
      setSearchParams({ stream: created.id })

      setTimeout(() => {
        if (localVideoRef.current && mediaStreamRef.current) {
          localVideoRef.current.srcObject = mediaStreamRef.current
        }
      }, 150)

      toast.success('You are LIVE now! Viewers can chat and send gifts.', { icon: '🔴' })
      loadStreams()
    } catch (err: any) {
      toast.error(err?.message || 'Camera/microphone permission is required to go live.')
    }
  }

  const handleEndLive = async () => {
    if (activeStream?.id && isHosting) {
      try {
        await liveApi.endLive(activeStream.id)
      } catch {
        // ignore
      }
    }
    stopCamera()
    setIsHosting(false)
    setActiveStream(null)
    setSearchParams({})
    loadStreams()
    toast.success('Live stream ended.')
  }

  const handleSendComment = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!commentInput.trim() || !activeStream?.id) return
    if (!isAuthenticated) {
      toast.error('Sign in to chat on Live.')
      return
    }
    const text = commentInput.trim()
    setCommentInput('')
    try {
      const created = await liveApi.sendComment(activeStream.id, text)
      setActiveStream((prev: any) =>
        prev ? { ...prev, comments: [...(prev.comments || []), created] } : prev
      )
    } catch {
      toast.error('Could not send comment.')
    }
  }

  const handleSendGift = async (gift: { name: string; emoji: string; coins: number; color: string }) => {
    if (!activeStream?.id) return
    if (!isAuthenticated) {
      toast.error('Sign in to send Live tool gifts.')
      return
    }
    try {
      const res = await liveApi.sendGift(activeStream.id, {
        gift_name: gift.name,
        gift_emoji: gift.emoji,
        coin_value: gift.coins,
      })
      setShowGiftTray(false)
      if (giftTimerRef.current) clearTimeout(giftTimerRef.current)
      setGiftBanner((prev) => ({
        id: Date.now(),
        sender: res.sender_name || user?.firstName || 'You',
        emoji: gift.emoji,
        name: gift.name,
        coins: gift.coins,
        combo: prev && prev.name === gift.name ? prev.combo + 1 : 1,
        color: gift.color,
      }))
      giftTimerRef.current = setTimeout(() => setGiftBanner(null), 3600)
      setActiveStream((prev: any) =>
        prev
          ? {
              ...prev,
              total_gifts_coins: res.total_gifts_coins ?? (prev.total_gifts_coins || 0) + gift.coins,
              comments: [
                ...(prev.comments || []),
                {
                  id: `gift-${Date.now()}`,
                  user_name: res.sender_name || user?.firstName || 'You',
                  text: `sent ${gift.emoji} ${gift.name} (${gift.coins} coins)!`,
                },
              ],
            }
          : prev
      )
    } catch {
      toast.error('Could not send gift.')
    }
  }

  const spawnFloatingLikes = (count = 2) => {
    const batch = Array.from({ length: count }).map((_, idx) => ({
      id: Date.now() + Math.random() + idx,
      emoji: LIKE_EMOJIS[Math.floor(Math.random() * LIKE_EMOJIS.length)],
      drift: Math.round((Math.random() - 0.5) * 70),
      scale: 0.9 + Math.random() * 0.6,
    }))
    setFloatingHearts((prev) => [...prev.slice(-18), ...batch])
    batch.forEach((h) => {
      setTimeout(() => {
        setFloatingHearts((prev) => prev.filter((item) => item.id !== h.id))
      }, 1600)
    })
  }

  const handleTapHeart = async (fromDoubleTap = false) => {
    if (!activeStream?.id) return
    spawnFloatingLikes(fromDoubleTap ? 4 : 2)
    if (fromDoubleTap) {
      const popId = Date.now()
      setDoubleTapHeart(popId)
      setTimeout(() => setDoubleTapHeart((cur) => (cur === popId ? null : cur)), 750)
    }
    setActiveStream((prev: any) => (prev ? { ...prev, likes_count: (prev.likes_count || 0) + 1 } : prev))
    try {
      const res = await liveApi.sendLike(activeStream.id)
      if (typeof res?.likes_count === 'number') {
        setActiveStream((prev: any) => (prev ? { ...prev, likes_count: res.likes_count } : prev))
      }
    } catch {
      // ignore
    }
  }

  // ── FULL-SCREEN TIKTOK LIVE STAGE VIEW ──
  if (activeStream) {
    return (
      <div className="h-[calc(100dvh-60px)] bg-black relative overflow-hidden flex items-center justify-center">
        {/* Video / Stage Background (Double-tap anywhere to send TikTok Live Likes!) */}
        <div
          onDoubleClick={() => handleTapHeart(true)}
          className="relative w-full max-w-md h-full bg-gradient-to-b from-[#1B212E] via-[#12161F] to-black overflow-hidden sm:rounded-3xl sm:my-2 sm:h-[calc(100%-16px)] border border-white/10 shadow-2xl select-none"
        >
          {isHosting ? (
            <video
              ref={localVideoRef}
              autoPlay
              playsInline
              muted
              className={`w-full h-full object-cover ${camOff ? 'opacity-0' : 'opacity-100'}`}
            />
          ) : (
            <div className="w-full h-full flex flex-col items-center justify-center p-8 text-center bg-gradient-to-br from-[#2E1065] via-[#1B212E] to-[#12161F]">
              <img
                src={
                  activeStream.host_avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(activeStream.host_name || 'Host')}&backgroundColor=1580D8`
                }
                alt={activeStream.host_name}
                className="w-28 h-28 rounded-full object-cover border-4 border-red-500 shadow-2xl mb-4 animate-pulse"
              />
              <span className="px-3 py-1 rounded-full bg-red-600 text-white text-[11px] font-black uppercase tracking-wider mb-2">
                ● LIVE NOW
              </span>
              <h2 className="text-xl font-black text-white">{activeStream.title}</h2>
              <p className="text-xs text-primary-300 mt-1">
                {activeStream.host_name} · {activeStream.host_profession || activeStream.category}
              </p>
            </div>
          )}

          {/* Top Bar Overlay */}
          <div className="absolute top-3 left-3 right-3 flex items-center justify-between gap-2 z-20">
            <div className="flex items-center gap-2 bg-black/55 backdrop-blur-md px-2.5 py-1.5 rounded-full border border-white/15 min-w-0">
              <img
                src={
                  activeStream.host_avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(activeStream.host_name || 'Host')}&backgroundColor=1580D8`
                }
                alt=""
                className="w-8 h-8 rounded-full object-cover border border-red-400 flex-shrink-0"
              />
              <div className="min-w-0">
                <div className="text-xs font-bold text-white truncate">{activeStream.host_name}</div>
                <div className="text-[10px] text-amber-300 font-bold flex items-center gap-1">
                  <Coins className="w-3 h-3" />
                  <span>{activeStream.total_gifts_coins || 0} coins</span>
                </div>
              </div>
            </div>

            <div className="flex items-center gap-1.5 flex-shrink-0">
              <span className="px-2.5 py-1 rounded-full bg-red-600 text-white text-[10px] font-black flex items-center gap-1">
                <Users className="w-3 h-3" />
                {activeStream.viewer_count || 1}
              </span>
              {isHosting ? (
                <button
                  type="button"
                  onClick={handleEndLive}
                  className="px-3 py-1.5 rounded-full bg-red-600 hover:bg-red-500 text-white text-[11px] font-black cursor-pointer"
                >
                  End Live
                </button>
              ) : (
                <button
                  type="button"
                  onClick={() => {
                    setActiveStream(null)
                    setSearchParams({})
                  }}
                  className="p-2 rounded-full bg-black/60 hover:bg-black/80 text-white cursor-pointer"
                >
                  <X className="w-4 h-4" />
                </button>
              )}
            </div>
          </div>

          {/* Host Controls (Mic / Cam) */}
          {isHosting && (
            <div className="absolute top-16 right-3 flex flex-col gap-2 z-20">
              <button
                type="button"
                onClick={() => {
                  const next = !micMuted
                  setMicMuted(next)
                  mediaStreamRef.current?.getAudioTracks().forEach((t) => (t.enabled = !next))
                }}
                className="p-2.5 rounded-full bg-black/60 text-white border border-white/15 cursor-pointer"
                title={micMuted ? 'Unmute Mic' : 'Mute Mic'}
              >
                {micMuted ? <MicOff className="w-4 h-4 text-red-400" /> : <Mic className="w-4 h-4" />}
              </button>
              <button
                type="button"
                onClick={() => {
                  const next = !camOff
                  setCamOff(next)
                  mediaStreamRef.current?.getVideoTracks().forEach((t) => (t.enabled = !next))
                }}
                className="p-2.5 rounded-full bg-black/60 text-white border border-white/15 cursor-pointer"
                title={camOff ? 'Turn Camera On' : 'Turn Camera Off'}
              >
                {camOff ? <VideoOff className="w-4 h-4 text-red-400" /> : <Video className="w-4 h-4" />}
              </button>
            </div>
          )}

          {/* TikTok-Style Animated Worker Tool Gift Showcase (Center Burst + Side Combo Ribbon) */}
          <AnimatePresence>
            {giftBanner && (
              <>
                {/* Left Slide-in Combo Ribbon */}
                <motion.div
                  key={`ribbon-${giftBanner.id}`}
                  initial={{ opacity: 0, x: -120, scale: 0.8 }}
                  animate={{ opacity: 1, x: 0, scale: 1 }}
                  exit={{ opacity: 0, x: -80, scale: 0.9 }}
                  transition={{ type: 'spring', stiffness: 320, damping: 22 }}
                  className={`absolute top-20 left-3 right-16 z-30 p-2.5 rounded-full bg-gradient-to-r ${giftBanner.color} border border-white/40 shadow-2xl flex items-center gap-2.5`}
                >
                  <motion.span
                    animate={{ rotate: [0, -18, 18, -10, 10, 0], scale: [1, 1.3, 1.15, 1.25, 1] }}
                    transition={{ duration: 0.9, repeat: 2 }}
                    className="text-3xl drop-shadow-lg"
                  >
                    {giftBanner.emoji}
                  </motion.span>
                  <div className="min-w-0 flex-1">
                    <div className="text-xs font-black text-white truncate">
                      {giftBanner.sender} sent {giftBanner.name}!
                    </div>
                    <div className="text-[10px] text-amber-200 font-bold">+{giftBanner.coins} Tool Coins</div>
                  </div>
                  <motion.div
                    key={giftBanner.combo}
                    initial={{ scale: 1.8 }}
                    animate={{ scale: 1 }}
                    className="px-2.5 py-1 rounded-full bg-black/40 border border-amber-300/60 text-amber-300 text-sm font-black italic"
                  >
                    x{giftBanner.combo}
                  </motion.div>
                </motion.div>

                {/* Full-Stage Center Animated Tool Pop & Sparkle Burst */}
                <motion.div
                  key={`center-${giftBanner.id}`}
                  initial={{ opacity: 0, scale: 0.25, y: 80 }}
                  animate={{ opacity: 1, scale: 1, y: 0 }}
                  exit={{ opacity: 0, scale: 1.35, y: -40 }}
                  transition={{ type: 'spring', stiffness: 260, damping: 18 }}
                  className="absolute inset-0 pointer-events-none z-30 flex items-center justify-center"
                >
                  <div className="relative flex flex-col items-center">
                    <motion.div
                      animate={{ scale: [0.85, 1.4, 1.1], opacity: [0.7, 0.25, 0] }}
                      transition={{ duration: 1.4, repeat: Infinity }}
                      className={`absolute w-40 h-40 rounded-full bg-gradient-to-tr ${giftBanner.color} blur-2xl`}
                    />
                    <motion.div
                      animate={{ rotate: [0, -16, 16, -12, 12, 0], y: [0, -14, 0, -8, 0] }}
                      transition={{ duration: 1.2, repeat: 2 }}
                      className="text-7xl sm:text-8xl drop-shadow-[0_10px_30px_rgba(21, 128, 216,0.85)] relative z-10"
                    >
                      {giftBanner.emoji}
                    </motion.div>
                    <div className="mt-2 px-4 py-1.5 rounded-full bg-black/70 backdrop-blur-md border border-amber-300/50 text-white text-xs font-black tracking-wide shadow-xl relative z-10">
                      ✨ {giftBanner.name} Tool Gift ✨
                    </div>
                  </div>
                </motion.div>
              </>
            )}
          </AnimatePresence>

          {/* Double-Tap Center Heart Pop */}
          <AnimatePresence>
            {doubleTapHeart && (
              <motion.div
                key={doubleTapHeart}
                initial={{ opacity: 0.95, scale: 0.4, rotate: -15 }}
                animate={{ opacity: 0, scale: 1.7, rotate: 10 }}
                exit={{ opacity: 0 }}
                transition={{ duration: 0.7 }}
                className="absolute inset-0 pointer-events-none z-25 flex items-center justify-center text-7xl"
              >
                ❤️
              </motion.div>
            )}
          </AnimatePresence>

          {/* TikTok-Style Floating Likes Stream (Right Side Curve + Sway) */}
          <div className="absolute bottom-24 right-4 w-20 h-72 pointer-events-none z-20 overflow-visible">
            <AnimatePresence>
              {floatingHearts.map((h) => (
                <motion.div
                  key={h.id}
                  initial={{ opacity: 0.95, y: 0, x: 0, scale: 0.5 }}
                  animate={{
                    opacity: [0.95, 1, 0.85, 0],
                    y: -240,
                    x: [0, h.drift * 0.5, -h.drift * 0.4, h.drift],
                    scale: [0.6, h.scale * 1.25, h.scale, 0.7],
                  }}
                  exit={{ opacity: 0 }}
                  transition={{ duration: 1.5, ease: 'easeOut' }}
                  className="text-2xl absolute bottom-0 right-2 drop-shadow-lg"
                >
                  {h.emoji}
                </motion.div>
              ))}
            </AnimatePresence>
          </div>

          {/* Bottom Scrolling Live Chat & Action Bar */}
          <div className="absolute bottom-0 left-0 right-0 p-3 pt-12 bg-gradient-to-t from-black/95 via-black/70 to-transparent z-20 space-y-2.5">
            {/* Live Comments */}
            <div className="max-h-40 overflow-y-auto no-scrollbar space-y-1.5 pr-12">
              {(activeStream.comments || []).slice(-12).map((c: any) => (
                <div
                  key={c.id}
                  className="inline-block max-w-full bg-black/50 backdrop-blur-sm px-3 py-1.5 rounded-2xl text-xs text-white border border-white/10"
                >
                  <span className="font-bold text-primary-300 mr-1.5">{c.user_name}:</span>
                  <span>{c.text}</span>
                </div>
              ))}
            </div>

            {/* Comment Input + Gift + Heart Buttons */}
            <div className="flex items-center gap-2">
              <form onSubmit={handleSendComment} className="flex-1 flex items-center gap-1.5 bg-white/10 backdrop-blur-md rounded-full px-3 py-1.5 border border-white/15">
                <input
                  type="text"
                  value={commentInput}
                  onChange={(e) => setCommentInput(e.target.value)}
                  placeholder="Say something live..."
                  className="flex-1 bg-transparent text-xs text-white placeholder-gray-300 outline-none"
                />
                <button type="submit" className="text-primary-300 hover:text-white p-1 cursor-pointer">
                  <Send className="w-4 h-4" />
                </button>
              </form>

              <button
                type="button"
                onClick={() => setShowGiftTray((v) => !v)}
                className="on-brand p-2.5 rounded-full text-white shadow-lg cursor-pointer hover:scale-105 transition-transform"
                style={{ background: '#1580D8', color: '#FFFFFF' }}
                title="Send Virtual Gift"
              >
                <Gift className="w-5 h-5" />
              </button>

              <button
                type="button"
                onClick={() => handleTapHeart(false)}
                className="p-2.5 rounded-full bg-pink-600/90 hover:bg-pink-500 active:scale-125 transition-transform text-white shadow-lg cursor-pointer flex items-center gap-1 text-xs font-bold"
                title="Send Like"
              >
                <Heart className="w-4 h-4 fill-white" />
                <span>{activeStream.likes_count || 0}</span>
              </button>
            </div>
          </div>

          {/* TikTok-Style Virtual Gift Tray Drawer */}
          <AnimatePresence>
            {showGiftTray && (
              <motion.div
                initial={{ y: 260 }}
                animate={{ y: 0 }}
                exit={{ y: 260 }}
                className="absolute bottom-0 left-0 right-0 z-30 bg-[#1B212E]/98 backdrop-blur-xl border-t border-primary-500/40 rounded-t-3xl p-4 space-y-3"
              >
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2 text-white font-bold text-sm">
                    <Sparkles className="w-4 h-4 text-amber-400" />
                    <span>Send a Worker Tool Gift</span>
                  </div>
                  <button type="button" onClick={() => setShowGiftTray(false)} className="text-gray-400 hover:text-white">
                    <X className="w-4 h-4" />
                  </button>
                </div>
                <div className="grid grid-cols-3 gap-2.5">
                  {LIVE_GIFTS.map((g) => (
                    <button
                      key={g.name}
                      type="button"
                      onClick={() => handleSendGift(g)}
                      className="p-3 rounded-2xl bg-white/5 hover:bg-primary-700/35 border border-white/10 hover:border-primary-400 flex flex-col items-center gap-1 transition-all cursor-pointer"
                    >
                      <span className="text-2xl">{g.emoji}</span>
                      <span className="text-xs font-bold text-white">{g.name}</span>
                      <span className="text-[10px] text-amber-300 font-bold">{g.coins} coins</span>
                    </button>
                  ))}
                </div>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
    )
  }

  // ── LIVE STREAMS LOBBY ──
  return (
    <div className="min-h-dvh bg-dark-bg text-white pb-24 pt-6 px-4">
      <div className="max-w-5xl mx-auto space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <button
              type="button"
              onClick={() => navigate('/feed')}
              className="text-xs text-gray-400 hover:text-white flex items-center gap-1 mb-2 cursor-pointer"
            >
              <ArrowLeft className="w-3.5 h-3.5" /> Back to Feed
            </button>
            <h1 className="text-2xl sm:text-3xl font-black text-white flex items-center gap-2.5">
              <Radio className="w-6 h-6 text-red-500 animate-pulse" />
              <span>LocalFix Live</span>
            </h1>
            <p className="text-xs text-gray-400 mt-1">
              Watch artisans fix live, ask repair questions, and send virtual gifts in real time.
            </p>
          </div>

          <button
            type="button"
            onClick={() => setShowGoLiveModal(true)}
            className="on-brand px-5 py-3 rounded-2xl text-xs font-black text-white flex items-center gap-2 shadow-glow cursor-pointer hover:brightness-110 transition-all"
            style={{ background: '#1580D8', color: '#FFFFFF' }}
          >
            <Video className="w-4 h-4" />
            <span>Go Live Now</span>
          </button>
        </div>

        {isLoading ? (
          <div className="glass-panel rounded-3xl p-12 text-center text-gray-400 text-sm">
            Loading active live streams...
          </div>
        ) : streams.length === 0 ? (
          <div className="glass-panel rounded-3xl p-10 text-center space-y-3 border border-primary-500/20">
            <Radio className="w-12 h-12 text-red-400 mx-auto" />
            <h2 className="text-lg font-bold text-white">No one is live right now</h2>
            <p className="text-xs text-gray-400 max-w-md mx-auto">
              Start the first LocalFix Live stream to showcase your craft, answer live questions, and receive virtual gifts from viewers!
            </p>
            <button
              type="button"
              onClick={() => setShowGoLiveModal(true)}
              className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold text-white cursor-pointer"
              style={{ background: '#1580D8', color: '#FFFFFF' }}
            >
              🔴 Start Live Stream
            </button>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {streams.map((s) => (
              <div
                key={s.id}
                onClick={() => openStream(s.id)}
                className="glass-panel rounded-2xl overflow-hidden border border-white/10 hover:border-primary-500/50 transition-all cursor-pointer group"
              >
                <div className="h-48 bg-gradient-to-br from-[#2E1065] via-[#1B212E] to-black relative flex flex-col items-center justify-center p-4 text-center">
                  <span className="absolute top-3 left-3 px-2.5 py-0.5 rounded-full bg-red-600 text-white text-[10px] font-black">
                    ● LIVE
                  </span>
                  <span className="absolute top-3 right-3 px-2 py-0.5 rounded-full bg-black/60 text-white text-[10px] font-bold flex items-center gap-1">
                    <Users className="w-3 h-3" /> {s.viewer_count || 1}
                  </span>
                  <img
                    src={
                      s.host_avatar ||
                      `https://api.dicebear.com/7.x/avataaars/svg?seed=${encodeURIComponent(s.host_name || 'Host')}&backgroundColor=1580D8`
                    }
                    alt={s.host_name}
                    className="w-16 h-16 rounded-full object-cover border-2 border-red-500 mb-2 group-hover:scale-105 transition-transform"
                  />
                  <div className="text-sm font-bold text-white line-clamp-1">{s.title}</div>
                  <div className="text-[11px] text-primary-300 mt-0.5">{s.host_name}</div>
                </div>
                <div className="p-3 flex items-center justify-between text-xs text-gray-400">
                  <span>{s.category}</span>
                  <span className="text-amber-300 font-bold">🎁 {s.total_gifts_coins || 0} coins</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Go Live Setup Modal */}
      <AnimatePresence>
        {showGoLiveModal && (
          <div className="fixed inset-0 z-50 bg-black/80 backdrop-blur-sm flex items-center justify-center p-4">
            <motion.div
              initial={{ opacity: 0, scale: 0.94 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, scale: 0.94 }}
              className="glass-panel max-w-md w-full rounded-3xl p-6 border border-primary-500/40 space-y-4"
              style={{ background: '#1B212E' }}
            >
              <div className="flex items-center justify-between">
                <h3 className="text-lg font-black text-white flex items-center gap-2">
                  <Radio className="w-5 h-5 text-red-500" />
                  <span>Go Live on LocalFix</span>
                </h3>
                <button type="button" onClick={() => setShowGoLiveModal(false)} className="text-gray-400 hover:text-white">
                  <X className="w-5 h-5" />
                </button>
              </div>
              <div className="space-y-3">
                <div>
                  <label className="block text-xs font-bold text-gray-300 mb-1">Live Stream Title</label>
                  <input
                    type="text"
                    value={liveTitle}
                    onChange={(e) => setLiveTitle(e.target.value)}
                    placeholder="e.g. Live 5kVA Solar Inverter Installation & Q&A"
                    className="w-full px-4 py-3 rounded-xl bg-dark-bg border border-white/15 text-white text-sm outline-none focus:border-primary-400"
                  />
                </div>
                <div>
                  <label className="block text-xs font-bold text-gray-300 mb-1">Category</label>
                  <select
                    value={liveCategory}
                    onChange={(e) => setLiveCategory(e.target.value)}
                    className="w-full px-4 py-3 rounded-xl bg-dark-bg border border-white/15 text-white text-sm outline-none focus:border-primary-400"
                  >
                    <option value="Live Fix & Q&A">Live Fix &amp; Q&amp;A</option>
                    <option value="Electrical & Solar">Electrical &amp; Solar</option>
                    <option value="Plumbing & Borehole">Plumbing &amp; Borehole</option>
                    <option value="AC & Refrigeration">AC &amp; Refrigeration</option>
                    <option value="Auto & Generator">Auto &amp; Generator</option>
                    <option value="Carpentry & Crafts">Carpentry &amp; Crafts</option>
                  </select>
                </div>
              </div>
              <button
                type="button"
                onClick={handleStartLive}
                className="on-brand w-full py-3.5 rounded-xl text-sm font-black text-white cursor-pointer hover:brightness-110 transition-all shadow-glow"
                style={{ background: '#1580D8', color: '#FFFFFF' }}
              >
                🔴 Start Live Broadcast
              </button>
            </motion.div>
          </div>
        )}
      </AnimatePresence>
    </div>
  )
}
