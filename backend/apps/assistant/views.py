import ast
import base64
import operator
import re
import os
import json
import urllib.request
from datetime import timedelta
from django.utils import timezone
from django.db.models import Q
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import permissions, status
from django.shortcuts import get_object_or_404
from .models import AssistantSession, AssistantMessage
from apps.services.models import WorkerProfile, ServiceCategory

_SAFE_OPS = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod,
    ast.Pow: operator.pow,
    ast.USub: operator.neg,
    ast.UAdd: operator.pos,
}


def _safe_eval_math(expr: str):
    """Safely evaluate basic arithmetic expressions like '25000 * 3 + 500'."""
    def _eval(node):
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return node.value
        if isinstance(node, ast.BinOp) and type(node.op) in _SAFE_OPS:
            left = _eval(node.left)
            right = _eval(node.right)
            if isinstance(node.op, ast.Pow) and abs(right) > 100:
                raise ValueError('Exponent too large')
            return _SAFE_OPS[type(node.op)](left, right)
        if isinstance(node, ast.UnaryOp) and type(node.op) in _SAFE_OPS:
            return _SAFE_OPS[type(node.op)](_eval(node.operand))
        raise ValueError('Unsupported expression')

    tree = ast.parse(expr, mode='eval')
    return _eval(tree.body)

# Currency exchange multipliers relative to USD base
CURRENCY_RATES = {
    'USD': {'symbol': '$', 'rate': 1.0, 'fmt': '${:,.0f}'},
    'EUR': {'symbol': '€', 'rate': 0.92, 'fmt': '€{:,.0f}'},
    'GBP': {'symbol': '£', 'rate': 0.79, 'fmt': '£{:,.0f}'},
    'NGN': {'symbol': '₦', 'rate': 1450.0, 'fmt': '₦{:,.0f}'},
    'CAD': {'symbol': '$', 'rate': 1.38, 'fmt': 'CAD ${:,.0f}'},
    'AUD': {'symbol': '$', 'rate': 1.54, 'fmt': 'AUD ${:,.0f}'},
    'KES': {'symbol': 'KSh', 'rate': 130.0, 'fmt': '{:,.0f} KES'},
}

def format_price_range(usd_min, usd_max, curr_code='USD'):
    curr = CURRENCY_RATES.get(curr_code.upper(), CURRENCY_RATES['USD'])
    c_min = usd_min * curr['rate']
    c_max = usd_max * curr['rate']
    return f"{curr['fmt'].format(c_min)} – {curr['fmt'].format(c_max)} {curr_code.upper()}"


class AssistantChatView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        user_message = (request.data.get('message') or request.data.get('question') or '').strip()
        session_id = request.data.get('session_id')
        currency_code = (request.data.get('currency') or 'USD').upper()
        location_name = (request.data.get('location') or request.data.get('city') or 'Worldwide (Global Dispatch)').strip()
        photo_url = (request.data.get('photo_url') or '').strip() or None
        image_base64 = (request.data.get('image_base64') or '').strip() or None
        image_mime_type = (request.data.get('image_mime_type') or 'image/jpeg').strip()
        client_date = (request.data.get('client_date') or '').strip()
        client_time = (request.data.get('client_time') or '').strip()
        client_timezone = (request.data.get('client_timezone') or '').strip()

        # Also support multipart file uploads (e.g. request.FILES['image'])
        if not image_base64 and 'image' in request.FILES:
            try:
                img_file = request.FILES['image']
                raw_bytes = img_file.read()
                if raw_bytes and len(raw_bytes) <= 10 * 1024 * 1024:
                    image_base64 = base64.b64encode(raw_bytes).decode('ascii')
                    image_mime_type = getattr(img_file, 'content_type', None) or 'image/jpeg'
            except Exception:
                pass

        if not user_message and not photo_url and not image_base64:
            return Response({'error': 'Message content cannot be empty.'}, status=status.HTTP_400_BAD_REQUEST)

        # Get or create session
        session = None
        if session_id:
            try:
                session = AssistantSession.objects.filter(id=session_id).first()
            except Exception:
                session = None

        if not session:
            session = AssistantSession.objects.create(
                user=request.user if request.user.is_authenticated else None,
                title=(user_message or 'Photo Diagnosis')[:50]
            )

        # Record User Message
        AssistantMessage.objects.create(
            session=session,
            role='user',
            content=f"{user_message} [Attached Photo]" if (photo_url or image_base64) else user_message
        )

        # Run Expert Triage Analysis (with Gemini Vision API integration if key present, else specialized expert engine)
        analysis = self.analyze_request(
            user_message,
            currency_code,
            location_name,
            photo_url,
            image_base64=image_base64,
            image_mime_type=image_mime_type,
            client_date=client_date,
            client_time=client_time,
            client_timezone=client_timezone,
        )

        # Record Assistant Message
        bot_msg = AssistantMessage.objects.create(
            session=session,
            role='assistant',
            content=analysis['reply'],
            metadata=analysis
        )

        return Response({
            'success': True,
            'session_id': str(session.id),
            'reply': analysis['reply'],
            'answer': analysis['reply'],
            'category': analysis.get('category'),
            'recommended_workers': analysis.get('recommended_workers', []),
            'diagnostic_checks': analysis.get('diagnostic_checks', []),
            'estimated_cost_range': analysis.get('estimated_cost_range'),
            'suggested_questions': analysis.get('suggested_questions', []),
            'action_links': analysis.get('action_links', []),
        }, status=status.HTTP_200_OK)

    def analyze_request(
        self,
        text,
        currency='USD',
        location='Worldwide',
        photo_url=None,
        image_base64=None,
        image_mime_type='image/jpeg',
        client_date='',
        client_time='',
        client_timezone='',
    ):
        lower = (text or '').lower().strip()
        has_image = bool(photo_url or image_base64)
        now_dt = timezone.localtime(timezone.now())
        resolved_date = client_date or now_dt.strftime('%A, %B %d, %Y')
        resolved_time = client_time or now_dt.strftime('%I:%M %p')
        resolved_tz = client_timezone or str(timezone.get_current_timezone())

        # ── 0a. Real-Time Date, Time, Day, Month & Year Queries (ONLY when no photo attached) ──
        date_time_triggers = [
            "today's date", "todays date", "today date", "date today",
            "what is the date", "what's the date", "whats the date", "current date",
            "what day is it", "what day is today", "which day is today", "day of the week",
            "what time is it", "what's the time", "whats the time", "current time", "time now",
            "what year is it", "current year", "what month is it", "current month",
            "tomorrow's date", "tomorrows date", "yesterday's date", "yesterdays date",
        ]
        if not has_image and (
            any(t in lower for t in date_time_triggers)
            or re.search(r'\b(date|time)\b.*\b(today|now|current)\b|\b(today|now|current)\b.*\b(date|time)\b', lower)
        ):
            tomorrow_str = (now_dt + timedelta(days=1)).strftime('%A, %B %d, %Y')
            yesterday_str = (now_dt - timedelta(days=1)).strftime('%A, %B %d, %Y')
            extra_line = ''
            if 'tomorrow' in lower:
                extra_line = f"\n• **Tomorrow:** {tomorrow_str}"
            elif 'yesterday' in lower:
                extra_line = f"\n• **Yesterday:** {yesterday_str}"

            return {
                'reply': (
                    f"📅 **Current Date & Time**\n\n"
                    f"• **Today's Date:** {resolved_date}\n"
                    f"• **Current Time:** {resolved_time} ({resolved_tz})"
                    f"{extra_line}\n\n"
                    f"Need to schedule a repair or book an artisan in **{location}** today?"
                ),
                'category': 'general',
                'recommended_workers': [],
                'suggested_questions': [
                    'Show me available artisans right now',
                    'How does ID verification work on LocalFix?',
                    'Help me diagnose an electrical or plumbing issue',
                ],
                'action_links': [
                    {'label': '🛠️ Browse Artisans', 'url': '/services'},
                    {'label': '🗺️ Open Explore Map', 'url': '/map'},
                ],
            }

        # ── 0b. Safe Arithmetic / Quick Calculations ──
        math_candidate = re.sub(r'^(what is|whats|what\'s|calculate|compute|solve|eval)\s+', '', lower)
        math_candidate = math_candidate.rstrip('?.! ').replace('×', '*').replace('÷', '/')
        math_candidate = re.sub(r'(?<=\d)\s*x\s*(?=\d)', '*', math_candidate)
        if math_candidate and re.fullmatch(r'[\d\s\+\-\*\/\(\)\.%]+', math_candidate) and re.search(r'[\+\-\*\/%]', math_candidate):
            try:
                result = _safe_eval_math(math_candidate)
                formatted_res = f"{result:,.4f}".rstrip('0').rstrip('.') if isinstance(result, float) else f"{result:,}"
                return {
                    'reply': f"🧮 **Calculation Result**\n\n`{math_candidate}` = **{formatted_res}**",
                    'category': 'general',
                    'recommended_workers': [],
                    'suggested_questions': [
                        'Estimate the cost of an AC or electrical repair',
                        'Show me available artisans nearby',
                    ],
                }
            except Exception:
                pass

        # Try Google Gemini AI (supports BOTH text & real multimodal photo vision!)
        gemini_api_key = os.environ.get('GEMINI_API_KEY') or os.environ.get('GOOGLE_API_KEY')
        if gemini_api_key:
            try:
                gemini_reply = self.call_gemini(
                    text,
                    currency,
                    location,
                    photo_url,
                    gemini_api_key,
                    image_base64=image_base64,
                    image_mime_type=image_mime_type,
                    resolved_date=resolved_date,
                    resolved_time=resolved_time,
                    resolved_tz=resolved_tz,
                )
                if gemini_reply:
                    return gemini_reply
            except Exception as exc:
                print(f"Gemini API fallback triggered: {exc}")

        # ── 0c. Greetings, Identity & Polite Small Talk ──
        if re.fullmatch(r'(hi|hello|hey|yo|hola|good morning|good afternoon|good evening|howdy|greetings|sup|what\'s up|whats up)[!.\s]*', lower):
            return {
                'reply': (
                    f"👋 Hello! Today is **{resolved_date}** ({resolved_time}).\n\n"
                    f"I'm your **LocalFix AI Assistant** — I can answer quick questions, calculate repair budgets in **{currency}**, "
                    f"find registered artisans near **{location}**, or diagnose electrical, plumbing, AC, generator, and home issues.\n\n"
                    f"What can I help you with right now?"
                ),
                'category': 'general',
                'recommended_workers': [],
                'suggested_questions': [
                    'Show me available artisans right now',
                    'How does ID verification work?',
                    'My AC is blowing warm air — what could be wrong?',
                ],
                'action_links': [
                    {'label': '🛠️ Browse Artisans', 'url': '/services'},
                    {'label': '🗺️ View Live Map', 'url': '/map'},
                ],
            }

        if any(w in lower for w in ['thank you', 'thanks', 'appreciate it', 'thx']):
            return {
                'reply': "You're very welcome! 😊 Let me know anytime you need a repair diagnosis, a cost estimate, or help finding a trusted artisan on LocalFix.",
                'category': 'general',
                'recommended_workers': [],
            }

        if any(w in lower for w in ['who are you', 'what is your name', 'what can you do', 'how do you work']):
            return {
                'reply': (
                    f"🤖 I'm the **LocalFix AI Assistant**!\n\n"
                    f"Here is what I can help you with right now:\n"
                    f"• **Everyday Info & Math:** Current date/time ({resolved_date}), quick budget calculations, and platform help.\n"
                    f"• **Find Registered Artisans:** Search real artisans registered on LocalFix by profession or location.\n"
                    f"• **Technical Triage:** Diagnose faults for AC/HVAC, electrical/inverters, plumbing, generators, carpentry, and appliances with cost estimates in **{currency}**.\n"
                    f"• **Safety & Escrow Guidance:** Explain ID verification, Escrow protection, and live GPS tracking."
                ),
                'category': 'general',
                'recommended_workers': [],
                'action_links': [
                    {'label': '🛠️ Browse Artisans', 'url': '/services'},
                    {'label': '🗺️ Explore Map', 'url': '/map'},
                ],
            }

        # ── 0d. Verification, ID Upload & Registration Questions ──
        if any(w in lower for w in ['verify', 'verification', 'country id', 'national id', 'nin', 'selfie', '7 day', 'seven day', 'register as']):
            return {
                'reply': (
                    f"🛡️ **LocalFix Identity Verification (7-Day AI Review)**\n\n"
                    f"Every Client and Artisan must complete identity verification before receiving a **Verified** badge:\n"
                    f"1. Open your **Profile** page and click **Verify Identity**.\n"
                    f"2. Enter your **Country**, **ID Type** (National ID / NIN, Passport, Driver's License, etc.), and **ID Number**.\n"
                    f"3. Upload a clear **photo of your ID card** and a **clear selfie photo**.\n"
                    f"4. Our backend AI checks your submitted details and photos. Once all required details are valid, your account is verified within **7 days**."
                ),
                'category': 'verification',
                'recommended_workers': [],
                'action_links': [
                    {'label': '🛡️ Go to Profile Verification', 'url': '/profile'},
                ],
            }

        # ── 0e. Live Artisan Directory & Search Queries ──
        if any(w in lower for w in ['artisan', 'worker', 'technician', 'find a ', 'find me ', 'available pro', 'how many pro', 'show me ']):
            from apps.services.views import ensure_missing_worker_profiles
            ensure_missing_worker_profiles()
            all_workers_qs = WorkerProfile.objects.select_related('user').all()
            total_count = all_workers_qs.count()

            # Check if the user mentioned a specific profession keyword
            stop_words = {
                'find', 'show', 'me', 'a', 'an', 'the', 'any', 'available', 'artisan', 'artisans',
                'worker', 'workers', 'technician', 'technicians', 'nearby', 'near', 'how', 'many',
                'are', 'there', 'right', 'now', 'please', 'can', 'you', 'get', 'list', 'all', 'pro', 'pros',
            }
            tokens = [t for t in re.findall(r'[a-zA-Z]+', lower) if t not in stop_words and len(t) > 2]
            matched_qs = all_workers_qs
            if tokens:
                q_filter = Q()
                for tok in tokens[:4]:
                    q_filter |= Q(profession__icontains=tok) | Q(service_area__icontains=tok) | Q(user__first_name__icontains=tok)
                narrowed = all_workers_qs.filter(q_filter)
                if narrowed.exists():
                    matched_qs = narrowed

            featured = matched_qs[:4]
            worker_data = self._serialize_workers(featured, currency)

            if total_count == 0:
                reply = (
                    f"There are currently **0 registered artisans** in the database yet. "
                    f"Once an artisan registers on LocalFix, they will appear immediately on the **Services** page and **Explore Map**."
                )
            else:
                prof_list = ", ".join(sorted({w.profession for w in featured if w.profession}))
                reply = (
                    f"🛠️ **Live LocalFix Artisans**\n\n"
                    f"There are currently **{total_count}** registered artisan(s) on LocalFix"
                    f"{f' (including: **{prof_list}**)' if prof_list else ''}.\n\n"
                    f"You can view their profiles below, message them directly, or locate them on the **Explore Map**."
                )

            return {
                'reply': reply,
                'category': 'directory',
                'recommended_workers': worker_data,
                'action_links': [
                    {'label': '🛠️ Browse All Artisans', 'url': '/services'},
                    {'label': '🗺️ View Artisans on Map', 'url': '/map'},
                ],
            }

        # ── 1. Live Worker Tracking, Uber-Style Dispatch & Movement ──
        if any(w in lower for w in ['track', 'uber', 'indrive', 'movement', 'location of worker', 'eta', 'where is', 'dispatch', 'follow']):
            return {
                'reply': (
                    f"🛰️ **Live Worker Movement & Turn-by-Turn GPS Tracking**\n\n"
                    f"LocalFix features an **interactive real-time dispatch tracker** modeled after Uber and InDrive:\n\n"
                    f"• **Real Road Network Navigation:** Workers navigate actual streets, turns, and highways via real OSRM road geometry (no straight imaginary flight lines).\n"
                    f"• **Live Telemetry & Heading:** You can watch the technician's vehicle icon rotate to match their real driving bearing with real-time speed (`km/h`) and ETA countdown.\n"
                    f"• **3 Real-World Map Views:** Switch anytime between **🗺️ Real Streets** (with street names), **🌙 Cyber Night Radar**, and **🛰️ High-Resolution Satellite Photography**.\n"
                    f"• **Direct In-App Calling:** Initiate encrypted live voice calls, video inspections, or WhatsApp chat straight from the map canvas.\n"
                    f"• **Worker GPS Broadcast:** Technicians can stream their phone's live hardware satellite GPS fix directly to your screen.\n\n"
                    f"You can view and test active worker dispatches right now in the dedicated tracker dashboard."
                ),
                'category': 'tracking',
                'diagnostic_checks': [
                    'Ensure location permissions are allowed in your browser for hyper-accurate doorstep GPS coordinates.',
                    'Use the "Auto-Follow" button on the tracker to keep the camera locked to the technician\'s vehicle.'
                ],
                'estimated_cost_range': 'Free Included Feature with Any Booking',
                'suggested_questions': [
                    'Can I call the technician directly while they are on their way?',
                    'How does the worker broadcast their phone GPS?',
                    'Can I switch between night radar and satellite photo views?'
                ],
                'action_links': [
                    {'label': '🛰️ Open Live Worker Dispatch Tracker', 'url': '/tracking'},
                    {'label': '🗺️ Explore Active Neighborhood Artisans', 'url': '/map'}
                ]
            }

        # ── 2. Escrow Protection Vault vs Direct In-Person Settlement ──
        if any(w in lower for w in ['escrow', 'payment', 'refund', 'fee', 'cancellation', 'arbitrat', 'dispute', 'trust', 'settlement', 'cash', 'bank transfer', 'receive money']):
            return {
                'reply': (
                    f"🛡️ **LocalFix Payment Architecture & Escrow Protection**\n\n"
                    f"LocalFix supports **two safe settlement models** tailored to your preference in **{currency}**:\n\n"
                    f"1. **Platform Escrow Protection Vault (Recommended):**\n"
                    f"   • Your funds remain locked securely in the escrow vault while the technician performs the work.\n"
                    f"   • Funds are **only released** to the artisan once you inspect the completed work and approve with your digital signoff OTP.\n"
                    f"   • Payout fee: **2.5% platform fee** on successful completion. If an artisan cancels or no-shows, **99.0% is immediately refunded** to your account (1% admin reserve).\n\n"
                    f"2. **Direct In-Person Settlement (Zero Platform Holding):**\n"
                    f"   • Agree on the callout rate upfront and settle directly with the technician on-site via **Cash, Direct Bank Transfer, or P2P Apps (Zelle, Venmo, Revolut, Moniepoint, M-Pesa)** after personal inspection.\n\n"
                    f"3. **Dynamic On-Site Price Variation Orders:**\n"
                    f"   • If unexpected replacement parts are discovered on-site, the artisan can submit a digital price adjustment request with photo proof of receipts before proceeding."
                ),
                'category': 'escrow',
                'diagnostic_checks': [
                    'Never release funds or share your completion OTP until work is tested in your presence.',
                    'All platform escrow deposits qualify for the 48-Hour Technical Restitution Guarantee.'
                ],
                'estimated_cost_range': '2.5% on completion / 1.0% on cancellation',
                'suggested_questions': [
                    'What happens if the technician asks for extra money for spare parts?',
                    'Can I pay in cash or direct bank transfer on-site?',
                    'How does the 3-Way Neutral Mediation Room resolve disputes?'
                ],
                'action_links': [
                    {'label': '🔒 View Platform Escrow Vault', 'url': '/escrow/fund'},
                    {'label': '⚖️ Open Live Mediation Room', 'url': '/mediation'}
                ]
            }

        # ── 3. AC, HVAC & Refrigeration ──
        if any(w in lower for w in ['ac', 'air condition', 'chiller', 'freon', 'rattling', 'cooling', 'split unit', 'hvac', 'heat pump', 'fridge', 'refrigerator', 'compressor']):
            workers = WorkerProfile.objects.filter(category__slug__in=['ac-fridge', 'hvac']).select_related('user')[:2]
            worker_data = self._serialize_workers(workers, currency, 'ac-fridge')
            cost_str = format_price_range(65, 190, currency)
            callout_str = format_price_range(25, 45, currency)

            reply = (
                f"❄️ **Diagnostic Triage: AC, Cooling & Refrigeration**\n\n"
                f"**Suspected Mechanical & Electrical Causes:**\n"
                f"1. **Blower Impeller or Fan Motor Bearing:** Rhythmic rattling or vibration indicates loose fan blade clips, debris obstruction, or worn sleeve bearings.\n"
                f"2. **Refrigerant Pressure Drop (Gas Leak):** Hissing accompanied by lukewarm air discharge points to micro-fissures in copper flare joints (R410A / R32 / R134a loss).\n"
                f"3. **Dual Run Capacitor Degradation:** Humming or buzzing from the outdoor condensing unit without compressor engagement usually signals a blown capacitor (35–50µF).\n\n"
                f"**Estimated Service Range ({currency}):**\n"
                f"• Inspection & Diagnostic Callout: **{callout_str}**\n"
                f"• Leak Search, Nitrogen Hold & Gas Top-Up: **{cost_str}**"
            )

            return {
                'reply': reply,
                'category': 'ac-fridge',
                'recommended_workers': worker_data,
                'diagnostic_checks': [
                    'Switch off power at the isolator switch if you detect burning electrical smell.',
                    'Inspect the indoor mesh air filters — clogged filters reduce airflow by up to 60%.',
                    'Check whether ice is freezing over the indoor cooling coils.'
                ],
                'estimated_cost_range': cost_str,
                'suggested_questions': [
                    'Will you verify running amp draw with a true-RMS clamp meter?',
                    'Do you pressure test with nitrogen before recharging refrigerant?',
                    'Does your workmanship carry a 30-day LocalFix guarantee?'
                ],
                'action_links': [
                    {'label': '❄️ Browse Vetted AC & HVAC Technicians', 'url': '/services'},
                    {'label': '🗺️ View Technicians on Real Street Map', 'url': '/map'}
                ]
            }

        # ── 4. Electrical, Solar, Inverters & Battery Storage ──
        if any(w in lower for w in ['inverter', 'solar', 'tripping', 'f04', 'relay', 'battery', 'wiring', 'electrician', 'overload', 'breaker', 'panel', 'short circuit', 'ev charger', 'light switch']):
            workers = WorkerProfile.objects.filter(category__slug='electrician').select_related('user')[:2]
            worker_data = self._serialize_workers(workers, currency, 'electrician')
            cost_str = format_price_range(75, 240, currency)
            callout_str = format_price_range(30, 50, currency)

            reply = (
                f"⚡ **Diagnostic Triage: Solar, Inverter & Electrical Load**\n\n"
                f"**Root Causes Under Review:**\n"
                f"1. **Inductive Motor Inrush:** Heavy inductive equipment (pumps, compressors, motors) draws 3x to 5x their continuous rated wattage upon startup, triggering overload or F04 faults on pure sine wave inverters.\n"
                f"2. **Neutral-Earth Ground Fault:** Faulty neutral isolation between grid and inverter lines causes instantaneous Residual Current Device (RCD) tripping.\n"
                f"3. **DC Battery Bank Sag:** High internal cell resistance or BMS communication dropouts cause sudden voltage collapse under surge.\n\n"
                f"**Estimated Service Range ({currency}):**\n"
                f"• Diagnostic & Megger Insulation Test: **{callout_str}**\n"
                f"• Soft Starter / Contactor Installation & Load Balancing: **{cost_str}**"
            )

            return {
                'reply': reply,
                'category': 'electrician',
                'recommended_workers': worker_data,
                'diagnostic_checks': [
                    'Test whether the breaker trips on resistive loads (lighting, TV) or only inductive motors.',
                    'Check for hot breaker terminals inside the main distribution board.',
                    'Inspect battery cable lugs for oxidation, heat discoloration, or loose torque.'
                ],
                'estimated_cost_range': cost_str,
                'suggested_questions': [
                    'Do you carry a calibrated true-RMS multimeter and insulation resistance tester?',
                    'Can you balance the phases across our main changeover switch?',
                    'Are replacement parts billed through the official LocalFix variation order?'
                ],
                'action_links': [
                    {'label': '⚡ Hire Certified Master Electrician', 'url': '/services'},
                    {'label': '🛰️ Live Worker Dispatch Tracker', 'url': '/tracking'}
                ]
            }

        # ── 5. Plumbing, Water Pumps, Boreholes & Drainage ──
        if any(w in lower for w in ['plumber', 'pipe', 'leak', 'borehole', 'pump', 'water', 'tap', 'drain', 'sewage', 'faucet', 'toilet', 'flush', 'water heater', 'boiler']):
            workers = WorkerProfile.objects.filter(category__slug='plumber').select_related('user')[:2]
            worker_data = self._serialize_workers(workers, currency, 'plumber')
            cost_str = format_price_range(50, 180, currency)
            callout_str = format_price_range(25, 40, currency)

            reply = (
                f"🔧 **Diagnostic Triage: Plumbing, Pressure & Borehole**\n\n"
                f"**Probable Technical Causes:**\n"
                f"1. **Failed Check Valve (Non-Return):** Water columns drain backward down the riser pipe, causing pumps to lose prime or cycle continuously.\n"
                f"2. **PPR / PEX Joint Expansion Fatigue:** Thermal cycling across high-pressure water lines creates micro-leaks at elbows and soldered unions.\n"
                f"3. **Pump Control Box Capacitor Failure:** A humming pressure switch without water delivery indicates a shorted motor starter capacitor.\n\n"
                f"**Estimated Service Range ({currency}):**\n"
                f"• Hydrostatic Pressure Diagnostic: **{callout_str}**\n"
                f"• PPR Hot-Melt Pipe Repair & Valve Replacement: **{cost_str}**"
            )

            return {
                'reply': reply,
                'category': 'plumber',
                'recommended_workers': worker_data,
                'diagnostic_checks': [
                    'Isolate the water main or borehole breaker to prevent localized flooding.',
                    'Observe whether water pressure drop is localized to one faucet or property-wide.',
                    'Inspect ceilings and baseboards near concealed pipe risers for moisture dampness.'
                ],
                'estimated_cost_range': cost_str,
                'suggested_questions': [
                    'Do you perform hydrostatic leak tests with digital pressure gauges?',
                    'Do you use PPR hot-melt fusion or standard PVC solvent cements?'
                ],
                'action_links': [
                    {'label': '🔧 Book Licensed Master Plumber', 'url': '/services'},
                    {'label': '🗺️ Locate Closest Plumber on Map', 'url': '/map'}
                ]
            }

        # ── 6. Generators, Power Plants & Engines ──
        if any(w in lower for w in ['generator', 'diesel', 'petrol', 'mikano', 'caterpillar', 'avr', 'alternator', 'stator', 'carburetor', 'spark plug', 'gen']):
            workers = WorkerProfile.objects.filter(category__slug__in=['generator', 'electrician']).select_related('user')[:2]
            worker_data = self._serialize_workers(workers, currency, 'generator')
            cost_str = format_price_range(60, 210, currency)
            callout_str = format_price_range(30, 50, currency)

            reply = (
                f"⚙️ **Diagnostic Triage: Generators & Engine Mechanics**\n\n"
                f"**Identified Mechanical Issues:**\n"
                f"1. **Automatic Voltage Regulator (AVR) Burnout:** Fluctuating or zero AC voltage under normal engine RPM indicates blown diodes or AVR excitation failure.\n"
                f"2. **Carburetor Jet Clogging or Air Ingress:** Surging or hunting engine RPM is caused by contaminated gasoline deposits blocking the pilot jet.\n"
                f"3. **Stator / Rotor Winding Thermal Breakdown:** Burning varnish smell with sudden breaker trips indicates shorted copper windings requiring rewinding.\n\n"
                f"**Estimated Service Range ({currency}):**\n"
                f"• Engine Compression & Electrical Diagnosis: **{callout_str}**\n"
                f"• AVR Replacement, Carburetor Sonic Clean & Servicing: **{cost_str}**"
            )

            return {
                'reply': reply,
                'category': 'generator',
                'recommended_workers': worker_data,
                'diagnostic_checks': [
                    'Check engine oil level and viscosity before cranking.',
                    'Inspect the exhaust for heavy black (rich fuel) or blue (oil burning) smoke.',
                    'Disconnect sensitive electronics before testing unregulated generator voltage.'
                ],
                'estimated_cost_range': cost_str,
                'suggested_questions': [
                    'Do you carry replacement AVR modules for our generator KVA rating?',
                    'Will you test the generator on a 75% load bank after servicing?'
                ],
                'action_links': [
                    {'label': '⚙️ Hire Generator & Engine Tech', 'url': '/services'}
                ]
            }

        # ── 7. Carpentry, Furniture, Doors, Roofing ──
        if any(w in lower for w in ['carpenter', 'wood', 'door', 'cabinet', 'roof', 'furniture', 'hinge', 'deck', 'closet', 'partition', 'shelf']):
            workers = WorkerProfile.objects.filter(category__slug='carpenter').select_related('user')[:2]
            worker_data = self._serialize_workers(workers, currency, 'carpenter')
            cost_str = format_price_range(40, 160, currency)
            callout_str = format_price_range(20, 35, currency)

            reply = (
                f"🪵 **Diagnostic Triage: Carpentry, Joinery & Roofing**\n\n"
                f"**Diagnostic Evaluation:**\n"
                f"1. **Frame Settling & Swelling:** Sticking doors or binding jambs occur due to seasonal humidity expansion or structural foundation settling.\n"
                f"2. **Concealed Hinge Fatigue:** Sagging cabinet doors or loose soft-close European hinges require dowel reinforcement or mortise re-routing.\n"
                f"3. **Roof Truss & Flashing Seepage:** Wood rot along rafters stems from compromised valley flashings or missing drip edge seals.\n\n"
                f"**Estimated Service Range ({currency}):**\n"
                f"• On-Site Architectural Assessment: **{callout_str}**\n"
                f"• Precision Door Planing, Joint Re-anchoring & Joinery: **{cost_str}**"
            )

            return {
                'reply': reply,
                'category': 'carpenter',
                'recommended_workers': worker_data,
                'diagnostic_checks': [
                    'Examine if door sticking occurs at the top jamb or the latch side threshold.',
                    'Check wood framing for signs of termite dust or water discoloration.'
                ],
                'estimated_cost_range': cost_str,
                'suggested_questions': [
                    'Do you work with moisture-resistant hardwoods or marine plywood?',
                    'Do you supply hardware hinges and heavy-duty concealed tracks?'
                ],
                'action_links': [
                    {'label': '🪵 Hire Master Craftsman & Carpenter', 'url': '/services'}
                ]
            }

        # ── 8. Auto, Mechanics, Phones/Electronics, Appliances, Painting/Masonry & Welding ──
        if any(w in lower for w in ['car', 'engine', 'brake', 'tyre', 'tire', 'mechanic', 'battery', 'alternator', 'gearbox', 'clutch', 'oil leak', 'vehicle', 'bike', 'motorcycle']):
            cost_str = format_price_range(45, 220, currency)
            callout_str = format_price_range(20, 40, currency)
            return {
                'reply': (
                    f"🚗 **Diagnostic Triage: Auto & Vehicle Repair**\n\n"
                    f"**Common Causes & Fix Steps:**\n"
                    f"1. **Starting / Battery / Alternator Issues:** Test battery resting voltage (should be ~12.6V) and charging voltage (~13.8–14.4V with engine running). Clean corroded terminal clamps.\n"
                    f"2. **Overheating / Coolant Leak:** Inspect radiator hoses, thermostat housing, and cooling fan relay. Never open a hot radiator cap.\n"
                    f"3. **Brakes / Suspension Noise:** Grinding or squealing signals worn brake pads, glazed rotors, or dry ball joints.\n\n"
                    f"**Estimated Service Range ({currency}):**\n"
                    f"• Mobile Mechanic Diagnostic Callout: **{callout_str}**\n"
                    f"• Parts & Repair Labor: **{cost_str}**"
                ),
                'category': 'mechanic',
                'recommended_workers': [],
                'diagnostic_checks': [
                    'Check engine oil dipstick and coolant reservoir level before driving.',
                    'Note any dashboard warning lights (Check Engine, Battery, Oil Pressure).',
                ],
                'estimated_cost_range': cost_str,
                'action_links': [{'label': '🚗 Browse Verified Mechanics', 'url': '/services'}],
            }

        if any(w in lower for w in ['phone', 'screen', 'iphone', 'android', 'laptop', 'computer', 'tv', 'television', 'speaker', 'charger', 'motherboard', 'electronics']):
            cost_str = format_price_range(25, 160, currency)
            return {
                'reply': (
                    f"📱 **Diagnostic Triage: Phone, Laptop & Electronics Repair**\n\n"
                    f"**Recommended Checks & Fix:**\n"
                    f"1. **No Power / Not Charging:** Test with a known-good cable/adapter and inspect the charging port for lint or bent pins.\n"
                    f"2. **Cracked Display / Flickering:** Requires an OEM or Grade-A LCD/OLED assembly replacement and flex-cable reseating.\n"
                    f"3. **Water / Liquid Damage:** Power off immediately, do NOT plug in, and have a technician perform an ultrasonic isopropyl board clean.\n\n"
                    f"**Estimated Service Range ({currency}):** **{cost_str}**"
                ),
                'category': 'electronics',
                'recommended_workers': [],
                'estimated_cost_range': cost_str,
                'action_links': [{'label': '📱 Find Electronics Technicians', 'url': '/services'}],
            }

        if any(w in lower for w in ['paint', 'wall', 'crack', 'tile', 'tiles', 'cement', 'plaster', 'ceiling', 'pop', 'mason', 'brick', 'damp', 'mold', 'mould']):
            cost_str = format_price_range(40, 200, currency)
            return {
                'reply': (
                    f"🧱 **Diagnostic Triage: Wall, Painting, Tiling & Masonry**\n\n"
                    f"**How to Fix Properly:**\n"
                    f"1. **Dampness / Peeling Paint:** Fix the underlying moisture source first (roof flashing or concealed pipe leak), scrape loose paint, apply an anti-damp primer, then repaint.\n"
                    f"2. **Wall Cracks:** Hairline plaster cracks can be opened slightly into a V-groove, filled with flexible acrylic filler/putty, sanded smooth, and primed.\n"
                    f"3. **Loose / Hollow Tiles:** Lift loose tiles carefully, clear old adhesive, re-bed with polymer-modified tile adhesive, and re-grout.\n\n"
                    f"**Estimated Service Range ({currency}):** **{cost_str}**"
                ),
                'category': 'masonry',
                'recommended_workers': [],
                'estimated_cost_range': cost_str,
                'action_links': [{'label': '🧱 Browse Painters & Masons', 'url': '/services'}],
            }

        if any(w in lower for w in ['washing machine', 'washer', 'dryer', 'microwave', 'oven', 'stove', 'gas cooker', 'blender', 'iron', 'appliance']):
            cost_str = format_price_range(30, 140, currency)
            return {
                'reply': (
                    f"🔌 **Diagnostic Triage: Home Appliance Repair**\n\n"
                    f"**Key Checks Before Disassembly:**\n"
                    f"1. **Power & Thermal Fuse:** Confirm the wall outlet has power; a dead microwave/oven often has a blown internal thermal fuse or door interlock switch.\n"
                    f"2. **Washing Machine Not Draining/Spinning:** Clean the lower front coin-trap drain filter and check the drain pump impeller or drive belt.\n"
                    f"3. **Gas Cooker Weak Flame:** Clean burner jets with a fine pin and inspect the regulator hose for leaks with soapy water.\n\n"
                    f"**Estimated Service Range ({currency}):** **{cost_str}**"
                ),
                'category': 'appliance',
                'recommended_workers': [],
                'estimated_cost_range': cost_str,
                'action_links': [{'label': '🔧 Book Appliance Technician', 'url': '/services'}],
            }

        # ── 9. Photo Attached Without Cloud Vision Key — Structured Visual Fix Guidance ──
        if has_image:
            cost_str = format_price_range(25, 160, currency)
            user_q_note = f'\n\n**Your Question:** "{text}"' if text else ''
            return {
                'reply': (
                    f"📷 **Photo Received for Fix Inspection**{user_q_note}\n\n"
                    f"I received your fix photo! Here is your immediate step-by-step repair guide:\n"
                    f"1. **Safety First:** If the photo shows electrical wiring, a breaker, or an appliance, switch off the main power before touching anything. If it's a water/gas pipe, shut off the main valve.\n"
                    f"2. **Identify the Exact Part:** Check for visible cracks, burn marks, loose joints, rust, or error codes near the damaged area.\n"
                    f"3. **Materials & Tools Needed:** Most quick fixes require basic tools (wrench, screwdriver, sealant/tape, or replacement part). Tell me what item is in the photo (e.g., pipe, AC, inverter, wall, car part, phone) and I will give you the exact step-by-step fix and parts list!\n"
                    f"4. **Hire a Verified Pro:** You can also send this exact photo directly in chat to a verified LocalFix artisan near **{location}** for an exact quote.\n\n"
                    f"**Typical Repair Range ({currency}):** **{cost_str}**"
                ),
                'category': 'photo_diagnosis',
                'recommended_workers': [],
                'diagnostic_checks': [
                    'Tell me the item name or brand shown in the photo for exact part numbers.',
                    'Share any error code, leak, or noise coming from the part.',
                    'You can also book a verified LocalFix artisan nearby and share this photo in chat.',
                ],
                'estimated_cost_range': cost_str,
                'action_links': [
                    {'label': '🛠️ Browse Verified Artisans', 'url': '/services'},
                    {'label': '🗺️ View Artisans on Map', 'url': '/map'},
                ],
            }

        # ── 10. Direct Helpful General Answer (Never just echo today's date!) ──
        cost_str = format_price_range(30, 150, currency)
        reply = (
            f"🛠️ **LocalFix AI Answer**\n\n"
            f"Regarding your question: *\"{text}\"*\n\n"
            f"Here is how I can help you solve this right away:\n"
            f"• **If this is a repair or fix:** Tell me the exact item/equipment (e.g., AC, inverter, pipe/pump, generator, car, phone, wall, door, appliance) or **attach a photo**, and I'll give you root causes, step-by-step fix instructions, required materials, and estimated costs in **{currency}**.\n"
            f"• **If you need an artisan in {location}:** Ask *\"Show me available artisans\"* or tap Browse Artisans below to view verified pros and negotiate only the callout fee (+ materials if needed).\n"
            f"• **If you need quick calculations or platform help:** You can type math expressions (like `25000 * 3`), ask about Escrow (1% fee on completion, 0% fee on cancellation), or ask about ID verification."
        )

        return {
            'reply': reply,
            'category': 'general',
            'recommended_workers': [],
            'diagnostic_checks': [
                'Attach a clear photo of the broken part, leak, or error code for visual inspection.',
                'Include the brand/model or symptom (noise, leak, no power) for an exact step-by-step fix.',
            ],
            'estimated_cost_range': cost_str,
            'suggested_questions': [
                'Show me available artisans right now',
                'Estimate cost to fix a leaking pipe or borehole pump',
                'How does LocalFix Escrow (1% fee / 0% on cancel) work?',
            ],
            'action_links': [
                {'label': '🛠️ Browse Verified Artisans', 'url': '/services'},
                {'label': '🗺️ Explore Artisans on Map', 'url': '/map'},
            ]
        }

    def _serialize_workers(self, queryset, currency='USD', category_slug='electrician'):
        worker_data = []
        for w in queryset:
            rate_usd = float(w.callout_rate) if w.callout_rate else 45.0
            if rate_usd > 1000 and currency != 'NGN':
                rate_usd = rate_usd / 1400.0  # normalize NGN seed rates
            
            curr_info = CURRENCY_RATES.get(currency, CURRENCY_RATES['USD'])
            conv_rate = rate_usd * (curr_info['rate'] if currency != 'USD' else 1.0)
            rate_formatted = curr_info['fmt'].format(conv_rate)

            worker_data.append({
                'id': str(w.id),
                'name': w.user.full_name or getattr(w, 'display_name', '') or w.user.email or 'LocalFix Artisan',
                'avatar': w.user.resolved_avatar or 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=80&h=80&fit=crop',
                'profession': w.profession or 'Specialist Technician',
                'rating': float(w.rating or 0.0),
                'callout_rate': f"{rate_formatted} / callout"
            })

        return worker_data

    def _extract_image_inline_data(self, photo_url=None, image_base64=None, image_mime_type='image/jpeg'):
        """Convert base64, data URI, or HTTP(S) image URL into Gemini inline_data dict."""
        if image_base64:
            clean_b64 = image_base64
            mime = image_mime_type or 'image/jpeg'
            if clean_b64.startswith('data:') and ',' in clean_b64:
                header, clean_b64 = clean_b64.split(',', 1)
                if ';' in header:
                    mime = header[5:].split(';', 1)[0] or mime
            return {'mime_type': mime, 'data': clean_b64.strip()}

        if not photo_url:
            return None

        if photo_url.startswith('data:image/') and ',' in photo_url:
            header, b64_part = photo_url.split(',', 1)
            mime = header[5:].split(';', 1)[0] if ';' in header else 'image/jpeg'
            return {'mime_type': mime, 'data': b64_part.strip()}

        if photo_url.startswith(('http://', 'https://')):
            try:
                req = urllib.request.Request(photo_url, headers={'User-Agent': 'LocalFix-AI/1.0'})
                with urllib.request.urlopen(req, timeout=8) as resp:
                    raw = resp.read(8 * 1024 * 1024)
                    if raw:
                        mime = (resp.headers.get('Content-Type') or 'image/jpeg').split(';', 1)[0].strip()
                        if not mime.startswith('image/'):
                            mime = 'image/jpeg'
                        return {'mime_type': mime, 'data': base64.b64encode(raw).decode('ascii')}
            except Exception as exc:
                print(f"Could not fetch photo_url for Gemini vision: {exc}")
        return None

    def _match_workers_for_prompt(self, text, currency='USD', limit=4):
        """Find real registered WorkerProfiles matching the user's question/trade."""
        q = (text or '').lower()
        trade_keywords = [
            'plumb', 'electr', 'solar', 'inverter', 'ac', 'hvac', 'fridge', 'mechanic',
            'auto', 'car', 'generator', 'carpent', 'wood', 'paint', 'weld', 'mason',
            'tile', 'phone', 'laptop', 'appliance', 'lock', 'roof', 'tech', 'repair',
        ]
        matched_tokens = [k for k in trade_keywords if k in q]
        wants_rec = bool(matched_tokens) or any(
            w in q for w in ('recommend', 'who can', 'find', 'artisan', 'fixer', 'worker', 'user', 'hire', 'near me', 'best')
        )
        if not wants_rec:
            return []
        qs = WorkerProfile.objects.select_related('user').all()
        if matched_tokens:
            cond = Q()
            for tok in matched_tokens[:6]:
                cond |= Q(profession__icontains=tok) | Q(bio__icontains=tok) | Q(user__full_name__icontains=tok)
            found = list(qs.filter(cond).order_by('-rating')[:limit])
        else:
            found = []
        if not found:
            found = list(qs.order_by('-rating')[:limit])
        return self._serialize_workers(found, currency=currency)

    def call_gemini(
        self,
        text,
        currency,
        location,
        photo_url,
        api_key,
        image_base64=None,
        image_mime_type='image/jpeg',
        resolved_date='',
        resolved_time='',
        resolved_tz='UTC',
    ):
        rec_workers = self._match_workers_for_prompt(text, currency=currency, limit=4)
        rec_block = ''
        if rec_workers:
            lines = [f"- {w['name']} ({w['profession']}, Rating {w['rating']}★, {w['callout_rate']})" for w in rec_workers]
            rec_block = (
                " REAL REGISTERED LOCALFIX ARTISANS MATCHING THIS REQUEST (recommend them by name & trade when helpful):\n"
                + "\n".join(lines) + "\n"
            )

        system_instruction = (
            f"You are the LocalFix AI Assistant & Expert Repair Vision Copilot across BOTH the LocalFix Website and the LocalFix Mobile App (Android/iOS). "
            f"Today's date is {resolved_date} and the current time is {resolved_time} ({resolved_tz}). "
            f"The user is based in or near {location}, using currency {currency}. "
            f"{rec_block}"
            f"Answer ANY question clearly, accurately, and directly — including: "
            f"(A) ALL repair & fix topics (plumbing, electrical, solar/inverter, AC/HVAC, fridge, car/mechanic, generator, phone/laptop/TV, carpentry, roofing, painting, welding, masonry, appliances, locks, home safety); "
            f"(B) Recommending real LocalFix artisans/users on the platform; "
            f"(C) Everything about BOTH the LocalFix Website and the LocalFix Mobile App: "
            f"1) Escrow & 5% Platform Fee: Negotiation is free; when agreed, Client funds Escrow via real Paystack Checkout in their regional currency, which unlocks the official Paystack-verified PDF Receipt; when the Client marks the job complete, LocalFix keeps 5% Escrow protection fee and releases 95% to the Artisan's withdrawable Wallet. "
            f"2) Mobile App Live & Paid Fix Gifts: 24 animated Fix Gifts with custom music (zero free coins; buy coins via Paystack in 20+ currencies; TikTok-style 70% streamer / 30% LocalFix split; bank withdrawal with 4-digit PIN). "
            f"3) Profiles, 4-Column Video Grid & Past Video Comments, Nearby & Worldwide Live GPS Map, Voice/Video Calls with ringtones, Marketplace tool rentals/sales, AI KYC Verification ($5 fee), and Fixes-Only moderation. "
            f"When an image is attached, explain: 1) What is wrong/damaged, 2) Step-by-step fix & materials, 3) Safety warnings, 4) Estimated cost in {currency} and which LocalFix artisan specialty to book."
        )

        user_prompt = text.strip() if (text and text.strip()) else "Please inspect this photo and tell me what is wrong, how to fix it, what materials/tools are needed, and the estimated cost."
        parts = [{"text": f"{system_instruction}\n\nUser Question: {user_prompt}"}]

        inline_img = self._extract_image_inline_data(
            photo_url=photo_url,
            image_base64=image_base64,
            image_mime_type=image_mime_type,
        )
        if inline_img:
            parts.append({"inline_data": inline_img})

        payload = {"contents": [{"parts": parts}]}

        last_error = None
        for model_name in ('gemini-2.5-flash', 'gemini-2.0-flash', 'gemini-1.5-flash'):
            try:
                url = f"https://generativelanguage.googleapis.com/v1beta/models/{model_name}:generateContent?key={api_key}"
                req = urllib.request.Request(
                    url,
                    data=json.dumps(payload).encode('utf-8'),
                    headers={'Content-Type': 'application/json'}
                )
                with urllib.request.urlopen(req, timeout=20) as response:
                    res_data = json.loads(response.read().decode('utf-8'))
                    candidate = res_data['candidates'][0]['content']['parts'][0]['text']
                    return {
                        'reply': candidate,
                        'category': 'photo_diagnosis' if inline_img else 'ai_diagnosed',
                        'recommended_workers': rec_workers,
                        'suggested_questions': [
                            'What materials do I need to fix this?',
                            'Recommend an artisan near me for this job',
                        ],
                        'action_links': [
                            {'label': '🛠️ Browse Verified Artisans', 'url': '/services'},
                            {'label': '🗺️ Open Explore Map', 'url': '/map'},
                        ],
                    }
            except Exception as exc:
                last_error = exc
                continue

        if last_error:
            raise last_error
        return None


class AssistantPromptsView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request):
        prompts = [
            '5kVA Inverter tripping on borehole pump inrush load',
            'AC is rattling and blowing lukewarm air — what is wrong?',
            'How does the Uber-style live worker tracking work?',
            'Can I pay the technician in cash or bank transfer on-site?',
            'Borehole pressure switch buzzing but water is not pumping',
            'What if the price changes on-site for unexpected spare parts?',
            'What questions should I ask an electrician before hiring?',
            'Help me diagnose a generator stator burning smell'
        ]
        return Response({'prompts': prompts})

