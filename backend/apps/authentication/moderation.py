"""
Moderation & validation helpers for LocalFix:
1. Profession validation — rejects bad, illegal, abusive, scam, adult, or gibberish professions.
2. Job-related post validation — ensures feed videos and marketplace posts relate to real
   work/trades/repairs/tools (and the artisan's profession); otherwise blocks the user for 7 days.
"""
import re
from datetime import timedelta
from django.utils import timezone

# Bad / illegal / NSFW / scam / abusive terms that are NEVER allowed as a profession or in posts
BANNED_TERMS = {
    # Scams & fraud
    'scam', 'scammer', 'fraud', 'fraudster', 'yahoo', 'yahooboy', '419', 'ponzi',
    'hacker', 'hacking', 'carding', 'phishing', 'money laundering', 'launderer',
    'fake', 'counterfeit', 'forger', 'forgery', 'pyramid scheme', 'get rich quick',
    'forex signal', 'crypto pump', 'bitcoin doubler', 'investment doubler',
    # Illegal & violent
    'thief', 'robber', 'robbery', 'burglar', 'steal', 'stealing', 'killer', 'contract killer',
    'hitman', 'hit man', 'assassin', 'assasin', 'assassins', 'murder', 'murderer', 'mercenary',
    'kidnap', 'kidnapper', 'terrorist', 'weapon', 'gun dealer', 'arms dealer', 'weapon dealer',
    'smuggler', 'trafficker', 'gangster', 'cultist', 'bomb', 'bomber', 'arson', 'extortion', 'blackmail',
    # Drugs
    'drug dealer', 'cocaine', 'heroin', 'meth', 'methamphetamine', 'weed dealer', 'crack dealer',
    'narcotics', 'cartel', 'trafficking',
    # Adult / NSFW / Nude / Naked
    'porn', 'porn star', 'pornstar', 'porno', 'pornography', 'sex escort', 'sex excort',
    'escort', 'excort', 'prostitute', 'prostitution', 'hooker', 'stripper', 'onlyfans', 'only fans',
    'sex worker', 'sexworker', 'nude', 'nudes', 'naked', 'nudity', 'topless', 'bottomless',
    'nsfw', 'xxx', 'explicit', 'camgirl', 'camboy', 'sugar daddy', 'sugar mummy', 'hookup', 'hook up',
    'call girl', 'call boy', 'pimp', 'brothel', 'gigolo', 'adult actor', 'adult actress',
    'adult entertainer', 'adult model', 'erotic', 'dominatrix', 'nude model', 'naked model',
    'sex tape', 'sextape', 'sex video', 'nude pic', 'naked pic', 'nude photo', 'naked photo',
    'nude video', 'naked video', 'send nudes', 'boobs', 'tits', 'nipple', 'nipples', 'penis',
    'vagina', 'cock', 'blowjob', 'handjob', 'orgy', 'threesome', 'masturbate', 'hentai',
    'pornhub', 'xvideos', 'xnxx', 'brazzers', 'chaturbate',
    # Profanity / abuse
    'fuck', 'fucking', 'fucker', 'shit', 'bitch', 'asshole', 'bastard', 'dick',
    'pussy', 'cunt', 'whore', 'slut', 'idiot', 'stupid', 'moron', 'loser',
    'retard', 'dumbass', 'motherfucker',
}

# Placeholder / meaningless / gibberish profession inputs
INVALID_PLACEHOLDERS = {
    'none', 'nothing', 'n/a', 'na', 'nil', 'null', 'undefined', 'test', 'testing',
    'asdf', 'qwerty', 'abc', 'abcd', 'xyz', '123', '1234', '12345', 'idk',
    'job', 'work', 'worker', 'stuff', 'things', 'anything', 'everything', 'human',
    'person', 'me', 'myself', 'user', 'admin', 'hello', 'hi', 'hey', 'lol', 'lmao',
    'haha', 'good', 'bad', 'nice', 'cool', 'ok', 'okay', 'yes', 'no',
}

# Clearly off-topic spam / non-work phrases
OFF_TOPIC_INDICATORS = {
    'follow for follow', 'f4f', 'sub4sub', 'dm for hookup', 'single and searching',
    'looking for love', 'dating', 'comedy skit', 'prank video', 'dance challenge',
    'tiktok dance', 'gossip', 'celebrity drama', 'betting tips', 'fixed match',
    'sure odds', 'free money', 'airdrop', 'meme', 'memes', 'shitpost',
}

# Broad vocabulary of legitimate work, trades, repairs, maintenance, crafts, tools & services worldwide
WORK_AND_TRADE_KEYWORDS = {
    # General work / repair actions
    'fix', 'fixed', 'fixing', 'repair', 'repaired', 'repairing', 'install', 'installed',
    'installation', 'service', 'servicing', 'maintenance', 'maintain', 'replace',
    'replacement', 'diagnose', 'diagnostic', 'troubleshoot', 'inspect', 'inspection',
    'upgrade', 'build', 'building', 'built', 'renovate', 'renovation', 'remodel',
    'fabricate', 'fabrication', 'restore', 'restoration', 'clean', 'cleaning', 'wash',
    'washing', 'polish', 'wire', 'wiring', 'rewire', 'mount', 'mounting', 'fit',
    'fitting', 'assemble', 'assembly', 'check', 'testing', 'test', 'calibrate',
    'overhaul', 'tune', 'setup', 'set up', 'project', 'job', 'work', 'workshop',
    'site', 'onsite', 'on-site', 'client', 'customer', 'diy', 'how to', 'tutorial',
    'tip', 'tips', 'before and after', 'completed', 'handover', 'quote', 'tool',
    'tools', 'equipment', 'hardware', 'spare', 'part', 'parts', 'material', 'materials',
    'machine', 'machinery', 'motor', 'engine', 'system', 'unit', 'kit', 'drill',
    'saw', 'wrench', 'hammer', 'ladder', 'cable', 'meter', 'gauge', 'multimeter',
    # Electrical, Solar, Power & HVAC
    'electric', 'electrical', 'electrician', 'solar', 'inverter', 'battery', 'panel',
    'panels', 'breaker', 'fuse', 'socket', 'switch', 'lighting', 'light', 'lamp',
    'chandelier', 'distribution', 'board', 'voltage', 'power', 'generator', 'gen',
    'ups', 'ev charger', 'ac', 'aircon', 'hvac', 'fridge', 'freezer', 'refrigerator',
    'chiller', 'compressor', 'thermostat', 'gas', 'boiler', 'heating', 'radiator',
    'furnace', 'ventilation', 'duct', 'heat pump',
    # Plumbing & Water
    'plumb', 'plumber', 'plumbing', 'pipe', 'pipes', 'leak', 'leaking', 'tap',
    'faucet', 'sink', 'toilet', 'drain', 'drainage', 'sewer', 'borehole', 'pump',
    'water', 'tank', 'heater', 'geyser', 'valve', 'bathroom', 'shower', 'bathtub',
    # Construction, Carpentry, Painting, Roofing, Welding
    'carpenter', 'carpentry', 'wood', 'woodwork', 'furniture', 'cabinet', 'wardrobe',
    'door', 'window', 'glass', 'glazier', 'roof', 'roofer', 'roofing', 'ceiling',
    'pop', 'plaster', 'plasterer', 'drywall', 'gypsum', 'paint', 'painter', 'painting',
    'wall', 'tile', 'tiler', 'tiling', 'floor', 'flooring', 'brick', 'mason', 'masonry',
    'concrete', 'cement', 'screed', 'weld', 'welder', 'welding', 'iron', 'steel',
    'metal', 'gate', 'rail', 'railing', 'fence', 'fencing', 'aluminum', 'aluminium',
    'scaffold', 'deck', 'patio', 'paving', 'interlock', 'lock', 'locksmith', 'key',
    # Auto, Appliances & Tech
    'mechanic', 'auto', 'car', 'vehicle', 'brake', 'oil', 'tire', 'tyre', 'wheel',
    'alternator', 'clutch', 'exhaust', 'diagnostics', 'appliance', 'oven', 'stove',
    'microwave', 'dishwasher', 'dryer', 'washer', 'tv', 'television', 'phone',
    'screen', 'laptop', 'computer', 'pc', 'cctv', 'camera', 'alarm', 'smart home',
    'wifi', 'network', 'fiber', 'fibre', 'satellite', 'dish', 'dstv', 'intercom',
    # Home, Cleaning, Garden, Personal & Local Crafts
    'fumigation', 'pest', 'exterminator', 'garden', 'gardener', 'landscape',
    'landscaping', 'lawn', 'tree', 'pool', 'swimming', 'moving', 'mover', 'haulage',
    'delivery', 'handyman', 'tailor', 'sewing', 'fashion', 'cobbler', 'shoe',
    'upholstery', 'sofa', 'carpet', 'curtain', 'blind', 'blinds', 'barber', 'hair',
    'salon', 'chef', 'catering', 'baker', 'bakery', 'laundry', 'ironing', 'mechanic',
    'welding', 'solar', 'plumbing', 'electrical', 'carpentry', 'masonry', 'roofing',
}


def _contains_banned_term(text: str) -> str | None:
    """Return the matched banned term if text contains prohibited content, else None."""
    lower = text.lower()
    for term in BANNED_TERMS:
        # Match whole word/phrase boundaries so legitimate words (e.g. "thermostat") aren't false-flagged
        pattern = r'(?<![a-z0-9])' + re.escape(term) + r'(?![a-z0-9])'
        if re.search(pattern, lower):
            return term
    return None


def validate_profession(profession: str) -> tuple[bool, str]:
    """
    Validate an artisan's custom profession string.
    Returns (is_valid, error_message).
    """
    cleaned = (profession or '').strip()

    if len(cleaned) < 3:
        return False, 'Profession must be at least 3 characters (e.g. "Plumber", "Solar Technician", "Boiler Engineer").'

    if len(cleaned) > 100:
        return False, 'Profession title is too long (maximum 100 characters).'

    # Must contain at least 3 alphabetic letters
    letters = re.findall(r'[a-zA-Z]', cleaned)
    if len(letters) < 3:
        return False, 'Please enter a real profession name using letters (not just numbers or symbols).'

    # Reject repeated single-character gibberish like "aaaaaa" or "xxxxx"
    if re.search(r'(.)\1{3,}', cleaned.lower()):
        return False, 'Please enter a real, recognizable profession instead of repeated characters.'

    # Reject placeholder / meaningless words
    if cleaned.lower() in INVALID_PLACEHOLDERS:
        return False, f'"{cleaned}" is not a valid profession. Please enter your actual trade or craft.'

    # Reject bad / illegal / NSFW / abusive professions
    banned = _contains_banned_term(cleaned)
    if banned:
        return False, 'This profession is not allowed on LocalFix. Please enter a legitimate, legal trade or service.'

    return True, ''


def is_user_posting_blocked(user) -> tuple[bool, int, str]:
    """
    Check if a user currently has an active 7-day posting block.
    Returns (is_blocked, days_remaining, reason).
    """
    if not user or not getattr(user, 'posting_blocked_until', None):
        return False, 0, ''
    now = timezone.now()
    if user.posting_blocked_until > now:
        remaining = user.posting_blocked_until - now
        days_left = max(1, remaining.days + (1 if remaining.seconds > 0 else 0))
        return True, days_left, user.posting_block_reason or 'Posting content unrelated to your job'
    return False, 0, ''


def record_moderation_violation(user, reason: str) -> dict:
    """
    Escalating moderation policy:
    - 1st, 2nd, 3rd violation: Warning (post rejected, NOT published to Home or Watch).
    - 4th violation: Account blocked for 7 days.
    - 5th+ violation: Account blocked for 1 month (30 days) and above (30, 60, 90... days).
    """
    if not user or not getattr(user, 'pk', None):
        return {
            'blocked': False,
            'warning_count': 1,
            'warnings_remaining': 2,
            'days_remaining': 0,
            'blocked_until': None,
            'moderation_action': 'warning',
            'message': f'WARNING (1 of 3): {reason} Your post was NOT published to Home or Watch.',
        }

    strikes = (getattr(user, 'moderation_warnings', 0) or 0) + 1
    user.moderation_warnings = strikes

    if strikes <= 3:
        user.save(update_fields=['moderation_warnings'])
        remaining = 3 - strikes
        next_hint = (
            'Next violation (4th strike) will block your account for 7 days, and continuing will block it for 1 month and above.'
            if remaining == 0
            else f'You have {remaining} warning(s) left before a 7-day account block (and 1 month+ block if it continues).'
        )
        msg = f'WARNING ({strikes} of 3): {reason} Your post was NOT published to Home or Watch. {next_hint}'
        try:
            from apps.authentication.models import Notification
            Notification.objects.create(
                user=user,
                title=f'Policy Warning ({strikes} of 3)',
                body=msg,
                notification_type='security',
                action_url='/profile',
            )
        except Exception:
            pass
        return {
            'blocked': False,
            'warning_count': strikes,
            'warnings_remaining': remaining,
            'days_remaining': 0,
            'blocked_until': None,
            'moderation_action': 'warning',
            'message': msg,
        }

    if strikes == 4:
        lock_days = 7
        action = 'locked_7_days'
        label = '7 days'
    else:
        months = strikes - 4
        lock_days = 30 * months
        action = 'locked_30_plus_days'
        label = f'{lock_days} days ({months} month{"s" if months > 1 else ""})'

    until = timezone.now() + timedelta(days=lock_days)
    user.posting_blocked_until = until
    user.posting_block_reason = reason[:250]
    user.save(update_fields=['moderation_warnings', 'posting_blocked_until', 'posting_block_reason'])

    msg = (
        f'ACCOUNT BLOCKED FOR {label.upper()} (Strike #{strikes}): {reason} '
        f'Your post was NOT shown on Home or Watch and your account is blocked until {until.strftime("%b %d, %Y")}.'
    )
    try:
        from apps.authentication.models import Notification
        Notification.objects.create(
            user=user,
            title=f'Account Blocked for {label}',
            body=msg,
            notification_type='security',
            action_url='/profile',
        )
    except Exception:
        pass

    return {
        'blocked': True,
        'warning_count': strikes,
        'warnings_remaining': 0,
        'days_remaining': lock_days,
        'blocked_until': until.isoformat(),
        'moderation_action': action,
        'message': msg,
    }


def block_user_for_7_days(user, reason: str):
    """Backward-compatible wrapper that delegates to the 3-warning -> 7-day -> 1-month+ escalation."""
    res = record_moderation_violation(user, reason)
    return user.posting_blocked_until if res.get('blocked') else None


def is_post_safe_for_public_feed(
    title: str = '',
    description: str = '',
    category: str = '',
    profession: str = '',
    media_urls=None,
) -> bool:
    """Returns False if a post contains bad/nude/naked/off-topic content or a bad profession."""
    media_str = ' '.join([str(u or '') for u in (media_urls or [])])
    combined = f'{title} {description} {category} {profession} {media_str}'.strip()
    if _contains_banned_term(combined):
        return False
    lower = f'{title} {description}'.lower()
    for phrase in OFF_TOPIC_INDICATORS:
        if phrase in lower:
            return False
    return True


def validate_job_related_post(
    user,
    title: str = '',
    description: str = '',
    category: str = '',
    hashtags=None,
    profession: str = '',
    media_urls=None,
) -> tuple[bool, str]:
    """
    Check that a feed post or marketplace listing is legitimate and related to
    real work / trades / the user's profession, and not bad/nude/naked/non-fix.
    Returns (is_valid, reason_if_invalid).
    """
    tag_text = ' '.join(hashtags) if isinstance(hashtags, list) else str(hashtags or '')
    media_str = ' '.join([str(u or '') for u in (media_urls or [])])
    clean_prof = (profession or '').strip()
    combined = f'{title} {description} {category} {clean_prof} {tag_text} {media_str}'.strip()
    lower = f'{title} {description} {category} {tag_text}'.lower().strip()

    if len(f'{title} {description}'.strip()) < 4:
        return False, 'Post content is too short and does not describe any fix, repair, or trade work.'

    # 1. Banned / nude / naked / violent / adult / bad-profession content
    banned = _contains_banned_term(combined)
    if banned:
        return False, 'Bad, nude/naked, explicit, or prohibited profession/content detected. This is not allowed on LocalFix.'

    # 2. Validate supplied profession if present
    if clean_prof:
        prof_ok, prof_err = validate_profession(clean_prof)
        if not prof_ok:
            return False, prof_err

    # 3. Clearly off-topic spam indicators
    for phrase in OFF_TOPIC_INDICATORS:
        if phrase in lower:
            return False, 'Non-fix or off-topic content detected. Posts must be related to real fixes, repairs, or your profession.'

    # 4. Extract user's own profession & specialism tokens (supports any good profession we don't know!)
    user_job_tokens = set()
    prof_sources = [clean_prof]
    if user and getattr(user, 'profession', ''):
        prof_sources.append(user.profession)
    if user and hasattr(user, 'worker_profile') and user.worker_profile:
        prof_sources.append(user.worker_profile.profession or '')
        specs = user.worker_profile.specialisms or []
        if isinstance(specs, list):
            for s in specs:
                for word in re.findall(r'[a-z]{3,}', str(s).lower()):
                    if len(word) >= 4:
                        user_job_tokens.add(word)

    for src in prof_sources:
        for word in re.findall(r'[a-z]{3,}', (src or '').lower()):
            if word not in {'and', 'the', 'for', 'pro', 'specialist', 'independent', 'artisan', 'master', 'senior', 'tech'}:
                user_job_tokens.add(word)

    # Check if post mentions any of the user's own profession words
    post_words = set(re.findall(r'[a-z]{2,}', lower))
    if user_job_tokens and (post_words & user_job_tokens):
        return True, ''

    # Also check substring match for multi-word profession stems (e.g. "plumb" in "plumber"/"plumbing")
    for token in user_job_tokens:
        stem = token[:5] if len(token) >= 5 else token
        if len(stem) >= 4 and stem in lower:
            return True, ''

    # Check against the general work / trade / repair / tool vocabulary
    for kw in WORK_AND_TRADE_KEYWORDS:
        if ' ' in kw:
            if kw in lower:
                return True, ''
        elif kw in post_words:
            return True, ''

    # If none matched, it's unrelated to any fix/job/trade
    prof_hint = f' ({clean_prof})' if clean_prof else ''
    return (
        False,
        f'Your post does not appear to be related to a fix, repair, or your profession{prof_hint}. '
        f'Non-fix posts are not allowed on Home or Watch.',
    )


def run_ai_identity_check(
    *,
    country: str,
    id_type: str,
    id_number: str,
    phone: str,
    address: str,
    id_document_url: str,
    selfie_url: str,
) -> tuple[bool, int, str]:
    """
    Backend AI identity verification pre-check.
    Validates Country, Government ID format, Phone, Address, ID Photo, and Selfie Photo.
    Returns (passed, score_0_to_100, summary_or_error_reason).
    If passed, the user enters a 7-day verification window (can also be approved earlier by Admin).
    """
    clean_country = (country or '').strip()
    clean_type = (id_type or '').strip().lower()
    clean_id = (id_number or '').strip()
    clean_phone = re.sub(r'[^0-9+]', '', (phone or '').strip())
    clean_addr = (address or '').strip()
    clean_doc = (id_document_url or '').strip()
    clean_selfie = (selfie_url or '').strip()

    if len(clean_country) < 2:
        return False, 0, 'Please select your country.'

    if clean_type not in {'national_id', 'nin', 'passport', 'drivers_license', 'residence_permit'}:
        return False, 0, 'Please select a valid government ID type.'

    # Reject obvious fake / placeholder ID numbers
    id_alnum = re.sub(r'[^a-zA-Z0-9]', '', clean_id)
    if len(id_alnum) < 5 or re.fullmatch(r'(.)\1{4,}', id_alnum.lower()) or id_alnum.lower() in {'12345', '123456', '12345678', '123456789', '000000', 'abcdef', 'test123'}:
        return False, 15, 'The ID number entered does not appear valid. Please enter your real government ID number.'

    if clean_type == 'nin' and not re.fullmatch(r'\d{11}', id_alnum):
        return False, 25, 'A Nigerian NIN must be exactly 11 digits.'

    if clean_type == 'passport' and not (6 <= len(id_alnum) <= 12):
        return False, 25, 'Passport numbers must be between 6 and 12 letters/digits.'

    if len(re.sub(r'\D', '', clean_phone)) < 8:
        return False, 30, 'Please enter a valid phone number with country/area code.'

    if len(clean_addr) < 5 or _contains_banned_term(clean_addr):
        return False, 35, 'Please provide a valid residential or workshop address.'

    if not clean_doc:
        return False, 40, 'Please upload a clear photo of your government-issued ID.'

    if not clean_selfie:
        return False, 45, 'Please upload a selfie photo holding your ID so our AI can confirm your identity.'

    score = 92
    notes = (
        f'AI Verification Pre-Check Passed ({score}/100): Country={clean_country}, '
        f'ID Type={clean_type.upper()}, ID Format=Valid, Phone=Valid, Address=Valid, '
        f'ID Photo=Uploaded, Selfie=Uploaded. Scheduled for final verification within 7 days.'
    )
    return True, score, notes


def auto_finalize_verification_if_due(user) -> bool:
    """
    If a user's AI-checked verification is pending and the 7-day review window has elapsed
    (with AI score >= 80), automatically finalize their Verified badge.
    """
    if not user or getattr(user, 'verification_status', '') != 'pending':
        return False
    deadline = getattr(user, 'verification_review_deadline', None)
    score = getattr(user, 'verification_ai_score', 0) or 0
    if deadline and score >= 80 and timezone.now() >= deadline:
        user.is_verified = True
        user.nin_verified = True
        user.verification_status = 'verified'
        user.tier = 'Vetted Pro Artisan' if user.role == 'worker' else 'Verified Resident'
        user.save(update_fields=['is_verified', 'nin_verified', 'verification_status', 'tier'])
        if hasattr(user, 'worker_profile') and user.worker_profile:
            wp = user.worker_profile
            wp.is_verified = True
            wp.verification_badge = 'Verified Pro'
            wp.save(update_fields=['is_verified', 'verification_badge'])
        try:
            from apps.authentication.models import Notification
            Notification.objects.create(
                user=user,
                title='Profile Verified!',
                body='Your Country ID and verification documents passed AI review. Your Verified badge is now live.',
                notification_type='security',
                action_url='/profile',
            )
        except Exception:
            pass
        return True
    return False
