# EX-217 — EISEN Finance — Monad / BSC / Soneium / Mode (+ 19 sibling chains)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24 (pins below; timestamps 1,798,142,xxx UTC)
**Dossier:** `extractables/executable_now/EX-217-eisen-finance-residual-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

EISEN's diamond routers still expose unguarded `WithdrawFacet.wrapETH` (`0x295f8433`),
`unwrapETH` (`0xd33ee2a4`) and swap entrypoints accepting `payer = address(2)`
(`ADDRESS_THIS`), allowing anyone to sweep the routers' residual native/WETH/WMON/ERC20
balances. Live state and fork tests confirm every primary-chain sweep (Monad, BSC,
Soneium, Mode). But the total verified **on-chain net after gas is only $0.19098**, and
the best all-in route from the ETH treasury (Monad, including Relay funding/repatriation)
nets **+$0.03408**; BSC is all-in negative (-$0.00695), and the other chains' residuals
are below fixed bridge minimums/fees. The dossier undercounted the Monad WSOL residual
(~$0.060, omitted), but the total is still far below the $5 GO floor. **Verdict: NO-GO.**

## 1. Dossier re-derivation against live state

- **Primary deployments (fresh pins, runtime 935 bytes each):**

| Chain | ID | EisenDiamond | Live pin | Pin hash | Code keccak (live) |
|---|---:|---|---:|---|---|
| Monad | 143 | `0x787C474B8A86354d0F5f19FB599a5FC7662A265f` | 133,677,139 | `0xb712c3c58c81736baa5f60d23fa5bc64ee5130042fc41864dfec2d602ee67311` | `0x23ff1dd9…` |
| BSC | 56 | `0xf1afD3bbEeFE61042b2B29F42d65F71ac5bC881e` | 141,277,078 | `0xfe88ff0df512137650a88f3f203e3cb032bd8a1c160abca519656a6cf7240253` | `0xb75b0c5b…` |
| Soneium | 1868 | `0x7E36665858D17FD1CbFd4Fd464d2a3Da49aa3B9d` | 32,503,871 | `0x19fe4233984322fe5413a6728fb5dc71c1275867639da3ae8ce8fd73915b8935` | `0x8d16280d…` |
| Mode | 34443 | `0x37Cb37b752DBDcd08A872e7dfec256A216C7144C` | 48,987,453 | `0x15ea0e394d3334c8f17afaf4283e3482046410cccc1cb1c788d035821579a8f5` | `0xde162e1c…` |

  Full hashes/pins for all 23 checked chains: `evidence/code_hashes.json` and
  `evidence/pinned_live_state.json`. All 23 readable chains have runtime 935 bytes except
  Abstract (14,688), owner `0x6e9Ad191A8D2480CCd3D19727d28619fDAbaD27A` (Cronos/Bitlayer
  `0xdaf87a…`), and all expose selectors `0x295f8433` (wrapETH), `0xd33ee2a4` (unwrapETH),
  `0x53e9d16c` (uniV2SwapExactInput), `0x707ea9bd` (uniswapV3SwapExactInput) in
  `facets()` at the pinned blocks.
- **Bug path in code:** `WithdrawFacet.wrapETH(amountIn, recipient)` has no access
  control; `LibPayments.wrapETH` treats `CONTRACT_BALANCE = 0x8000…0000` as
  `address(this).balance`, wraps the diamond's entire native balance into WETH/WMON
  and transfers it to any `recipient`. `unwrapETH` with `payer = address(2)` maps to
  `address(this)` (`permit2TransferFrom` no-op because `from == to`) and withdraws the
  diamond's WETH/WMON to any recipient. Public swap facets accept `payer = address(2)`
  and spend the diamond's own ERC20 balance, sending output to the attacker recipient.
  Verified source excerpt: `evidence/vulnerable_source_excerpt.md`.
- **Live state read at pins (raw calls saved):**
  - **Monad:** native `21,591,556,957,863,475` wei; USDC `64,783` raw; WSOL `1,114,297`
    raw; WMON dust `2,536,127` wei; WETH dust `10,926,362,099` wei. `eth_call`
    `wrapETH(CONTRACT_BALANCE, attacker)` returns WMON; `uniV2 USDC→WMON` returns
    `7,408,819,182,852,598,438` WMON; `uniV2 WSOL→WMON` via factory `0xCe104…` returns
    `6,854,668,670,604,912,499` WMON; `unwrapETH(WETH_bala)` reverts (`0x948ac503…`,
    because WETH() on Monad is WMON, not 0xEE8c WETH). Fork test passes
    (`evidence/forge_fork_monad.log`), total attacker WMON `14,285,079,410,415,374,412`.
  - **BSC:** USDT `59,609,482,066,915,679` raw → `129,867,760,483,810` WBNB; USDC
    `1,279,065,938,451,029` raw → `2,787,277,391,987` WBNB; gas estimates 120,546 /
    129,484; fork test passes (`evidence/forge_fork_bsc_soneium_mode.log`).
  - **Soneium:** WETH `3,837,053,739,807` wei → native ETH `3,837,053,739,807` wei
    (fork test passes; USDC dust 86 raw).
  - **Mode:** WETH `1,691,126,418,997` wei → native ETH `1,691,126,418,997` wei (fork
    test passes).
  - **Negative controls:** Monad `unwrapETH` with payer `address(3)` reverts
    `0x948ac503…26` (INVALID_PARAMS); `wrapETH(balance + 1)` reverts `0x948ac503…0a`
    (INSUFFICIENT_VALUE); invalid payer swap reverts `0x948ac503…26`; non-whitelisted
    factory reverts (`evidence/negative_controls.json`).
- **Pause/upgrades:** all selectors callable; no access gate/allowlist on the public
  functions; owner EOA can still upgrade facets (centralization risk, not blocking now).

### Dossier differences (dossier said X vs live Y)

| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| Pins | Monad 133519677, BSC 141171593, Soneium 32480131, Mode 48963715 | 133677139 / 141277078 / 32503871 / 48987453 | Blocks advanced; balances *identical* raw values (all residual untouched) |
| Monad WSOL | Not in economics table | 1,114,297 raw WSOL (9 dp) → 6.854669 WMON via factory `0xCe104…`; worth ~$0.0601 | **Dossier omitted WSOL**, undercounting realized output; WSOL/WMON pool is shallow (~10% slippage) |
| Monad gross/net | USDC+wrap only in table; total 6-item gross $0.134076, net $0.126843 | Monad alone gross $0.12524 / net $0.12468 (includes WSOL $0.0601); primary 4-chain gross $0.1946; verified all-chain on-chain net $0.19098 | Dossier arithmetic stale/partial; corrected live gross higher but still <$1 |
| Prices | WMON $0.008535967, BNB $457.27, etc. (2026-12-24) | live snapshot: WMON $0.00876599, MON $0.00882495, BNB $458.973, WETH $1541.48, SOL $60.26 | Minor mark-to-market changes; direction unchanged |
| Monad WETH 0xEE8c | Listed as residual in balance file | unwrapETH reverts because WETH()=WMON (`0x3bd359…`); value ~$0.000017, not swept | Dossier did not claim unwrap of this token; we confirmed it is not a path |
| Other chains | Taiko/Arbitrum/Scroll residuals listed as gas-negative/marginal | Verified: Taiko WETH net +$0.00237, TAIKO/USDC swaps gas-negative; Arbitrum ARB→WETH net -$0.00044; Scroll USDT+USDC gross $0.00156; Hemi dust exit not verified | Dossier mostly right; tiny positives still uneconomic after bridges |
| Code/selectors | All 4 selectors live on 23 chains | Re-verified live `facets()` selectors, code sizes, owners; fresh code hashes saved | Confirmed unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live Relay quotes captured in `evidence/relay_quotes_final.json` and
`evidence/relay_quotes_combined.json`:

- **ETH→Monad:** 0.001 ETH → 171.060159571672288669 MON. Input $1.541821 → output
  $1.500101 (impact $0.041720, ~1 s). Gas token = MON/WMON. Fallback: Monad official
  bridge / CEX MON if available.
- **Monad→ETH:** combined 185.35 MON → 0.00102096781887168 ETH. Input $1.632841 →
  output $1.576464 (impact $0.056377, ~4 s). Fallback: swap MON→USDC on Monad DEX and
  bridge via Relay/LiFi; CEX.
- **ETH→BSC:** 0.001 ETH → 0.00330164554470034 BNB ($1.541821 → $1.510598; impact
  $0.031223). **BSC→ETH:** combined 0.0034218 BNB → 0.000994028450654015 ETH
  ($1.569402 → $1.534868; impact $0.034534). Fallbacks: official BSC bridge, swap to
  USDC/deBridge, CEX BNB.
- **ETH→Mode:** 0.001 ETH → 0.000961300365010997 ETH ($1.541024 → $1.481387; impact
  $0.059637). **Mode→ETH** for the ~$0.0026 residual returned HTTP 400 from Relay
  (below minimum taker amount); fallback official Superbridge/OP bridge has ~7-day
  challenge and fixed cost > value; CEX path uncertain.
- **Soneium:** ETH→Soneium quote attempt hit Relay 429 after repeated queries
  (UNVERIFIED exact quote); **Soneium→ETH** for ~$0.0059 returned HTTP 400 (below
  minimum). Fallback official bridge/7-day withdrawal costs exceed value. Gas token on
  Soneium/Mode is ETH itself.
- **Net repatriated value:** Monad all-in net **+$0.03408** (`start $1.541821`,
  harvest on-chain net `$0.12468`, combined exit quote → `~$1.576` back);
  BSC all-in net **-$0.00695**; every other chain is below bridge minimum/fees or
  gas-negative. All details/arithmetic in `evidence/calculations.json`.

## 3. Private mempool / front-running

- **BSC:** public mempool; recommended **bloXroute BSC Protect** or **48Club** private
  endpoint via `PRIVATE_RPC_URL`. A copycat seeing the calldata can substitute their own
  recipient and take the dust.
- **Monad:** no canonical Flashbots relay; submit via private RPC/provider endpoint
  (`PRIVATE_RPC_URL`) and keep each call atomic; do not leave pending public txs.
- **Soneium & Mode (OP Stack):** no public mempool; sequencer receives txs directly in
  FCFS order, so submitting through the chain RPC is the ordering path; no private relay
  needed. Mitigation for all: single atomic tx per call, immediate submission,
  preflight, tiny exposure.
- Copycat analysis: direct function calls name attacker as recipient; a searcher can
  front-run only on BSC/public-mempool routes and capture the dust; worst-case loss to
  us is gas, upside caps at ~$0.19.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — unnecessary (capital is dust).** The path
   requires no principal: all selectors spend the diamond's own balances and accept
   `payer=address(2)`/`recipient=attacker`. Only native gas is needed: Monad gas for
   three sweeps + WMON unwrap = `575,885 + 50,000 = 625,885` gas × 102 gwei = 0.06384
   MON ≈ **$0.000563**; BSC 250,030 gas × 50M wei = 0.0000125 BNB ≈ **$0.00574**;
   Soneium 57,076 gas × 13M wei ≈ **$0.00114**; Mode 56,880 × 1,000,252 wei ≈
   **$0.000088**. None approaches the $500 budget. Canonical Aave V3 Pool
   `0x794a…14aD` and Balancer Vault `0xBA12…F2C8` have **no code on Monad**
   (`code_size 0`); on BSC Mode Balancer Vault code exists (24,512 bytes) and Soneium
   (2,109 bytes) but flash-borrowing cannot pay native gas (sender must already hold
   the gas token) nor increase the fixed diamond residual. Any flashloan fee would only
   reduce the tiny net; e.g. Aave V3 Polygon fee evidence is 5 bps (not on these chains),
   and no Aave deployment was found on Monad/BSC/Soneium/Mode at the canonical address.
2. **Acquisition-only flashloan — not applicable.** No token/position is acquired;
   swaps use the diamond's existing balances with `payer=address(2)`.
3. **LP/receipt/PT token flashloan — not applicable.** The diamonds hold only residual
   native/WETH/WMON/USDC/USDT/WSOL/meme dust; no LP/receipt/PT tokens unlock the path.
4. **Flashloan + collateralized loop — not meaningful.** Residual balances are fixed
   and one-shot; after one sweep the balance is 0, and loops multiply zero. No collateral
   or leverage scales a fixed diamond balance; borrowing adds fee with no upside.
5. **Cross-chain / non-atomic variant.** Each chain sweep is atomic on that chain with
   no time lock. Bridge funding (Relay ~1–4 s) is non-atomic and not flashloanable
   across chains. Best non-atomic funding is the quoted 0.001 ETH bridge per chain.
6. **Final determination: unnecessary (gas-only dust).** `flashloan_feasible=false`,
   `flashloan_provider="none (unnecessary: gas-only capital <$0.006/chain; no principal)"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal $0; Monad gas $0.00056; BSC gas $0.00574;
  Soneium $0.00114; Mode $0.00009. The tested ETH-treasury bridge 0.001 ETH is
  **$1.5418** (Monad route); this fits the $500 budget. No token acquisition, no
  flashloan fee, no lock.
- **Loopability:** false (`loops=0`). Binding constraint is the one-shot residual
  balance of each diamond (zero after sweep). No shares/receipts to compound; repeat
  calls revert or return zero (`value` checks). Profit decay after loop 1 = 100% to $0;
  stop when balances are zero.

## 6. Maximum profit and siblings

- **Optimized live result:** Monad gross $0.12524 (USDC→7.408819 WMON $0.06495;
  WSOL→6.854669 WMON $0.06009; wrap native 0.021592 WMON $0.000189; dust $0.000017)
  − gas $0.00056 = **$0.12468 net**. BSC gross $0.06082 − gas $0.00574 = **$0.05509**.
  Soneium gross $0.00591 − gas $0.00114 = **$0.00477**. Mode gross $0.00261 − gas
  $0.000088 = **$0.00252**. Taiko WETH unwrap net **$0.00237** (TAIKO/USDC swaps
  gas-negative −$0.026 / −$0.015); Arbitrum ARB→WETH **−$0.00044**; Scroll tokens gross
  **$0.00156**. **Max verified on-chain net across all chains = $0.19098**
  (`evidence/calculations.json`). Hemi dust (~$0.003 gross) has no verified exit and is
  excluded (`UNVERIFIED`).
- **Sibling table (fresh pins; full raw in `evidence/pinned_live_state.json`):**

| Chain | EisenDiamond | Live held value (fresh pin) | Estimated net | Status / evidence |
|---|---|---|---|---|
| Monad (143) | `0x787C…265f` | USDC 64,783 → 7.4088 WMON; native → 0.02159 WMON; WSOL 1,114,297 → 6.8547 WMON; $0.12524 gross | $0.12468 | fork PASS; `forge_fork_monad.log` |
| BSC (56) | `0xf1af…881e` | USDT 59.6e15 → 0.00012987 WBNB; USDC 1.279e15 → 0.000002787 WBNB; $0.06082 gross | $0.05509 | fork PASS; `forge_fork_bsc_soneium_mode.log` |
| Soneium (1868) | `0x7E36…3B9d` | WETH 3,837,053,739,807 wei ($0.00591) + USDC 86 raw | $0.00477 | fork PASS |
| Mode (34443) | `0x37Cb…144C` | WETH 1,691,126,418,997 wei ($0.00261) | $0.00252 | fork PASS |
| Taiko (167000) | `0xFA0e…731d` | WETH 0.000009757 ($0.01505); TAIKO 0.07494; USDC 0.019213 | WETH +$0.00237; swaps negative | eth_call PASS; `sweep_call_simulations.json` |
| Arbitrum (42161) | `0xf1af…881e` | ARB 0.038433 → 0.000002642 WETH ($0.00408) | −$0.00044 | eth_call PASS; gas > output |
| Scroll (534352) | `0xA065…2093` | USDT 1,528 raw + USDC 31 raw ($0.00156 gross); STONE dust | +$0.00156 (unbridged) | `pinned_live_state.json` |
| Hemi (43111) | `0x3E25…9Ad4` | WETH dust + USDC.e 1,393 + USDT 1,789 (~$0.0032 gross) | UNVERIFIED exit | not exit-verified |
| Base/Linea/Core/Mantle/Berachain/Rootstock/Zircuit/Hyperliquid/Plume/Flow/Katana/Bitlayer/Cronos/Megaeth | addresses in `pinned_live_state.json` | all dust/zero (max dust <$0.000001; Base WETH 116,734 wei etc.) | $0 | live reads checked |
| Abstract (2741) | `0x8280…E31d` | newer 14,688-byte diamond, no token balances | $0 | `pinned_live_state.json` |

- **Sibling search / duplicates:** 23 readable chains verified (Blast excluded dead,
  TVL 0, RPC failure per dossier); no other EISEN value-holding family found; search
  of `pocs/INDEX.csv` and all execution reports found no overlap beyond EX-217 itself.
- **Caps:** exit liquidity: WSOL/WMON factory 0xCe104 pool gave 6.85 WMON vs spot
  ~$0.066 (≈10% price impact); USDC/BSC pancake pools fine; 1inch/openocean-style
  aggregator routes not used; bridge minimum/fee dominates every chain except Monad.

## 7. Timing, locks and maturity

- **Gate:** none; no oracle/epoch/keeper/victim/signature. Callable now (T0) by any
  EOA; balances are one-shot and mutable by future flows/other sweepers.
- **Locks >24h:** none; `maturity_days=0`, `maturity_date=""`.
- **Calendar:** T0 preflight/fork → T0 bridge 0.001 ETH via Relay (~1 s) → T0+minutes
  fresh state read + execute sweeps/atomic calls → T0+minutes bridge WMON/MON back via
  Relay (~4 s) → done. On Mode/Soneium official bridge fallback would add ~7-day
  withdrawal (not economic; skip). No dated gate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner `0x6e9Ad…` upgrades facets/removes selectors or sweeps balances | L | H | Preflight code length 935; simulate on fork at pin immediately before send; act now | State can vanish; no recovery |
| Smart contract: function reverts due hidden guard/pause/reentrancy | L | M | Fork tests pass on all 4 chains; negative controls show sentinel checks only; script assertions | Abort, gas only |
| Token behavior: fee-on-transfer/blacklist/non-standard WSOL/USDT | M | L | Only use verified swap outputs; WSOL is standard wrapped token; fork tests pass; exclude failed paths | Dust loss |
| Market/liquidity: WSOL/WMON pool shallow (~10% slippage) / WMON price move | M | L | Used exact live quotes (6.8547 WMON out); immediate swap; small size | ≤$0.06 gross |
| Execution: gas spike, RPC failure, nonce/key handling | M | L | Gas price abort threshold; dry-run default; env-only key; private RPC | Gas ~$0.01 per chain |
| MEV/front-running: copycat on BSC/public mempool alters recipient | M | M | bloXroute/48Club private RPC on BSC; Monad private RPC; Soneium/Mode FCFS sequencer | Copycat takes dust; we lose gas |
| Bridge: Relay min/failure (Mode/Soneium HTTP 400), 7-day official exit, CEX no support | M | L | Captured quotes for Monad/BSC/Mode funding; skip chains below min; fund only best chain | Up to ~$1.54 stranded if bridge lands but exit fails |
| Regulatory/legal: sanctions/allowlist/KYC | L | L | Permissionless public calls, no KYC/allowlist; dust; legal review if scaling | Low |
| Counterparty/admin: owner EOA / upgradeability; off-chain keeper none | L | H | Live code check; immediate execution; no reliance on keeper | Upgrade risk |
| Operations: multiple chains need gas funding | M | L | Prioritize Monad only; execute one chain per env; skip uneconomic chains | Low |

**Worst-case loss:** gas across attempted chains (~$0.0006–$0.006 per chain) plus up to
0.001 ETH (~$1.54) if a bridge funds a chain and repatriation fails; no principal or
victim approvals at risk. With pre-held gas tokens, worst-case loss is <$0.01.

## 9. Execution package

- **`broadcast/script/Sweep.s.sol`** — chain-id dispatch (143/56/1868/34443), dry-run
  `vm.prank` / broadcast `vm.startBroadcast(pk)`, exact calls above, balance-zero
  assertions; no helper deployment.
- **`broadcast/submit.sh`** — chain-id whitelist (143/56/1868/34443), code length
  935-byte check, gas-price cap, dry-run default, `--broadcast` requires
  `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_DUST_NO_GO=YES`, `PRIVATE_KEY` from env, uses
  `PRIVATE_RPC_URL` if provided.
- **`broadcast/unsigned_tx.json`** — unsigned per-chain calldata templates (Monad 3,
  BSC 2, Soneium 1, Mode 1) with expected outputs and selectors; no secrets.
- **`broadcast/README.md`** — exact commands per chain, env names, addresses, expected
  output, abort conditions, explorer links, private routes, rollback.
- **Dry-run logs:** `evidence/dry_run_monad.log`, `dry_run_bsc.log`,
  `dry_run_soneium.log`, `dry_run_mode.log` (all pass, matching values above).
- **Broadcast command example (Monad):**
  `RPC_URL=… PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES
  PRIVATE_RPC_URL=… ./submit.sh --broadcast`.
- **Rollback/exit:** single atomic calls per sweep; if a later call fails after earlier
  ones, already-received WMON/WBNB/native dust remains in attacker EOA and can be
  unwrapped/bridged; no helper contract or approval to revoke beyond in-call approvals.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:

1. **Profit < $5:** maximum verified on-chain net after gas across all chains is
   **$0.19098**; the best single-chain all-in ETH-treasury route (Monad) nets
   **+$0.03408**; Polygon-like 10× threshold is unmet by >25×. Even the gross ceiling
   (all chains, before gas/bridges) is ~$0.24–$0.28.
2. **Bridge/minimum gates dominate:** BSC all-in is negative (-$0.00695); Soneium/Mode
   residuals ($0.0059/$0.0026) are below Relay's minimum (HTTP 400) and official
   7-day OP withdrawal costs exceed value; Taiko/Arbitrum/Scroll/Hemi dust cannot
   cover fixed bridge fees (or are gas-negative).
3. **One-shot, non-loopable, mutable:** fixed residual balances held by diamonds; any
   sweeper can take them first; owner can upgrade facets; no compound loop. WSOL
   residual omitted by dossier is the only material correction (~$0.060), still dust.
4. **No flashloan/loop lever:** path requires $0 principal; flashloan adds fee and cannot
   pay native gas or scale fixed balances.

What would flip to GO: any reachable EISEN diamond acquiring >$5 net extractable value
(e.g., >$5 liquid ERC20/native, or high-throughput residual flows) while public
selectors remain; also a bridge route with negligible fixed cost for the small chains
would only add <$0.05. Current values are far below $5.

## 11. Evidence index

- `evidence/pinned_live_state.json` — 23-chain fresh pins, block hashes/timestamps, code,
  native/token balances, `facets()` and selector presence, gas prices.
- `evidence/code_hashes.json` — per-chain runtime sizes and keccak hashes recomputed at pin.
- `evidence/vulnerable_source_excerpt.md` — verified WithdrawFacet/LibPayments/swap-payer
  source excerpt.
- `evidence/sweep_call_simulations.json` — exact `eth_call` outputs and `eth_estimateGas`
  for Monad, BSC, Soneium, Mode, Taiko, Arbitrum.
- `evidence/approved_contracts_and_extra_calls.json` — allowlisted contracts per chain,
  Taiko/Arbitrum alternative swap calls.
- `evidence/negative_controls.json` — invalid payer/wrap-over-balance/non-whitelisted
  factory reverts.
- `evidence/forge_tests/`, `evidence/forge_fork_monad.log`,
  `evidence/forge_fork_bsc_soneium_mode.log` — Foundry fork proofs.
- `evidence/prices_snapshot.json`, `evidence/calculations.json` — live pricing snapshot
  and exact arithmetic (gross/gas/net/all-in).
- `evidence/relay_quotes_final.json`, `evidence/relay_quotes_combined.json`,
  `evidence/flashloan_lenders.json` — live bridge quotes and lender checks.
- `evidence/dry_run_*.log` — guarded dry-run logs for all four primary chains.

**UNVERIFIED items/blockers:**
- Hemi residual exits (~$0.0032 gross) not exit-verified (no route/DEX simulation);
  excluded from max. Its value is dust regardless.
- Soneium ETH→Soneium Relay quote not captured (HTTP 429 after rate-limit); Soneium→ETH
  tiny amount rejected 400; Mode→ETH tiny rejected 400. Exact bridge quotes for these
  dust amounts could differ, but fixed/minimum costs exceed the residuals.
- Base/Linea/Core/Mantle/Rootstock/Zircuit/Hyperliquid/Plume/Flow/Katana/Bitlayer/
  Cronos/Megaeth token inventories rely on the dossier's 1,234-token scan + our live
  wrapped/stable balance checks; live reads all showed zero/negligible dust. No
  hidden value was observed, but exhaustive per-chain token enumeration beyond that is
  not re-run for all 23 chains (UNVERIFIED).
- Blast excluded (dead chain, all RPCs failed, TVL 0).
