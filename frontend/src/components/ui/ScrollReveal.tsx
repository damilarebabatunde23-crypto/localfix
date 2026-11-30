/**
 * ScrollReveal — reusable scroll-triggered animation wrapper.
 *
 * Uses Framer Motion `whileInView` so elements animate once when they enter the
 * viewport. Respects `prefers-reduced-motion` via `useReducedMotion()` — when
 * the OS preference is on, elements appear instantly with no motion.
 *
 * Usage:
 *   <ScrollReveal>          → default "fade-up"
 *   <ScrollReveal variant="slide-left" delay={0.1}>
 *   <ScrollReveal stagger>  → staggers children using `staggerChildren`
 */
import { ReactNode } from 'react'
import { motion, useReducedMotion, type Variants } from 'framer-motion'

/* ── Variant presets ── */
const PRESETS: Record<string, Variants> = {
  'fade-up': {
    hidden: { opacity: 0, y: 32 },
    visible: { opacity: 1, y: 0 },
  },
  'fade-in': {
    hidden: { opacity: 0 },
    visible: { opacity: 1 },
  },
  'scale-up': {
    hidden: { opacity: 0, scale: 0.92 },
    visible: { opacity: 1, scale: 1 },
  },
  'slide-left': {
    hidden: { opacity: 0, x: 48 },
    visible: { opacity: 1, x: 0 },
  },
  'slide-right': {
    hidden: { opacity: 0, x: -48 },
    visible: { opacity: 1, x: 0 },
  },
}

export type RevealVariant = keyof typeof PRESETS

interface ScrollRevealProps {
  children: ReactNode
  /** Animation preset name. Default: "fade-up" */
  variant?: RevealVariant
  /** Extra delay in seconds before the element animates. */
  delay?: number
  /** Duration in seconds. Default: 0.5 */
  duration?: number
  /** Enable staggered children mode. Each direct child animates 0.08s apart. */
  stagger?: boolean
  /** Override stagger interval in seconds. Default: 0.08 */
  staggerInterval?: number
  /** Extra className applied to the wrapper `motion.div`. */
  className?: string
  /** Render as a different HTML element via `motion[as]`. Default: "div" */
  as?: 'div' | 'section' | 'article' | 'aside' | 'header' | 'footer'
}

export default function ScrollReveal({
  children,
  variant = 'fade-up',
  delay = 0,
  duration = 0.5,
  stagger = false,
  staggerInterval = 0.08,
  className = '',
  as = 'div',
}: ScrollRevealProps) {
  const prefersReduced = useReducedMotion()

  // When reduced motion is preferred, render children immediately without motion wrapper
  if (prefersReduced) {
    const Tag = as
    return <Tag className={className}>{children}</Tag>
  }

  const preset = PRESETS[variant] || PRESETS['fade-up']
  const MotionTag = motion[as] as typeof motion.div

  /* Container variant drives stagger when `stagger` is true */
  const containerVariants: Variants = stagger
    ? {
        hidden: {},
        visible: {
          transition: {
            staggerChildren: staggerInterval,
            delayChildren: delay,
          },
        },
      }
    : preset

  if (stagger) {
    return (
      <MotionTag
        variants={containerVariants}
        initial="hidden"
        whileInView="visible"
        viewport={{ once: true, margin: '-60px' }}
        className={className}
      >
        {children}
      </MotionTag>
    )
  }

  return (
    <MotionTag
      variants={containerVariants}
      initial="hidden"
      whileInView="visible"
      viewport={{ once: true, margin: '-60px' }}
      transition={{ duration, delay, ease: [0.25, 0.1, 0.25, 1] }}
      className={className}
    >
      {children}
    </MotionTag>
  )
}

/**
 * ScrollRevealItem — use as a direct child of `<ScrollReveal stagger>`.
 * Inherits parent's stagger timing and uses the given variant preset.
 */
interface ScrollRevealItemProps {
  children: ReactNode
  variant?: RevealVariant
  duration?: number
  className?: string
}

export function ScrollRevealItem({
  children,
  variant = 'fade-up',
  duration = 0.5,
  className = '',
}: ScrollRevealItemProps) {
  const prefersReduced = useReducedMotion()
  if (prefersReduced) return <div className={className}>{children}</div>

  const preset = PRESETS[variant] || PRESETS['fade-up']

  return (
    <motion.div
      variants={preset}
      transition={{ duration, ease: [0.25, 0.1, 0.25, 1] }}
      className={className}
    >
      {children}
    </motion.div>
  )
}
