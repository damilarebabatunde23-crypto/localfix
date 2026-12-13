import type { User } from '@/types'

/**
 * Convert the backend (snake_case) user payload into the camelCase `User`
 * shape the whole site uses. Used for email sign-up, Google sign-in and the
 * profile re-sync that runs every time the app opens, so saved data always
 * comes back from the database instead of depending on the browser cache.
 */
export function mapApiUser(api: any): User {
  const lat = typeof api?.latitude === 'number' ? api.latitude : undefined
  const lng = typeof api?.longitude === 'number' ? api.longitude : undefined
  return {
    id: String(api?.id ?? ''),
    email: api?.email ?? '',
    phone: api?.phone ?? undefined,
    firstName: api?.first_name ?? api?.firstName ?? '',
    lastName: api?.last_name ?? api?.lastName ?? '',
    role: api?.role ?? 'customer',
    avatar: api?.avatar || api?.avatar_url || undefined,
    isVerified: !!(api?.is_verified ?? api?.isVerified),
    isEmailVerified: true,
    location: lat !== undefined && lng !== undefined ? { lat, lng } : undefined,
    locationName: api?.location_name ?? api?.locationName ?? undefined,
    tier: api?.tier ?? undefined,
    bio: api?.bio ?? undefined,
    languages: Array.isArray(api?.languages) ? api.languages : undefined,
    worker_profile_id: api?.worker_profile_id ?? undefined,
    profession: api?.profession || undefined,
    ...(api?.callout_rate !== undefined && api?.callout_rate !== null
      ? { calloutRate: Number(api.callout_rate) }
      : {}),
    ...(api?.price_negotiable !== undefined
      ? { priceNegotiable: Boolean(api.price_negotiable) }
      : {}),
    country: api?.country || undefined,
    idType: api?.id_type || undefined,
    idNumber: api?.id_number || undefined,
    idDocumentUrl: api?.id_document_url || undefined,
    selfieUrl: api?.selfie_url || undefined,
    verificationStatus: api?.verification_status || (api?.is_verified ? 'verified' : 'unverified'),
    verificationReviewDeadline: api?.verification_review_deadline || undefined,
    verificationAiScore: typeof api?.verification_ai_score === 'number' ? api.verification_ai_score : undefined,
    verificationAiNotes: api?.verification_ai_notes || undefined,
    isPostingBlocked: !!api?.is_posting_blocked,
    postingBlockDaysLeft: typeof api?.posting_block_days_left === 'number' ? api.posting_block_days_left : 0,
    postingBlockReason: api?.posting_block_reason || undefined,
    postingBlockedUntil: api?.posting_blocked_until || undefined,
    createdAt: api?.created_at ?? api?.createdAt ?? '',
    updatedAt: api?.updated_at ?? api?.updatedAt ?? '',
  }
}
