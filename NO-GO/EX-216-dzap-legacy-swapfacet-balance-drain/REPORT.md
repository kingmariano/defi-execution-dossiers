# EX-216 — DZap — Polygon (siblings on Avalanche, Arbitrum, Mantle, Celo, Base)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24 (Polygon block 99,624,393; timestamp 1,798,142,122)
**Dossier:** `extractables/executable_now/EX-216-dzap-legacy-swapfacet-balance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

DZap's Polygon `DZapDiamond` (`0xF708…C0a6`) still delegates selector `0x76dda4cd` to the
legacy `SwapFacet` (`0xDFFD…7B27`). Passing empty `_inputTokens`, a reverting call to
whitelisted Uniswap `0x68b346…` and `withoutRevert=true` makes `LibSwap.swap` refund
the diamond's own native/token balance to `msg.sender`. The path is live and fork-proven
(Polygon native balance `2,430,291,317,202,555,037` wei drained to the attacker).
However, the **net now** is only **+$0.095** all-in from the ETH treasury on the primary
Polygon route (gross $0.251; measured gas $0.093; Relay funding/repatriation cuts the
rest). The dossier overstated Polygon value by ~$0.44 because it read the raw WPOL
balance `7,737,538,249` as 7.7375 tokens; WPOL has 18 decimals, so that is
**7.74e-9 WPOL (~$0.0000000004)**. Maximum verified on-chain net across all reachable
chains is **$0.377**, still far below the $5 GO floor. **Verdict: NO-GO.**

## 1. Dossier re-derivation against live state

- **Primary chain / contract:** Polygon (chain id 137), `DZapDiamond`
  `0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6`, runtime 194 bytes, keccak
  `0x0335e74ab5aac447fe2b33e52d09f3b25460dbc1a5a26801a4329c7c474f5864`.
  Legacy facet `0xDFFD3a88dbF0C2E2Fadd5cD61FcB8aE50AEb7B27`, runtime 9,238 bytes,
  keccak `0x4622f2e96313e2d9e56a3fb63f57be58bd60a7e57c052dd62171a109a817ef77`
  (`evidence/code_hashes.json`).
- **Fresh pin:** Polygon block **99,624,393**, hash
  `0xd8b6ff16d1a803c1b720bb89ecd0505ef5e4c082a6be09185a95a0d0b775e61e`, timestamp
  `1,798,142,122` (raw RPC reads saved in `evidence/pinned_live_state.json`). The
  dossier pin was 99,592,585 (hash `0x692a…9dba`); balances, code hashes, facet
  registration and router whitelist are unchanged.
- **Bug path in deployed code:** `SwapFacet.swap(bytes32,address,InputToken[],SwapData[],SwapExecutionData[],bool)`
  (selector `0x76dda4cd`) calls `LibAsset.depositBatch(msg.sender, _inputTokens)` with an
  empty array (no-op); `_validateSwapData` only checks the DEX whitelist, non-zero
  recipient and non-zero `fromAmount`; `LibSwap.swap` forwards the diamond's
  `_fromAmount` and, on failed call with `withoutRevert=true`, calls
  `LibAsset.transferToken(_from, _user, _fromAmount)` where `_user == msg.sender`.
  Verified source excerpt: `evidence/vulnerable_source_excerpt.md`.
- **Live state read:** `eth_call` at pin 99,624,393 with
  `from=0x…a11c`, `value=0`, native `fromAmount=2,430,291,317,202,555,037` and
  `callTo=0x68b346…` / `swapCallData=0xdeadbeef` / `withoutRevert=true` returned
  `0x` success; `eth_estimateGas` = 83,880 (`0x147a8`). Negative controls at the same
  pin: `withoutRevert=false` reverts (`0x9c7cc243…` SwapCallFailed), non-whitelisted
  `callTo` reverts (`0xe8176846…` DexNotWhitelisted), `fromAmount = balance + 1` reverts
  (`0xf4b3b1bc…`) (`evidence/negative_controls.json`).
- **Fork proof:** `forge test` fork at block 99,624,393: native balance drained
  `2,430,291,317,202,555,037` wei to attacker; 18 of 19 indexed ERC20 positions were
  drained and swapped to a total of `2,033,554,185,015,294,377` WPOL; one token
  (`0xc098…` AI) reverted on swap and was excluded (`evidence/forge_fork_polygon.log`,
  `evidence/forge_tests/`).
- **Pause/upgrade/role check:** no caller allowlist/role on `swap`; `isDexWhitelisted(0x68b346…) == true`
  at pin; `whenNotPaused` passed because both `eth_call` and fork test succeeded.

### Dossier differences (dossier said X vs live Y)

| Item | Dossier claim | Live at fresh pin | Difference |
|---|---|---|---|
| Polygon pin | block 99,592,585 hash `0x692a…9dba` | block 99,624,393 hash `0xd8b6…e61e`, timestamp 1798142122 | Advanced 31,808 blocks; codehash, facet selectors and balances unchanged |
| Diamond native | `2,430,291,317,202,555,037` wei | same `2,430,291,317,202,555,037` wei | No change |
| WPOL balance value | `7.737538249 WPOL` (~$0.4384) | raw `7,737,538,249` at `decimals()=18` = `7.737538249e-9 WPOL` ≈ $4.35e-10 | **Dossier mis-scaled by 1e9×**; WPOL is dust |
| Polygon priced gross | ~$0.58 (`2.43 POL + 7.74 WPOL + dust`) | native $0.1368 + verified token exits $0.1145 = **$0.2513 gross** (19 indexed ERC20 approached, 18 exited; marks $0.1263 before slippage) | Dossier overstated ~$0.33 from WPOL alone and ignored gas |
| Token inventory | 24 additional nonzero ERC20 (spam/memes, most <$0.02) | 26 nonzero ERC20 + WPOL; 19 Dexscreener pairs; 18 fork-exited to 2.0336 WPOL; one AI token swap reverted | Live list differs slightly (new EVAA etc.); unverified marks excluded |
| Other chains | native only: Avalanche 0.01343 AVAX, Mantle 0.11486 MNT, Celo 0.37654 CELO | same native + **Arbitrum holds USD₮0 90,791 raw (~$0.0907) and WETH 0.00002194 (~$0.0338)** (exits verified: 90,742 + 33,799 USDC units); Avalanche holds WETH.e 7.4e-9; BSC holds negligible tokens; Base WETH same | Dossier missed Arbitrum ERC20 value (~$0.125 gross) |
| Code / facet | diamond 194, facet 9,238, selectors live | exact bytecode hashes match at fresh pin; facet selectors `0x76dda4cd/a56c5742/bad9a133` live | Confirmed unchanged |
| Economics | net >0 (~$0.58 gross) | on-chain Polygon net $0.159; all-in ETH-treasury Polygon net **+$0.095** | Correct that on-chain net positive; **not** a $5+ opportunity |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live Relay quotes (`evidence/relay_quotes_first.json`, `evidence/relay_quotes_final.json`):

- **ETH → Polygon:** Relay, 0.001 ETH → 26.763509242261260758 POL. Input $1.534425 →
  output $1.501212 (fee/impact $0.033213, ~1 s). This output POL is also the gas token
  (no separate swap needed). Fallbacks: Polygon PoS bridge (ETH/POL, slower), LiFi/
  deBridge, or CEX POL withdrawal.
- **Polygon → ETH:** Relay, 29.1938 POL → 0.001042820516813024 ETH. Input $1.642775 →
  output $1.607843 (impact $0.034932, ~3 s). Fallback: unwrap/swap POL→USDC.e on
  Uniswap V3 and bridge USDC via Relay/LiFi; Polygon PoS bridge exit takes 7-day
  checkpoint; CEX deposit/withdraw works but has withdrawal minimums.
- **Net repatriated value:** funding 0.001 ETH ($1.534425) + harvest of 4.4638455 POL
  equivalent minus measured Polygon gas 1.647435 POL = 29.579920 POL after harvest;
  scaling the 29.1938 POL quote gives **$1.629108** back → **net +$0.095216**
  (`evidence/calculations.json`).
- **Other chains:** Avalanche funding quote 0.001 ETH → 0.245011 AVAX costs $0.0923
  (6.0%), already exceeding the entire $0.0795 Avalanche harvest; Mantle/Celo/Base/
  Scroll fixed bridge fees likewise exceed their ≤$0.023 harvests. Arbitrum's ~$0.125
  gross could be funded by ETH→Arbitrum Relay, but best-effort estimate after two bridge
  legs and $0.021 gas is only ~+$0.04, still tiny. Repatriation for Celo/BSC dust is
  uneconomic.

## 3. Private mempool / front-running

Polygon PoS has a public mempool and no canonical Flashbots relay. The private route is
**bloXroute Polygon Protect / private transaction submission** (set `PRIVATE_RPC_URL` in
`submit.sh --broadcast`), or another validator-direct/private RPC. If submitted to the
public mempool, any searcher sees selector `0x76dda4cd` and the attacker recipient and
can copy the call with their own recipient and higher gas; the value at stake is dust
(2.43 POL + small tokens), so worst-case loss is gas (~$0.002) and copied upside. Mitigation:
private RPC, preflight checks, immediate single-tx execution. No approval/allowance is
needed for the native path; ERC20 path grants max allowance to the chosen whitelisted
router in-tx but transfers the full balance in the same call.

## 4. Flashloan feasibility

1. **Atomic flashloan of the required asset — unnecessary (gas capital is dust).**
   The exploit requires **no** principal/token deposit: `_inputTokens` is empty and the
   payout is the diamond's own balance. The only upfront capital is native gas: pinned
   gas estimate 83,880 gas × 280 gwei = `0.0234864 POL` ($0.00132) for native drain;
   full native+tokens fork path used 5,883,695 gas = `1.647435 POL` ($0.0927). That is
   dust versus the $500 budget and cannot be eliminated by a flash loan: native gas
   must already be held by the tx sender before execution, and `msg.sender` is the
   repayment source. For completeness: Polygon Aave V3 Pool `0x794a…14aD` has
   `FLASHLOAN_PREMIUM_TOTAL = 5` (5 bps) and Balancer V2 Vault `0xBA12…F2C8` holds
   870,129.696 WPOL (`evidence/flashloan_lenders.json`). A hypothetical Aave flash loan
   of 2.0 WPOL would owe 2.001 WPOL (fee 0.001 WPOL ≈ $0.000056), but it adds fee and
   still cannot pay native gas; it does not scale the fixed diamond balance. The
   native/ERC20 refund path does not call the lender.
2. **Acquisition-only flashloan — not applicable.** No token/position acquisition is
   needed; attacker supplies an empty input array and no approval to the diamond.
3. **LP/receipt/PT token flashloan — not applicable.** The diamond holds no LP,
   receipt or PT positions that unlock the path; the only WPOL is 7.74e-9 tokens.
4. **Flashloan + collateralized loop — not meaningful.** Balances are fixed one-shot
   residual holdings. After one call the diamond native balance is 0 and token balances
   are 0; borrowing capital cannot increase what the diamond holds, and an Aave/Balancer
   fee only reduces the tiny net. Loop count = 0.
5. **Cross-chain / non-atomic variant.** Each chain's drain is a single atomic
   transaction on that chain with no time lock; cross-chain ETH funding through Relay
   is non-atomic (~1–3 s bridge) and cannot be flash-loaned across chains. Best
   non-atomic funding is the quoted Relay 0.001 ETH transfer; there is no need for a
   flash loan.
6. **Final determination: unnecessary (capital is dust).** No flashloan provider/fee
   required (`flashloan_feasible=false`, `flashloan_provider="none (unnecessary:
   gas-only capital $0.09 max; no principal)"`, `flashloan_fee_usd=0`).

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal $0 (empty input); native gas for Polygon
  native-only 83,880 gas × 280 gwei = 0.0235 POL ≈ $0.0013; full Polygon token+native
  harvest 1.6474 POL ≈ $0.093; tested ETH-treasury bridge 0.001 ETH = **$1.534** gives
  26.7635 POL, enough for gas and harvest. This fits well inside the $500 budget.
  Token acquisition $0; flashloan fee $0; slippage negligible at these sizes; no lock.
- **Loopability:** false (`loops=0`). The target balances are fixed residual amounts
  (`2.430291 POL`, 2.0336 WPOL-equivalent tokens). After one sweep the balances are 0,
  so repeat profit is 0; there is no share/receipt to compound. Binding constraint is
  the one-shot diamond balance, not capital or gas; stop condition is diamond native
  and token balances reaching 0 (or an upgrade/pause).

## 6. Maximum profit and siblings

- **Optimized at live state:** Polygon native `2.4302913172 POL` ($0.13680 at
  $0.05629/POL) + 18 token exits `2.0335541850 WPOL` ($0.11447) = **$0.25127 gross**;
  measured gas 5,883,695 gas × 280 gwei = `1.647435 POL` ($0.09273) → **$0.15854 net**
  on Polygon (the 19th token, AI `0xc098…`, reverted on swap and is counted $0; 6
  unindexed tokens have no verified exit and are counted $0). Maximum verified on-chain
  net across all reachable chains: **$0.37651** (`evidence/calculations.json`).

### Sibling table (all live reads saved under `evidence/`)

| Target | Chain | Address | Pin / status | TVL / held value | Estimated net | Evidence |
|---|---|---|---|---|---|---|
| DZapDiamond primary | Polygon | `0xF708…C0a6` | 99,624,393; legacy facet `0xDFFD…` live; router `0x68b346…` whitelisted; fork PASS | 2.430291 POL + 18 token exits 2.033554 WPOL = $0.2513 gross | $0.1585 on-chain; $0.095 all-in | `siblings` + `pinned_live_state.json` |
| DZapDiamond | Avalanche | `0xF708…C0a6` | pin 104005821; router `0xbb00FF08…` whitelisted; `eth_call` native drain PASS (gas 0x11705) | 0.0134303455 AVAX ($0.07947) + WETH.e 7.4e-9 | $0.0710 on-chain | `siblings_avalanche_arbitrum.json`, `avalanche_token_inventory.json` |
| DZapDiamond | Arbitrum | `0xF708…C0a6` | pin 536392681; router `0x68b346…` whitelisted; fork PASS | USD₮0 90,791 → 90,742 USDC units ($0.09072); WETH → 33,799 USDC units ($0.03379); WBTC 1 sat; USDC.e 15 raw = $0.1250 | $0.1039 on-chain | `arbitrum_weth_drain.json`, `arbitrum_mantle_token_inventory.json`, `forge_fork_arbitrum.log` |
| DZapDiamond | Mantle | `0xF708…C0a6` | pin 105005974; router `0x57df…4d58` whitelisted; `eth_call` drain PASS | 0.1148602985 MNT ($0.02265) | $0.0212 | `siblings_mantle_celo_scroll.json` |
| DZapDiamond | Celo | `0xF708…C0a6` | pin 86242461; router `0x1231…4eae` whitelisted; `eth_call` drain PASS | 0.3765358101 CELO ($0.01993) | $0.0183 | `siblings_mantle_celo_scroll.json` |
| DZapDiamond | Base | `0xF708…C0a6` | pin 74759456; router `0x2626664c…` whitelisted; ERC20 drain `eth_call` PASS | WETH 0.000003075321371303 ($0.00474) | $0.0036 | `siblings_partial_base.json` |
| DZapDiamond | Scroll | `0xF708…C0a6` | pin 37158455; router `0x1231…4eae` whitelisted; drain `eth_call` PASS | 0.0001336895 SCR ($0.0000022) | ~$0.000002 | `siblings_mantle_celo_scroll.json` |
| DZapDiamond | BSC/Gnosis/other | `0xF708…C0a6` | BSC native 0, tokens ~$0.000000005; Gnosis USDC 1 raw; remainder 0 | negligible / zero | $0 | `multichain_state.json`, `bsc_base_celo_common_tokens.json` |

- **Duplicates/overlaps:** no prior `EX-01…EX-83` report or other execution-campaign
  folder matches DZap; `pocs/INDEX.csv` has only EX-216 for this target; grep over
  reports found no overlap. This report is the sole owner of the DZap target.
- **Caps:** exit depth verified on Uniswap V3 pools; one AI token failed swap; bridge
  fixed/percentage fees exceed small-chain values. Celo ERC20 inventory beyond native
  and common tokens is unenumerated (`UNVERIFIED`, see §11); any additional value would
  still be bounded by the chain's tiny residual and does not approach $5.

## 7. Timing, locks and maturity

- **Gate:** none. No epoch/oracle/keeper/victim/role/signature; the call is permissionless
  and atomic at any block. Next action is immediate (T0).
- **Locks >24h:** none; `maturity_days=0`, `maturity_date=""`.
- **Calendar:** T0 preflight/fork check at current block → T0 bridge 0.001 ETH via Relay
  (~1 s) → T0+minutes drain native and (optional) token exits on Polygon → T0+minutes
  bridge POL back via Relay (~3 s). Other chains independent; no lock/queue. If the
  diamond is paused/upgraded by owner or another actor sweeps first, the window closes
  permanently (one-shot).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: diamond upgrade/facet removal or pause before execution | L | H | Preflight codehash `0x0335…`, selector/facet check, router whitelist, simulate on fork immediately before send | Value can disappear; no recovery |
| Smart contract: token non-standard/honeypot blocks ERC20 swap (AI token already reverted) | M | L | Exclude failed token, drain only verified tokens, native-only path requires no token transfer | $0 for that dust token |
| Market/liquidity: exit slippage or token mark inaccurate | M | L | Fork-tested exact Uniswap V3 swaps (18 tokens) to 2.0336 WPOL; counted only executed outputs; unverified marks excluded | <$0.01 swing |
| Execution: gas spike / RPC failure / nonce | M | L | `submit.sh` aborts gas >2000 gwei; retry on alternate RPC; fork pin evidence | Worst-case gas ~$0.002–$0.09 |
| MEV/front-running: public-mempool copycat changes recipient | M | M | Private bloXroute Polygon Protect/private RPC; atomic single tx; dust value caps loss | Copycat takes dust; attacker loses gas |
| Bridge: Relay quote changes/fails, minimum below dust | M | L | Captured live quotes; fallbacks LiFi/deBridge/Polygon PoS bridge/CEX | Could strand up to ~$1.6 funded/harvested value; net loss bounded by bridge amount |
| Regulatory/legal: sanctions/allowlist/KYC on permissionless drain | L | L | No KYC/allowlist on-chain; tiny dust; legal review before scaling | Low |
| Counterparty/admin: owner upgrades facets or sweeps balances | L | H | Verified immutable runtime at pin; race by acting immediately; monitor logs | One-shot state can vanish |
| Token behavior: fee-on-transfer/reentrancy/blacklist | M | L | Failed-call refund path uses `safeTransfer`; fork tests prove WPOL/WETH/USDT0/SANTA etc.; native path avoids token code | Excluded unverified tokens |
| Bridge/funding operational: CEX/Relay rejects tiny amount | M | L | Tested 0.001 ETH quote; if rejected, skip chain (dust <$0.08) | No loss beyond gas |

**Worst-case loss:** if funding succeeds (0.001 ETH ≈ $1.534) but the exploit or bridge
back fails, up to ~$1.53 minus recoverable gas is stranded on Polygon; plus target gas
($0.001–$0.093). If only gas-token balance is pre-held, worst-case loss is gas ~$0.002
(native-only) / ~$0.093 (full token path). No principal or victim funds are at risk.

## 9. Execution package

- **`broadcast/script/Drain.s.sol`** — dry-run `vm.prank` or guarded `vm
  startBroadcast`; checks chain 137, diamond size/hash, facet size/hash, router
  whitelist, balance >0; drains diamond native to attacker.
- **`broadcast/submit.sh`** — preflight (chain id, codehash, whitelist, balance, gas
  price) and default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES`,
  `ACKNOWLEDGE_DUST_NO_GO=YES` and `PRIVATE_KEY` from env; uses `PRIVATE_RPC_URL` if set.
- **`broadcast/unsigned_tx.json`** — unsigned calldata template (selector `0x76dda4cd`)
  and optional ERC20 notes; no keys/secret URL.
- **`broadcast/README.md`** — full commands, env names, expected output, abort
  conditions, explorer links, private mempool route, rollback/exit plan.
- **Dry-run evidence:** `evidence/dry_run.log` (preflight chain=137, fork block 99624393,
  `DRY-RUN expected native wei 2430291317202555037`, received equal amount).
- **Broadcast command:** `RPC_URL=… PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES
  ACKNOWLEDGE_DUST_NO_GO=YES PRIVATE_RPC_URL=… ./submit.sh --broadcast`.
- **Rollback/exit:** native drain is a single call; nothing to unwind if it reverts. If
  it lands, received POL is native and can be bridged back with the Relay route above;
  optional token exits each succeed/fail atomically per call.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blockers (all verified live):

1. **Profit < $5:** maximum verified on-chain net across every reachable chain is
   **$0.37651** (Polygon $0.15854 + Arbitrum $0.10386 + Avalanche $0.07101 + Mantle
   $0.02117 + Celo $0.01832 + Base $0.00360 + Scroll $0.000002); Polygon gross alone is
   $0.25127. Even counting every Dexscreener mark and all-chain gross ceiling gives
   <$0.51 — below the $5 GO threshold by >10×.
2. **All-in ETH-treasury route is dust:** primary Polygon route nets **+$0.0952** after
   the live Relay funding/exit quotes and measured gas; other chains are negative after
   fixed bridge costs. Capital $1.53 fits the $500 budget, but ROI is not worth execution.
3. **Dossier error:** WPOL raw `7,737,538,249` was wrongly treated as 7.7375 WPOL instead
   of 7.74e-9 WPOL (18 decimals), overstating gross by ~$0.44. Corrected live Poly gross
   is $0.2513 (including 18 verified token exits and native).
4. **One-shot, mutable, non-loopable:** balances can be swept by any actor first; a
   public-mempool copycat can substitute recipient; no loop/compound exists.

What would flip the verdict to GO: the diamond (or any reachable sibling with economical
exit) acquiring >~$5 net after gas/bridge — e.g., >~90 POL-equivalent of native liquid
tokens on Polygon, or >$5 of liquid verified ERC20s — while keeping the legacy facet
and a whitelisted router live. Current live balances are far below that.

## 11. Evidence index

- `evidence/pinned_live_state.json` — raw RPC calls at Polygon 99,624,393: block
  header, code, native balance, gas price, `facets()`, `isDexWhitelisted`, 94-token
  balance scan, drain `eth_call`/estimateGas/facet trace and ERC20 drain.
- `evidence/code_hashes.json` — diamond/facet runtime size + keccak recomputed at pin.
- `evidence/vulnerable_source_excerpt.md` — verified `SwapFacet`/`LibSwap`/`LibAsset`
  source excerpt (Etherscan V2 `getsourcecode`).
- `evidence/negative_controls.json` — failed swap with `withoutRevert=false`,
  non-whitelisted callTo, over-draw amount all revert; positive control returns `0x`.
- `evidence/forge_tests/` + `evidence/forge_fork_polygon.log` +
  `evidence/forge_fork_arbitrum.log` — Foundry fork proofs (native/18 token exits;
  Arbitrum USD₮0/WETH exits).
- `evidence/multichain_state.json`, `evidence/siblings_avalanche_arbitrum.json`,
  `evidence/siblings_mantle_celo_scroll.json`, `evidence/siblings_partial_base.json`,
  `evidence/arbitrum_weth_drain.json`, `evidence/arbitrum_mantle_token_inventory.json`,
  `evidence/avalanche_token_inventory.json`, `evidence/bsc_base_celo_common_tokens.json`
  — fresh sibling pins, balances, whitelisted routers, `eth_call` results.
- `evidence/polygon_token_marks.json`, `evidence/arbitrum_token_prices.json`,
  `evidence/polygon_wpol_pool.json`, `evidence/prices_snapshot.json`,
  `evidence/calculations.json` — pricing, exit/valuation arithmetic, all-in net.
- `evidence/relay_quotes_first.json`, `evidence/relay_quotes_final.json`,
  `evidence/flashloan_lenders.json` — live bridge quotes and lender liquidity/fee reads.
- `evidence/dry_run.log` — guarded dry-run log (`preflight` + fork simulation).

**UNVERIFIED items and blockers:**
- Celo ERC20 inventory beyond native/common tokens was not exhaustively enumerated
  (public Celo RPC returned HTTP 403 for common-token calls; `celoscan` token API
  timed out). Celo native (0.3765 CELO) is verified and drainable. Any hidden Celo
  token value is bounded by the tiny residual and does not change the <$5 verdict.
- Six Polygon nonzero tokens without Dexscreener pairs (`HORACE`, `BUNDLECAT`, `CES`,
  `GAMEN`, `GENESIS 0xaaa…`, `VOLLAR`) and the failed-swap AI token (`0xc098…`) are
  counted at $0; no verified exit was observed.
- Sibling legacy-facet bytecode hashes were not recomputed on every chain; selector
  presence and `eth_call` drain/fork execution succeeded at each pinned block. The
  Polygon primary facet/diamond hashes are verified recomputed.
