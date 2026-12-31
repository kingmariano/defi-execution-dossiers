# EX-89 — Cozy V2 UMA trigger / Router redemption bug (Optimism, chain id 10) — guarded broadcast package

**Verdict: NO-GO at fresh pinned state 161275521** (hash `0xda8f7d98a3c269730e414937f5414ca7ec0521fc065ad9b2280f09704eb5cfe6`, 2026-12-24T22:03:39Z). All 12 Cozy Sets are PAUSED (`setState()==1`, `deposit`/`purchase` revert `0xbaf3f0f7` = `InvalidState()`), and no pending redemption has a connector receiver. This folder is complete so the path is auditable/reproducible; its preflight **aborts before any transaction**.

## What is in this folder

- `CozyExploit.s.sol` — Foundry script with `vm.startBroadcast(pk)` reading `PRIVATE_KEY` from env (simulation defaults to key `1` if unset), chain-id 10 targets. Preflight checks all 12 Sets for `setState()==0` (ACTIVE) and scans pending redemptions ids 0..399 on each Set via the **real deployed getter `redemptions(uint256)` selector `0xbeb65893`** (returns a static 8-word struct; word[3]=owner, word[4]=receiver). At the current pin it reverts with `NO-GO: Cozy Sets are PAUSED (no CPT purchase/deposit path)` before `startBroadcast`. It implements only the Router `completeWithdraw + unwrapWrappedAssetViaConnectorForWithdraw` path; the UMA fake-YES path requires a 432,000 s (5-day) non-atomic wait.
- `foundry.toml` — minimal standalone config (no vendored libs).
- `run.sh` — default simulation only (`forge script ... --rpc-url $RPC_URL -vvvv`, no `--broadcast`).
- `submit.sh` — broadcast wrapper; requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_OPTIMISM_TXS`, `RPC_URL` and `PRIVATE_KEY` from env. Preflight still aborts while Sets are paused.
- `unsigned_tx.json` — unsigned template for `Router.aggregate([completeWithdraw(mainSet,18), unwrapWrappedAssetViaConnectorForWithdraw(connector, placeholderAttacker)])`. At pin this completes a redemption whose stored receiver is an EOA (pays owner, not caller) and unwraps 0 to attacker; **do not broadcast** — net is $0; it is only a calldata template for when a future victim connector-receiver redemption exists.

## Addresses (Optimism mainnet, chain id 10)

- CozyRouter (current, exploited historically 2025-08-29): `0x562460D8cFB40Ada3eA91d8Cf98eAF25D53d53D8` (16,910 bytes, sha256 `7f1e5470bf202125…`, unchanged at pin 161275521)
- Old router generations (immutable, also contain the selector pattern): `0x724ba9b5546dfc66af75048b86d09fea5d6b8aa7`, `0x0aae8c2afec95ace8fb49a49a2e3f319b83f7864`, `0xba4cb5a755b05de761933f5642fabee25926a622`
- Connector: `0xEABD74ee7399b38d63069039BbD9F1c2fcC8EB88` (live USDC.e balance 0 at pin)
- Set implementation: `0x17aFF89bf88B4eB56A1bCB256ff49FA1910E8410` (24,280 bytes, sha256 `e6b16b24a1d22ae7…`, unchanged)
- Factory `0xdebe19b57e8b7eb6ea6ebea67b12153e011e6447`; Manager `0x7edfad1b566657a236c8422ba6997536bc647a29`; PToken factory `0x20433c2fb6cd1c9472147452183b32c3c746989e`; PToken impl `0xbfc907920a9d9e11a356727f43b6c56ae2774add`; Backstop `0xcb4c5190017cb106803d6d5225e21a06231b11ff`. No new SetCreated logs from factory 161272612→161275521.
- 12 Sets (all `setState=1` PAUSED at pin): main `0x17705474203F7ff7ba8a940c433AB43D1F58E249` (4,168.126922 USDC.e, 7 markets), `0x426713c9E9522Bd840b8506BC14a3fE761A5fBd8` (1,150.675622 USDC.e, 1 triggered market), `0x09947441e3F379Ed98cDEdE84c6E38D77Bb73c84` (50.000000 USDC.e, 2 markets), `0xCd1889f7DeB404D489678fB9C243B41Ca1321d40` (0.502501 USDC.e, 1 market), `0xbbf3a80c2ec900d877c13302f4407df08AeFfd28` (24.897443 stataOptUSDC `0x41b75372f734ee9b7792ca5576a40e008c91a098`, 30 markets), 7 empty/paused Sets (`0xc1B6…`, `0xBF3c…`, `0x4da7…`, `0xFE5a…`, `0xEaf0…`, `0xfB8b…`, `0x1a68…`). Total residual 5,369.305045 USDC.e + 24.897443 stataOptUSDC.
- UMATrigger instances (all 8,754 B sha256 `8bebc883d881711d…`): `0xacd105feea362d5c27caaba0b45f53d91b92de27` (state 2 TRIGGERED), `0xb634bf771915f1a22f26498098620f19340c06b0` (ACTIVE), `0xeaadbc9edeb1f398ae603227a7eb508ef7e39392` (ACTIVE), `0xeb6613fac35fed17c276e3fe45d67da67685f1ef` (state 2 TRIGGERED); UMA OOv2 `0x255483434aba5a75dc60c1391bB162BCd9DE2882`. Live `bondAmount()` = **500 USDC.e** per proposal, `proposalDisputeWindow()` = **432000 s** (5 days), `rewardToken` = USDC.e.
- Historical positive controls (on-chain tx receipts saved `evidence/historical_txs_receipts.json`; prior fork logs retained): UMA drain TX1 `0x53b454…` block 156,364,035 / TX2 `0x876116…` block 156,580,507 (fork block 156,364,034: Set `0x1770…` drained 158,148.088467 USDC.e); Router hijack TX `0x71e72c…` block 140,421,918 (fork block 140,421,917: 427,606.138519 USDC.e to arbitrary caller).

## Environment variables (names only; never write keys into files)

`RPC_URL` (Optimism mainnet RPC; e.g. a public endpoint), `PRIVATE_KEY` (broadcast/signing only; omit for read-only simulation since the script defaults to key 1), `CONFIRM_BROADCAST` (must equal `YES_I_UNDERSTAND_LIVE_OPTIMISM_TXS` for `submit.sh`).

## Commands

```bash
cd execution-campaign/reports/EX-89-cozy-v2-uma-trigger-fake-yes/broadcast

# Preflight/simulation only (no --broadcast, no funds move). Expected: revert NO-GO.
RPC_URL="https://mainnet.optimism.io" ./run.sh

# Broadcast wrapper (WILL STILL ABORT at preflight while Sets are paused):
# export PRIVATE_KEY="<your key from env/secret store>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_OPTIMISM_TXS RPC_URL="<optimism rpc>" ./submit.sh
```

Expected simulation tail (recorded in `evidence/forge_script_preflight.log`):
```
0x17705474203F7ff7ba8a940c433AB43D1F58E249::setState() -> 1
...
└─ ← [Revert] NO-GO: Cozy Sets are PAUSED (no CPT purchase/deposit path)
Error: script failed: NO-GO: Cozy Sets are PAUSED (no CPT purchase/deposit path)
```

## Preflight / abort conditions

- All 12 Sets `setState()==1` (PAUSED) → abort (live at pin; `deposit`/`purchase` revert `0xbaf3f0f7` = `InvalidState()` on every Set, confirmed by fresh fork test `evidence/forge_fresh_pin.log`).
- Scan pending redemptions ids 0..399 via `redemptions(uint256)`; at pin 9 pending on main Set (ids 11,18,43,56,59,63,70,81,87), every one `receiver == owner` EOA, 0 connector-receiver. `completeRedeem(11)` permissionless pays the stored owner (58,375 raw USDC.e) and attacker 0; Router `aggregate(completeWithdraw(18)+unwrap(connector, attacker))` succeeds but pays attacker 0 because id 18 receiver is an EOA and connector holds 0.
- If a future state has an ACTIVE Set, the script still requires a pending connector-receiver redemption; otherwise abort. Never broadcast against paused Sets: no CPT can be minted, and any Router call on an owner-receiver redemption pays the owner, not the caller.
- `submit.sh` requires explicit `CONFIRM_BROADCAST`; keys are read only from env and never printed.

## Private mempool / ordering / copycat

Optimism is an OP Stack L2 with a first-come-first-served sequencer and **no public mempool**; there is no Flashbots Protect or MEV Blocker relay on OP. Submit directly to the sequencer RPC (`RPC_URL`) or your own node; do not use a third-party public relay unless verified. The Router exploit (when a victim exists) is a single atomic transaction; a copycat observing a pending victim redemption could try to land the same `completeWithdraw+unwrap` first, so submit directly and promptly. At the current pin there is no victim queue, so no copycat opportunity.

## Flashloan / capital status

- **Atomic USDC.e flashloan exists mechanically** (fork test `evidence/forge_fresh_pin.log`): Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has **781,044.927196 USDC.e** available, premium **5 bps** (0.05%; borrow 1,000 USDC.e costs 0.5 USDC, repaid atomically in test); Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **4,703.760713 USDC.e**, flash fee **0** (fees collector `0xce88686553686da562ce7cea497ce749da109f9f`); Uniswap V3 USDC.e/WETH pools hold 563 / 35,695 / 48,610 / 6,228 USDC.e (fee tiers 100/500/3000/10000).
- **But it cannot be repaid from the exploit atomically**: all Sets paused → CPT purchase/deposit reverts; even if unpaused, UMA trigger bond is 500 USDC.e per proposal and dispute window is 432,000 s (5 days) before claim, so acquisition-only flashloan is non-atomic/infeasible, and peak own capital if unpaused (~$67 premium + $500 bond per proposal, 2 historical markets) exceeds the $500 budget.
- Router path needs **no asset, only gas** (~0.0000003045 ETH ≈ $0.00048 per 300k-gas tx incl. L1 data fee) — flashloan unnecessary — but requires a victim to queue a Router redemption (0 at pin).

## Exit / repatriation (if the gate later opens)

- Profit asset USDC.e `0x7F5c764cBc14f9669B88837ca1490cCa17c31607` on Optimism; exit via Uniswap V3 USDC.e/WETH (0.05% pool `0x85149247691df622eaF1a8Bd0CaFd40BC45154a9` has 35,695.73 USDC.e live; 0.30% pool has 48,610.05; or Curve/1inch) → WETH/ETH on OP, then bridge OP ETH → Ethereum ETH via 1Click NEAR Intents (fresh quote 0.01 OP ETH → `0.009953017123905788` ETH, minOut `0.00985348695266673` ETH, ETA ~44 s, withdrawFee 0.000035 ETH, quote USD in $15.6614 / out $15.5878) or official Superbridge; fallback CEX (Coinbase/Kraken/Binance Optimism ETH or USDC.e deposit, withdraw Ethereum ETH).
- Funding ETH → OP: fresh 1Click quote 0.01 ETH → `0.009987719864427788` OP ETH, minOut `0.00988784266578351`, ETA ~50 s, withdrawFee 0.000000262522 ETH, USD in $15.6614 / out $15.6422; fallback official Superbridge/CEX. Live OP gas at pin: `eth_gasPrice` 1,009,759 wei; candidate tx (388 bytes) `getL1Fee` = 1,522,590,515 wei; L2 300k gas = 302,927,700,000 wei; total ~0.00000030445 ETH (~$0.00048).
- At pin there is nothing to exit (attacker profit $0).

## Why NO-GO / what would flip it

All Sets paused and no connector-receiver pending redemption. Flip conditions: (a) a Set owner unpauses a Set with residual value (`0x1770…` holds 4,168.126922 USDC.e; `0x4267…` 1,150.675622; `0x0994…` 50; `0xcd18…` 0.502501; `0xbbf3…` 24.897443 stataOptUSDC) AND an active market can be purchased → UMA fake-YES path requires 432,000 s wait, live bond 500 USDC.e per proposal + ~1.6% premium, peak capital ≈ $567+ > $500 (capital-gated even then); (b) a victim queues a Router redemption with receiver == connector → zero-capital atomic hijack for the victim's redemption amount (requires victim action, not present at pin).
