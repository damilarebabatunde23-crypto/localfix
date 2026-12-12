/**
 * Resolves the exact destination route for any LocalFix notification so
 * clicking a notification always takes the user directly to where it came from.
 */
export function resolveNotificationTarget(notif: any): string {
  const direct = (notif?.action_url || notif?.actionUrl || '').trim()
  if (direct && direct !== '/profile?tab=notifications') {
    return direct
  }

  const type = String(notif?.notification_type || notif?.type || '').toLowerCase()
  const title = String(notif?.title || '').toLowerCase()
  const body = String(notif?.body || '').toLowerCase()
  const text = `${title} ${body}`

  if (text.includes('message') || text.includes('chat') || text.includes('call')) {
    return '/messages'
  }
  if (text.includes('dispute') || text.includes('mediat') || text.includes('arbitrat')) {
    return '/disputes'
  }
  if (text.includes('en route') || text.includes('arrived') || text.includes('tracking') || text.includes('radar')) {
    return '/tracking'
  }
  if (type === 'escrow' || text.includes('escrow') || text.includes('vault') || text.includes('payout') || text.includes('payment')) {
    return '/profile?tab=wallet'
  }
  if (text.includes('marketplace') || text.includes('listing') || text.includes('hardware') || text.includes('tool')) {
    return '/marketplace'
  }
  if (text.includes('video') || text.includes('feed') || text.includes('comment') || text.includes('liked')) {
    return '/feed'
  }
  if (text.includes('hire') || text.includes('nearby') || text.includes('gps')) {
    return '/map'
  }
  if (type === 'job' || text.includes('booking') || text.includes('job') || text.includes('work order')) {
    return '/profile?tab=services'
  }
  if (type === 'security' || text.includes('blocked') || text.includes('verified') || text.includes('profile')) {
    return '/profile'
  }
  if (text.includes('live') || text.includes('gift')) {
    return '/live'
  }

  return '/'
}

/**
 * Registers the LocalFix Service Worker so WhatsApp-style OS notifications work
 * even when the tab is minimized or in the background.
 */
export async function registerNotificationServiceWorker(): Promise<void> {
  if (typeof window === 'undefined' || !('serviceWorker' in navigator)) return
  try {
    await navigator.serviceWorker.register('/sw.js')
  } catch {
    // Ignore registration errors in unsupported contexts
  }
}

export async function requestBrowserNotificationPermission(): Promise<NotificationPermission | 'unsupported'> {
  if (typeof window === 'undefined' || !('Notification' in window)) return 'unsupported'
  if (Notification.permission === 'granted') return 'granted'
  if (Notification.permission === 'denied') return 'denied'
  try {
    return await Notification.requestPermission()
  } catch {
    return 'denied'
  }
}

export async function showSystemNotification(title: string, body: string, url = '/'): Promise<void> {
  if (typeof window === 'undefined' || !('Notification' in window)) return
  if (Notification.permission !== 'granted') return
  try {
    if ('serviceWorker' in navigator) {
      const reg = await navigator.serviceWorker.ready
      await reg.showNotification(title, {
        body,
        icon: '/logo-icon.png',
        badge: '/logo-icon.png',
        data: { url },
      })
      return
    }
    const n = new Notification(title, { body, icon: '/logo-icon.png' })
    n.onclick = () => {
      window.focus()
      window.location.href = url
    }
  } catch {
    // Fallback ignored
  }
}
