# SafiPay Mobile App & Serverless Backend

**SafiPay** digital banking wallet & virtual Visa card platform for iOS and Android (`SAFI INTERNATIONAL CAPITAL LTD`).

## Repository Layout

- `mobile_app/` — Flutter mobile application (Riverpod, GoRouter, Claymorphic Light Emerald UI, Biometrics & 6-digit PIN vault, KYC 3-step R2 wizard, Ktap virtual Visa card controls, P2P `/pay` Universal Links & QR scanner, Crypto USDT/USDC Deposits & On-Chain Withdrawals, Realtime Support Chat & Chat History, Support Tickets with R2 attachments).
- `backend/supabase/` — PostgreSQL double-entry ledger migrations, ACID PL/pgSQL RPCs, strict Row-Level Security (RLS) policies, and Deno Edge Functions (`kyc-upload-url`, `ktap-card-actions`, `ktap-webhook`, `crypto-deposit-hook`, `crypto-withdraw`, `p2p-transfer`, `support-telegram-notify`, `cron-lifecycle`).
- `backend/well-known/` — Ready-to-host `apple-app-site-association` and `assetlinks.json` verification manifests for `https://safipay.net/.well-known/`.

## Setup

### 1. Mobile App (`mobile_app/`)

```bash
cd mobile_app
cp .env.example .env
# Populate Supabase URL/keys, Cloudflare R2 credentials, and Ktap configuration in .env
flutter pub get
flutter analyze
flutter test
```

### 2. Deep Links (`https://safipay.net/.well-known/`)

Upload the manifests from `backend/well-known/` to `https://safipay.net/.well-known/` (inserting your release Android SHA-256 keystore fingerprint into `assetlinks.json`) to enable iOS Universal Links and Android App Links for `/pay`, `/p/<tag>`, `/request`, `/cards`, `/wallet`, and `/support`.
