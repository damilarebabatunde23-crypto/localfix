import hashlib
import time
from decimal import Decimal
from django.db import transaction
from django.utils import timezone
from .models import EscrowVault, EscrowTransaction

def generate_ledger_hash(vault_ref, tx_type, amount):
    payload = f"{vault_ref}:{tx_type}:{amount}:{time.time()}"
    return hashlib.sha256(payload.encode()).hexdigest()

class EscrowSettlementService:
    @staticmethod
    @transaction.atomic
    def process_final_release(vault_id):
        """
        Releases the final balance to worker.
        Deducts the 1% platform transaction fee for LocalFix only when payment goes through.
        """
        vault = EscrowVault.objects.select_for_update().get(id=vault_id)
        
        if vault.status in ('fully_settled', 'cancelled'):
            raise ValueError(f"Vault {vault.vault_reference} is already closed.")

        # Compute 1% platform fee on completed payment
        vault.platform_fee_percent = Decimal('1.00')
        fee_amount = (vault.total_amount * Decimal('0.01')).quantize(Decimal('0.01'))
        worker_payout = (vault.total_amount - fee_amount).quantize(Decimal('0.01'))

        # 1. Record 1% platform fee retained by LocalFix
        EscrowTransaction.objects.create(
            vault=vault,
            transaction_type='platform_commission',
            amount=fee_amount,
            ledger_hash=generate_ledger_hash(vault.vault_reference, 'commission', fee_amount),
            note=f"1% Platform fee retained by LocalFix on completed order {vault.vault_reference}"
        )

        # 2. Record net payout sent to worker (99%)
        EscrowTransaction.objects.create(
            vault=vault,
            transaction_type='final_payout',
            amount=worker_payout,
            recipient_nuban=vault.settlement_nuban or '0123456789',
            ledger_hash=generate_ledger_hash(vault.vault_reference, 'payout', worker_payout),
            note=f"Net artisan payout (99%, after 1% LocalFix fee) disbursed upon customer confirmation."
        )

        vault.status = 'fully_settled'
        vault.settled_at = timezone.now()
        vault.save()

        return {
            'vault_reference': vault.vault_reference,
            'total_amount': vault.total_amount,
            'platform_fee_retained': fee_amount,
            'net_worker_payout': worker_payout,
            'status': 'fully_settled'
        }

    @staticmethod
    @transaction.atomic
    def process_cancellation_and_refund(vault_id, client_nuban=None):
        """
        Executes when a job is cancelled.
        0% platform fee is taken — 100% of the payment is refunded back to the client.
        """
        vault = EscrowVault.objects.select_for_update().get(id=vault_id)

        if vault.status in ('fully_settled', 'cancelled'):
            raise ValueError(f"Vault {vault.vault_reference} cannot be cancelled.")

        admin_fee = Decimal('0.00')
        client_refund = vault.total_amount.quantize(Decimal('0.01'))

        if client_nuban:
            vault.client_refund_nuban = client_nuban

        # Record 100% full refund sent back to client (0% fee retained by LocalFix)
        EscrowTransaction.objects.create(
            vault=vault,
            transaction_type='client_refund',
            amount=client_refund,
            recipient_nuban=vault.client_refund_nuban or 'Original Payment Method',
            ledger_hash=generate_ledger_hash(vault.vault_reference, 'refund', client_refund),
            note=f"100% Full client refund returned because job was cancelled (0% LocalFix fee)."
        )

        vault.status = 'cancelled'
        vault.platform_fee_amount = Decimal('0.00')
        vault.cancellation_fee_percent = Decimal('0.00')
        vault.cancellation_fee_amount = Decimal('0.00')
        vault.client_refund_amount = client_refund
        vault.settled_at = timezone.now()
        vault.save()

        return {
            'vault_reference': vault.vault_reference,
            'total_amount': vault.total_amount,
            'cancellation_fee_retained': admin_fee,
            'client_refund_sent': client_refund,
            'status': 'cancelled'
        }
