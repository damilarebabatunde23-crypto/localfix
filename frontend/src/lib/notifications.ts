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

  return '/'
}
