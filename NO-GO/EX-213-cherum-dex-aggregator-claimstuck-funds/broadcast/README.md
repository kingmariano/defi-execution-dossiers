# EX-213 broadcast package — CherumFanOutRouter `claimStuckFunds` aggregate sweep (Polygon PoS, chain id 137)

**Verdict: NO-GO — `no_go` (profit far below $5; ETH-treasury repatriation uneconomic).**
`CherumFanOutRouter` at `0x925A2EdA850f786fc40BEF6AFb42c2B36631d391` holds **30,000 raw USDC (0.03 USDC)** and `refundReserved[USDC]=106,660,048` raw at pin 99625185. Any EOA can self-sign a Permit2 order, open a 30,000-raw BRIDGED leg via allowlisted RelayApprovalProxyV3 (own 30,000 is returned same tx through public RelayRouter), wait >1 hour, then call `claimStuckFunds` to take the 30,000 stray USDC. Fresh fork proof PASSES (open callGas 303,455; claim callGas 69,055; attacker +30,000 raw). Gross $0.029994; local net after ~$0.0068 gas **$0.02322**; exit-to-POL net **$0.0209**; all-in ETH-treasury net **$0.00** (Across rejects 0.03/0.5 USDC with `AMOUNT_TOO_LOW`; 1 USDC fee 29,835 raw = 2.98%; minimum > profit). This complete package is provided for auditability/reproducibility and guarded execution only if conditions change.

## Addresses (chain id 137, Polygon PoS)
| Item | Value |
|---|---|
| Vulnerable router | `0x925A2EdA850f786fc40BEF6AFb42c2B36631d391` — runtime 12,854 bytes, codehash `0x8710a9ec90bb352dd0bb259b3ea56de9762ccfe943d9bf5dcbc6262c2650120c` |
| Owner (2-of-3 Safe) | `0x3271Bd563cD39cAa67EC8944f2Dc7e67a81543B0`; `paused=false`, `maxBatchLegs=12`, `relayerEnabled=false` |
| Native Polygon USDC | `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` (stray `30000` raw; other canonical tokens 0) |
| Permit2 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Allowlisted provider | RelayApprovalProxyV3 `0xCcC88a9d1B4ED6b0EABA998850414b24f1c315bE` (7,746 bytes, codehash `0xa3b36a6aa3c2fb588b92336d88b0735b40dea0282c110d2034edf688ca661b5b`); selector `0xf9e4bab4` enabled; `bridgeKilled=false`; `approveTargetFor=0` (approves provider) |
| RelayRouterV3 (called by provider) | `0xb92fe925DC43a0ECdE6c8b1a2709c170Ec4fFf4f` (public multicall; returns own 30,000) |
| CherumRouter (sibling, 20,000 raw USDC trapped) | `0xa0eca6a116b192d24df3d423e0839e44c1ee12fa`; `rescue()` onlyOwner whenPaused; baseline stray not swept by batchSwap |
| CherumClaim (sibling, 10,000 raw USDC trapped) | `0xfdb201f9176571c2f3dca0b02a68c2bf0692a560`; `held(USDC)=0`; no ERC20 sweep; no valid leaf |
| Safe owner / fee config | `0x3271Bd563cD39cAa67EC8944f2Dc7e67a81543B0`; `refundReserved(USDC)=106,660,048`; `maxNotionalUsdPerIntent=0`; `globalDailyUsdCap=0` |
| QuickSwap V2 router (local exit) | `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff`; 30,000 raw USDC -> 534,306,871,604,662,313 wei WPOL |
| WPOL | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` |

Pins: fresh **99625185** (`0x6a7064da...9b2faf`, 2026-12-24T20:15:10Z, gasPrice 280 gwei); dossier **99590660** (`0xad59a54a...58ba61`, 2026-12-24T05:51:58Z); latest recheck **99626405** (`0x13d0de6b...0bcee`, 2026-12-24T20:45:40Z) unchanged (FanOut 30000, Router 20000, Claim 10000 raw USDC). Explorer: https://polygonscan.com/address/0x925A2EdA850f786fc40BEF6AFb42c2B36631d391 .

## Files
- `script/Cherum.s.sol` — Foundry script, `STEP=open` builds/signs the Permit2 witness order with deadline=`block.timestamp+3601`, ensures USDC->Permit2 approval if needed, calls `bridgeAndCallBatch` via RelayApprovalProxyV3; `STEP=claim` verifies leg state BRIDGED, `block.timestamp > deadline`, `refundRecipient==attacker`, then calls `claimStuckFunds(INTENT_ID,0)`. Reads `PRIVATE_KEY`, `STEP`, `PERMIT2_NONCE` from env; uses `vm.startBroadcast(pk)`; never prints key.
- `run.sh` — preflight + guard. Default dry-run runs fork simulation `forge test --match-path test/Ex213Fork.t.sol -vv` (no signing/broadcast); `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` (Polygon Private Mempool/private-tx RPC), sender >=30,000 raw USDC and >=0.15 POL; checks chain id, codehash, owner, paused, maxBatchLegs, relayerEnabled, balances, allowlist, relay code.
- `submit.sh` — wrapper; `--send` maps to `--broadcast` with same gates.
- `unsigned_txs.json` — unsigned audit templates for approve/open/claim (placeholder sender, no keys/signatures).
- `test/Ex213Fork.t.sol` — live fork proof at 99625185; also asserts early `claimStuckFunds` reverts before deadline.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not listed in verdict files).

## Env vars (names only; never store keys or key-bearing URLs in files)
- `RPC_URL` — Polygon PoS read RPC (required).
- `STEP` — `open` (default) or `claim`.
- `PERMIT2_NONCE` — attacker's Permit2 nonce (default 0; must be current unused nonce for sender).
- `PRIVATE_KEY` — required only for broadcast; read inside Solidity via `vm.envUint`.
- `PRIVATE_RPC_URL` — required for broadcast: Polygon Private Mempool endpoint or private-tx RPC/gateway.
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213` — explicit broadcast gate.

## Commands
```bash
cd execution-campaign/reports/EX-213-cherum-dex-aggregator-claimstuck-funds/broadcast
export RPC_URL="<Polygon read RPC>"

# 1) DRY-RUN (default; no key, no signing, no broadcast) -> fork proof at pin 99625185
./run.sh

# 2) Broadcast (NO-GO economically; only after review)
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<Polygon Private Mempool endpoint / private-tx RPC>"
STEP=open PERMIT2_NONCE=0 ./submit.sh --send

# 3) After >1 hour past the stored deadline (open tx logs `deadline`), claim the stray
STEP=claim ./submit.sh --send
```
Expected preflight: `chain=137`, `fanout_runtime_hash=0x8710a9ec...120c`, `owner=0x3271Bd56...`, `paused=false`, `maxBatchLegs=12`, `relayerEnabled=false`, `usdc_stray=30000`, `refundReserved=106660048`, `allowedTargetRelay=true`, `allowedSelector_f9e4bab4=true`, `bridgeKilled=false`. Expected dry-run: fork test PASS, logs `open callGas ~303k`, `claim callGas ~69k`, `attacker final USDC 60000`. See `../evidence/dryrun.log`.

## Abort conditions
- chain id != 137; fanout codehash != `0x8710a9ec...`; owner != Safe; paused=true; maxBatchLegs !=12; relayerEnabled!=false; stray USDC <30000 raw; refundReserved <30000 raw; Relay proxy not allowed/selector not allowed/killed or no code.
- broadcast: `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY`/`PRIVATE_RPC_URL` unset; sender USDC <30000 raw; sender POL <0.15; private RPC chain id !=137.
- `claim`: leg not BRIDGED, `block.timestamp <= deadline` (wait more), or claim delta !=30000 raw.
- Any revert: do not resend claim blindly; re-read legState and router balance.

## Private mempool / ordering
- Polygon PoS: **Polygon Private Mempool** official endpoint (routes directly to elected block producers; obtain URL from Polygon dashboard and set `PRIVATE_RPC_URL`), or **bloXroute** `polygon_private_tx` via Cloud API `https://api.blxrbdn.com/` (Authorization header/prepaid). Never submit to public Polygon RPC/mempool.
- Submission command: `RPC_URL=<read RPC> PRIVATE_RPC_URL=<private endpoint> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213 PRIVATE_KEY="$PRIVATE_KEY" PERMIT2_NONCE=0 STEP=open ./submit.sh --send`.
- Copycat analysis: your signed order is bound to `order.account` and `relayerEnabled=false`, so a searcher cannot replay it from another address. A searcher can, however, open their own 30,000-raw leg with their own USDC and an earlier deadline if they see your public open tx; once their leg is BRIDGED earlier, they can claim the stray first after their deadline and your claim would revert (`RouterLacksRefundBalance`). Mitigation: private submission and set minimum deadline (`now+3601`); your own 30,000 USDC returns in the open tx either way, so worst-case loss is gas ~$0.0068 (≈0.12 POL), not the 0.03 USDC. If a competitor is detected (stray drops to 0 before claim), abort claim.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Polygon gas token POL:** Across API ETH->Polygon currently returns `ROUTE_NOT_ENABLED`; fallback Polygon PoS RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` depositETH (Ethereum gas + bridge, ~5–10 min) then swap ETH->POL via QuickSwap, or CEX POL withdrawal (KYC/min fee). Minimum/fees (>~$0.50) exceed the $0.03 gross by >10×. Required local gas ~0.1204 POL = $0.00677.
- **Polygon -> ETH profit:** Across V3 SpokePool Polygon `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` -> Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, asset USDC. Live quote at 29,994 raw and 500,000 raw returns `AMOUNT_TOO_LOW`; at 1 USDC quote fee 29,835 raw (2.98%), output ~970,165 raw, ~7 s; minimum effective bridge >$0.50. Not economical; CEX deposit/withdraw minimum/fee > gross; realizable treasury net **$0.00**. Local exit via QuickSwap USDC->WPOL returns 0.5343068716 WPOL ($0.03005 at $0.05624) before ~$0.00236 swap gas → local net ~$0.0209.

## Rollback / failure plan
- If open tx fails/reverts: no leg exists, own 30,000 USDC stays in EOA; loss is gas only (~$0.0068). Recheck Permit2 nonce/allowance and deadline (must be within [now+1h, now+24h]).
- If open tx lands: own 30,000 USDC is back in EOA; leg is BRIDGED until claimed or deadline+; wait > deadline then claim. If claim fails because stray was swept, leg remains BRIDGED but router balance <30000 (`RouterLacksRefundBalance`); abandon, loss gas only.
- If You accidentally open a second leg: each intentId/legState is unique; claimable only one stray amount (balance check caps it); do not reuse INTENT_ID for a fresh open after it is BRIDGED (script reverts LegAlreadyProcessed).
