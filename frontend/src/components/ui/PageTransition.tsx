/**
 * PageTransition — wraps page-level route content with a subtle enter animation.
 *
 * Uses Framer Motion `AnimatePresence` + `motion.div` to animate page content
 * on mount. Respects `prefers-reduced-motion`.
 *
 * Usage: Wrap each page's root JSX:
 *   <PageTransition>
 *     <div> ...page content... </div>
 *   </PageTransition>
 */
import { ReactNode } from 'react'
import { motion, useReducedMotion } from 'framer-motion'

interface PageTransitionProps {
  children: ReactNode
  className?: string
}

export default function PageTransition({ children, className = '' }: PageTransitionProps) {
  const prefersReduced = useReducedMotion()

  if (prefersReduced) {
    return <div className={className}>{children}</div>
  }

  return (
    <motion.div
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: [0.25, 0.1, 0.25, 1] }}
      className={className}
    >
      {children}
    </motion.div>
  )
}
