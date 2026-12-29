# Wallet and payments: implementation boundary

## Implemented foundation

- One INR wallet account per user.
- All amounts are integer paise; no floating-point arithmetic is used for stored or computed balances.
- Wallet balance is derived from an append-only ledger, not a mutable balance column.
- Ledger entries are positive credits or debits with a globally unique idempotency key.
- Debit posting checks available balance and rejects an insufficient debit.
- Authenticated, read-only APIs:
  - `GET /api/v1/wallet`
  - `GET /api/v1/wallet/transactions?limit=20&offset=0`
- Alembic revision `20261230_wallet_ledger` adds the tables to databases already at the prior migration head. The empty-database baseline also includes the models.
- The wallet APIs explicitly report `payments_enabled: false`. There is no client endpoint to credit a wallet or create a fake successful payment.

## Financial safety invariants

1. Never trust a mobile client to confirm a payment or request a credit.
2. A future payment adapter must verify the gateway webhook signature against a server-side secret before posting a credit.
3. Webhook events must be idempotent; duplicate delivery must never duplicate a credit.
4. Wallet debits and corresponding business actions must commit atomically in one database transaction.
5. Refunds and reversals are new compensating ledger entries; never edit or delete historical ledger rows. Wallet and ledger foreign keys use restrictive deletion rules so deleting a user or wallet cannot cascade-delete financial history.
6. Store gateway references and audit metadata, but never store card numbers, CVV, UPI PINs, OTPs, or raw payment credentials.
7. Use integer paise and explicit currency for every amount.
8. Reconcile internal ledger entries against gateway settlements before enabling payouts or production payments.
9. Apply rate limits, audit logs, access control, monitoring, and a verified backup/restore plan before launch.

## Decisions required before live payment activation

These are intentionally not guessed in code:

- Payment provider and merchant account (for example, Razorpay, Cashfree, or another provider).
- Whether users can add wallet funds, pay per casting, pay subscriptions, or use a combination.
- Platform commission, payment gateway fee treatment, taxes/GST invoices, and who bears each fee.
- Refund and cancellation policy, dispute handling, chargebacks, and negative-balance handling.
- Whether artist payouts are supported, payout schedule, minimum threshold, KYC requirements, bank-account verification, and payout provider.
- Whether funds are merely recorded as a marketplace payment or any legally reviewed escrow/hold arrangement is required.
- Wallet expiry, dormant-account treatment, transaction limits, and customer support escalation.
- Production currency and any multi-currency requirements (the current foundation is INR-only).

## Activation checklist

Live payments remain disabled until the provider is selected, merchant account is verified, encrypted host-side credentials are configured, signed webhook handling and reconciliation tests pass, financial/legal policy is approved, and a controlled sandbox-to-production rollout is explicitly authorized. Never paste secrets into chat or commit them to the repository.
