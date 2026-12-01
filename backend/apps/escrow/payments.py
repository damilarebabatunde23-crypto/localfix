"""
Worldwide Multi-Gateway Payment Service for LocalFix.

Routes payments automatically by currency / region:
- Africa (NGN, GHS, KES, ZAR, XOF, XAF, UGX, TZS) -> Paystack or Flutterwave
- Europe, UK, US, Canada, Australia & Global (EUR, GBP, USD, CAD, AUD, AED, CHF) -> Stripe

Configure via environment variables (Render / .env):
- STRIPE_SECRET_KEY
- PAYSTACK_SECRET_KEY
- FLUTTERWAVE_SECRET_KEY
"""
import json
import os
import urllib.parse
import urllib.request
import uuid

AFRICA_CURRENCIES = {'NGN', 'GHS', 'KES', 'ZAR', 'XOF', 'XAF', 'UGX', 'TZS', 'RWF'}


def select_gateway_for_currency(currency: str, preferred: str | None = None) -> str:
    cur = (currency or 'USD').upper()
    if preferred in ('stripe', 'paystack', 'flutterwave'):
        return preferred
    if cur in AFRICA_CURRENCIES:
        if os.environ.get('PAYSTACK_SECRET_KEY'):
            return 'paystack'
        if os.environ.get('FLUTTERWAVE_SECRET_KEY'):
            return 'flutterwave'
        return 'paystack'
    return 'stripe'


def get_gateway_status(currency: str = 'USD') -> dict:
    return {
        'recommended': select_gateway_for_currency(currency),
        'currency': (currency or 'USD').upper(),
        'gateways': {
            'stripe': {
                'name': 'Stripe Worldwide (Cards, Apple Pay, SEPA, Klarna)',
                'regions': 'Europe, UK, USA, Canada, Australia & Global',
                'configured': bool(os.environ.get('STRIPE_SECRET_KEY')),
            },
            'paystack': {
                'name': 'Paystack Africa (Bank Transfer, Cards, USSD, Mobile Money)',
                'regions': 'Nigeria, Ghana, Kenya, South Africa',
                'configured': bool(os.environ.get('PAYSTACK_SECRET_KEY')),
            },
            'flutterwave': {
                'name': 'Flutterwave Pan-Africa & Global',
                'regions': '34+ African countries & international cards',
                'configured': bool(os.environ.get('FLUTTERWAVE_SECRET_KEY')),
            },
        },
    }


def create_worldwide_checkout(
    *,
    amount: float,
    currency: str,
    email: str,
    description: str,
    success_url: str,
    cancel_url: str,
    preferred_gateway: str | None = None,
    metadata: dict | None = None,
) -> dict:
    """
    Initialize a real checkout session with Stripe, Paystack, or Flutterwave when
    API keys are configured; otherwise return a clean sandbox response.
    """
    cur = (currency or 'USD').upper()
    gateway = select_gateway_for_currency(cur, preferred_gateway)
    reference = f"LF-PAY-{uuid.uuid4().hex[:10].upper()}"

    # 1. STRIPE CHECKOUT (Europe / UK / US / Global)
    if gateway == 'stripe' and os.environ.get('STRIPE_SECRET_KEY'):
        secret = os.environ['STRIPE_SECRET_KEY']
        unit_amount = int(round(float(amount) * 100))
        form_data = urllib.parse.urlencode({
            'mode': 'payment',
            'customer_email': email,
            'success_url': success_url,
            'cancel_url': cancel_url,
            'line_items[0][quantity]': '1',
            'line_items[0][price_data][currency]': cur.lower(),
            'line_items[0][price_data][unit_amount]': str(max(50, unit_amount)),
            'line_items[0][price_data][product_data][name]': description[:120],
            'client_reference_id': reference,
        }).encode('utf-8')
        req = urllib.request.Request(
            'https://api.stripe.com/v1/checkout/sessions',
            data=form_data,
            headers={
                'Authorization': f'Bearer {secret}',
                'Content-Type': 'application/x-www-form-urlencoded',
            },
            method='POST',
        )
        with urllib.request.urlopen(req, timeout=12) as resp:
            payload = json.loads(resp.read().decode('utf-8'))
            return {
                'provider': 'stripe',
                'live': True,
                'reference': payload.get('id', reference),
                'checkout_url': payload.get('url'),
                'currency': cur,
                'amount': amount,
            }

    # 2. PAYSTACK CHECKOUT (Nigeria, Ghana, Kenya, South Africa)
    if gateway == 'paystack' and os.environ.get('PAYSTACK_SECRET_KEY'):
        secret = os.environ['PAYSTACK_SECRET_KEY']
        body = json.dumps({
            'email': email,
            'amount': int(round(float(amount) * 100)),
            'currency': cur if cur in {'NGN', 'GHS', 'KES', 'ZAR', 'USD'} else 'NGN',
            'reference': reference,
            'callback_url': success_url,
            'metadata': metadata or {'description': description},
        }).encode('utf-8')
        req = urllib.request.Request(
            'https://api.paystack.co/transaction/initialize',
            data=body,
            headers={
                'Authorization': f'Bearer {secret}',
                'Content-Type': 'application/json',
            },
            method='POST',
        )
        with urllib.request.urlopen(req, timeout=12) as resp:
            payload = json.loads(resp.read().decode('utf-8'))
            data = payload.get('data') or {}
            return {
                'provider': 'paystack',
                'live': True,
                'reference': data.get('reference', reference),
                'checkout_url': data.get('authorization_url'),
                'currency': cur,
                'amount': amount,
            }

    # 3. FLUTTERWAVE CHECKOUT (Pan-Africa & Global)
    if gateway == 'flutterwave' and os.environ.get('FLUTTERWAVE_SECRET_KEY'):
        secret = os.environ['FLUTTERWAVE_SECRET_KEY']
        body = json.dumps({
            'tx_ref': reference,
            'amount': float(amount),
            'currency': cur,
            'redirect_url': success_url,
            'customer': {'email': email},
            'customizations': {'title': 'LocalFix Escrow', 'description': description[:120]},
        }).encode('utf-8')
        req = urllib.request.Request(
            'https://api.flutterwave.com/v3/payments',
            data=body,
            headers={
                'Authorization': f'Bearer {secret}',
                'Content-Type': 'application/json',
            },
            method='POST',
        )
        with urllib.request.urlopen(req, timeout=12) as resp:
            payload = json.loads(resp.read().decode('utf-8'))
            data = payload.get('data') or {}
            return {
                'provider': 'flutterwave',
                'live': True,
                'reference': reference,
                'checkout_url': data.get('link'),
                'currency': cur,
                'amount': amount,
            }

    # Sandbox / keys-not-yet-set fallback (lets app flow complete cleanly until live keys are added on Render)
    return {
        'provider': gateway,
        'live': False,
        'reference': reference,
        'checkout_url': None,
        'currency': cur,
        'amount': amount,
        'note': f'Add {gateway.upper()}_SECRET_KEY in Render Environment Variables to enable live {gateway.title()} checkout.',
    }
