import { useEffect } from 'react'
import { X } from 'lucide-react'

interface ImageLightboxProps {
  src: string | null
  alt?: string
  title?: string
  subtitle?: string
  onClose: () => void
}

export default function ImageLightbox({
  src,
  alt = 'Full profile photo',
  title,
  subtitle,
  onClose,
}: ImageLightboxProps) {
  useEffect(() => {
    if (!src) return
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose()
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [src, onClose])

  if (!src) return null

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={title || alt}
      onClick={onClose}
      className="fixed inset-0 z-[100] bg-black/90 backdrop-blur-sm flex flex-col items-center justify-center p-4"
    >
      <button
        type="button"
        onClick={onClose}
        aria-label="Close full image"
        className="fixed top-4 right-4 w-10 h-10 rounded-full bg-white/15 hover:bg-white/25 text-white flex items-center justify-center transition-colors cursor-pointer z-[101]"
      >
        <X className="w-5 h-5" />
      </button>

      <div
        onClick={(e) => e.stopPropagation()}
        className="flex flex-col items-center max-w-[94vw] max-h-[90dvh] gap-3"
      >
        <img
          src={src}
          alt={alt}
          className="max-w-[92vw] max-h-[80dvh] w-auto h-auto object-contain rounded-2xl shadow-2xl bg-black"
        />
        {(title || subtitle) && (
          <div className="text-center px-4">
            {title && <div className="text-white font-bold text-sm sm:text-base">{title}</div>}
            {subtitle && <div className="text-slate-300 text-xs mt-0.5">{subtitle}</div>}
          </div>
        )}
      </div>
    </div>
  )
}
