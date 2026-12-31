# FanVibe — unauthenticated stake-report refund spoof drains referee wallet

**Slug:** `fanvibe` (queue rank 2329, Prediction Market, prediction-launchpad track)
**Chain:** X Layer mainnet (chain id 196), pinned block **79704146** (hash `0xe95c86df6eb2f78688e70291822fdffdfba20dfc5b5b7cc6976b4d3cef448f55`)
**Verdict:** EXTRACTABLE — confidence HIGH (conditional: real bug in the FanVibe Railway backend source; the production Railway host currently returns HTTP 404 “Application not found”, so realisation requires the backend to be live/redeployed and funded)
**Folder:** conditional (off-chain/liveness dependency)

## Protocol
FanVibe is an OKX X Layer World Cup prediction market. The prediction market has **no on-chain market/settlement contract**: users send native OKB with `abi.encode(bytes32 fixtureId, uint8 outcome)` calldata directly to an EOA referee wallet (`0x789e6fcb4f3061b918991f670b9906c9c8e0723a` is the fallback referee address compiled into the production bundle). A Node/TypeScript backend (`src/server.ts`, `src/engine/referee.ts`, `src/rewards.ts`) indexes stake transactions, keeps the off-chain ledger, resolves markets and signs payouts/refunds from the referee hot wallet (`REFEREE_PRIVATE_KEY`).

Live on-chain artifacts at the pin are the FVB token (Eulr launchpad token, migrated to Uniswap v4) and the experimental owner-gated FanVibe v4 MatchdayHook / V4ProofRouter (no custody). The value-bearing prediction-market path is the off-chain referee backend.

## Addresses / endpoints
- Referee/refund fallback EOA: `0x789e6fcb4f3061b918991f670b9906c9c8e0723a` (bundle `qD` constant; no code; nonce 102; balance at pin `646,976,577,595,878` wei = `0.000646976577595878` OKB). It is the only referee fallback in the frontend bundle and matches the 102 outgoing payout/refund transactions.
- Backend host in bundle/docs: `https://xcup-fanvibe-production.up.railway.app` (GET `/health` on 2026-12-28 -> HTTP 404 `{"status":"error","code":404,"message":"Application not found"}`; Vercel frontend `https://www.fanvibe.xyz` is static fallback feed with no API routes).
- FVB token: `0x35a676Ca9347499f97819813a38ED14e6a7C5e3F` (Eulr factory `0xBf2334d853D1239B093934c2BCB7a78869d1F287`; hook `0xA21240dADA683d2563034C4F43D080b488b07dDD`; migrated by tx `0x446fa4a18c6e84b8959db1b15892720348ed98c1f72983f487ee79b8c08e9e08`).
- FanVibe hook: `0x4B6612ca209f07db44f8A651E4217A75106C4080`; proof router: `0x1e950c0b870b974dF997D61C3dF0A6701C489720`.

## Bug
`POST /stake/report` is unauthenticated and accepts a `txHash` (`src/server.ts:2554-2588`). It calls `engine.reportStakeTx(txHash)` (`src/engine/referee.ts:1065-1077`), which:

1. fetches the transaction by hash and its block timestamp,
2. calls `processStakeTx(tx, timestamp)`,
3. returns whether the backend now considers the hash a stake,
4. **never checks that `tx.to` is the referee wallet, never checks the receipt `status == 1`, and never checks that the referee actually received `tx.value`**.

`processStakeTx` (`src/engine/referee.ts:1089-1173`) trusts `tx.from`, `tx.value` and decoded `tx.input`. For any unknown/not-open fixture it calls `refundRejectedStake(tx, ...)` (`src/engine/referee.ts:1129-1142`). `refundRejectedStake` (`src/engine/referee.ts:1177-1214`) immediately sends native OKB from the backend referee account back to `tx.from` with `walletClient.sendTransaction({ to: tx.from, value: tx.value })`.

The block scanner (`scanBlock`, line 1083) does compare `tx.to` to the referee address, but the explicit `/stake/report` path bypasses `scanBlock` and calls `processStakeTx` directly. `decodeStakeTx` accepts any `(bytes32,uint8)` calldata; a fixture id that does not exist (and does not start with `season-`) falls into the rejected-stake refund branch.

## Path (single attacker flow)
1. Attacker crafts calldata `abi.encode(bytes32("not-a-real-fixture"), uint8(0))` (`0x6e6f742d612d7265616c2d66697874757265...00`; also produced by `/encode-stake?fixtureId=not-a-real-fixture&outcome=home` if backend live).
2. Attacker sends an ordinary **self-transfer** on X Layer: `to = attacker`, `value = X` OKB, `data = calldata` (or to any contract that accepts/ignores calldata; tx.to is not checked). The value stays with the attacker.
3. Attacker calls `POST https://<backend>/stake/report` with `{"txHash": <hash>}`. No auth, no signature, no Origin check required.
4. Backend `reportStakeTx` fetches the attacker self-transfer, `decodeStakeTx` sees fixture `not-a-real-fixture`, `processStakeTx` enters the no-fixture branch and calls `refundRejectedStake`.
5. Backend signs and broadcasts `refundRejectedStake` from the referee wallet: `to = tx.from` (attacker), `value = tx.value = X` OKB.
6. Attacker repeats with fresh self-transfer hashes to drain the referee wallet balance (each tx has a unique hash and `rejectedStakeRefunds` is keyed by `tx.hash`, so every new self-transfer gets a fresh refund).

A second variant uses an open fixture id: the fabricated stake is credited as a real stake without any OKB reaching the referee, and pays out from the referee wallet if that outcome wins. The rejected-fixture refund is immediate and needs no oracle outcome.

## Before / after state (pinned block 79704146)
- Referee fallback EOA `0x789e...0723a`: nonce `102`, OKB balance `646,976,577,595,878` wei (`0.000646976577595878` OKB), no code.
- Attacker before: `X` OKB principal + gas. After self-transfer: still `X` OKB principal (self-transfer does not move value to the referee). After backend refund: `2X` OKB principal-equivalent minus gas, of which `X` OKB is newly minted from the referee wallet.
- Referee wallet after: balance `B - X` (minus its own payout gas), where `B = 646,976,577,595,878` wei at the pin.
- Current production backend host returns 404 Application not found, so the state-changing call cannot currently be delivered; when live, the same path works with no role or signature.

## Economics
- Pick `X = B = 646,976,577,595,878` wei (attacker needs temporary capital of `X`, returned in the same sweep; no flash loan needed because self-transfer returns it).
- Attacker net = `+X - gas_attacker - nothing_else` = `+646,976,577,595,878 wei` minus attacker self-transfer gas. In the local simulation (`work/fanvibe/evidence/spoof_simulation.json`) with conservative 1 gwei X Layer gas: attacker net `624,952,577,595,878 wei` ≈ `0.00062495 OKB` (≈ $0.055 at $88/OKB). The referee wallet itself pays the refund tx gas, reducing what remains.
- If a funded referee wallet is ever restored (e.g., backend redeployed for another event/season), the same bug drains the entire referee OKB balance in `ceil(B / X)` calls; there is no cap or per-wallet limit in this path. The historical DefiLlama listing showed only ~$73.19 cumulative prediction volume / $0.40 cumulative fees and TVL 0, consistent with the residual 0.000647 OKB at the pin; value is small today but the bug is complete and unconditional whenever the backend is reachable.
- Gate: **backend liveness**. The only backend host found in repo/bundle (`xcup-fanvibe-production.up.railway.app`) returns 404 on 2026-12-28; trigger is any redeploy/restart of the FanVibe Railway backend with `REFEREE_PRIVATE_KEY` configured.

### Secondary backend issue (same trust boundary)
`POST /referrals/claim` and `POST /stake/report` accept arbitrary `referrer`/`referred` pairs with any existing valid stake txHash and no consent/proof from the referred wallet (`server.ts:2068-2095`, `2554-2588`), allowing an attacker to attribute arbitrary existing stakers to themselves and claim the referee/reward-wallet referral payouts (0.0005 OKB referrer + 0.0002 OKB referred, 10/day per referrer, 0.05 OKB/day reward-wallet cap). This is a separate, much smaller off-chain payout leak.

## PoC
- Source trace: `work/fanvibe/evidence/backend_check_and_source.txt` (exact `referee.ts:1055-1215`, `server.ts:2554-2588`, backend 404 evidence).
- Local simulation (no network, no funds): `work/fanvibe/poc/spoof_simulation.mjs` -> `work/fanvibe/evidence/spoof_simulation.json`. It encodes the attacker self-transfer calldata, runs the exact `decodeStakeTx` (match, unknown fixture), hits the `fixture` not found branch, and records the referee refund `646,976,577,595,878` wei to the attacker.
- Reproduction against a live/redeployed backend (read-only note; do NOT broadcast mainnet transactions while auditing):
  1. On X Layer create self-transfer tx to your own address with `data = 0x6e6f742d612d7265616c2d66697874757265` + 28 zero bytes + uint8(0), `value = X`.
  2. `curl -X POST https://<live-backend>/stake/report -H 'Content-Type: application/json' -d '{"txHash":"0x<your tx hash>"}'`.
  3. Observe referee wallet send `X` OKB to `tx.from` (`GET /positions/<attacker>` / explorer link in backend log).
- Local mock-replay: `node work/fanvibe/poc/spoof_simulation.mjs work/fanvibe/evidence/spoof_simulation.json` (from the target workdir).

## Risks / caveats
- Liveness/scope gate: the production backend is offline (Railway 404) at the pin; this finding is **conditional** on the backend being redeployed/reachable. The Vercel frontend is static and exposes no API.
- No private keys or transactions were used; all evidence is source review plus read-only RPC/HTTP GETs and a local Node simulation.
- If the backend is live with a different referee address than the bundle fallback `0x789e...`, the exploit still drains that backend's `REFEREE_PRIVATE_KEY` account because refunds go to `tx.from` and the amount is `tx.value`; the exact live balance would need `/state` (currently unreachable).
- FanVibe's on-chain FVB token / Eulr launchpad proxies and the FanVibe hook/router have no unprivileged value-moving path found at the pin (Eulr token mint/burn is hook-only and post-graduation hook/router calls revert; FanVibe hook/router are owner-gated and hold 0 OKB/0 FVB).
