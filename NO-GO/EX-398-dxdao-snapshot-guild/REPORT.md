# EX-398 — DXdao DXD Guild (`SnapshotERC20Guild`) — Gnosis

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:37:20Z (Gnosis pin 50049288; later recheck 50050055 at 05:42:45Z)
**Dossier:** `extractables/conditional/EX-398-dxdao-snapshot-guild.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed Gnosis DXD Guild `0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE` still has both bugs: `SnapshotERC20Guild` measures proposal thresholds against `totalLocked` (only 0.071 xDXD) rather than total supply (525.017560919 xDXD), and the old `PermissionRegistry` `0xAdCdEfa459168443b3667C2482ED8ECA8D1f2093` allows a value-bearing call with selector `bytes4(0)` to skip the per-recipient check under the global native cap (10,000 xDAI). At fresh pin 50049288, buying and locking the minimum `71,000,000,000,000,001` wei xDXD costs `0.046155665326619848` xDAI and gives `71,000,000,000,000,001` voting power against execution threshold `71,000,000,000,000,000`; a one-call proposal with `data=0x00000000` and `value=2,049,985,300,000,000,000` drains the entire guild native balance. Fresh fork proof PASSES (concrete exploit gas 1,394,720; 1,000-run fuzz PASS; Balancer V2 zero-fee flashloan PASS).

Economics: gross drain **2.0499853 xDAI = $2.049995**; immediate local net **2.003829634673380152 xDAI ($2.00384)**; after the 14,400s lock expires and xDXD is sold back, local max **2.049756185934224726 xDAI ($2.04977)**. All-in ETH-treasury full-cycle route (0.005 ETH via Relay -> xDAI -> exploit -> Relay back to ETH) nets **$1.8074** at ETH $1571.03. **NO-GO — `no_go`:** one-shot profit is below the $5 threshold (and gross itself is only ~$2.05), no loop/recurring inflow exists, and the dossier's $1.995 headline omitted bridge/token-recovery economics and used stale pair reserves.

## 1. Dossier re-derivation against live state

### 1.1 Code, addresses and pins

| Item | Dossier (pin 50035452, 2026-12-29T08:59:50Z) | Fresh pin 50049288 (2026-12-30T04:37:20Z) | Status |
|---|---|---|---|
| Chain | Gnosis 100 | Gnosis 100 | ok |
| DXD Guild | `0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE` | same; runtime 21,444 bytes; keccak `0xa6fb0147a0a35f1c60b44cd2b68bff18cd42d1b32069f07a767b33b80a480032`; sha256 `fd86767b9c7d80f075f7f88d2660348bbb0b36597872d80d4bf2292e7b393fa2` | unchanged; codehash verified |
| Guild native xDAI | `2,049,985,300,000,000,000` wei | `2,049,985,300,000,000,000` wei | unchanged |
| Guild WXDAI | `50,000,000,000,000,000` wei | `50,000,000,000,000,000` wei | unchanged; no transfer permission |
| xDXD token | `0xb90D6bec20993Be5d72A5ab353343f7a0281f158` | same; totalSupply `525,017,560,919,008,656,089`; guild balance 0 | ok |
| TokenVault | `0xcA85D6f8eDc4CEc0E92D3D4bE74aF569B5786eF6` | same; xDXD `71,000,000,000,000,000` wei | unchanged |
| PermissionRegistry | `0xAdCdEfa459168443b3667C2482ED8ECA8D1f2093` | same; global `ethPermissions[guild][0][0x00000000]` = `valueTransferred=50,000,000,000,000,000`, onBlock `25700654`, valueAllowed `10,000,000,000,000,000,000,000` (10,000 xDAI), fromTime `1672347741`; per-recipient WXDAI `a9059cbb` = 0; getERC20Limit(guild,WXDAI)=0 | live |
| Guild params | `totalLocked 71e15`, `lockTime 14400`, `proposalTime 300`, `timeForExecution 3600` | identical; votingPctCreation 500, votingPctExecution 5000, activeProposals 4/10, totalMembers 3, totalProposals 17, currentSnapshotId 18 | live |
| DXswap pair | `0xC0089390a8969330600bD9545897Dc8eb490Ef88`; reserves xDXD `408,758,253,698,891,726` / WXDAI `224,104,162,769,603,911` | same pair; reserves xDXD `413,125,503,139,819,717` / WXDAI `221,741,649,741,041,957` | **changed by market trades**; spot 0.53675 WXDAI/xDXD |
| Pins | block 50035452 (`0x14048262...09141d1b`, 08:59:50Z) | block 50049288 (`0x60551dc130ecd897eec3248625d9873ce8a05ed9caa89861470fd420572342a6`, 04:37:20Z); later 50050055 hash `0x2b6f74d2...ce98c0d` at 05:42:45Z | fresh |

### 1.2 Bug path in deployed code

- `SnapshotERC20Guild.lockTokens(uint256)` is permissionless and increments `totalLocked`; `tokensLocked[msg.sender].timestamp = block.timestamp + lockTime` (14,400s). `createProposal` requires `votingPowerOf(msg.sender) >= getVotingPowerForProposalCreation()` where `getVotingPowerForProposalCreation() = totalLocked * 500 / 10000` (5%).
- `endProposal` requires a winning option totalVote `>= getVotingPowerForProposalExecution(snapshotId) = totalLockedAt(snapshot) * 5000 / 10000` (50%). With initial totalLocked `T = 71,000,000,000,000,000` wei, attacker locks `L = T + 1`: new total `142,000,000,000,000,001`, execution threshold `floor(142,000,000,000,000,001*5000/10000) = 71,000,000,000,000,000`, attacker voting power `71,000,000,000,000,001 >= threshold`; creation threshold `7,100,000,000,000,000` is trivially passed.
- `endProposal` loops proposal calls; it calls `permissionRegistry.setETHPermissionUsed(address(this), to[i], bytes4(first4bytes), value[i])`. In deployed `PermissionRegistry.setETHPermissionUsed`, when `valueTransferred > 0` it charges only the global permission `ethPermissions[from][address(0)][bytes4(0)]`; then if `getETHPermission(from,to,functionSignature).fromTime == 0` it reverts only when `functionSignature != bytes4(0)`. A proposal with `data = hex"00000000"` has `bytes4(0)` and bypasses the missing per-recipient permission; the call then executes `attacker.call{value: guildNative}(0x00000000)` and sends the entire native balance to the attacker EOA.
- PermissionRegistry state confirms the global native cap (10,000 xDAI, active since 2023) and **no** WXDAI transfer permission (`ethPermissions[guild][WXDAI][0xa9059cbb]` all zero; `getERC20Limit(guild,WXDAI)=0`), so the 0.05 WXDAI balance is not reachable this way. Non-zero selector control `setETHPermissionUsed(guild,WXDAI,0xa9059cbb,0)` reverts/denied on fork; `bytes4(0)` control succeeds.

### 1.3 Fresh fork proof

`broadcast/test/Ex398Fork.t.sol` at Gnosis pin 50049288 (public RPC):
- `testExploitDXDGuildNativeDrainAtFreshPin()` PASS, gas 1,394,720: logs `guildNativeBefore 2049985300000000000`, `totalLockedBefore 71000000000000000`, `lockAmount 71000000000000001`, `wxdaiIn 46155665326619848`, `totalLockedAfter 142000000000000001`, `executionThreshold 71000000000000000`, `creationThreshold 3550000000000000`, `votingPowerAtSnapshot 71000000000000001`, `guildNativeAfter 0`, `attackerNativeProfit 2003829634673380152`.
- `testFuzz_lockAmountAboveHalfDrains(uint256)` PASS 1,000 runs (lock amounts `71e15+1 .. 100e15` all profitable and cross threshold).
- `testBalancerFlashLoanZeroFeeAtFreshPin()` PASS: Balancer V2 Vault holds `156,210.200323233140745137` WXDAI at pin, flash loan `46,155,665,326,619,848` WXDAI fee `0`, repaid same tx.

### 1.4 Difference table (dossier vs live)

| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| Pair reserves | xDXD `408,758,253,698,891,726` / WXDAI `224,104,162,769,603,911` at 50035452 | xDXD `413,125,503,139,819,717` / WXDAI `221,741,649,741,041,957` at 50049288 | **Trades moved reserves** (+1.07% xDXD, -1.05% WXDAI); quote changes. |
| xDXD acquisition | 0.08 xDXD for `54,697,576,894,755,072` wei | min lock 0.071000000000000001 xDXD for `46,155,665,326,619,848` wei; 0.08 now `53,411,431,854,490,430` wei | Dossier used suboptimal 0.08 lock and stale reserves; min-lock optimization lowers capital by 0.00854 xDAI. |
| Native profit | `1,995,287,723,105,244,928` wei (=2.0499853−0.0546976) | Immediate min-lock net `2,003,829,634,673,380,152` wei; 0.08 at fresh reserves immediate `1,996,573,868,145,509,570` wei; with 4h xDXD recovery/sellback max `2,049,756,185,934,224,726` wei | Dossier omitted post-lock token recovery and used stale pair; headline net differs. |
| Total supply ratio | "xDXD is 0.0135% of total supply" | pair xDXD `413,125,503,139,819,717` / totalSupply `525,017,560,919,008,656,089` = **0.0786879%** | Dossier ratio ~5.8× too low (minor analytical error). |
| Runtime code size | "42,890 bytes" | `eth_getCode` length = **21,444 bytes** (42,888 hex chars + 0x prefix = 42,890 chars) | Dossier reported hex-character count as bytes; sha256 matches exactly. |
| Economics / bridge | "Net +1.995 xDAI before gas; no flashloan required" | Local max 2.049756 xDAI ($2.0498); all-in full-cycle ETH treasury net **$1.8074** after Relay funding+repatriation | **Dossier omitted cross-chain funding/repatriation and <$5 gate**; verdict flips to NO-GO. |
| Gate/classification | conditional, EXTRACTABLE/HIGH | Bug still live and permissionless; only 300s proposalTime + optional 4h lock; 4/10 active proposals | Mechanism verified; economic verdict is NO-GO. |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live Relay API quotes (saved in `evidence/bridge_quotes.json`; fetched 2026-12-30T05:38–05:46Z; ETH $1571.03 at 05:43:46Z):
- **ETH -> Gnosis:** Relay quote chain 1 -> 100 native ETH -> native xDAI: `0.005 ETH` -> `7.771869210221936207 xDAI` (~3 s; quote totalImpact −$0.088316 / −1.12%; gas+relayer fees ~0.000111 ETH). This is far more than the 0.04616 xDAI needed; smaller quotes possible but fixed Relay fees make dust bridging inefficient. Fallback: **xDai Bridge** `eth:0x4aa42145Aa6Ebf72e164C9bBC74fbD3788045016` <-> `gno:0x7301CFA0e1756B71869E93d4e4Dca5c7d0eb0AA6` (USDS/DAI -> native xDAI, ~30 min finality wait, 4-of-7 validator multisig, 8-of-15 governance); or CEX xDAI withdrawal. Note **Omnibridge** `eth:0x88ad09518695c6c3712AC10a214bE5109a655671` <-> `gno:0xf6A78083ca3e2a662D6dd1703c939c8aCE2e268d` handles ERC20s; bridging DAI via Omnibridge does **not** mint native xDAI (Gnosis docs 2026-11-16).
- **Gnosis -> ETH:** Relay quote chain 100 -> 1 WXDAI -> native ETH: `2.049756185934224726 WXDAI` -> `0.00127852645299817 ETH` (~4.5 s; quote totalImpact −$0.056524 / −2.76%); at ETH $1571.03 this is **$2.0086**. Wrap native xDAI to WXDAI first (`WXDAI.deposit`; gas negligible). Full-cycle quote: 0.005 ETH -> `9.821625` xDAI (funding + net after exploit/token recovery) -> `0.006150473954951994 ETH` ($9.66245); input 0.005 ETH = $7.85515 -> **all-in treasury net $1.8074**. Fallback: xDai Bridge xDAI -> USDS/DAI on Ethereum (~30 min, same validator trust) or CEX deposit/withdraw (minimum/KYC).
- **Gas token acquisition:** Relay delivers native xDAI directly; fallback xDai bridge mints native xDAI. Gas on Gnosis is negligible: at pin gas price ~0.00259 gwei, exploit gas 1.39M costs ~0.00000361 xDAI ($0.0000036); even at 100 gwei it would be ~$0.14.
- **Net repatriated value:** gross $2.049995, local max $2.04977, all-in full-cycle treasury **$1.8074** — still far below $5. If only bridging net profit and keeping leftover funded xDAI on Gnosis, net after funding+profit-bridge fees is ~$1.93–$2.01; either way < $5.

## 3. Private mempool / front-running

- **Gnosis EVM private route:** Gnosis Chain has **no permissionless Flashbots Protect/builder private relay** default comparable to Ethereum mainnet; transactions are submitted to validator/sequencer RPC endpoints. Set `PRIVATE_RPC_URL` to a direct validator/private-tx endpoint from your provider/node (or a private-tx service that supports Gnosis) and submit via `PRIVATE_RPC_URL=... CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398 PRIVATE_KEY="$PRIVATE_KEY" STEP=open ./submit.sh --send`. Do not broadcast through a broad public mempool.
- **Copycat/front-running:** The exploit is non-atomic (300s proposal window). A searcher seeing the `open` (xDXD purchase + lock) or `propose` tx could try to acquire more xDXD and lock a competing majority. Barriers: pair has only ~0.413 xDXD total, pushing size moves price sharply; attacker must buy/lock >50% of totalLocked and race within the same 300s `proposalTime` (plus `timeForExecution=3600s`). Critically, `endProposal(proposalId)` is permissionless but executes the proposal's stored `to[0]=attacker` call paying the native xDAI to **the attacker EOA**, so a searcher calling it cannot redirect funds; they only pay gas for the attacker. A competing proposal that drains first would leave the attacker's xDXD locked but recoverable after 14,400s; worst-case loss is gas + ~0.00023 xDAI round-trip slippage/swap fee (~$0.05 including funding costs), not the principal.
- **Mitigation:** private/direct validator submission, preflight immediately before each step, minimum lock `totalLocked+1`, execute `end` promptly after proposalTime expires (before endTime+3600s).

## 4. Flashloan feasibility

Final determination: **unnecessary** (capital is dust: `0.0461556653` xDAI ≈ $0.04616). Every hypothesis tested with live numbers (`evidence/flashloan_liquidity.json`):

1. **Atomic flashloan of required asset (WXDAI/xDAI to acquire xDXD):**
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: live WXDAI balance at pin `156,210.200323233140745137` WXDAI; `getFlashLoanFeePercentage()` = 0. **Fork-tested at 50049288**: borrow `46,155,665,326,619,848` WXDAI, fee `0`, same-tx repayment exact, receiver callback PASS (`testBalancerFlashLoanZeroFeeAtFreshPin`). Repayment path: transfer amount back to Vault in `receiveFlashLoan`.
   - **Aave V3 Gnosis Pool** `0xb50201558B00496A145fE76f7424749556E326D8`: `FLASHLOAN_PREMIUM_TOTAL()=5` bps; WXDAI aToken `0xd0Dd6cEF72143E22cCED4867eb0d5F2328715533` holds `263,636.112112695598313232` WXDAI liquidity at pin. Fee on `46,155,665,326,619,848` = `ceil(amount*5/10000) = 23,077,832,633,310` wei = `0.0000230778` WXDAI ($0.0000231); repayment `46,178,742,899,253,158` wei via `approve(pool, amount+premium)` in `executeOperation`.
   - Economics: Balancer fee 0; Aave fee $0.0000231. Borrowing cannot complete the exploit atomically: `lockTokens` locks xDXD for 14,400s and `endProposal` requires `block.timestamp > endTime = creation + 300s`. A same-tx flashloan of WXDAI would be swapped into locked xDXD and cannot be repaid from exit proceeds in that tx unless the borrower already holds equivalent WXDAI. No benefit over dust capital.
2. **Acquisition-only flashloan:** Not atomic-feasible for the same reason: acquire xDXD -> lock -> proposal requires 300s + token unlock 14,400s; no same-tx repayment source. Best funding is own `0.0461556653` xDAI dust.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT or lending market for xDXD; the pair LP token represents reserves only and does not grant borrowable xDXD; Aave/Balancer have no xDXD reserve.
4. **Flashloan + collateralized loop:** Not applicable — no xDXD lending market/collateral loop; one-shot treasury balance, no recurring yield.
5. **Cross-chain / non-atomic variant:** Atomic impossible due 300s proposal + 14,400s lock; best funding is 0.0461556653 xDAI held locally or bridged via Relay/canonical xDai Bridge. No cross-chain atomic substitute.

`flashloan_feasible=false` (not needed; feasible lenders exist but cannot span the time lock and add no economics), `flashloan_provider` explained above, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** local principal `46,155,665,326,619,848` wei xDAI = `0.0461556653` xDAI ($0.046156) + gas `~1.39M * 2,591,019 wei = 0.00000361 xDAI` = **0.0461593 xDAI ≈ $0.04616**; optional 4h xDXD sellback not needed for initial execution. From a cold ETH treasury using the live Relay 0.005 ETH quote, peak outlay is `0.005 ETH = $7.855` (7.77 xDAI delivered; much more than needed; exact minimal quote lower). Both are vastly under the **$500 budget** (shortfall none; ~108× and ~64× headroom). No flashloan fee, no token acquisition beyond xDXD pair swap, no bridge min blocking.
- **Loopability: not loopable (`loops=0`).** Binding constraint: fixed guild native balance `2,049,985,300,000,000,000` wei; after `endProposal` guild native is 0, proposal state Executed, `activeProposalsNow` decremented. No recurring inflow/emission/epoch; only a new unrelated deposit could replenish. Profit per pass = local max ~$2.0498 (all-in ~$1.81); cumulative max = one pass; decay = 100% after drain; stop condition = guild native balance 0. Token lock expiry after 14,400s (4h) only recovers ~0.04593 xDAI of xDXD value; it is not a repeatable yield.

## 6. Maximum profit and siblings

- **Live-state max extractable:** guild native `2,049,985,300,000,000,000` wei = **$2.049995 gross**; acquisition+optional sellback round-trip loses `229,114,065,775,274` wei = 0.000229 xDAI; local max = **$2.049766**. Bridge/repatriation full-cycle net = **$1.8074**. Size cannot exceed guild native balance; WXDAI 0.05 unreachable (no permission/limit); native path global cap 10,000 xDAI not binding. Arithmetic in `evidence/calculations.json` / `.md`.
- **Sibling table** (`evidence/siblings_scan.json`):

| Target | Chain | Address | TVL / live liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| DXD Guild `SnapshotERC20Guild` (target) | Gnosis | `0x99Fa0131...f10BE` | 2.0499853 xDAI + 0.05 WXDAI; vault 0.071 xDXD | **$2.0498 gross / $1.81 all-in** | Live, fork-proven at 50049288 |
| `SnapshotRepERC20Guild` 0x277383... | Gnosis | `0x27738372381c69baee8efd832efa097295418b1b` | 1,450 WXDAI + 0 native (live pin) | $0 | Non-transferable SnapshotRep reputation token; codehash `0xec75e00a...`; not attacker-acquirable (VoiceGuild 1450 WXDAI per dossier) |
| `SnapshotRepERC20Guild` 0xfd40F8... | Gnosis | `0xfd40F8ab40f21f99810E0A060BDc49d082Ce23D5` | 0.08 xDAI + 49 WXDAI (live pin) | $0 | Same non-transferable rep guild family |
| `SnapshotRepERC20Guild` 0x3f8427... | Gnosis | `0x3f842726188FcD932d43bcA291be28138228e6D9` | 0.64 xDAI + 0.7378 WXDAI (live pin) | $0 | Same non-transferable rep guild family |
| Gnosis guilds `0xa379e0...`, `0xEef224...`, `0x0Fe782...` | Gnosis | see addresses | 0 native / 0 WXDAI / 0 xDXD | $0 | Empty/non-transferable rep |
| Ethereum controller/avatar/DXD proxy + legacy locks | Ethereum | avatar `0x519b...`; DxLockEth4Rep `0x27ab...` (0.101 ETH), `0xe398...` (0.305223 ETH) | 0.406223 ETH in legacy locks; controller sole active Safe `0x4942...` (6/14) | $0 | `release`/`redeem` pay only recorded locker/beneficiary; owner/role gated; live balances verified at pin 26740779 |
| Arbitrum controller + 9 WalletSchemes | Arbitrum | controller `0xdB0015...` | 9 active WalletSchemes | $0 | WalletScheme proposals require reputation-positive vote; boostedVoteRequiredPercentage=0 still winningVote starts NO; no active signaled proposals (dossier log replay) |
| Other same-code `SnapshotERC20Guild` | Ethereum/Gnosis/Arbitrum | sha256 `fd86767b...` unique to target per 95-deployment map | n/a | $0 | No other deployment of exact DXD Guild family found |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-398 for DXDao/Gnosis `0x99Fa...`; no prior EX-01..EX-223 report for DXdao/DXD Guild; no overlapping GO. Dossier is unique target.

## 7. Timing, locks and maturity

- **Gate:** `createProposal` opens immediately once attacker locks `totalLocked+1`; `proposalTime=300` seconds; `endProposal` is permissionless after `endTime` and must be called before `endTime + timeForExecution` (3,600s) or proposal becomes Failed. `activeProposalsNow=4 < maxActiveProposals=10`, so creation is open now. No victim/oracle/keeper required.
- **Lock:** `lockTokens` sets `tokensLocked[attacker].timestamp = block.timestamp + 14,400` (4h); the native drain does **not** require waiting for token unlock. Optional capital recovery via `withdrawTokens` after 4h, then sell xDXD back on the pair. Proposal wait 300s (0.0035 days), not >24h; no maturity-gated profit.
- **Dated execution calendar (UTC, relative to pin 2026-12-30T04:37:20Z):** T0 04:37:20Z preflight+open/propose (steps can be sent within minutes; at fresh live recheck pair reserves moved but script reads live) → vote immediately after proposal id → earliest `end` after T_create+301s (~04:42:20Z expected if first block) → native xDAI received in attacker EOA; optional token unlock at T_lock+14,400s (~08:37:20Z) → wrap/bridge to ETH via Relay (~4.5s). If first `end` misses `endTime+3600`, re-create proposal; no profit until drained.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: guild code upgrade/pause/guard or permission revocation before tx | L | H | Codehash `0xa6fb0147...` verified immutable/no pause; PermissionRegistry global permission `fromTime` and cap checked live; abort on any change | Low; immutable old contract |
| Smart contract: proposal timing missed / >3600s execution window | M | L | Preflight and `STEP=end` promptly after 300s; script pre-checks state; token recoverable after 4h if failed | Low; retry proposal if failed |
| Market/exit: xDXD pair reserve shifts or thin liquidity | M | L | Script reads live reserves and computes amountIn; abort if reserve <= lock; local max includes round-trip loss; pair at pin has 0.413 xDXD | Low; 0.046 xDAI dust |
| Execution: Gnosis gas spike/RPC failure/nonce/wrong step order | M | L | Dry-run fork test; gas price at pin 0.0026 gwei; script sequential steps with preflight; use private/direct RPC; abort on mismatch | Low; gas dust (<$0.14 even at 100 gwei) |
| MEV/front-run: copycat races majority lock/proposal | M | M | Direct validator private RPC; minimum lock; `endProposal` pays stored attacker EOA so third-party execution is harmless; worst case gas + round-trip ~$0.05, xDXD recoverable | Medium-low |
| Bridge: Relay route failure/min fee or xDai bridge 4-of-7 validator delay (~30 min) | M | L | Live Relay quotes saved; fallback canonical xDai Bridge/Omnibridge/CEX; profit small so any failure leaves xDAI recoverable locally | Low; treasury net <$5 |
| Regulatory/legal: governance takeover/drain legal characterization/KYC if CEX fallback | M | M | Self-custody, small value, lawful venue/jurisdiction; no CEX on primary path; not legal advice | Medium (informational) |
| Counterparty/admin: PermissionRegistry owner `0x7A33...` EOA or guild admin changes permissions | L | H | Preflight checks global permission still active and no WXDAI permission; owner is old deployer EOA, no pause; abort on change | Low |
| Token behavior: xDXD transfer fee/blacklist/rounding, WXDAI unwrap | L | L | Live ERC20 balance checks and pair swap proven on fork; WXDAI standard deposit/withdraw; xDXD fixed 18 decimals; quote adds 1e6 wei buffer | Low |
| Worst-case loss (no principal loss expected) | M | L | Cap wallet at 0.04616 xDAI + gas; xDXD locked but withdrawable after 4h; worst case gas + round-trip slippage ~$0.05 (or ~$0.30 incl bridge fees if cold treasury funded) | Low |

## 9. Execution package

- **Files:** `broadcast/script/Dxdao.s.sol` (guarded multi-step Foundry script), `broadcast/run.sh` (preflight + dry-run/guard), `broadcast/submit.sh` (wrapper), `broadcast/unsigned_txs.json` (unsigned calldata templates), `broadcast/test/Ex398Fork.t.sol` (fork proof/fuzz/flashloan), `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (unlisted), `broadcast/README.md`.
- **Commands:** see `broadcast/README.md` and §0 evidence. Dry-run: `cd broadcast && RPC_URL=<Gnosis RPC> ./run.sh` (no key/signing/broadcast; runs fork test at pin 50049288). Broadcast (NO-GO, review only): `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398 PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="<direct Gnosis validator/private endpoint>" STEP=open ./submit.sh --send`, then `STEP=propose`, fetch `PROPOSAL_ID`, `STEP=vote`, wait >300s, `STEP=end`.
- **Env vars (names only):** `RPC_URL`, `STEP`, `PROPOSAL_ID`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`. Keys read only from env; never printed; no key-bearing URLs in files.
- **Preflight:** chain 100; guild runtime keccak `0xa6fb...0032`; full state read (reserves, totalLocked, native, WXDAI, vault, active proposals, voting %, timing, global permission, WXDAI permission 0); sender >= amountIn+0.001 xDAI; private RPC chain 100.
- **Expected output:** dry-run 3/3 tests PASS and logs in `evidence/dryrun.log`/`fork_tests.log`; broadcast emits Creation event and `end` sends `2049985300000000000` wei to attacker, guild native 0.
- **Abort conditions:** any preflight mismatch, wrong chain, insufficient balance, missing `PROPOSAL_ID`, or proposal past `endTime+3600`; see README.
- **Private mempool:** normal `PRIVATE_RPC_URL` = direct Gnosis validator/private-tx endpoint; command shown above. No permissionless Flashbots builder relay default on Gnosis; submit directly to validator endpoint.
- **Rollback/exit plan:** if open fails, xDAI/WXDAI remains in EOA; if lock/proposal fails, xDXD recoverable via `withdrawTokens` after 4h; if end missed window, proposal Failed and recreate; if drain succeeds, wrap/bridge/repatriate per §2; no rollback of executed call. No transaction signed/broadcast by this work.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified numbers: gross guild native drain = `2,049,985,300,000,000,000` wei = **$2.049995**; immediate local net = **$2.00384**; local max after 4h xDXD sellback = **$2.04977**; all-in ETH-treasury full-cycle net = **$1.8074**. Every value is far below the **$5** GO threshold; the exploit is one-shot, not loopable; there is no recurring stream or maturity-gated repeat path. Bug itself is real and live (fresh fork PASS, fuzz PASS), but economics fail. What would change the verdict: guild native balance ≥ ~5 xDAI (e.g. any new deposit pushing balance ≥ $5), or substantially lower bridge/exit costs permitting >$5 net; re-run preflight/script at that state. Residual caveats for parent: dossier's profit/date/reserve numbers stale; do not count locked xDXD as immediate cash; all-in treasury net includes ~$0.0565 bridge impact.

## 11. Evidence index

- `evidence/pins.json` — dossier/fresh/later block headers (50035452, 50049288, 50050055) with hashes/timestamps/baseFee.
- `evidence/raw_rpc_reads.json` — 61 raw JSON-RPC eth_getCode/eth_call/eth_getBalance/eth_gasPrice responses at pin 50049288 (incl. dossier-pin comparison calls).
- `evidence/bytecode.json` — runtime sizes and keccak/sha256 for guild/token/WXDAI/pair/vault/permission registry.
- `evidence/live_state.json` — decoded live guild/pair/permission state.
- `evidence/calculations.json`, `evidence/calculations.md` — exact acquisition/drain/recovery/gas/Aave/Balancer/bridge arithmetic.
- `evidence/flashloan_liquidity.json` — lender addresses, balances, fee math, fork test result and all hypotheses.
- `evidence/bridge_quotes.json` — full Relay raw quotes (ETH->Gnosis native, Gnosis->ETH 2.049756/full cycle) + fallback bridge contracts.
- `evidence/exit_liquidity.json` — DXswap pair reserves/quote/sellback and native xDAI repatriation.
- `evidence/siblings_scan.json` — all sibling families/addresses/balances + duplicate check (416 INDEX.csv, prior reports).
- `evidence/fork_tests.log`, `evidence/dryrun.log` — fresh fork test output at 50049288 (concrete/fuzz/Balancer) and run.sh dry-run preflight 50050055.
- `evidence/negative_controls.txt`, `evidence/source_excerpts.txt` — controls and deployed PermissionRegistry/SnapshotERC20Guild code excerpts.
- `evidence/token_prices.json` — DefiLlama price snapshot timestamped 2026-12-30T05:43:46Z.
- `evidence/unverified.json` — no material unverified blocker; all core state/fork/bridge quotes verified.
