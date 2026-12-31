# EX-195 — Tivel Finance — zkSync Era

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:32Z (zkSync Era block **73,512,954**, hash `0x6f34f632…97a78d`)
**Dossier:** `extractables/executable_now/EX-195-tivel-finance-legacy-pool-free-collateral.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Tivel's legacy verified Pool `0x761b63F5800B2C1254021E99F3d0193710430048` still has the
cumulative-`accFee` free-collateral bug: at fresh zkSync Era block **73,512,954** the pool holds
`1,001,897` raw USDC against `quoteReserve=1,000,000`, `quoteInDebt=0`, `accFee=913,897`, so
`_checkInputTokens` accepts **915,794 raw USDC = 0.915794 USDC ≈ $0.9156** of phantom collateral
and `open()` transfers that USDC to the caller. A fork at the fresh block reproduces the drain
(pool 1,001,897 → 86,103; attacker +915,794 raw; `evidence/fork_test_fresh.log`) and the
negative controls pass (second open reverts, 915,795 reverts, newer pool reverts).

But the all-in economics fail the `$5` floor decisively. Gross **$0.9156**; exploit gas budget
1.2M × 45,250,000 wei = **$0.0835**; official L1→L2 funding (`l2TransactionBaseCost(200k)` +
150k L1 gas) = **$0.1561**; Relay USDC.e→ETH repatriation yields `0.000566835 ETH` =
**$0.8663** (5.29% impact); **net all-in ≈ $0.6308 (~$0.63)**, below `$5` by **$4.37**.
Min capital from an Ethereum treasury is **$0.2405** (fits `$500`). No flashloan is needed:
the only principal is 1 wei WETH (≈ $0) plus gas. Not loopable: after one `open()`,
`quoteInDebt=915,794` makes the next `_checkInputTokens` subtraction revert.

## 1. Dossier re-derivation against live state

**Identity / code / scope.** Target Pool `0x761b63F5800B2C1254021E99F3d0193710430048` on zkSync
Era (chain 324), legacy verified Factory `0x846FcA826196B3D674fd1691Bb785F3E4216BC0F`
(`manager()=0xE1b4…692A`, `poolLength()=4`, `pools(0)=target`, no proxy/upgrade slot; live
calls in `evidence/live_reads_raw.json`). Runtime code at both dossier block 73,500,000 and
fresh block 73,512,954 is identical: **105,376 bytes**, keccak256
`0x2b4dbbb64e671dafcace58204a7bc496b3e1bfd09aae64b15b9c26887af47546`. Verified explorer
source (`contracts/Pool.sol:Pool`, solc 0.8.15) is quoted in `evidence/source_excerpts.md`.
The vulnerable logic is `collect()` decrementing only `pos.pendingFee` while never reducing the
lifetime `accFee`, combined with `_checkInputTokens()` subtracting `quoteReserve - quoteInDebt -
accFee - accProtocolFee` from the actual quote balance. The gap is free collateral:

`free = USDC.balanceOf(pool) - collateralReserve[USDC] - baseReserve[USDC] - (quoteReserve - quoteInDebt - accFee - accProtocolFee)`
= `1,001,897 - 0 - 0 - (1,000,000 - 0 - 913,897 - 0)` = **915,794 raw USDC**.

**Live state at fresh block 73,512,954 (`evidence/live_reads_raw.json`).**
`quoteToken=0x3355df6D…3aaf4` (USDC.e), `quoteReserve=1,000,000`, `quoteInDebt=0`,
`withdrawingLiquidity=0`, `accFee=913,897`, `accProtocolFee=0`, `availableLiquidity=1,000,000`,
`maxOpenInterest=uint256.max`, `openInterest=0`, `USDC.balanceOf(pool)=1,001,897`,
`baseReserve(WETH)=0`, `collateralReserve(USDC)=0`, `tradeableBaseToken(WETH)=true`,
`baseReserve(USDC)=0`, `collateralReserve(USDC)=0`, block baseFee/gasPrice `45,250,000 wei`,
block timestamp `0x6b2d7933` (2026-12-24T19:57:39Z), l1Batch `0x7f798`. The Pool is not paused and
has no caller restriction on `open()` (`external ... lock`, owner is caller-chosen).

**Reachability / fork proof.** Foundry zkSync fork at block 73,512,954 (`/tmp/fz/forge test
--zksync` with `evidence/TivelExploit_fresh.t.sol`):
- `test_exploit_drain_free_collateral` **PASS**: poolBefore `1,001,897`, poolAfter `86,103`,
  attacker USDC `0 → 915,794`, position key
  `46329665573444997957431180978147700559470305310805580343660914150628112386966`.
- `test_control_no_free_collateral_reverts` **PASS**: newer pool `0x686FB54B…` with `accFee=0`
  rejects zero-deposit open.
- `test_gas_second_revert_and_overmax` **PASS**: after the drain, a second 1-unit open reverts
  and 915,795 over-max reverts (`evidence/fork_negative_and_overmax.log`).

### Dossier difference table

| Dossier claim (pin 73,500,000) | Live at fresh pin 73,512,954 | Effect |
|---|---|---|
| Pool USDC balance `1,001,897`, quoteReserve `1,000,000`, quoteInDebt `0`, accFee `913,897`, free `915,794` | Identical values at fresh pin | Bug and amount unchanged; target still live |
| Verified explorer source `contracts/Pool.sol` 46,891-byte source; PoC drain `915,794` | Live runtime 105,376 bytes, keccak `0x2b4d…7546`; fork at fresh pin drains `915,794` | Code unchanged (dossier reported source length, not runtime size) |
| Dossier summary: zkSync 32 pools / Scroll 5 pools; total quote balances 31.61 USDC + ~0.001805 WETH | Fresh enumeration: 32 zkSync + 5 Scroll pools; only **937,466 raw USDC + 10,769,404,839,072 wei WETH** are free & currently available; theoretical gross **$0.9538** | Total TVL is not extractable; most quote value is reserves/collateral or underflowed |
| Dossier gas example 0.04525 gwei, ETH $1,532.18, net ~$0.85–$0.87 | Live gasPrice `45,250,000 wei` (same); ETH spot `$1,528.34`; plus funding $0.1561 and Relay $0.0484 impact → net all-in **$0.6308** | Dossier omitted bridge/funding/repatriation costs; still <$5 even before them (local net $0.8321) |
| Dossier lists other free pools: 0xa5d7 18,172 raw USDC; 0xfb73 1,269; 0x73de 321; 0xbf15 1,910; 0x7da0c 7,087; WETH 150,864,454,659 / 344,792,723,659 wei; 0xad52 capped by 10,273,747,660,754 wei | Fresh reads match those numbers; 0x7da0c `availableLiquidity()` reverts (panic 0x11) so take=0; 0x47e7/0x5415 quote subtraction underflows (quoteReserve < accFee); Scroll 0x787d free 75,140,099,624 wei WETH but `availableLiquidity=0` | No sibling adds ≥$5; extra pools are dust relative to gas |
| Dossier says 10 fuzz runs, full 1000-run not run | Our fresh deterministic exploit + controls pass; no new 1000-run claim | Honest limit retained; deterministic bytecode execution at fresh pin proves path |
| Dossier had no EX number | Assigned **EX-195** by parent | Bookkeeping only |

**Is the bug still present / reachable?** Yes at block 73,512,954: code hash unchanged, state
exact, fork `open()` succeeds; no upgrade/pause/role gate. If any LP collects fees, another
caller drains, or an admin changes state, the free collateral changes and preflight must abort.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → zkSync Era (gas funding):** official zkSync DiamondProxy/L1 bridge
  `0x32400084C286CF3E17e7B677ea9583E60A000324` (`portal.zksync.io/bridge`), native ETH deposit.
  Live `l2TransactionBaseCost(342106844, 200000, 800)` = `50,855,267,000,000 wei` =
  0.000050855267 ETH ≈ **$0.0777**; plus ~150,000 L1 gas at live base fee 0.342106834 gwei =
  0.000051316 ETH ≈ **$0.0784**; total **$0.1561**. Time ~1–5 min; no protocol minimum
  (economic minimum is practical gas). Fallback: Relay/other bridge or CEX withdrawal to
  zkSync Era (Binance lists 0.00001 ETH fee, 0.001 ETH min; KYC/balance required). Gas token is
  native ETH; only 1 wei is wrapped for the exploit.
- **zkSync Era → ETH (repatriate):** live Relay intent quote (2026-12-24,
  `evidence/relay_usdc_to_eth_quote.json`): input `915,794` USDC.e → output
  `566,835,461,460,120 wei` ETH (`$0.867255` at quote, minimum `543,255,106,263,379 wei`,
  time estimate 3 s, total impact `$0.04842` = 5.29%). Fallback: swap USDC.e→WETH on SyncSwap
  classic pool `0x80115c…c05c` (1,669,913.55 USDC / 1,086.62 WETH; $0.92 causes negligible
  impact, 0.05–0.3% fee) or Uniswap V3 0.05% pool `0x291d9f…f9977` (WETH balance 21.5909 WETH),
  then official zkSync withdrawal (24 h delay + L1 finalize gas) or CEX. Relay is the best
  quick route; output is canonical native ETH.
- **Net repatriated value:** Relay output `$0.867255` − exploit gas `$0.083474` − funding
  `$0.156153` = **$0.630840**. Local-only (already funded on zkSync, sell USDC.e on DEX) net ≈
  `$0.83215` before DEX fee; still <$5. No path to bridge/fund below ~$0.24; all-in fits `$500`.

## 3. Private mempool / front-running

zkSync Era has no Ethereum-style public mempool and no verified Flashbots Protect/MEV Blocker/
Merkle/Titan/bloXroute bundle relay; the centralized sequencer orders transactions. There is no
private relay to name as an exact public endpoint on zkSync Era (do not assume Ethereum relays
support chain 324). Mitigation: keep the exploit atomic in one `TivelExecutor.attack()` call
(deploy can be a separate harmless tx), submit via the sequencer RPC or an own/private zkSync
node (`PRIVATE_RPC_URL` optional in `run.sh`), and preflight exact state. A searcher that sees
the pending tx can copy the same call only by winning ordering; because the pool can only be
drained once (second `open()` reverts on underflow), the loser spends only gas (~$0.08). Value
is ~$0.63, so front-running is not economically attractive. Do **not** use a multi-tx EOA flow
(WETH.deposit → transfer → open): 1 wei WETH could be stranded or the open front-run.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee / repayment | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | Required principal is **1 wei WETH** (≈ $1.5e-15). Live Uniswap V3 USDC/WETH 0.05% pool `0x291d9f9764c72c9ba6ff47b451a9f7885ebf9977` on zkSync has `fee()=500 ppm` and WETH balance **21.590943476584270165 WETH** at pin; Uniswap V3 `flash(recipient,0,1,data)` would owe `1 + ceil(1*500/1e6)=2 wei WETH`. | **Feasible but unnecessary**; direct wrap of 1 wei ETH costs 1 wei and no flash callback/wrapper. Capital is dust. |
| 2. Acquisition-only flashloan | No token needs to be acquired beyond the 1 wei WETH base input (USDC is the output paid by the pool). Borrowing 1 wei WETH and repaying 2 wei is strictly worse than owning 1 wei WETH. | **Unnecessary / dominated**. |
| 3. LP / receipt / PT token flashloan | No LP, receipt, PT, or collateral token is required or minted by this path. | **Not applicable** (none exists/needed). |
| 4. Flashloan + collateralized loop | A flashloan loop would borrow 1 wei WETH, call `open()`, repay in same tx; no leverage or collateral loop exists because `open()` is a one-shot free-collateral drain and the next open reverts (`quoteReserve - quoteInDebt - accFee` underflow). | **Impossible to loop**; one-shot only. |
| 5. Cross-chain / non-atomic substitute | Attack is atomic on zkSync Era; no cross-chain leg is needed. Funding gas from Ethereum is non-atomic but can be done separately (official bridge/Relay/CEX) before the attack. | **Feasible non-atomic funding**, but no flashloan needed because gas/min capital is `$0.083` local / `$0.2405` from ETH treasury. |

**Final determination: unnecessary (capital is dust), not impossible.** Required local capital is
1 wei WETH + `0.0000543 ETH` gas = **$0.0835**, well under `$500`. The direct-capital path was
fork-proven (`evidence/fork_test_fresh.log`); no flashloan wrapper is required or beneficial.

## 5. Minimum capital and loopability

- **All-in minimum capital from ETH treasury:** exploit gas 1.2M × 45,250,000 wei =
  0.0000543 ETH = `$0.08347`; official bridge L2 base cost (200k) = `$0.07772`; L1 tx gas
  estimate (150k × 0.3421 gwei) = `$0.07843`; 1 wei WETH ≈ `$0` → **$0.2405**. Fits `$500`
  with 2,000× room. If the wallet is already funded on zkSync, min is **$0.0835**.
- **Loopability:** **not loopable**, loops = `0`. Binding constraint: after the first `open()`
  for 915,794, `quoteInDebt=915,794`; `_checkInputTokens` computes
  `quoteReserve - quoteInDebt - accFee - accProtocolFee = 1,000,000 - 915,794 - 913,897` which
  underflows (Solidity 0.8 panic), so a second call reverts (fork-confirmed). Stop condition:
  any change in `quoteInDebt/accFee/balance` or drained balance; no cumulative loop curve, no
  decay, no repeat profit.

## 6. Maximum profit and siblings

Optimized trade size is the entire free collateral cap **915,794 raw USDC** on target pool
`0x761b…`; requesting 915,795 reverts (fork-tested). Gross `$0.9156`; optimized all-in max net
= **$0.6308** at current funding/repatriation costs. The theoretical sum of all free collateral
across the 32 zkSync pools is `937,466 raw USDC + 10,769,404,839,072 wei WETH` = **$0.9538**
gross, but the other pools add only `$0.0382` gross over target while requiring 4+ extra
`open()` calls whose gas (~$0.02–$0.08 each) exceeds that; none is worth including. Therefore
max net remains **$0.6308** (single target path). Additional pools do not change the NO-GO.

| Target | Chain | Address | Live free collateral / cap | Est. extractable / status | Evidence |
|---|---|---|---|---|---|
| Tivel legacy Pool (target) | zkSync Era | `0x761b63F5…30048` | free 915,794 raw USDC; avail 1,000,000; balance 1,001,897 | **$0.9156 gross / $0.6308 all-in**; executable, no loop | `live_reads_raw.json`, fork log |
| Tivel legacy Pool | zkSync Era | `0xa5d7531c…2a87d` | free 18,172 raw USDC; avail 230,000 | $0.0182 gross; extra tx gas > profit → skip | `all_factory_pools_fresh.json` |
| Tivel legacy Pool | zkSync Era | `0xfb735caf…0fb8f` | free 1,269 raw USDC | $0.00127 dust | same |
| Tivel legacy Pool | zkSync Era | `0x73de467f…04c53` | free 321 raw USDC | $0.00032 dust | same |
| Tivel legacy Pool | zkSync Era | `0xbf15a491…e922e` | free 1,910 raw USDC | $0.00191 dust | same |
| Tivel legacy Pool | zkSync Era | `0x7da0cb2d…31986` | free 7,087 raw USDC but `availableLiquidity()` reverts (panic 0x11) | $0 now; skip | same |
| Tivel legacy Pool | zkSync Era | `0xb7f8200c…4888` | free 344,792,723,659 wei WETH (~$0.00053) | dust | same |
| Tivel legacy Pool | zkSync Era | `0xf43dd93c…ab06` | free 150,864,454,659 wei WETH (~$0.00023) | dust | same |
| Tivel legacy Pool | zkSync Era | `0xad520391…426d` | free 403,588,610,827,713 wei WETH but avail 10,273,747,660,754 wei (~$0.0157) | $0.0157 max; extra gas > value | same |
| Tivel legacy Pool | zkSync Era | `0x47e70c9b…a2501`, `0x5415fe0c…980a` | quote subtraction underflows (quoteReserve < accFee) | $0/unreachable | same |
| Tivel newer pools | zkSync Era | `0x686fb54b…6997d` etc. | `accFee=0`, free=0 (e.g. 89,727 USDT) | $0; control reverts | fork control log |
| Tivel Scroll pools | Scroll | `0x787d37f9…ED9d` | free 75,140,099,624 wei WETH (~$0.000115), `availableLiquidity()=0` due stale withdrawingLiquidity 0.045 WETH > quoteReserve | $0 now | `all_factory_pools_fresh.json` |
| Tivel Scroll pools | Scroll | `0x7492e145…f947` etc. | quoteReserve 0 < accFee 83 (underflow); others 0 | $0 | same |

**Duplicates/overlap:** `pocs/INDEX.csv` has only EX-195 for Tivel (`0x761b…`); grep over all 223
dossiers and prior EX-01…EX-83 reports shows no other Tivel/0x761b entry. No duplicate in prior
campaign archive located locally. Siblings across factories were enumerated (32 zk + 5 Scroll)
and none is economical.

## 7. Timing, locks and maturity

No oracle, epoch, keeper, victim, or signature gate: `Pool.open()` is permissionless and the
free-collateral state is present at every block until someone else drains it or state changes.
**Maturity: immediate (0 days).** Best execution window: as soon as possible after preflight;
the first caller wins and all later calls revert. Dated calendar (no wait):
- T0: preflight pinned state (pool balance 1,001,897, accFee 913,897, quoteInDebt 0; free
  915,794) and ensure ≥1 wei + gas on zkSync.
- T0 + ~1–5 min (if funding): official L1→L2 deposit of ~0.0001–0.001 ETH (fee ~$0.156).
- T0: deploy `TivelExecutor` and call `attack(attacker){value:1}` atomically in one tx.
- T0 + ~3 s: Relay USDC.e→ETH quote/settlement (or DEX swap + official 24 h withdrawal).
- T+3 s: ETH arrives at treasury; no lock, no maturity wait, no early-exit workaround needed.
If another actor drains the pool before our tx lands, abort; there is no way to manufacture a
new free-collateral state (no permissionless fee/collect path for attacker without LP position).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert/upgrade/pause/reentrancy/hidden guard | L | H (but value tiny) | Code hash/size unchanged; fork-pinned pass; second-open/overmax controls; preflight exact state | Pool may be drained by another caller; loss gas only |
| Market: USDC.e depeg / USDC price / exit slippage | L | L | USDC.e $0.9998; SyncSwap deep ($1.67M USDC side); tiny $0.92 trade; Relay quote locked at 5.29% cost | Depeg >5% could reduce exit; value ≤$0.92 |
| Execution: gas/RPC/nonce/ordering/failed bridge | M | L | 1.2M gas budget; chain-id/code/state preflight; atomic helper; `PRIVATE_RPC_URL`; retry only after state check | Failed tx loses gas (~$0.08); failed bridge can delay/strand up to ~$0.9 until retry |
| MEV/front-running/copycats | L | M | Atomic single tx; no public mempool; direct sequencer/own node; one-shot pool means copycat only causes revert (gas loss) | If copycat wins, profit lost; max loss gas + funding fee ~$0.24 |
| Bridge contract/delay/wrapped-asset/counterparty | M | L | Official zkSync bridge for funding; Relay for exit with fallback SyncSwap + official 24h bridge/CEX; amount tiny | Relay/official bridge delay or outage can strand ~$0.9 until fallback |
| Regulatory/legal: jurisdiction/sanctions/KYC | L | M | Permissionless on-chain exploit, no KYC; if CEX fallback used, KYC/AML applies; user must confirm local law | CEX fallback unavailable without KYC; on-chain path remains |
| Counterparty/admin: manager EOA/upgradeability | L | L | Factories non-proxy; no admin action needed; manager EOA `0xE1b4…` could alter factory config but not needed; no off-chain keeper | Admin could pause/change state before execution; preflight catches it |
| Token behavior: USDC.e blacklist/transfer fee | L | M | USDC.e standard bridged USDC, no fee; check transfer success in fork; tiny size | Blacklist could block attacker address (unlikely for fresh EOA) |
| Economics: profit < $5 after all costs | **H** | H (NO-GO) | Verified live net $0.6308 (<$5 by $4.37); guard `ACK_BELOW_5USD`; do not execute | Decisive blocker; only larger free collateral/waived costs would flip |

**Worst-case loss:** if funded from Ethereum and tx fails or copycat wins, loss is gas
`$0.083` + bridge funding fee `$0.156` ≈ **$0.24** (the 1 wei wrap is dust; unspent ETH remains
in the wallet). If private route not used and USDC.e gets locked by relay failure, temporary
stranded value ≤$0.92 until fallback; no leverage/collateral at risk. Upside ≤$0.63.

## 9. Execution package

- Files: `broadcast/README.md` (commands, addresses, guards, cross-chain/private notes),
  `broadcast/run.sh` (guarded default dry-run; `FORGE_BIN`; env-only key/RPC),
  `broadcast/submit.sh` (alternate preflight), `broadcast/script/TivelExploit.s.sol`
  (`TivelExecutor` atomic wrap/transfer/open + state guards), `broadcast/unsigned_tx.json`
  (zkSync deployment + `attack(address)` templates), `broadcast/foundry.toml` (zkSync solc
  0.8.20). Evidence files listed in §11.
- Exact commands (env names only): from `broadcast/`:
  `export RPC_URL="<zkSync RPC>"; export PRIVATE_KEY="<key>"; export FORGE_BIN="/tmp/fz/forge"`
  then `./run.sh --dry-run`; broadcast requires `CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./run.sh --broadcast`.
- Preflight: chain id 324; Pool code size 105,376 and hash `0x2b4d…7546`; `quoteToken=USDC.e`;
  `quoteReserve=1,000,000`; `quoteInDebt=0`; `accFee=913,897`; `accProtocolFee=0`;
  `withdrawingLiquidity=0`; `availableLiquidity=1,000,000`; USDC balance `1,001,897`;
  `tradeableBaseToken(WETH)=true`; attacker has ≥1 wei; gasPrice read.
- Expected output: dry-run emits `pool_usdc_before=1001897`, `expected_gross_raw_usdc=915794`,
  simulated `attacker_usdc_after=1001897` (fresh attacker), `pool_usdc_after=86103`; fork logs in
  evidence show PASS. Script guards `EXECUTE_MODE=1` with `CONFIRM_EXECUTE`/`ACK_BELOW_5USD`.
- Simulation/fork evidence: `evidence/fork_test_fresh.log` and
  `evidence/fork_negative_and_overmax.log` at block 73,512,954.
- Private-mempool submission: zkSync has no public Flashbots-style relay; submit atomic tx via
  sequencer RPC/own node (`PRIVATE_RPC_URL` optional). No public-mempool submission recommended.
- Rollback: if deployment lands but attack reverts, executor holds nothing; retry only after
  preflight confirms unchanged state; if attack lands, USDC is sent directly to beneficiary in
  same tx (no second leg). Exit via Relay (fallback SyncSwap + official bridge); worst-case loss
  gas + funding fee ≈ `$0.24`.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The vulnerability is real, live, reproducible, and unprivileged (fresh
fork at block 73,512,954: +915,794 raw USDC), but the decisive verified blocker is economics:
maximum all-in net **$0.6308** (`$0.63`) is below the `$5` threshold by **$4.37**; even
ignoring bridge/funding/repatriation, local net is only **$0.8321**, and all pools combined are
theoretical **$0.9538 gross** before extra gas. Min capital `$0.2405` fits budget, no lock, no
flashloan needed, loops=0. What would flip the verdict: free collateral rising to ≥~`5.3 USDC`
on this or another callable legacy pool (or a waiver/rebate making gas+funding+exit costs
negligible plus ≥~`5.1 USDC` free), or live gas/bridge costs falling enough that gross remains
≥`$5` after all costs (gross is currently `$0.92`, so state change is decisive). Residual
caveats for parent: zkSync requires a zkSync-enabled Foundry binary (`FORGE_BIN`), no private
builder relay exists; Kava/Scroll sibling states are dust; do not execute despite package being
complete. No keys/secrets in files; no transaction signed/broadcast.

## 11. Evidence index

All files under `execution-campaign/reports/EX-195-tivel-finance-legacy-pool-free-collateral/`:
- `evidence/live_reads_raw.json` — raw JSON-RPC calls at fresh block 73,512,954 and dossier
  block 73,500,000: block headers, code/codehash, pool/factory state, balances, tradeable flags,
  Uniswap V3 flash source, SyncSwap reserves.
- `evidence/all_factory_pools_fresh.json` — all 32 zkSync + 5 Scroll pools at fresh pins
  (73,512,954 and 37,157,978) with reserves, fees, debt, balances and available liquidity.
- `evidence/calculations.json` — exact price/gas/funding/repatriation/net/max/min-capital and
  free-collateral arithmetic.
- `evidence/relay_usdc_to_eth_quote.json` — raw Relay quote USDC.e zkSync→ETH (output
  `0.00056683546146012 ETH`, min output, 5.29% total impact, 3 s).
- `evidence/l1_bridge_cost_raw.json` — Ethereum L1 gas price/block and
  `l2TransactionBaseCost(342106844,200000,800)` raw call (`50,855,267,000,000 wei`).
- `evidence/source_excerpts.md` — verified Pool.sol `collect`/`_checkInputTokens`/`open` excerpts.
- `evidence/TivelExploit_fresh.t.sol` — fresh-pin fork harness (same logic as dossier harness
  with pin 73,512,954 plus second-open/overmax checks).
- `evidence/fork_test_fresh.log` — fork PASS at 73,512,954 (pool 1,001,897→86,103, attacker
  +915,794, newer-pool control PASS).
- `evidence/fork_negative_and_overmax.log` — second open reverts, 915,795 reverts.
- `evidence/prices_llama.json` — live DefiLlama price snapshot used (ETH $1,528.34, USDC
  $0.99979, WETH $1,530.97).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/TivelExploit.s.sol`, `broadcast/unsigned_tx.json`, `broadcast/foundry.toml`.
- `REPORT.md`, `verdict.json`.
**UNVERIFIED / caveats:** official L1 bridge L1-tx gas (150k) is an estimate (L2 base cost was
eth_call exact); Relay is third-party intent infrastructure (fallback documented); zkSync
private builder relay absent (state as no private endpoint rather than claiming one); full
1,000-run fuzz not re-run (deterministic exploit + controls at fresh pin; dossier's honest
10-run limit retained).
