# EX-176 — SynthEx (EscrowedSYX) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:05:44Z / Arbitrum block 536383473 (L2 pin; EVM `block.number` on Arbitrum is L1 number ≈26,702,502)
**Dossier:** `extractables/executable_now/EX-176-synthex-escrowed-claim-unlock.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- `EscrowedSYX.claimUnlocked(bytes32[])` at `0xd4b3e086ad2132aCFd51b692ee3c58DA84218888` still lets any address claim another user's matured unlock request because `_unlockInternal(msg.sender, requestId)` never checks that the requestId belongs to `msg.sender`. The single historical request (`0xfc2b...05f4`, victim `0x25d5c669...e5d2c7`, 10,000 SYX) is still unclaimed and fully unlocked at fresh pin; a fresh fork reproduces the theft (attacker receives exactly `10,000e18` SYX, gas 116,336 internal).
- **Realizable value is $0.** SYX has no observable exit: Uniswap V3 pools at all four fees, Uniswap V2, SushiSwap V2 and Camelot V2 all return `0x0` for SYX/WETH; Dexscreener returns `pairs: null`; GeckoTerminal 404; `EscrowedSYX` holds 10,000,000 SYX = 100% of the 10,000,000 SYX total supply (no circulating float).
- **Expected net now: −$0.0044** (gross $0 minus ~142k gas × 20,056,000 wei/gas = 2.855e12 wei = 0.000002855 ETH; L1 data fee small/UNVERIFIED). **Max realizable USD: $0**.
- **Flashloan:** unnecessary — required principal is 0 (only `msg.sender` + gas). No lender even holds SYX at pin: Balancer V2 Vault SYX balance = 0; Aave V3 SYX reserve inactive (all-zero reserve data).
- **Min capital:** ~$0.005 on-chain gas only (or ~$0.50 all-in if counting L1 ETH→Arbitrum deposit gas). Fits $500; not loopable (one request, one-shot).
- **NO-GO** because there is no real exit and value is $0 (<$5); the bug is live and unprivileged but financially worthless at pin. What would flip it: a real liquid SYX market/OTC buyer/bridge listing or protocol redemption giving >$5 net for 10,000 SYX.

## 1. Dossier re-derivation against live state

**Deployment / code (fresh pin block 536383473, hash `0x106160f4...cefc5`, timestamp 1798142744; raw reads in `evidence/live_state_arbitrum.json`)**

| Item | Address | Live code len / hash |
|---|---|---:|
| EscrowedSYX proxy | `0xd4b3e086ad2132aCFd51b692ee3c58DA84218888` | 680 B / `0x932cddc50793da935ccf915651ad67f6b746e9936fcc5614f0ff492563782c75` |
| EscrowedSYX impl (EIP-1967 slot `0x3608...bbc`) | `0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f` | 22,002 B / `0x75aee1e9dc64a32fef027dc275f0cec0dfe81d1822ae913817750d0f26c1ab49` |
| SYX proxy | `0x18Fa738852eDa3FE309459c97782c44aFa5C199b` | 680 B / same proxy hash |
| SYX impl | `0x6adfda982910f9396a40524b2e18a4ca13158e91` | 10,701 B / `0x95a8380d62f9a75502e9d412fa2a236098067cb89e961166aab7910c3928718e` |

Verified source (`research/.../wave_25/work/synthex/src.tar.gz` → `EscrowedSYX_2f3a10/contracts__token__redeem__BaseTokenRedeemer.sol` and `contracts__token__EscrowedSYX.sol`; excerpt in `evidence/source_verified.md`):

```solidity
function claimUnlocked(bytes32[] calldata _requestIds) external whenNotPaused {
    for (uint i = 0; i < _requestIds.length; i++) { _unlockInternal(msg.sender, _requestIds[i]); }
}
function _unlockInternal(address _account, bytes32 _requestId) internal virtual {
    uint amountToUnlock = unlocked(_requestId);
    if (amountToUnlock == 0) { return; }
    if (TOKEN.balanceOf(address(this)) < amountToUnlock) { amountToUnlock = TOKEN.balanceOf(address(this)); }
    TOKEN.safeTransfer(_account, amountToUnlock);
    unlockRequests[_requestId].claimed += amountToUnlock;
    reservedForUnlock -= amountToUnlock;
    emit Unlocked(_account, _requestId, amountToUnlock);
}
```

The requestId is `keccak256(abi.encodePacked(user, unlockRequestCount[user]))`, computed in `_startUnlock`, but `_unlockInternal` accepts any existing requestId and pays `_account = msg.sender`. `unlocked()` only checks request existence and `block.timestamp >= requestTime + lockPeriod` (plus linear unlock formula). No role, whitelist or signature gates `claimUnlocked`; only `whenNotPaused`. `pause/unpause` are `onlyL2Admin`; UUPS upgrade is `onlyL1Admin`; neither was changed for attacker.

**Raw live calls (exact values at pin)**

- `paused()` = `0x0` (false); `TOKEN()` = `0x18fa...199b`; `lockPeriod()` = 15,552,000; `unlockPeriod()` = 4,838,400; `percUnlockAtRelease()` = 500.
- `getRequestId(victim,0)` = `0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4`.
- `unlockRequests(reqId)` = amount `10,000e18`, claimed `0`, requestTime `1695435176`; `unlocked(reqId)` = `10,000e18`; `reservedForUnlock` = `10,000e18`; `unlockRequestCount(victim)` = 1.
- `SYX.balanceOf(EscrowedSYX)` = `10,000,000e18`; `SYX.totalSupply()` = `10,000,000e18`; `SYX.balanceOf(victim)` = 0; victim `esSYX.balanceOf` = `1,138,980,095,759,128,646,454`.
- Chunked `eth_getLogs` for `UnlockRequested(address,bytes32,uint256)` over the full history from deployment block 82,762,900 to pin returned exactly one log: block `0x7f807c7` = 133,695,431, tx `0x87aab5a5...42442`, user victim, requestId above, amount 10,000e18.

**Difference table (dossier vs live)**

| Claim | Dossier | Live re-derivation | Reconciliation |
|---|---|---|---|
| Pin block | 536119075 (fork frontier 536125529) | 536383473 | +264,398 blocks; state static |
| Code / implementation | verified EscrowedSYX impl `0x2f3a...` | same proxy/impl; lengths 680/22,002 and hashes recorded | unchanged |
| Request state | amount 10,000e18, claimed 0, unlocked 10,000e18 | identical at fresh pin | unchanged |
| Escrow SYX / total supply | 10,000,000e18 / 10,000,000e18 | identical | unchanged |
| Fee/lock params | 15,552,000 / 4,838,400 / 500 bps | identical | unchanged |
| Pause / roles | `paused()=false`, no auth on claimUnlocked | identical; fork test confirms attacker cannot pause/upgrade | unchanged |
| SYX market | no pairs (Uniswap/Sushi; Dexscreener null) | still zero on Uni V3 (100/500/3000/10000), Uni V2, Sushi V2, Camelot V2; Dexscreener `pairs:null`; GeckoTerminal 404 | confirmed, extended with Camelot + APIs |
| Economics | realizable ~$0, gas $0.01-0.05 | gross $0; L2 gas ~$0.0044 + L1 data small; net −$0.0044 | confirmed; gas slightly lower at pin |
| PoC | fork test claims 10,000e18, fuzz 2,000 runs | fresh fork at 536383473 reproduces exactly; negative controls (wrong request reverts; second claim/victim claim gets 0; unmatured warped time reverts) | confirmed |

The bug is still present and reachable permissionlessly; no upgrade/pause occurred. The dossier's facts are correct; the only notable gap is that no kill/exit analysis existed beyond "no DEX market", which we re-verified on more venues and APIs.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Target chain:** Arbitrum One; ETH is the native gas token. Canonical bridge: Ethereum L1 Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (live code 2,092 B) / Arbitrum Bridge `0x8315177aB297bA92A06054cE80a67Ed4DBd7ed3a` (live code 2,147 B); deposit ETH, credited as native ETH on Arbitrum; L1 deposit costs L1 gas (~$0.1-0.5) + small L2 fee, ~10 min. Fast fallback: Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (live code 680 B) or CEX ETH-withdrawal to Arbitrum (minutes; fixed fee ~$0.5-5). Live LiFi quote returned HTTP 429 (rate limited), so exact fee/time/min are **UNVERIFIED** (`evidence/bridge_quotes.json`).
- **Gas token acquisition:** none needed beyond ETH; the same ETH is both funding and gas. For a fresh wallet, depositing ~$0.50-1 of ETH via canonical/fast bridge covers all gas with margin.
- **Target→ETH repatriation:** claim yields SYX, which has **no DEX pair or bridge/listing** found; there is no swap route to ETH. Even if sold OTC, on-chain route would be SYX→WETH (no pool exists) → bridge/CEX. Canonical Arbitrum→Ethereum withdrawal take ~7 days; fast bridge/CEX costs >$0.5. **Net repatriable value $0.** Because the asset cannot be exited economically, this is a NO-GO independent of gas.
- **Fallbacks:** canonical bridge ↔ Across/CEX for ETH; for SYX there is no fallback market — if a pool is created later, use it only after re-quoting and re-pinning code/state.

## 3. Private mempool / front-running

- **Target chain ordering:** Arbitrum One has a private sequencer mempool — pending transactions are not broadcast/gossiped like Ethereum, are ordered by the sequencer (PGA/arrival rules), and visible only once sequenced (Arbitrum docs; Chainstack docs note L2 sequencer chains have no public mempool). There is no canonical Flashbots Protect/MEV Blocker Arbitrum endpoint confirmed; Alchemy/QuickNode/Chainstack offer MEV-protected Arbitrum RPC endpoints (provider/account-specific, use `${PRIVATE_RPC_URL}` env).
- **Exact submission command:** `PRIVATE_RPC_URL=<mev-protected-arbitrum-rpc> PRIVATE_KEY=<env> CONFIRM_BROADCAST=YES ./run.sh --broadcast` (or `cast send` via `submit.sh` with `--rpc-url "$PRIVATE_RPC_URL"`). Never submit through an RPC that sells flow if you care about copying.
- **Copycat analysis:** `claimUnlocked([reqId])` is one atomic call; a watcher who sees calldata before sequencing can copy it with their own address and receive the 10,000 SYX, leaving you nothing. Arbitrum's sequencer hides pending txs, but a provider can see it; use an MEV-protected RPC. Because the stolen asset has $0 realizable value at pin, a copycat gains nothing of value except griefing; your worst-case loss is gas (~$0.004-0.01) and if you bridged ETH, the bridge fee (~$0.1-0.5).

## 4. Flashloan feasibility

Mandatory hypotheses tested (raw reads in `evidence/live_state_arbitrum.json`, `evidence/lender_liquidity_arbitrum.json`, `evidence/lender_summary.json`):

1. **Atomic flashloan of required asset:** **unnecessary / not applicable** — required principal is **0**. `claimUnlocked(bytes32[])` needs only `msg.sender` and an existing requestId; it pulls no tokens from caller and has no callback. A flashloan would add deployment/callback gas on top of the 116k-gas call with no benefit.
2. **Flashloan of the profit asset (SYX) / acquisition-only flashloan:** **impossible / pointless** — no lender has SYX: Balancer V2 Vault Arbitrum `0xBA12222222228d8Ba445958a75a0704d566BF2C8` SYX balance = **0** wei; Aave V3 Pool Arbitrum `0x794a61358D6845594F94dc1DB02A252b5b4814aD` `getReserveData(SYX)` returns all-zero reserve (inactive; aToken/debt = 0x0), `FLASHLOAN_PREMIUM_TOTAL()` = 5 bps; all checked DEX pools have zero SYX liquidity. Even a hypothetical SYX flashloan would require repaying SYX, and there is no market to convert SYX to repay in another asset; no profit.
3. **LP/receipt/PT token flashloan:** **not applicable** — the claim does not require esSYX/LP/receipt tokens. `esSYX` itself is the escrow receipt and is non-transferable except by `AUTHORIZED_SENDER`; flashing it would not help claim another user's request.
4. **Flashloan + collateralized loop:** **not applicable** — no collateral/loop exists; claim is a one-shot transfer from escrow; and the asset has no price.
5. **Cross-chain/non-atomic variant:** **not needed** — claim is atomic in one transaction and already matured (requestTime 1695435176 + 15,552,000 = 1710987176 << pin timestamp 1798142744). No lock, no wait, no oracle/keeper. Cross-chain funding is only for gas (ETH on Arbitrum).
6. **Final determination:** `flashloan_feasible=false`, provider `none`, fee $0; capital is dust/zero principal; profit realizable $0, so any flashloan fee/gas is value-destructive.

## 5. Minimum capital and loopability

- **On-chain minimum capital:** principal **0**; only gas. Measured `claimUnlocked` internal gas = 116,336; with 21,000 intrinsic + ~5,000 calldata ≈ **142,336 gas**. At pin gas price `20,056,000 wei` (0.020056 gwei): `142,336 × 20,056,000 = 2,854,690,816,000 wei = 0.000002855 ETH ≈ $0.00437` (ETH $1,530.66 CoinGecko at check). Arbitrum L1 data fee is small/UNVERIFIED (<~$0.002). On-chain-only min ≈ **$0.005**.
- **All-in from ETH treasury:** adding L1 ETH→Arbitrum deposit gas/fast-bridge fixed cost (~$0.1-0.5) gives practical all-in min capital **~$0.50** (canonical L1 deposit gas dependent; LiFi quote UNVERIFIED). **Fits $500** with ~$499.50 unused, but there is no revenue.
- **Loopability:** **not loopable.** There is exactly one historical `UnlockRequested` request; after claiming, `unlocked(reqId)=0`, `claimed=10,000e18`, and no other request exists (`unlockRequestCount(victim)=1`; full log scan found 1 event). No future request can be manufactured without burning esSYX and waiting 180 days (and the attacker has no esSYX, which is non-transferable). One-shot.

## 6. Maximum profit and siblings

- **Optimized size against live exit liquidity:** there is **no exit liquidity**. Live pool checks: Uniswap V3 factory `0x1F98431c8aD98523631AE4a59f267346ea31F984` `getPool(SYX,WETH,fees 100/500/3000/10000)` all `0x000...0`; Uniswap V2 factory `0xf1D7CC64Fb4452F05c498126312eBE29f30Fbcf9` `getPair(SYX,WETH)=0x0`; SushiSwap V2 `0xc35DADB65012eC5796536bD9864eD8773aBc74C4` = 0x0; Camelot V2 `0x6EcCab422D763aC031210895C81787E87B43A652` = 0x0. Dexscreener token endpoint returned `{"pairs":null}`; GeckoTerminal 404. `EscrowedSYX` holds all 10,000,000 SYX supply. **Max realizable USD = $0**; theoretical in-kind theft = 10,000 SYX = 0.1% supply, but 10,000 × $0 = $0.
- **Sibling/overlap table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Victim request `0xfc2b...05f4` (the only request) | Arbitrum | EscrowedSYX `0xd4b3...8888` | 10,000 SYX; $0 exit | $0 (0.1% supply in-kind) | LIVE, fork-proven at 536383473 | `live_state_arbitrum.json`, `forge_fresh_fork.log` |
| Other unlock requests | Arbitrum | EscrowedSYX | none exist (full log scan 1 event) | 0 | none | `live_state_arbitrum.json` |
| `SyntheX.claimReward` esSYX over-allocation (dossier-scoped secondary) | Arbitrum | SyntheX/Pools | esSYX non-transferable; no market | $0 | not extractable in USD | dossier + source review; not re-forked (no exit) |
| SYX DEX pools (Uni V3/V2, Sushi, Camelot) | Arbitrum | factories above | all zero | 0 | no market | `live_state_arbitrum.json` |
| Other SynthEx deployments | other chains | none found in campaign evidence/creations (deployer `0xc98f...` Arbitrum only) | n/a | 0 | UNVERIFIED cross-chain scan, no indication of other deployment | wave_25 creations.json |
| Duplicate check | all 223 dossiers / prior EX-01..83 | `pocs/INDEX.csv` contains only EX-176 for SynthEx/SYX; no prior execution report for SynthEx | n/a | n/a | no overlap/duplicate | `pocs/INDEX.csv`, reports listing |

- **What caps total:** absence of any buyer/exit; the entire supply sits in escrow, and no DEX/bridge listing was found. No sibling with realizable value was found.

## 7. Timing, locks and maturity

- **Gate:** request maturity `requestTime 1695435176 + lockPeriod 15,552,000 = 1710987176` (2024-03-21T? UTC). Pin timestamp is 1798142744, so the request is fully matured and unlocked (`percentUnlock` capped at SCALER; `unlocked(reqId)=10,000e18`). No keeper/oracle/victim action is required; `claimUnlocked` is permissionless.
- **Execution window:** any block now. No >24h lock: `maturity_days=0`, `maturity_date=""`. Cannot manufacture extra value by waiting; no victim action needed.
- **Calendar:** T0 = now (any block) → call `claimUnlocked([reqId])` in one tx → immediately hold 10,000 SYX → no exit/ repatriation (no market). If a future listing appears, T_listing → sell/OTC → bridge/CEX (gas + bridge cost still applies).
- **Shorten/bypass:** maturity already passed; no way to create value from the token without an external market.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: bug fixed/upgraded/paused before execution | L | H (removes claim) | Preflight code lengths/hashes, impl slot, `paused()`, request state; fork reproduce immediately before broadcast | Low; admin Safe/L1 admin held externally, no upgrade at pin |
| Smart contract: wrong requestId / already claimed / state changed | L | M | Preflight checks `claimed==0`, `unlocked>0`, requestId derived from victim,0, escrow balance | Low |
| Smart contract: token behavior (SYX non-standard/transfer fee/paused) | L | M | SYX is verified ERC20X; fork transfer succeeds exactly 10,000e18; no fee observed | Low |
| Market: no exit / zero liquidity (decisive) | H | H | Verified zero pools across 4 venues + APIs + 100% supply in escrow; do not execute economically | **High — blocking**; realizable $0 |
| Market: potential OTC price not observable | M | M | No verifiable bid; count $0 per evidence standard; re-check only if listing appears | High; not bankable |
| Execution: RPC failure/nonce/key handling | M | L | Dry-run, preflight chain id/code hash, env-only key, `--slow`, one tx | Low; worst-case loss gas |
| MEV/front-running: copycat takes request from public mempool/RPC | M | L (value $0) | Arbitrum private sequencer mempool + MEV-protected RPC; atomic single tx; worst-case loss gas | Low economic impact |
| Bridge/funding: ETH→Arbitrum delay/fee, wrong chain | M | L | Canonical Delayed Inbox or fast bridge; verify chain id 42161; do not fund more than gas | Low; fixed fee ~$0.1-0.5 |
| Regulatory/legal: SYX could be deemed security; claiming victim property may be unlawful | M | M | Do not execute; gift/restitution to victim if ever claimed; legal review | Moderate; not relevant at $0 |
| Counterparty/admin: Safe/L1 admin upgrade, SyntheX governance | L | H | Monitor EIP-1967 impl slot and code hash in preflight | Low within execution window |
| Timing: none; maturity long passed | L | L | Re-check `block.timestamp >= requestTime+lockPeriod` in script | None |

- **Worst-case loss:** ~$0.004-0.01 gas (if funded on Arbitrum) or ~$0.1-0.5 bridge fee + gas if funding from Ethereum treasury; principal 0; no collateral lock. Not only upside: the "upside" is $0, so expected value is negative gas.

## 9. Execution package

- **Files:** `broadcast/ClaimUnlocked.s.sol` (guarded Foundry script), `broadcast/run.sh` (preflight + dry-run default + explicit `--broadcast`/`CONFIRM_BROADCAST=YES` gate + optional `PRIVATE_RPC_URL`), `broadcast/submit.sh` (unsigned tx path), `broadcast/unsigned_txs.json` (claim calldata template), `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted). Script reads `PRIVATE_KEY` from env; dry-run generates an ephemeral key and never prints it.
- **Commands:** (`cd` into `broadcast/`)
  - Dry-run: `export RPC_URL=https://arb1.arbitrum.io/rpc; ./run.sh`
  - Broadcast (explicit confirmation only): `export PRIVATE_KEY=<env>; export PRIVATE_RPC_URL=<mev-protected-arbitrum-rpc>; CONFIRM_BROADCAST=YES ./run.sh --broadcast`
  - Unsigned: `TX_JSON=./unsigned_txs.json ./submit.sh` (edit `from` first); broadcast with `CONFIRM_BROADCAST=YES ./submit.sh --broadcast`
- **Preflight checks / abort conditions:** chain id 42161; proxy code 680 B, impl 22,002 B, impl code hash `0x75aee1...1ab49`, SYX proxy 680 B; `paused=false`; `getRequestId(victim,0)==REQ`; request `amount=10,000e18`, `claimed=0`, `block.timestamp>=requestTime+lockPeriod`; `unlocked>0`; escrow SYX balance >= claimable; totalSupply 10,000,000e18; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`. Any mismatch aborts.
- **Expected output:** logged sender, `claimable_syx_wei=10000000000000000000000`, `syx_total_supply_wei=10000000000000000000000000`, after `sender_syx_after_wei=10000e18`, `escrow_syx_after_wei=9990000e18`, `unlocked_after_wei=0`; dry-run log saved at `evidence/broadcast_script_dryrun.log`. Simulation evidence: `evidence/fork_test.sol` + `evidence/forge_fresh_fork.log` (fresh fork passes theft + negative controls).
- **Private-mempool submission command:** `PRIVATE_RPC_URL="${PRIVATE_RPC_URL}" PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES ./run.sh --broadcast`; or `cast send <to> <data> --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" --chain 42161 --async` via `submit.sh`.
- **Rollback/exit plan:** claim is atomic and stateful only on success; on revert nothing changes. On success you hold 10,000 SYX; nothing to approve/transfer; no on-chain exit exists at pin. If a future listing appears, sell/transfer from your own wallet. No rollback needed; do not broadcast as an economic action (NO-GO).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The dossier finding is a true positive as a permissionless property-theft bug: at fresh pin 536383473 the victim's 10,000 SYX claim is unclaimed/mature, code unchanged, and a fork proves any caller receives exactly `10,000e18` SYX. However, the decisive blocker is economic/exit: **no observable DEX, bridge or marketplace exists for SYX** (all major Arbitrum DEX factories zero; Dexscreener null; GeckoTerminal 404; escrow holds 100% supply), so **gross realizable value is $0 and net after gas is −$0.0044** (or worse after bridge funding). $0 < $5 floor. Flashloan is unnecessary (0 principal) and impossible for SYX (no lender liquidity); not loopable (one request). Confidence HIGH because code/state/fork/market reads are all live and consistent. What would change the verdict: a verifiable liquid SYX market/OTC bid, token bridge/listing, or protocol redemption route with >$5 net for 10,000 SYX (then re-run economics incl. exit slippage/gas/bridge and re-pin code/state). No duplicate sibling; no prior EX report overlaps.

## 11. Evidence index

- `evidence/live_state_arbitrum.json` — full raw RPC responses at pin 536383473 (block header/hash/time/gas price, proxy/impl code + hashes, EIP-1967 slots, all `eth_call` state, UnlockRequested log scan, DEX factory reads).
- `evidence/fork_test.sol` — fresh fork reproducibility + negative controls (wrong requestId reverts, second/victim claim gets 0, unmatured warped claim reverts, pause reverts).
- `evidence/forge_fresh_fork.log` — fork run output at 536383473 (`gas_claimUnlocked=116336`, attacker SYX 10,000e18, reserved 0, escrow 9,990,000e18, unlocked 0).
- `evidence/source_verified.md` — live code/hash table, verified source excerpt, request details, guards.
- `evidence/market_queries.json` — Dexscreener (`pairs:null`) and GeckoTerminal (404) raw responses; on-chain pool-zero reads live in `live_state_arbitrum.json`.
- `evidence/lender_liquidity_arbitrum.json` — Balancer Vault SYX balance 0, Aave V3 SYX reserve inactive/premium 5 bps raw reads.
- `evidence/lender_summary.json` — flashloan hypothesis matrix and conclusion.
- `evidence/calculations.json` — arithmetic (gas, net, min capital, market flags).
- `evidence/bridge_quotes.json` — bridge contract code checks and LiFi 429 attempt.
- `evidence/broadcast_script_dryrun.log` — dry-run of `broadcast/run.sh` (no broadcast).
- `evidence/unverified.md` — exact UNVERIFIED items: exact L1 data fee wei, live bridge fee quote (LiFi 429), off-chain OTC valuation, byte-level compiler match (runtime hash + fork behavior verified instead).
