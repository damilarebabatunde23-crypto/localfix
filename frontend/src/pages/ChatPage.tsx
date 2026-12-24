import { useState, useRef, useEffect } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { motion, AnimatePresence } from 'framer-motion'
import {
  Send,
  Phone,
  Video,
  ArrowLeft,
  Image,
  Paperclip,
  Check,
  CheckCheck,
  Search,
  ThumbsUp,
  Smile,
  Info,
  ShieldCheck,
  Lock,
  ExternalLink,
  ChevronRight,
  FileText,
  MessageCircle,
  MessageSquare,
  X,
  Tag,
  Plus,
  Trash2,
  ShoppingBag,
  Camera,
  Receipt,
} from 'lucide-react'
import { formatTimeAgo } from '@/lib/utils'
import { chatApi, uploadApi } from '@/lib/api'
import { useAppStore } from '@/stores/useAppStore'
import { useChatStore } from '@/stores/useChatStore'
import toast from 'react-hot-toast'

const QUICK_EMOJIS = ['😀', '😂', '❤️', '😍', '🔥', '👏', '🙏', '💯', '⚡', '🛠️', '₦', '👍']
const REACTION_CHOICES = ['👍', '❤️', '😂', '😮', '😢', '😡', '🔥']

export default function ChatPage() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const { user, isAuthenticated, theme } = useAppStore()
  const isDark = theme === 'dark'
  const messages = useChatStore((s) => s.messages)
  const isTyping = useChatStore((s) => s.isTyping)
  const sendMessage = useChatStore((s) => s.sendMessage)
  const sendThumbsUp = useChatStore((s) => s.sendThumbsUp)
  const addReaction = useChatStore((s) => s.addReaction)

  const [threads, setThreads] = useState<any[]>([])
  const [showMaterialsModal, setShowMaterialsModal] = useState(false)
  const [chatMatItems, setChatMatItems] = useState<Array<{ name: string; qty: string; unit_price: string }>>([
    { name: '', qty: '1', unit_price: '' },
  ])
  const [chatMatNegotiable, setChatMatNegotiable] = useState(true)
  const [chatMatProofUrl, setChatMatProofUrl] = useState('')
  const [isUploadingChatMatProof, setIsUploadingChatMatProof] = useState(false)
  const [counterMsgId, setCounterMsgId] = useState<string | null>(null)
  const [counterAmount, setCounterAmount] = useState('')
  const [selectedThreadId, setSelectedThreadId] = useState<string | null>(null)
  const [input, setInput] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [showRightPanel, setShowRightPanel] = useState(false)
  const [showEmojiPicker, setShowEmojiPicker] = useState(false)
  const [hoveredMessageId, setHoveredMessageId] = useState<string | null>(null)
  const [mobileView, setMobileView] = useState<'threads' | 'chat'>(() => {
    return (searchParams.get('worker') || searchParams.get('conversation'))
      ? 'chat'
      : (typeof window !== 'undefined' && window.innerWidth < 768 ? 'threads' : 'chat')
  })

  const bottomRef = useRef<HTMLDivElement>(null)
  const fileInputRef = useRef<HTMLInputElement>(null)
  const photoInputRef = useRef<HTMLInputElement>(null)
  const videoInputRef = useRef<HTMLInputElement>(null)

  const activeThread = threads.find((t) => t.id === selectedThreadId) || (threads.length > 0 ? threads[0] : null)
  const currentCounterpart = activeThread?.user || null

  // Fetch real conversation threads from backend (ONLY people the user has actually chatted with)
  useEffect(() => {
    if (!isAuthenticated) {
      setThreads([])
      setSelectedThreadId(null)
      return
    }

    let isMounted = true
    const initChatThreads = async () => {
      try {
        const workerParam = searchParams.get('worker')
        const convParam = searchParams.get('conversation')

        const rawConvs = await chatApi.getConversations()
        const convList = Array.isArray(rawConvs) ? rawConvs : rawConvs?.results || []

        let mapped = convList.map((c: any) => ({
          id: String(c.id),
          conversationId: String(c.id),
          user: {
            id: String(c.other_participant?.id || ''),
            name: `${c.other_participant?.first_name || ''} ${c.other_participant?.last_name || ''}`.trim() || 'LocalFix User',
            avatar: c.other_participant?.avatar,
            role: c.other_participant?.role || 'Member',
            online: Boolean(c.other_participant?.is_online),
            lastSeen: c.other_participant?.last_seen || c.other_participant?.updated_at || c.updated_at || null,
            phone: c.other_participant?.phone,
            conversationId: String(c.id),
          },
          lastMessage: c.last_message?.content || 'Conversation started',
          time: c.last_message?.created_at
            ? formatTimeAgo(c.last_message.created_at)
            : 'Recently',
          unread: c.unread_count || 0,
        }))

        // Deduplicate any repeat conversations by participant user ID or name
        const seenKeys = new Set<string>()
        const cleanMapped: any[] = []
        for (const t of mapped) {
          const keyId = t.user.id ? `id:${t.user.id}` : null
          const keyName = t.user.name && t.user.name !== 'LocalFix User' ? `name:${t.user.name.toLowerCase().trim()}` : null
          if ((keyId && seenKeys.has(keyId)) || (keyName && seenKeys.has(keyName))) {
            continue
          }
          if (keyId) seenKeys.add(keyId)
          if (keyName) seenKeys.add(keyName)
          cleanMapped.push(t)
        }
        mapped = cleanMapped

        // If workerParam is provided: check if conversation already exists or start one!
        if (workerParam) {
          const existingThread = mapped.find(
            (t: any) => String(t.user.id) === String(workerParam) || t.id === String(workerParam)
          )

          if (existingThread) {
            if (!isMounted) return
            setThreads(mapped)
            setSelectedThreadId(existingThread.id)
            setMobileView('chat')
            useChatStore.setState({ messages: [] })
            useChatStore.getState().openChat(existingThread.user, existingThread.id)
            return
          }

          // Conversation doesn't exist yet: create real backend conversation
          try {
            const newConv = await chatApi.startConversation({
              worker_id: workerParam,
              recipient_id: workerParam,
            })
            if (newConv && newConv.id) {
              const newThread = {
                id: String(newConv.id),
                conversationId: String(newConv.id),
                user: {
                  id: String(newConv.other_participant?.id || workerParam),
                  name: `${newConv.other_participant?.first_name || ''} ${newConv.other_participant?.last_name || ''}`.trim() || 'Artisan',
                  avatar: newConv.other_participant?.avatar,
                  role: newConv.other_participant?.role || 'Artisan',
                  online: true,
                  phone: newConv.other_participant?.phone,
                  conversationId: String(newConv.id),
                },
                lastMessage: 'Ready to connect!',
                time: 'Just now',
                unread: 0,
              }
              const deduplicated = [
                newThread,
                ...mapped.filter((t: any) => t.id !== newThread.id && t.user.id !== newThread.user.id),
              ]
              if (!isMounted) return
              setThreads(deduplicated)
              setSelectedThreadId(newThread.id)
              setMobileView('chat')
              useChatStore.setState({ messages: [] })
              useChatStore.getState().openChat(newThread.user, newThread.id)
              return
            }
          } catch {
            // Local fallback
          }
        }

        // If convParam is provided
        if (convParam) {
          const match = mapped.find((t: any) => t.id === convParam)
          if (!isMounted) return
          setThreads(mapped)
          if (match) {
            setSelectedThreadId(match.id)
            setMobileView('chat')
            useChatStore.setState({ messages: [] })
            useChatStore.getState().openChat(match.user, match.id)
          } else {
            setSelectedThreadId(convParam)
            setMobileView('chat')
          }
          return
        }

        // Default: select first thread if none is selected
        if (!isMounted) return
        setThreads(mapped)
        if (mapped.length > 0 && !selectedThreadId) {
          setSelectedThreadId(mapped[0].id)
          useChatStore.getState().openChat(mapped[0].user, mapped[0].id)
        }
      } catch {
        // Ignore
      }
    }

    initChatThreads()

    return () => {
      isMounted = false
    }
  }, [isAuthenticated, searchParams])

  // Scroll to bottom on new message
  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages, isTyping])

  // Keep selected thread synced with Zustand store
  useEffect(() => {
    const thread = threads.find((t) => t.id === selectedThreadId) || (threads.length > 0 ? threads[0] : null)
    if (thread && thread.user) {
      if (!selectedThreadId) {
        setSelectedThreadId(thread.id)
      }
      const convId = thread.conversationId || (thread.id.startsWith('worker-') || thread.id.startsWith('active-') ? undefined : thread.id)
      if (useChatStore.getState().activeConversationId !== convId) {
        useChatStore.getState().openChat(thread.user, convId)
      }
    }
  }, [selectedThreadId, threads.length])

  // Fast real-time synchronization: 1s message poll + 3s sidebar refresh with in-flight guard
  useEffect(() => {
    if (!isAuthenticated) return

    let msgInFlight = false
    let convInFlight = false
    let tick = 0

    const interval = setInterval(async () => {
      tick += 1
      const activeConvId = useChatStore.getState().activeConversationId || activeThread?.conversationId
      if (
        !msgInFlight &&
        activeConvId &&
        !activeConvId.startsWith('worker-') &&
        !activeConvId.startsWith('thread-') &&
        !activeConvId.startsWith('active-')
      ) {
        msgInFlight = true
        try {
          await useChatStore.getState().loadMessagesForConversation(activeConvId)
        } finally {
          msgInFlight = false
        }
      }

      // Refresh thread list every 3s so new incoming chats appear automatically
      if (tick % 3 === 0 && !convInFlight) {
        convInFlight = true
        try {
          const rawConvs = await chatApi.getConversations()
          const convList = Array.isArray(rawConvs) ? rawConvs : rawConvs?.results || []
          if (Array.isArray(convList) && convList.length > 0) {
            setThreads((prev) => {
              const mapped = convList.map((c: any) => {
                const convId = String(c.id)
                const existing = prev.find((t) => t.id === convId)
                const isSelected = selectedThreadId === convId
                const rawLast = c.last_message?.content || existing?.lastMessage || 'Conversation started'
                const prettyLast = rawLast.startsWith('[MATERIALS_QUOTE]')
                  ? '🏷️ Materials Price List'
                  : rawLast.startsWith('[CALL:')
                  ? rawLast.replace(/^\[CALL:[^\]]+\]\s*/, '')
                  : rawLast
                return {
                  id: convId,
                  conversationId: convId,
                  user: {
                    id: String(c.other_participant?.id || ''),
                    name: `${c.other_participant?.first_name || ''} ${c.other_participant?.last_name || ''}`.trim() || existing?.user?.name || 'LocalFix User',
                    avatar: c.other_participant?.avatar || existing?.user?.avatar,
                    role: c.other_participant?.role || existing?.user?.role || 'Member',
                    online: Boolean(c.other_participant?.is_online),
                    lastSeen: c.other_participant?.last_seen || c.other_participant?.updated_at || c.updated_at || existing?.user?.lastSeen || null,
                    phone: c.other_participant?.phone || existing?.user?.phone,
                    conversationId: convId,
                  },
                  lastMessage: prettyLast,
                  time: c.last_message?.created_at
                    ? formatTimeAgo(c.last_message.created_at)
                    : (existing?.time || 'Recently'),
                  unread: isSelected ? 0 : (c.unread_count || 0),
                }
              })

              const seenKeys = new Set<string>()
              const cleanMapped: any[] = []
              for (const t of mapped) {
                const keyId = t.user.id ? `id:${t.user.id}` : null
                const keyName = t.user.name && t.user.name !== 'LocalFix User' ? `name:${t.user.name.toLowerCase().trim()}` : null
                if ((keyId && seenKeys.has(keyId)) || (keyName && seenKeys.has(keyName))) {
                  continue
                }
                if (keyId) seenKeys.add(keyId)
                if (keyName) seenKeys.add(keyName)
                cleanMapped.push(t)
              }
              return cleanMapped
            })
          }
        } catch {
          // ignore transient network hiccup
        } finally {
          convInFlight = false
        }
      }
    }, 1000)

    return () => clearInterval(interval)
  }, [isAuthenticated, selectedThreadId, activeThread?.conversationId])

  const handleSendMessage = async (textToSend?: string, mediaUrl?: string, mediaType = 'text') => {
    const content = textToSend ?? input
    if (!content.trim() && !mediaUrl) return

    // Ensure Zustand store is synced to the exact active artisan conversation before sending
    if (activeThread?.conversationId && useChatStore.getState().activeConversationId !== activeThread.conversationId) {
      useChatStore.setState({
        activeConversationId: activeThread.conversationId,
        activeContact: activeThread.user,
      })
    }

    setInput('')
    setShowEmojiPicker(false)

    // Update sidebar thread immediately for ultra-responsive feedback
    const prettyPreview = content.startsWith('[MATERIALS_QUOTE]')
      ? '🏷️ Materials Price List'
      : content || 'Sent an attachment'
    const targetThreadId = selectedThreadId || activeThread?.id
    if (targetThreadId) {
      setThreads((prev) =>
        prev.map((t) =>
          t.id === targetThreadId
            ? { ...t, lastMessage: prettyPreview, time: 'Just now' }
            : t
        )
      )
    }

    await sendMessage(content, mediaUrl, mediaType as any)
  }

  const handleSendThumbsUp = async () => {
    await sendThumbsUp()
  }

  const handleAddReaction = (msgId: string, emoji: string) => {
    addReaction(msgId, emoji)
  }

  const handleFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return

    const previewUrl = URL.createObjectURL(file)
    const isImage = file.type.startsWith('image/')
    toast.loading(`Uploading "${file.name}"...`, { id: 'chat-upload-page' })

    try {
      const res = await uploadApi.uploadFile(file)
      const uploadedUrl = res.full_url || res.url || previewUrl
      toast.success('File uploaded and sent!', { id: 'chat-upload-page' })
      handleSendMessage(file.name, uploadedUrl, isImage ? 'image' : 'document')
    } catch {
      toast.dismiss('chat-upload-page')
      handleSendMessage(file.name, previewUrl, isImage ? 'image' : 'document')
    } finally {
      if (fileInputRef.current) fileInputRef.current.value = ''
    }
  }

  const filteredThreads = threads.filter(
    (t) =>
      t.user.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
      t.lastMessage.toLowerCase().includes(searchQuery.toLowerCase())
  )

  const isConciergeChat = currentCounterpart?.id === 'localfix-concierge' || currentCounterpart?.id === 'localfix-support'
  const cleanMessages = messages.filter(
    (m) => isConciergeChat || (m.id !== 'lf-welcome-1' && !m.text.includes('automated LocalFix Concierge'))
  )

  return (
    <div className="flex bg-[#12161F] text-white overflow-hidden h-[calc(100dvh-60px)] w-full relative">
      {/* ======================================================== */}
      {/* 1. LEFT SIDEBAR: Facebook Messenger Conversations List   */}
      {/* ======================================================== */}
      <div
        className={`${
          mobileView === 'threads' ? 'flex' : 'hidden md:flex'
        } w-full md:w-80 lg:w-96 flex-col border-r border-primary-500/15 flex-shrink-0 bg-[#1B212E]`}
      >
        {/* Top Header */}
        <div className="p-3.5 sm:p-4 border-b border-white/5 flex items-center justify-between">
          <div className="flex items-center gap-2">
            <button
              onClick={() => navigate('/')}
              className="md:hidden p-1.5 -ml-1 rounded-lg text-gray-400 hover:text-white hover:bg-white/5 transition-colors"
              title="Return to Home"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>
            <h1 className="text-lg sm:text-xl font-black text-white tracking-tight">Chats</h1>
            <span className="lf-badge-purple text-[10px] font-semibold">Messenger</span>
          </div>
          <button
            onClick={() => toast('Direct encrypted messaging enabled across all verified artisans.')}
            className="p-2 rounded-xl text-gray-400 hover:text-white hover:bg-white/5 transition-colors"
            title="Chat info"
          >
            <ShieldCheck className="w-4 h-4 text-primary-400" />
          </button>
        </div>

        {/* Search Messenger */}
        <div className="px-4 py-2">
          <div className="flex items-center gap-2 px-3 py-2 rounded-2xl bg-white/5 border border-primary-500/15 focus-within:border-primary-400 transition-colors">
            <Search className="w-4 h-4 text-gray-400 flex-shrink-0" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search Messenger"
              className="w-full bg-transparent text-xs text-white placeholder-gray-500 outline-none"
            />
          </div>
        </div>

        {/* Thread List (Only people you have actually chatted with) */}
        <div className="flex-1 overflow-y-auto no-scrollbar divide-y divide-white/5">
          {filteredThreads.length === 0 ? (
            <div className="p-8 text-center text-gray-400 flex flex-col items-center justify-center">
              <MessageSquare className="w-8 h-8 text-primary-400/60 mb-2" />
              <p className="text-xs font-semibold text-white">No active conversations</p>
              <p className="text-[11px] text-gray-400 mt-1 max-w-[200px]">When you connect with verified artisans or clients, your messages will appear here.</p>
            </div>
          ) : (
            filteredThreads.map((thread) => {
              const isSelected = thread.id === selectedThreadId
              return (
                <div
                  key={thread.id}
                  onClick={() => {
                    setSelectedThreadId(thread.id)
                    setMobileView('chat')
                    useChatStore.setState({ messages: [] })
                    // Clear unread badge locally immediately
                    setThreads((prev) =>
                      prev.map((t) => (t.id === thread.id ? { ...t, unread: 0 } : t))
                    )
                    const convId = thread.conversationId || (thread.id.startsWith('thread-') || thread.id.startsWith('worker-') || thread.id.startsWith('active-')
                      ? thread.user.conversationId
                      : thread.id)
                    useChatStore.getState().openChat(thread.user, convId)
                  }}
                  className={`p-3.5 flex items-center gap-3 cursor-pointer transition-colors ${
                    isSelected ? 'bg-primary-600/20 border-l-4 border-primary-500' : 'hover:bg-white/5'
                  }`}
                >
                  <div className="relative flex-shrink-0">
                    <img
                      src={thread.user.avatar || `https://api.dicebear.com/7.x/avataaars/svg?seed=${thread.user.name}&backgroundColor=1580D8`}
                      alt={thread.user.name}
                      className="w-12 h-12 rounded-full object-cover border border-white/10"
                    />
                    {thread.user.online && (
                      <span className="absolute bottom-0 right-0 w-3 h-3 rounded-full bg-emerald-400 border-2 border-[#1B212E]" />
                    )}
                  </div>

                  <div className="flex-1 min-w-0">
                    <div className="flex items-center justify-between mb-0.5">
                      <span className="text-sm font-bold text-white truncate max-w-[140px]">{thread.user.name}</span>
                      <span className={`text-[10px] font-semibold ${thread.user.online ? 'text-emerald-400' : 'text-gray-400'}`}>
                        {thread.user.online
                          ? 'Online'
                          : thread.user.lastSeen
                          ? formatTimeAgo(thread.user.lastSeen)
                          : thread.time}
                      </span>
                    </div>
                    <div className="flex items-center justify-between">
                      <p className="text-xs text-gray-400 truncate max-w-[180px]">{thread.lastMessage}</p>
                      {thread.unread > 0 && (
                        <span className="w-5 h-5 rounded-full bg-primary-600 text-white text-[10px] font-bold flex items-center justify-center">
                          {thread.unread}
                        </span>
                      )}
                    </div>
                  </div>
                </div>
              )
            })
          )}
        </div>
      </div>

      {/* ======================================================== */}
      {/* 2. CENTER PANE: Active Facebook Messenger Conversation   */}
      {/* ======================================================== */}
      <div
        className={`${
          mobileView === 'chat' ? 'flex' : 'hidden md:flex'
        } flex-1 flex-col h-full bg-[#12161F] relative overflow-hidden`}
      >
        {!activeThread || !currentCounterpart ? (
          <div className="flex-1 flex flex-col items-center justify-center p-8 text-center text-gray-400 bg-[#12161F]">
            <div className="w-16 h-16 rounded-2xl bg-primary-500/10 flex items-center justify-center mb-4 border border-primary-500/20">
              <MessageSquare className="w-8 h-8 text-primary-400" />
            </div>
            <h3 className="text-lg font-bold text-white mb-1">Your Inbox is Ready</h3>
            <p className="text-xs text-gray-400 max-w-sm mb-6">Explore verified artisans in your area and click "Message" or "Direct Call" to connect in real-time.</p>
            <button
              onClick={() => navigate('/')}
              className="px-5 py-2.5 rounded-xl bg-[#2196F3] hover:bg-[#1580D8] text-white text-xs font-bold transition-all shadow-lg cursor-pointer"
            >
              Browse Verified Artisans
            </button>
          </div>
        ) : (
          <>
            {/* Chat Header */}
            <div
              className="px-4 py-3 flex items-center justify-between flex-shrink-0"
              style={{
                background: '#1B212E',
                borderBottom: '1px solid rgba(56, 189, 248, 0.15)',
              }}
            >
          <div className="flex items-center gap-3 min-w-0">
            {/* Mobile Back to Threads */}
            <button
              onClick={() => setMobileView('threads')}
              className="md:hidden p-1.5 rounded-lg text-gray-400 hover:text-white"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>

            <div className="relative flex-shrink-0">
              <img
                src={
                  currentCounterpart.avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${currentCounterpart.name}&backgroundColor=1580D8`
                }
                alt={currentCounterpart.name}
                className="w-10 h-10 rounded-full object-cover border border-primary-400/40"
              />
              {currentCounterpart.online && (
                <span className="absolute bottom-0 right-0 w-3 h-3 rounded-full bg-emerald-400 border-2 border-[#12161F]" />
              )}
            </div>

            <div className="min-w-0">
              <div className="flex items-center gap-1.5">
                <span className="text-sm font-bold text-white truncate">{currentCounterpart.name}</span>
                <ShieldCheck className="w-4 h-4 text-primary-400 flex-shrink-0" />
              </div>
              {currentCounterpart.online ? (
                <div className="text-[11px] text-emerald-400 flex items-center gap-1">
                  <span className="w-1.5 h-1.5 rounded-full bg-emerald-400" />
                  Online
                </div>
              ) : (
                <div className="text-[11px] text-gray-400 flex items-center gap-1">
                  <span className="w-1.5 h-1.5 rounded-full bg-gray-500" />
                  {currentCounterpart.lastSeen
                    ? `Offline · ${formatTimeAgo(currentCounterpart.lastSeen)}`
                    : 'Offline'}
                </div>
              )}
            </div>
          </div>

          {/* Action icons */}
          <div className="flex items-center gap-1 text-gray-300">
            <button
              onClick={() => {
                const safeName = currentCounterpart.name || 'Member'
                useChatStore.getState().startCall('audio', {
                  id: String(currentCounterpart.id),
                  name: safeName,
                  avatar: currentCounterpart.avatar,
                  role: currentCounterpart.role || 'Verified Member',
                  phone: currentCounterpart.phone || '',
                })
              }}
              className="p-2 rounded-xl hover:bg-white/10 hover:text-white transition-colors cursor-pointer"
              title="Voice Call"
            >
              <Phone className="w-4 h-4 text-primary-300" />
            </button>
            <button
              onClick={() => {
                const safeName = currentCounterpart.name || 'Member'
                useChatStore.getState().startCall('video', {
                  id: String(currentCounterpart.id),
                  name: safeName,
                  avatar: currentCounterpart.avatar,
                  role: currentCounterpart.role || 'Verified Member',
                  phone: currentCounterpart.phone || '',
                })
              }}
              className="p-2 rounded-xl hover:bg-white/10 hover:text-white transition-colors cursor-pointer"
              title="Video Call"
            >
              <Video className="w-4 h-4 text-primary-300" />
            </button>
            <button
              onClick={() => setShowRightPanel(!showRightPanel)}
              className={`p-2 rounded-xl transition-colors cursor-pointer ${
                showRightPanel ? 'bg-primary-700/40 text-primary-300' : 'hover:bg-white/10 text-gray-400 hover:text-white'
              }`}
              title="Conversation Details"
            >
              <Info className="w-4 h-4" />
            </button>
          </div>
        </div>

        {/* Escrow Milestone & Security Banner */}
        <div className="px-4 py-2 bg-primary-950/40 border-b border-primary-500/10 flex items-center justify-between text-xs text-gray-300">
          <div className="flex items-center gap-2">
            <Lock className="w-3.5 h-3.5 text-primary-400" />
            <span>Escrow Protected: Milestone release logged in audit registry</span>
          </div>
          <button
            onClick={() => navigate('/escrow/settlement')}
            className="text-primary-400 hover:text-primary-300 font-semibold text-xs flex items-center gap-1"
          >
            <span>View Vault</span>
            <ExternalLink className="w-3 h-3" />
          </button>
        </div>

        {/* Messages List */}
        <div className="flex-1 overflow-y-auto no-scrollbar p-4 space-y-3">
          {/* Facebook Day separator */}
          <div className="flex items-center justify-center my-2">
            <span className="text-[11px] text-gray-500 bg-white/5 px-3 py-1 rounded-full border border-white/5">
              Today · End-to-End Encrypted Communication
            </span>
          </div>

          {cleanMessages.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-16 text-center text-gray-400">
              <div className="w-14 h-14 rounded-2xl bg-white/5 border border-white/10 flex items-center justify-center mb-3 shadow-lg">
                <MessageCircle className="w-7 h-7 text-primary-400" />
              </div>
              <h4 className="text-white font-bold text-sm mb-1">Direct Chat with {currentCounterpart.name}</h4>
              <p className="text-xs text-gray-400 max-w-xs leading-relaxed">
                Send a message, repair photo, or document. Messages are exchanged directly between you and the artisan in real time.
              </p>
            </div>
          ) : (
            cleanMessages.map((msg) => {
            const isMe = msg.senderId === 'me'
            const isThumbsUp = msg.mediaType === 'thumbs_up' || msg.text === '👍'
            const isCallEvent = String(msg.mediaType) === 'call' || (typeof msg.text === 'string' && msg.text.startsWith('[CALL:'))

            if (isCallEvent) {
              const rawText = String(msg.text || '')
              const isMissed = rawText.includes('[CALL:MISSED') || rawText.toLowerCase().includes('missed') || rawText.toLowerCase().includes('declined')
              const isVideoCall = rawText.includes(':video]') || rawText.toLowerCase().includes('video')
              const displayLabel = rawText.replace(/^\[CALL:[^\]]+\]\s*/, '') || (isMissed ? 'Missed Call' : 'Received Call')

              return (
                <div key={msg.id} className={`flex flex-col ${isMe ? 'items-end' : 'items-start'}`}>
                  <div
                    className={`flex items-center gap-3 px-4 py-3 rounded-2xl border max-w-[85%] sm:max-w-xs ${
                      isMissed
                        ? 'bg-red-950/40 border-red-500/35 text-red-100'
                        : 'bg-emerald-950/40 border-emerald-500/35 text-emerald-100'
                    }`}
                  >
                    <div
                      className={`w-9 h-9 rounded-full flex items-center justify-center flex-shrink-0 ${
                        isMissed ? 'bg-red-500/25 text-red-400' : 'bg-emerald-500/25 text-emerald-400'
                      }`}
                    >
                      {isVideoCall ? <Video className="w-4 h-4" /> : <Phone className="w-4 h-4" />}
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="text-xs font-bold text-white">{displayLabel}</div>
                      <div className="text-[10px] text-gray-400">
                        {isMe ? 'Outgoing' : 'Incoming'} · {msg.time}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => {
                        if (!currentCounterpart) return
                        useChatStore.getState().startCall(isVideoCall ? 'video' : 'audio', {
                          id: String(currentCounterpart.id),
                          name: currentCounterpart.name || 'Member',
                          avatar: currentCounterpart.avatar,
                          role: currentCounterpart.role || 'Member',
                          phone: currentCounterpart.phone || '',
                        })
                      }}
                      className="px-2.5 py-1.5 rounded-xl bg-white/10 hover:bg-white/20 text-[10px] font-bold text-white cursor-pointer transition-all flex-shrink-0"
                    >
                      Call Back
                    </button>
                  </div>
                </div>
              )
            }

            // Structured Price-Tagged Materials Quote Card (Separate from Call-Out Fee)
            if (typeof msg.text === 'string' && msg.text.startsWith('[MATERIALS_QUOTE]')) {
              let quoteData: any = null
              try {
                quoteData = JSON.parse(msg.text.replace('[MATERIALS_QUOTE]', ''))
              } catch {
                quoteData = null
              }
              if (quoteData) {
                const sym = quoteData.currency || '₦'
                const items: Array<{ name: string; qty: number; unit_price: number }> = Array.isArray(quoteData.items)
                  ? quoteData.items
                  : []
                const total = Number(quoteData.total || 0)
                const isNeg = quoteData.negotiable !== false
                return (
                  <div key={msg.id} className={`flex flex-col ${isMe ? 'items-end' : 'items-start'}`}>
                    <div className="w-full max-w-xs sm:max-w-sm rounded-2xl p-3.5 bg-[#1B212E] border border-primary-500/40 shadow-xl space-y-2.5">
                      <div className="flex items-center justify-between gap-2">
                        <div className="flex items-center gap-1.5 text-xs font-black text-white">
                          <Tag className="w-3.5 h-3.5 text-primary-400" />
                          <span>Materials Price List</span>
                        </div>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[10px] font-bold ${
                            isNeg
                              ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/35'
                              : 'bg-amber-500/20 text-amber-300 border border-amber-500/35'
                          }`}
                        >
                          {isNeg ? 'Negotiable' : 'Fixed Shop Price'}
                        </span>
                      </div>
                      <p className="text-[10px] text-gray-400 -mt-1">
                        Separate from Call-Out / Labor Fee · {msg.time}
                      </p>

                      {items.length > 0 && (
                        <div className="space-y-1">
                          {items.map((it, i) => (
                            <div
                              key={i}
                              className="flex items-center justify-between gap-2 text-xs px-2.5 py-1.5 rounded-lg bg-black/30 border border-white/5"
                            >
                              <span className="text-gray-200 truncate">
                                {it.qty}× {it.name}
                              </span>
                              <span className="font-bold text-emerald-300 whitespace-nowrap">
                                {sym}
                                {(Number(it.qty || 1) * Number(it.unit_price || 0)).toLocaleString()}
                              </span>
                            </div>
                          ))}
                        </div>
                      )}

                      <div className="flex items-center justify-between pt-1.5 border-t border-white/10 text-xs">
                        <span className="text-gray-300 font-semibold">Materials Total</span>
                        <span className="text-sm font-black text-white">
                          {sym}
                          {total.toLocaleString()}
                        </span>
                      </div>

                      {quoteData.proofUrl && (
                        <a
                          href={quoteData.proofUrl}
                          target="_blank"
                          rel="noreferrer"
                          className="inline-flex items-center gap-1.5 text-[11px] font-bold text-emerald-300 hover:underline"
                        >
                          <Receipt className="w-3.5 h-3.5" />
                          <span>View Shop Price Tag / Receipt Photo</span>
                          <ExternalLink className="w-3 h-3" />
                        </a>
                      )}

                      {!isMe && (
                        <div className="pt-2 border-t border-white/10 space-y-2">
                          <div className="flex flex-wrap gap-1.5">
                            <button
                              type="button"
                              onClick={() =>
                                handleSendMessage(
                                  `✅ Accepted Materials Quote (${sym}${total.toLocaleString()}) — separate from Call-Out Fee.`
                                )
                              }
                              className="flex-1 px-2.5 py-1.5 rounded-lg bg-emerald-600 hover:bg-emerald-500 text-white text-[11px] font-bold cursor-pointer"
                            >
                              Accept ({sym}
                              {total.toLocaleString()})
                            </button>
                            {isNeg && (
                              <button
                                type="button"
                                onClick={() => {
                                  setCounterMsgId(counterMsgId === msg.id ? null : msg.id)
                                  setCounterAmount(String(Math.round(total * 0.8)))
                                }}
                                className="flex-1 px-2.5 py-1.5 rounded-lg bg-primary-600/30 hover:bg-primary-600/50 text-primary-200 border border-primary-500/40 text-[11px] font-bold cursor-pointer"
                              >
                                Counter-Offer
                              </button>
                            )}
                          </div>
                          <button
                            type="button"
                            onClick={() =>
                              handleSendMessage(
                                `🛍️ I'll buy the listed materials myself (${sym}0 materials fee — only Call-Out / Labor Fee applies).`
                              )
                            }
                            className="w-full px-2.5 py-1.5 rounded-lg bg-sky-500/15 hover:bg-sky-500/25 text-sky-300 border border-sky-500/35 text-[11px] font-bold flex items-center justify-center gap-1 cursor-pointer"
                          >
                            <ShoppingBag className="w-3.5 h-3.5" />
                            <span>I&apos;ll Buy Materials Myself ({sym}0)</span>
                          </button>

                          {counterMsgId === msg.id && (
                            <div className="flex items-center gap-1.5 pt-1">
                              <input
                                type="number"
                                min="0"
                                value={counterAmount}
                                onChange={(e) => setCounterAmount(e.target.value)}
                                placeholder="Your offer (e.g. 7000)"
                                className="flex-1 px-2.5 py-1.5 rounded-lg bg-black/40 border border-white/15 text-xs text-white outline-none focus:border-primary-400"
                              />
                              <button
                                type="button"
                                onClick={() => {
                                  const offerVal = Number(counterAmount || 0)
                                  if (offerVal <= 0) return
                                  handleSendMessage(
                                    `💬 Materials Counter-Offer: ${sym}${offerVal.toLocaleString()} (instead of ${sym}${total.toLocaleString()}) — separate from Call-Out Fee.`
                                  )
                                  setCounterMsgId(null)
                                  setCounterAmount('')
                                }}
                                className="px-3 py-1.5 rounded-lg bg-primary-600 hover:bg-primary-500 text-white text-[11px] font-bold cursor-pointer"
                              >
                                Send
                              </button>
                            </div>
                          )}
                        </div>
                      )}
                    </div>
                  </div>
                )
              }
            }

            return (
              <div
                key={msg.id}
                onMouseEnter={() => setHoveredMessageId(msg.id)}
                onMouseLeave={() => setHoveredMessageId(null)}
                className={`relative flex flex-col ${isMe ? 'items-end' : 'items-start'} group`}
              >
                <div className={`flex items-end gap-2 max-w-[80%] ${isMe ? 'flex-row-reverse' : 'flex-row'}`}>
                  {!isMe && (
                    <img
                      src={
                        currentCounterpart.avatar ||
                        `https://api.dicebear.com/7.x/avataaars/svg?seed=${currentCounterpart.name}&backgroundColor=1580D8`
                      }
                      alt=""
                      className="w-7 h-7 rounded-full object-cover flex-shrink-0 mb-1"
                    />
                  )}

                  <div className="relative">
                    {isThumbsUp ? (
                      /* Big Animated Facebook Thumbs Up Sticker */
                      <motion.div
                        initial={{ scale: 0.3 }}
                        animate={{ scale: [1.3, 1] }}
                        transition={{ duration: 0.25 }}
                        className="p-1 select-none cursor-pointer"
                        title="Liked"
                      >
                        <span className="text-5xl filter drop-shadow-[0_4px_14px_rgba(33, 150, 243,0.7)]">👍</span>
                      </motion.div>
                    ) : (
                      <div
                        className={`px-4 py-2.5 rounded-2xl text-sm leading-relaxed ${
                          isMe
                            ? 'on-brand rounded-br-sm text-white shadow-md'
                            : 'rounded-bl-sm'
                        }`}
                        style={{
                          background: isMe
                            ? '#1580D8'
                            : isDark
                            ? 'rgba(255, 255, 255, 0.10)'
                            : '#F1F5F9',
                          color: isMe ? '#FFFFFF' : isDark ? '#F8FAFC' : '#0F172A',
                          border: isMe
                            ? 'none'
                            : isDark
                            ? '1px solid rgba(255, 255, 255, 0.08)'
                            : '1px solid #E2E8F0',
                        }}
                      >
                        {/* Media Attachment (Photo, Video, or File) */}
                        {msg.mediaUrl && (
                          <div className="mb-2 rounded-xl overflow-hidden max-h-72 bg-black/40">
                            {msg.mediaType === 'video' || msg.mediaUrl.match(/\.(mp4|webm|mov|ogg)(\?.*)?$/i) ? (
                              <video
                                src={msg.mediaUrl}
                                controls
                                playsInline
                                className="w-full max-h-64 rounded-xl bg-black"
                              />
                            ) : msg.mediaType === 'image' || msg.mediaUrl.match(/\.(jpeg|jpg|png|webp|gif)(\?.*)?$/i) ? (
                              <img
                                src={msg.mediaUrl}
                                alt="attachment"
                                className="w-full h-auto max-h-60 object-cover rounded-xl cursor-pointer hover:scale-[1.02] transition-transform"
                                onClick={() => window.open(msg.mediaUrl, '_blank')}
                              />
                            ) : (
                              <a
                                href={msg.mediaUrl}
                                target="_blank"
                                rel="noreferrer"
                                className="p-2.5 rounded-lg bg-white/10 hover:bg-white/15 flex items-center gap-2 text-xs text-white"
                              >
                                <Paperclip className="w-4 h-4 text-primary-300" />
                                <span className="truncate">{msg.text || 'Document'}</span>
                              </a>
                            )}
                          </div>
                        )}
                        <p className="whitespace-pre-wrap break-words">{msg.text}</p>
                      </div>
                    )}

                    {/* Reaction Badges on Message */}
                    {msg.reactions && Object.keys(msg.reactions).length > 0 && (
                      <div
                        className={`absolute -bottom-2.5 flex items-center gap-1 bg-[#1B212E] px-2 py-0.5 rounded-full border border-primary-500/30 text-xs shadow-md z-10 ${
                          isMe ? 'right-2' : 'left-2'
                        }`}
                      >
                        {Object.entries(msg.reactions).map(([emoji, count]: [string, any]) => (
                          <span key={emoji} className="flex items-center">
                            <span>{emoji}</span>
                            {Number(count) > 1 && <span className="text-[10px] text-gray-300 ml-0.5 font-bold">{count}</span>}
                          </span>
                        ))}
                      </div>
                    )}

                    {/* Hover Reaction Popup Bar (Facebook Style) */}
                    {hoveredMessageId === msg.id && (
                      <motion.div
                        initial={{ opacity: 0, scale: 0.8, y: 5 }}
                        animate={{ opacity: 1, scale: 1, y: -4 }}
                        className={`absolute -top-9 flex items-center gap-1.5 bg-[#1b142e] px-2.5 py-1 rounded-full border border-primary-400/40 shadow-2xl z-20 ${
                          isMe ? 'right-0' : 'left-0'
                        }`}
                      >
                        {REACTION_CHOICES.map((emoji) => (
                          <button
                            key={emoji}
                            onClick={() => handleAddReaction(msg.id, emoji)}
                            className="hover:scale-130 transition-transform text-sm cursor-pointer p-0.5"
                            title={`React ${emoji}`}
                          >
                            {emoji}
                          </button>
                        ))}
                      </motion.div>
                    )}
                  </div>
                </div>

                {/* Status & Timestamp */}
                <div className={`flex items-center gap-1 px-1 mt-1 text-[10px] text-gray-500 ${isMe ? 'justify-end' : 'justify-start'}`}>
                  <span>{msg.time}</span>
                  {isMe && (
                    <span>
                      {msg.read ? (
                        <CheckCheck className="w-3.5 h-3.5 text-primary-400 inline" />
                      ) : (
                        <Check className="w-3.5 h-3.5 text-gray-400 inline" />
                      )}
                    </span>
                  )}
                </div>
              </div>
            )
          }))}

          {/* Typing Indicator */}
          {isTyping && (
            <div className="flex items-end gap-2">
              <img
                src={
                  currentCounterpart.avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${currentCounterpart.name}&backgroundColor=1580D8`
                }
                alt=""
                className="w-7 h-7 rounded-full object-cover flex-shrink-0"
              />
              <div className="px-4 py-2.5 rounded-2xl rounded-bl-sm bg-white/10 border border-white/5 flex items-center gap-1.5">
                <span className="w-2 h-2 rounded-full bg-primary-400 animate-bounce" style={{ animationDelay: '0ms' }} />
                <span className="w-2 h-2 rounded-full bg-primary-400 animate-bounce" style={{ animationDelay: '150ms' }} />
                <span className="w-2 h-2 rounded-full bg-primary-400 animate-bounce" style={{ animationDelay: '300ms' }} />
              </div>
            </div>
          )}

          <div ref={bottomRef} />
        </div>

        {/* Quick Emoji Picker Drawer */}
        <AnimatePresence>
          {showEmojiPicker && (
            <motion.div
              initial={{ height: 0, opacity: 0 }}
              animate={{ height: 'auto', opacity: 1 }}
              exit={{ height: 0, opacity: 0 }}
              className="px-4 py-2 flex flex-wrap gap-2.5 justify-center"
              style={{
                background: isDark ? '#1b1531' : '#FFFFFF',
                borderTop: isDark ? '1px solid rgba(56, 189, 248, 0.2)' : '1px solid #E2E8F0',
              }}
            >
              {QUICK_EMOJIS.map((emoji) => (
                <button
                  key={emoji}
                  onClick={() => {
                    setInput((prev) => prev + emoji)
                    setShowEmojiPicker(false)
                  }}
                  className="text-lg hover:scale-125 transition-transform p-1 cursor-pointer"
                >
                  {emoji}
                </button>
              ))}
            </motion.div>
          )}
        </AnimatePresence>

        {/* Facebook-style Bottom Input Bar (Theme-aware for crisp readability in Light & Dark Mode) */}
        <div
          className="p-2 sm:p-3 pb-3 sm:pb-3 flex items-center gap-1.5 sm:gap-2 flex-shrink-0 safe-area-inset-bottom"
          style={{
            background: isDark ? 'rgba(23, 18, 38, 0.98)' : '#FFFFFF',
            borderTop: isDark ? '1px solid rgba(56, 189, 248, 0.18)' : '1px solid #E2E8F0',
          }}
        >
          <input
            type="file"
            ref={photoInputRef}
            onChange={handleFileUpload}
            accept="image/*"
            className="hidden"
          />
          <input
            type="file"
            ref={videoInputRef}
            onChange={handleFileUpload}
            accept="video/*"
            className="hidden"
          />
          <input
            type="file"
            ref={fileInputRef}
            onChange={handleFileUpload}
            accept="image/*,video/*,application/pdf"
            className="hidden"
          />

          <button
            type="button"
            onClick={() => photoInputRef.current?.click()}
            className="p-2 rounded-full text-gray-400 hover:text-emerald-300 hover:bg-white/5 transition-colors cursor-pointer"
            title="Send picture"
          >
            <Image className="w-5 h-5" />
          </button>

          <button
            type="button"
            onClick={() => videoInputRef.current?.click()}
            className="p-2 rounded-full text-gray-400 hover:text-primary-300 hover:bg-white/5 transition-colors cursor-pointer"
            title="Send video"
          >
            <Video className="w-5 h-5" />
          </button>

          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className="hidden sm:inline-flex p-2 rounded-full text-gray-400 hover:text-primary-300 hover:bg-white/5 transition-colors cursor-pointer"
            title="Attach document"
          >
            <Paperclip className="w-5 h-5" />
          </button>

          <button
            type="button"
            onClick={() => setShowMaterialsModal(true)}
            className="p-2 rounded-full text-amber-400 hover:text-amber-300 hover:bg-white/5 transition-colors cursor-pointer"
            title="Send Price-Tagged Materials Quote (separate from Call-Out Fee)"
          >
            <Tag className="w-5 h-5" />
          </button>

          <button
            onClick={() => setShowEmojiPicker(!showEmojiPicker)}
            className={`p-2 rounded-full transition-colors ${
              showEmojiPicker ? 'text-primary-300 bg-white/10' : 'text-gray-400 hover:text-primary-300 hover:bg-white/5'
            }`}
            title="Add emoji"
          >
            <Smile className="w-5 h-5" />
          </button>

          {/* Pill text input */}
          <div className="flex-1 relative">
            <input
              type="text"
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault()
                  handleSendMessage()
                }
              }}
              placeholder="Type a message..."
              className="w-full px-4 py-2.5 rounded-full text-sm font-medium outline-none transition-all"
              style={{
                background: isDark ? 'rgba(255, 255, 255, 0.10)' : '#F1F5F9',
                color: isDark ? '#FFFFFF' : '#0F172A',
                caretColor: isDark ? '#38BDF8' : '#1580D8',
                border: isDark ? '1px solid rgba(56, 189, 248, 0.28)' : '1px solid #CBD5E1',
              }}
            />
          </div>

          {/* Facebook Signature: Thumbs-Up vs Send */}
          {input.trim().length === 0 ? (
            <button
              onClick={handleSendThumbsUp}
              className="p-2 rounded-full text-primary-400 hover:text-primary-300 hover:bg-white/5 hover:scale-115 active:scale-95 transition-all cursor-pointer"
              title="Send Thumbs Up"
            >
              <ThumbsUp className="w-6 h-6 fill-primary-400" />
            </button>
          ) : (
            <button
              onClick={() => handleSendMessage()}
              className="p-2.5 rounded-full bg-[#2196F3] hover:bg-[#1580D8] text-white hover:scale-105 active:scale-95 transition-all shadow-md cursor-pointer"
              title="Send message"
            >
              <Send className="w-4 h-4" />
            </button>
          )}
        </div>
        </>
        )}
      </div>

      {/* ======================================================== */}
      {/* 3. RIGHT DETAILS PANEL: Facebook Messenger Profile Drawer */}
      {/* ======================================================== */}
      <AnimatePresence>
        {showRightPanel && currentCounterpart && (
          <>
            {/* Mobile/tablet backdrop */}
            <div
              onClick={() => setShowRightPanel(false)}
              className="fixed inset-0 bg-black/60 backdrop-blur-xs z-30 lg:hidden"
            />
            <motion.div
              initial={{ x: 40, opacity: 0 }}
              animate={{ x: 0, opacity: 1 }}
              exit={{ x: 40, opacity: 0 }}
              className="fixed lg:static top-[60px] bottom-0 right-0 z-40 w-[min(320px,88vw)] lg:w-80 flex-shrink-0 flex flex-col border-l border-primary-500/15 bg-[#1B212E] overflow-y-auto no-scrollbar p-5 shadow-2xl lg:shadow-none"
            >
              {/* Mobile close button */}
              <div className="flex justify-end lg:hidden mb-2">
                <button
                  onClick={() => setShowRightPanel(false)}
                  aria-label="Close conversation details"
                  className="p-1.5 rounded-lg text-gray-400 hover:text-white hover:bg-white/10"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>
            {/* Profile Avatar & Info */}
            <div className="flex flex-col items-center text-center pb-5 border-b border-white/5">
              <div className="relative mb-3">
                <img
                  src={
                    currentCounterpart.avatar ||
                    `https://api.dicebear.com/7.x/avataaars/svg?seed=${currentCounterpart.name}&backgroundColor=1580D8`
                  }
                  alt={currentCounterpart.name}
                  className="w-20 h-20 rounded-full object-cover border-2 border-primary-400"
                />
                <span className="absolute bottom-1 right-1 w-4 h-4 rounded-full bg-emerald-400 border-2 border-[#1B212E]" />
              </div>
              <h2 className="text-base font-bold text-white">{currentCounterpart.name}</h2>
              <p className="text-xs text-primary-300 font-medium mt-0.5">{currentCounterpart.role || 'Verified Artisan'}</p>
              <span className="mt-2 text-[10px] text-emerald-400 bg-emerald-500/10 border border-emerald-500/20 px-2.5 py-0.5 rounded-full">
                ● Active on LocalFix
              </span>
            </div>

            {/* Quick Actions */}
            <div className="py-4 border-b border-white/5 space-y-2">
              <button
                onClick={() => navigate(`/workers/${currentCounterpart.id}`)}
                className="w-full py-2 px-3 rounded-xl bg-white/5 hover:bg-white/10 text-xs font-semibold text-white flex items-center justify-between transition-colors"
              >
                <span>View Full Profile</span>
                <ChevronRight className="w-4 h-4 text-gray-400" />
              </button>
              <button
                onClick={() => navigate(`/book/${currentCounterpart.id}`)}
                className="w-full py-2 px-3 rounded-xl bg-primary-700/30 hover:bg-primary-700/40 border border-primary-500/30 text-xs font-semibold text-primary-300 flex items-center justify-between transition-colors"
              >
                <span>Book Service with Escrow</span>
                <ChevronRight className="w-4 h-4 text-primary-400" />
              </button>
            </div>

            {/* Shared Media / Documents */}
            <div className="py-4 border-b border-white/5">
              <div className="text-xs font-bold text-gray-400 uppercase tracking-wider mb-2">Shared Files & Media</div>
              <div className="space-y-2">
                <div className="flex items-center gap-2.5 p-2 rounded-lg bg-white/5 text-xs text-gray-300">
                  <FileText className="w-4 h-4 text-primary-400" />
                  <span className="truncate">Escrow_Agreement_LX7829.pdf</span>
                </div>
              </div>
            </div>

            {/* Privacy & Safety */}
            <div className="pt-4 text-xs text-gray-500 leading-relaxed">
              All conversations are encrypted and timestamped for dispute evidence. Keep communication on LocalFix to preserve full escrow protection.
            </div>
          </motion.div>
          </>
        )}
      </AnimatePresence>

      {/* Price-Tagged Materials Quote Modal (Separate from Call-Out Fee) */}
      <AnimatePresence>
        {showMaterialsModal && (
          <div className="fixed inset-0 z-[1300] flex items-center justify-center p-3 sm:p-4 bg-black/75 backdrop-blur-sm">
            <motion.div
              initial={{ opacity: 0, scale: 0.95 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, scale: 0.95 }}
              className="w-full max-w-md max-h-[86dvh] flex flex-col rounded-2xl bg-[#161B26] border border-primary-500/35 shadow-2xl overflow-hidden"
            >
              <div className="p-4 border-b border-white/10 flex items-center justify-between">
                <div>
                  <h3 className="text-sm font-black text-white flex items-center gap-1.5">
                    <Tag className="w-4 h-4 text-amber-400" />
                    <span>Send Price-Tagged Materials Quote</span>
                  </h3>
                  <p className="text-[11px] text-gray-400 mt-0.5">
                    Separate from Call-Out Fee · Put a clear price tag on every item
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setShowMaterialsModal(false)}
                  className="p-1.5 rounded-lg text-gray-400 hover:text-white hover:bg-white/10 cursor-pointer"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              <div className="p-4 overflow-y-auto space-y-3 flex-1">
                <div className="space-y-2">
                  {chatMatItems.map((item, idx) => (
                    <div key={idx} className="grid grid-cols-12 gap-1.5 items-center">
                      <input
                        type="text"
                        value={item.name}
                        onChange={(e) => {
                          const next = [...chatMatItems]
                          next[idx] = { ...next[idx], name: e.target.value }
                          setChatMatItems(next)
                        }}
                        placeholder="Item (e.g. Tank Sealant)"
                        className="col-span-6 px-2.5 py-2 rounded-lg text-xs bg-black/35 border border-white/15 text-white placeholder-gray-500 outline-none focus:border-primary-400"
                      />
                      <input
                        type="number"
                        min="1"
                        value={item.qty}
                        onChange={(e) => {
                          const next = [...chatMatItems]
                          next[idx] = { ...next[idx], qty: e.target.value }
                          setChatMatItems(next)
                        }}
                        placeholder="Qty"
                        className="col-span-2 px-2 py-2 rounded-lg text-xs text-center bg-black/35 border border-white/15 text-white outline-none focus:border-primary-400"
                      />
                      <input
                        type="number"
                        min="0"
                        value={item.unit_price}
                        onChange={(e) => {
                          const next = [...chatMatItems]
                          next[idx] = { ...next[idx], unit_price: e.target.value }
                          setChatMatItems(next)
                        }}
                        placeholder="Price"
                        className="col-span-3 px-2.5 py-2 rounded-lg text-xs font-bold bg-black/35 border border-white/15 text-emerald-300 placeholder-gray-500 outline-none focus:border-primary-400"
                      />
                      <button
                        type="button"
                        onClick={() =>
                          setChatMatItems((prev) => (prev.length > 1 ? prev.filter((_, i) => i !== idx) : prev))
                        }
                        className="col-span-1 p-1.5 rounded-lg text-red-400 hover:bg-red-500/20 flex items-center justify-center cursor-pointer"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  ))}
                </div>

                <button
                  type="button"
                  onClick={() => setChatMatItems((prev) => [...prev, { name: '', qty: '1', unit_price: '' }])}
                  className="w-full py-2 rounded-xl border border-dashed border-primary-500/40 text-xs font-bold text-primary-300 hover:bg-primary-500/10 flex items-center justify-center gap-1 cursor-pointer"
                >
                  <Plus className="w-3.5 h-3.5" />
                  <span>Add Another Item</span>
                </button>

                {/* Negotiable by default toggle */}
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={() => setChatMatNegotiable(true)}
                    className={`py-2 px-3 rounded-xl text-xs font-bold border cursor-pointer ${
                      chatMatNegotiable
                        ? 'bg-emerald-500/20 border-emerald-500/50 text-emerald-300'
                        : 'bg-black/30 border-white/10 text-gray-400'
                    }`}
                  >
                    Negotiable (Default)
                  </button>
                  <button
                    type="button"
                    onClick={() => setChatMatNegotiable(false)}
                    className={`py-2 px-3 rounded-xl text-xs font-bold border cursor-pointer ${
                      !chatMatNegotiable
                        ? 'bg-amber-500/20 border-amber-500/50 text-amber-300'
                        : 'bg-black/30 border-white/10 text-gray-400'
                    }`}
                  >
                    Fixed Shop Price
                  </button>
                </div>

                {/* Optional Receipt / Price Tag Photo */}
                <div className="flex items-center justify-between gap-2 pt-1">
                  <label className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl bg-emerald-500/15 hover:bg-emerald-500/25 border border-emerald-500/35 text-xs font-bold text-emerald-300 cursor-pointer">
                    <Camera className="w-3.5 h-3.5" />
                    <span>
                      {isUploadingChatMatProof
                        ? 'Uploading...'
                        : chatMatProofUrl
                        ? 'Change Price Tag Photo'
                        : 'Attach Shop Price Tag / Receipt'}
                    </span>
                    <input
                      type="file"
                      accept="image/*"
                      className="hidden"
                      onChange={async (e) => {
                        const f = e.target.files?.[0]
                        if (!f) return
                        setIsUploadingChatMatProof(true)
                        try {
                          const res = await uploadApi.uploadFile(f)
                          const url = res?.full_url || res?.url || ''
                          if (url) {
                            setChatMatProofUrl(url)
                            toast.success('Price tag photo attached!')
                          }
                        } catch {
                          toast.error('Could not upload photo')
                        } finally {
                          setIsUploadingChatMatProof(false)
                        }
                      }}
                    />
                  </label>
                  {chatMatProofUrl && (
                    <span className="text-[11px] text-emerald-300 font-bold flex items-center gap-1">
                      <Check className="w-3.5 h-3.5" /> Ready
                    </span>
                  )}
                </div>
              </div>

              <div className="p-4 border-t border-white/10 bg-[#111520] flex items-center justify-between gap-3">
                <div className="text-xs text-gray-300">
                  Total:{' '}
                  <strong className="text-sm text-white">
                    ₦
                    {chatMatItems
                      .reduce(
                        (acc, r) =>
                          acc + (Math.max(1, parseInt(r.qty || '1', 10) || 1) * (parseFloat(r.unit_price || '0') || 0)),
                        0
                      )
                      .toLocaleString()}
                  </strong>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    const valid = chatMatItems
                      .filter((r) => r.name.trim())
                      .map((r) => ({
                        name: r.name.trim(),
                        qty: Math.max(1, parseInt(r.qty || '1', 10) || 1),
                        unit_price: Math.max(0, parseFloat(r.unit_price || '0') || 0),
                      }))
                    if (valid.length === 0) {
                      toast.error('Add at least one material item with its price.')
                      return
                    }
                    const total = valid.reduce((acc, r) => acc + r.qty * r.unit_price, 0)
                    const payload = JSON.stringify({
                      items: valid,
                      total,
                      negotiable: chatMatNegotiable,
                      proofUrl: chatMatProofUrl,
                      currency: '₦',
                    })
                    handleSendMessage(`[MATERIALS_QUOTE]${payload}`)
                    setShowMaterialsModal(false)
                    setChatMatItems([{ name: '', qty: '1', unit_price: '' }])
                    setChatMatProofUrl('')
                    setChatMatNegotiable(true)
                  }}
                  className="on-brand px-5 py-2.5 rounded-xl text-xs font-bold text-white cursor-pointer hover:brightness-110"
                  style={{ background: '#1580D8', color: '#FFFFFF' }}
                >
                  Send Quote in Chat
                </button>
              </div>
            </motion.div>
          </div>
        )}
      </AnimatePresence>
    </div>
  )
}
