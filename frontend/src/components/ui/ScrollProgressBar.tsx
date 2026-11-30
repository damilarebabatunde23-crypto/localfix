/**
 * ScrollProgressBar — thin brand-colored progress bar pinned to the top of the
 * viewport that smoothly tracks page scroll position.
 * Respects `prefers-reduced-motion`.
 */
import { motion, useScroll, useSpring, useReducedMotion } from 'framer-motion'

export default function ScrollProgressBar() {
  const prefersReduced = useReducedMotion()
  const { scrollYProgress } = useScroll()
  const scaleX = useSpring(scrollYProgress, {
    stiffness: 180,
    damping: 30,
    restDelta: 0.001,
  })

  if (prefersReduced) return null

  return (
    <motion.div
      aria-hidden="true"
      className="fixed top-0 left-0 right-0 h-[3px] z-[60] origin-left pointer-events-none"
      style={{
        scaleX,
        backgroundColor: '#5B13EC',
      }}
    />
  )
}
