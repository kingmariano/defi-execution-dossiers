# EX-290 — ETH treasury ⇄ Polygon routing (live checks at 2026-12-30)

No private keys or key-bearing RPC URLs are stored here. Public read-only endpoints used:
`https://polygon.drpc.org`, `https://ethereum-rpc.publicnode.com`.

## ETH → Polygon (funding + native USDC)

**Primary route for the profit asset (native USDC): Circle CCTP V2.**
- Ethereum TokenMessengerV2: `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (code 2,175 bytes verified live both on Ethereum and Polygon at pin; mainnet same address per Circle docs).
- Source asset: Ethereum native USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` (code 2,186 B).
- Destination asset: Polygon native USDC `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` (code 1,852 B at Polygon pin 99926447).
- Flow: on Ethereum approve USDC to TokenMessengerV2 → `depositForBurn(amount, destinationDomain=7, mintRecipient, USDC_ETH)` → Circle attestation → on Polygon call `receiveMessage(message, attestation)` on TokenMessengerV2 (domain 7) to mint native USDC.
- Fee/time: standard CCTP transfer has **0 protocol fee** (Circle docs; fast-transfer fee is variable and applies only to fast finality — live quote UNVERIFIED). Time ~15–30 min standard finality + inclusion. Minimum: none enforced by CCTP (dust amount is limited only by gas; bridging <$1 is allowed).
- Failure modes: CCTP pause/attestation delay, wrong destination domain, USDC blacklist, Ethereum gas spike; fallback below.

**Gas-token (POL) acquisition on Polygon.**
- Native gas token is POL (18 dec). The execution needs ~0.384 POL ($0.0207 at live 275 gwei, POL $0.0538267) for the 1,396,895-gas top-victim path.
- Route: bridge USDC via CCTP as above, then swap ~$0.05 USDC → POL on a Polygon DEX (e.g. Uniswap V3 / QuickSwap; route UNVERIFIED live quote), or bridge POL ERC-20 (`0x455e53CBB86018Ac2B8092FdCd39d8444aFFC3F6`, code 8,736 B on Ethereum, verified live) via the official Polygon PoS ERC20 bridge.
- Fallback: withdraw POL from a CEX to the attacker EOA (KYC/withdrawal minimum/availability UNVERIFIED).

**Fallback bridge route (mapped assets): official Polygon PoS bridge.**
- Ethereum RootChainManager proxy `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (code present on Ethereum at pin). Deposit mapped ERC-20 via `depositFor(user, token, bytes)`; Polygon child chain manager proxy `0xA6FA4fB5f76172d178d61B04b0ecd319C5d1C0aa` (code present on Polygon at pin).
- Used only if CCTP is down or for POL/WETH; withdrawal back has checkpoint delay (~30 min–3 h) and an Ethereum exit claim tx.
- Worse than CCTP for USDC native because it requires mapped token/wrapping; for POL it is the canonical route.

## Polygon → ETH (profit repatriation)

- Profit asset: native USDC on Polygon (attacker EOA receives USDC; no swap required).
- Route: approve native USDC to Polygon TokenMessengerV2 `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` → `depositForBurn(amount, destinationDomain=0, mintRecipient, USDC_POLY)` → Circle attestation → Ethereum `receiveMessage` on TokenMessengerV2 mints native USDC to treasury.
- Fee/time: standard 0 protocol fee; ~15–30 min; minimum none.
- Live gas economics (2026-12-30): Ethereum gas price `57,397,269 wei` (0.0574 gwei), ETH `$1,540.06` → 330k L1 gas (in+out approve/deposit/mint) ≈ **$0.018**; Polygon 300k gas at 275 gwei ≈ **$0.0044**; plus POL swap ~$0.005. All-in roundtrip bridge/gas estimate ≈ **$0.034** (`evidence/calculations.json`).
- Fallback: swap USDC → WETH/POL on Polygon DEX and bridge via Polygon PoS RootChainManager (exit claim delay), or CEX deposit/withdraw (KYC, minimum, ~minutes-hours).
- Net repatriated value at live state: top victim `$0.667` gross attacker USDC less attack gas `$0.021` less bridge/gas `$0.034` ≈ **$0.61**; still far below the $5 floor. All-43/optimal top-3 figures are in `evidence/calculations.json`. If profit grows, accumulate on Polygon and bridge once to amortise fixed gas.
