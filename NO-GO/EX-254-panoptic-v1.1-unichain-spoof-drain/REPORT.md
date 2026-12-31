# EX-254 — Panoptic V1.1 — Unichain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:35:00Z / Unichain block 67844641 (`0xdc4ca765...7904fffcb`, timestamp 1798593000 = 2026-12-30T01:10:00Z)
**Dossier:** `extractables/conditional/EX-254-panoptic-v1.1-unichain-spoof-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Panoptic V1.1 position-list fingerprint bug is still live in the verified implementation and the three Unichain
pools still hold the exact same tracked idle balances at fresh pin 67844641 (`ed26` 1,006,513,046,490,307 wei ETH +
6,964 raw USD₮0; `cc48` 22,118 raw USDC + 2,384 sats WBTC; `6d12` 17,788 raw USD₮0 + 869 sats WBTC). A fresh fork at
that pin reproduces the dossier's raw profits exactly: **gross $3.1259**, **in-chain net $3.0461** after 21.4M gas
and DEX exit/entry costs, and **all-in ETH-treasury net $2.8970** after live Relay funding/repatriation. Both are
below the **$5** GO floor. Decisively, the Pyth freshness gate is **not manufacturable**: both feeds are stale
(180.7 and 483.5 days old, `getPriceNoOlderThan(7200)` reverts `StalePrice`), Hermes returns 401 without a key and
403 `Not entitled ... crypto spot` with the environment key, and replaying a 1-second-old Pyth Core VAA from Arbitrum
reverts `InvalidWormholeVaa` (0x2acbe915) on Unichain's old Wormhole core. **Expected net now = $0; max potential
net if the oracle gate were solved = $2.897; minimum all-in capital = $12.87.** NO-GO.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Panoptic V1.1 on Unichain (chain id 130); pinned live block **67844641**, hash
  `0xdc4ca765160c6395e2f053de69bb6b544c369c363d9ddc4303997597904fffcb`, timestamp `1798593000`
  (2026-12-30T01:10:00Z). Dossier pin was block **67669830** (~2 days earlier).
- **Deployed code (fresh pin, `cast code`/`cast codehash`):** PanopticPool impl
  `0x0000000000035D9945Bf4d24393828e920376bAe` 24,552 B, codehash `0x28ee1170d0fa309fef7c75ab6fef8611e975339d168f7fef1c9059b05cb4c76e`;
  CollateralTracker impl `0x00000000000308eA65EdD5142b8189A17D2DEcFA` 21,472 B, codehash
  `0x733873401000c64b1e3a8d69e062642903b9973903235bb99fce2026116ed116`; Factory
  `0x0000000000000CF008e9bf9D01f8306029724c80` 20,360 B; SFPM `0x0000000000000aAbbcfCA8100a9ee78124E97B33`
  22,959 B; PanopticMath `0x000000000002a1aeE756F088F0ab4a98A9866F55` 13,774 B; all four pools are 310-byte
  clones with unchanged code sizes (ed26, cc48, 6d12, 00349). No upgrade/pause admin was found on V1.1.
- **Bug path (deployed code, unchanged):** `PanopticPool._validatePositionList` accepts any caller-supplied tokenId
  list whose XOR fingerprint over `uint248(keccak256(abi.encode(tokenId)))` plus total leg count equals
  `s_positionsHash[account]`; no ownership/existence/pool check. The 5-arg `CollateralTracker.withdraw(assets,
  receiver, owner, positionIdList, usePremiaAsCollateral)` burns shares, performs checked
  `s_poolAssets -= uint128(assets)`, then accepts the forged collision list in `validateCollateralWithdrawable`,
  letting the attacker withdraw tracked idle collateral (`s_poolAssets`) while open short legs remain. The checked
  subtraction caps extraction at tracked idle `s_poolAssets`; `s_inAMM` and untracked PoolManager surplus cannot
  move.
- **Live state at pin 67844641 (`evidence/live_state_unichain_pin67844641.json`):** `getPoolData()` first value
  (`s_poolAssets`) is **1006513046490307** wei ETH / **6964** raw USD₮0 for `ed26`; **22118** raw USDC / **2384**
  sats WBTC for `cc48`; **17788** raw USD₮0 / **869** sats WBTC for `6d12`; **1** wei ETH / **109726** raw USDC for
  `00349`. All 10 known Unichain pools were re-read: the other six have `s_poolAssets` ≤ 3 raw; none is material.
  `ed26` CT1 asset is `0x9151...EcC5` (USD₮0), `cc48` CT0/CT1 are USDC/WBTC, `6d12` CT0/CT1 are USD₮0/WBTC.
- **Path reachability today:** `slot0` calls `Pyth.getPriceNoOlderThan(feed, 7200)`. At pin, ETH/USD stored price
  `161834500000` expo -8 publishTime **1782979802** (age 15,613,198 s = 180.71 days) and BTC/USD `10875139000000`
  expo -8 publishTime **1756817007** (age 41,775,993 s = 483.52 days); both calls revert `StalePrice`. Exploit
  transactions therefore revert before `mintOptions`; raw `mintOptions` is conditionally safe-mode-allowed only after
  a fresh price.
- **Fresh fork reproduction (`evidence/fork_freshpin_ExploitAllUnichain.log`):** at block 67844641 with stored-price
  Pyth mock (what-if), `Exploit_ed26` PASS gas 6,962,973 profit 996,524,486,356,510 wei + 6,798 raw USD₮0;
  `Exploit_cc48` PASS gas 6,793,870 profit 19,513 raw USDC + 2,358 sats WBTC; `Exploit_6d12` PASS gas 6,649,014
  profit 16,741 raw USD₮0 + 858 sats WBTC; 256-run fuzz PASS. Our self-contained `PanopticV11Drainer` fork test
  reproduces the identical deltas (`profit_eth_wei 996524486356510`, `profit_usdt0 23539`, `profit_usdc 19513`,
  `profit_wbtc 3216`) in 21,412,665 gas including deploy.

### Difference table (dossier vs live/fresh)

| Item | Dossier said | Live/fresh observation | Difference |
|---|---|---|---|
| Pin block | 67669830 | fresh pin 67844641 | 174,811 blocks later; same state |
| Tracked `s_poolAssets` (ed26/cc48/6d12) | 1,006,513,046,490,307 + 6,964; 22,118 + 2,384; 17,788 + 869 | identical at block 67844641 | no state change |
| Pyth gate | "fresh signed Pyth VAA via permissionless updatePriceFeeds (singleUpdateFeeInWei=0); Hermes 401 not tested" | `StalePrice` live; `singleUpdateFeeInWei=0`; Hermes 401 no key, **403 Not entitled crypto spot** with env key; replaying a fresh Arbitrum Pyth Core VAA (tx `0x701984...`, publishTime 1798592858, age 1 s) on Unichain reverts **`InvalidWormholeVaa` 0x2acbe915** | Dossier overstated gate reachability: Unichain Pyth's old Wormhole core current guardian set is 7 (old 19-key set, expiry 0), while current Pyth Core VAAs use guardian set 1 (5-key set; set 1 on Unichain expired 1732215831). Permissionless update is not actually possible with current Pyth data. |
| Gross profit | $3.167811 at ETH $1560.90 / WBTC $48,796.70 | **$3.125864** at ETH $1540.73 / WBTC $48,117.48 | −$0.0419 from lower prices |
| Gas | 20,405,837 gas × 1.5e6 wei = $0.04778 | fresh 3 tests 20,405,857; package deploy+attackAll 21,412,665 gas = **$0.04949** | +$0.0017 |
| Net | $3.1200 (omits bridge/DEX) | in-chain **$3.0461**; all-in ETH treasury **$2.8970** | −$0.223 after DEX fees/slippage, Relay funding+return fees |
| Capital | ≈$12.8 across 3 pools | **$12.6515** principal (0.004026 ETH $6.203 + 13,012 sats WBTC $6.261 + 88,472 raw USDC $0.0885 + 99,008 raw USD₮0 $0.0989) | matches |
| 00349 residual | 1 wei ETH + 109,726 raw USDC, `ZeroLiquidity` | fresh `getPoolData` 1 wei ETH + 109,726 raw USDC | unchanged; not exploited |
| Minor dossier typo | "2 pools token profits" | 3 pools (ed26, cc48, 6d12) | editorial only |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Gas token:** Unichain's native gas token is **ETH** (no separate gas-token acquisition). Gas price at pin
  1,500,000 wei (0.0015 gwei); 21.4M gas costs 0.00003212 ETH (~$0.0495).
- **ETH → Unichain:** live Relay quote (`api.relay.link /quote`, 2026-12-30) for **0.01 ETH** Ethereum→Unichain:
  output **0.00998200819968472 ETH**, relayer fee **0.00001799180031528 ETH ($0.027711)** plus origin gas
  0.000003407991385766 ETH ($0.005249), ~2 s, input $15.402. This funds the $12.65 principal plus gas. Fallback:
  canonical Unichain OP Stack L1StandardBridge/Superbridge (canonical withdrawal has ~7-day challenge; deposit
  confirmation ~minutes), or a CEX; Across API returned HTTP 404 for 1→130 at test time.
- **Unichain → Ethereum:** exit token legs on Unichain Uniswap v4 pools then Relay native ETH back. Live DexScreener
  liquidity: WBTC/ETH `0x764a...e08f` $69,640; WBTC/USDC `0x53b0...d5b24` $19,608; WBTC/USD₮0 `0xc349...8df6a` $8,652;
  USD₮0/ETH `0x04b7...b16` $428,504; USD₮0/USDC `0x77ea...c9` $147,654; USDC/ETH `0x3258...39d9` $2,460,763.
  Live Relay quote Unichain→Ethereum **0.012 ETH** → **0.011924443526507096 ETH**, fee $0.116319
  (0.0000755565 ETH), ~4 s. The all-in model funds 0.01 ETH, exits all tokens to ETH, and relays back
  0.0119606 ETH; net after initial spend = 0.0018818 ETH = **$2.8970** (`evidence/calculations.json`).
- **Fallback risks:** canonical 7-day withdrawal is slow but trust-minimized; Relay is fast/cheap (~4 s) but adds
  counterparty/bridge risk; a CEX route requires KYC and fixed fees larger than the ~$3 gross.

## 3. Private mempool / front-running

Unichain is an OP Stack L2 with a centralized sequencer and **no public pending-tx mempool**; no documented
Flashbots Protect/MEV Blocker private relay for Unichain was verified. Use a dedicated/private RPC or direct
sequencer endpoint and submit a **single atomic transaction** (as in `PanopticV11Drainer.attackAll`) so no partial
state is exposed. A copycat seeing the spoof lists can only race to drain the same ~$3 residual; the path is
currently blocked by the oracle gate anyway. No public-mempool submission is recommended.

## 4. Flashloan feasibility

1. **Atomic flashloan of required assets:** required capital is native ETH 0.004026 (4× ed26 `s_poolAssets`) plus
   USD₮0 99,008 raw, USDC 88,472 raw, WBTC 13,012 sats — total **$12.6515** (including seed/principal). This is
   **39× below the $500 budget**, recovered in the same atomic transaction, so absolute fee cost matters: any
   flash premium paid on $12.65 (even 5 bps = $0.0063) reduces the already-below-$5 net. Live check: canonical Aave
   V3 Pool `0x87870B...` and Morpho `0xBBBBB...` have **0 bytes of code** on Unichain; the canonical Balancer
   address `0xBA122...` has 1,546 B (not the 24,512 B Vault) and is not a verified lender. Determination:
   **unnecessary** (capital dust, exact numbers; no lender fee needed). `flashloan_feasible=false`,
   `flashloan_fee_usd=0`.
2. **Acquisition-only flashloan:** same answer — borrowing the token legs adds fee and callbacks for an asset base
   of $12.65; none needed. Acquisition via Relay ETH + Uniswap v4 swaps costs ~$0.019 (0.30% conservative) and is
   recovered.
3. **LP/receipt/PT token flashloan:** not applicable — the position is deposited as native/ERC-20 CT shares; no
   PT/receipt token is held by the pool or needed.
4. **Flashloan + collateralized loop:** not applicable — no loop; one-shot drain of tracked idle balances; a loop
   cannot re-create `s_poolAssets` (checked subtraction leaves dust).
5. **Cross-chain/non-atomic variant:** not needed; capital originates atomically via Relay ETH funding; the only
   non-atomic element (Pyth oracle freshness) is a gate, not a funding constraint, and is unsatisfiable today.
6. **Final determination:** unnecessary with exact numbers ($12.65 principal, $12.87 all-in capital << $500;
   $2.897 net < $5).

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **$12.6515** (ETH 0.004026 + WBTC 13,012 sats + USDC 88,472 raw + USD₮0
  99,008 raw) + gas $0.0495 + acquisition swap $0.0193 + Relay funding relayer fee $0.0277 + origin gas $0.00525 +
  Relay return fee $0.1161 = **$12.869 ≈ $12.87**. Fits the $500 budget with $487.13 headroom.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Each pool's tracked idle balance is drained to
  ~2 wei dust in one tx; the checked subtraction prevents a second withdrawal beyond `s_poolAssets`. There is no
  time-accruing/epoch/referral stream. Binding constraint is the live `s_poolAssets` cap ($3.1259 gross), not
  capital. No cumulative curve can exceed the one-shot cap; a loop cannot reach $5.

## 6. Maximum profit and siblings

- **Maximum extracted at current state:** gross **$3.125864** (ETH 996,524,486,356,510 wei = $1.5354; USD₮0 6,798
  raw = $0.0068; USDC 19,513 raw = $0.0195; WBTC 2,358 sats = $1.1346; USD₮0 16,741 raw = $0.0167; WBTC 858 sats =
  $0.4128). In-chain net after gas/DEX = **$3.0461**; all-in from ETH treasury **$2.8970**. Capped by `s_poolAssets`;
  `s_inAMM` (~0.5482 ETH in ed26, 9.46 USDC in cc48, 9.69 USD₮0 in 6d12) and untracked PoolManager balances cannot
  be withdrawn past the checked subtraction.
- **Sibling table (fresh reads at pin / Base 77031550 / Ethereum 26740054; `evidence/siblings_base_ethereum_fresh.json`):**

| Target | Chain | Address | Tracked `s_poolAssets` / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| ed26 / cc48 / 6d12 | Unichain | `0x0000ed26...`, `0x0000cc48...`, `0x00006d12...` | ETH 0.0010065 + USD₮0 0.006964; USDC 0.022118 + WBTC 0.00002384; USD₮0 0.017788 + WBTC 0.00000869 | $3.1259 gross / $2.897 all-in | live code, but Pyth gate blocked + <$5 | fresh pin 67844641 fork |
| 00349 | Unichain | `0x00000349...` | 1 wei ETH + 109,726 raw USDC ($0.1097) | ≤$0.11 | blocked: S0=1 wei → `ZeroLiquidity` per dossier PoC (not re-forked) | dossier + fresh `getPoolData` |
| Other 6 Unichain pools | Unichain | `0x00000000...0cd1`, `...2818`, `...4cea`, `349c...`, `...0344`, `...0bdc` | `s_poolAssets` ≤3 raw each | $0 | empty/dust | fresh `getPoolData` |
| Base 0x128f / 0x36a3 | Base | `0x128f8227...c330`, `0x36a3088b...4f27` | tracked 2/2 and 2/348 raw (dust); untracked 0.189 ETH + 548 USDC locked by checked subtraction | $0 | untracked surplus stuck | fresh pin 77031550 |
| Ethereum 0xdfbf / 0x9de7 / 0x5e0e | Ethereum | `0xdfbf...6e50`, `0x9de7...ae63`, `0x5e0e...ae21` | tracked 1-2 raw each | $0 | dust | fresh pin 26740054 |
| Panoptic V1 (EX-253) | Ethereum | WAAC pool | sibling XOR bug, 2 WAAC (~$0.70 gross) | ~$0.04-0.45 | NO-GO dust; distinct chain/version | pocs/INDEX.csv |
| Panoptic V2 (EX-21) | Ethereum | V2 pools | different premia bug; safeMode 3 lock; $192k TVL | $0 unprivileged | NO-GO privileged/time lock | existing report |

- **Overlap/duplicates (`evidence/overlap_check.json`):** EX-254 is the only Unichain Panoptic V1.1 dossier; EX-253
  (V1/Ethereum) and EX-21 (V2/Ethereum) are distinct. No prior report covers these three Unichain pools; no duplicate
  GO.

## 7. Timing, locks and maturity

- **Lock:** none; atomic within one block. `maturity_days=0`, `maturity_date=""`.
- **Gate:** fresh Pyth prices within 7,200 s for ETH/USD and BTC/USD feeds. At pin both are stale by 180.7 and 483.5
  days. A fresh Pyth VAA cannot be verified on Unichain: Unichain Pyth routes through old Wormhole core
  `0xb27e5ca2...` whose current (and only unexpired) guardian set is **7** (19 keys, expiry 0) and whose set 1
  expired `1732215831`; current Pyth Core updates (Arbitrum tx `0x701984...`, publishTime 1798592858, age 1 s)
  use new guardian set 1 (5 keys) and revert `InvalidWormholeVaa` (0x2acbe915) on replay at block 67844641.
  Hermes keyed requests get HTTP 403 `Not entitled ... crypto asset spot`. The gate is **not permissionlessly
  manufacturable** and not merely a waiting period.
- **If gate were somehow restored:** single atomic transaction T0 (fund on Unichain via Relay ~2 s) → approve/pull
  → deposit/mint/withdraw all three pools in one tx (~21.4M gas, 0.0015 gwei) → swap tokens to ETH on Uniswap v4
  (~seconds) → Relay back to Ethereum (~4 s). No dated maturity calendar exists because the gate has no known
  next-open time.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (upgrade/pause/hidden guard/revert) | L | H | Verified impl/CT codehashes and clone sizes at fresh pin; fork test executes all three pools; abort if codehash/state changes | L (no upgrade found on V1.1; safeMode conditions could change) |
| Market (ETH/WBTC price, DEX slippage/exit liquidity) | M | H | Deep Uniswap v4 pools ($8.6k–$2.46M); size is ~$3; conservative 0.30% fee + 0.05% slippage modeled; still <$5 even at zero cost | M (profit floor already failed; price rise ~+60% could change economics only if gate solved) |
| Execution (gas/RPC/nonce/approval) | L | M | Dry-run default; preflight chain/codehash/state checks; atomic tx; low Unichain gas | L |
| MEV/front-running (copycat races spoof drain) | M | L | Single atomic tx via dedicated RPC; residual capped at ~$3; path currently blocked; no public mempool on OP Stack | L |
| Bridge (Relay downtime/counterparty; canonical delay) | L | M | Live Relay quotes (~2–4 s, $0.03–$0.12); fallback canonical L1StandardBridge (~7-day withdrawal) or CEX | L-M (fixed fees eat ~$0.15 of ~$3 gross) |
| Regulatory/legal (sanctions/KYC/token status) | L | L | Own-wallet permissionless DeFi calls on unrestricted public contracts; no mixer/allowlist; comply with local law | L |
| Counterparty/admin (Pyth/Wormhole upgrade control, PoolManager) | H | H | Gate already blocks; monitor Pyth/Wormhole admin; abort preflight if stale; no funds at risk if tx reverts | H (admin upgrade needed to unblock oracle) |

- **Worst-case loss:** if the tx reverts, only gas (~$0.05). If the attacker funds 0.01 ETH via Relay (~$15.41)
  and the exploit reverts or cannot exit tokens, up to **$15.41** is stranded on Unichain (principals recoverable as
  ETH/tokens if wallet still controls them; exit routes exist on Uniswap v4/Relay). With profit $2.90, a failed
  bridge or full loss of funded capital is ~5–7× the upside; this asymmetry plus the <$5 floor makes NO-GO clear.

## 9. Execution package

- **Files:** `broadcast/src/PanopticV11Drainer.sol` (full three-pool contract with spoof lists), `test/ForkDryRun.t.sol`
  (what-if fork test + live `StalePrice` negative control), `script/PanopticV11Guard.s.sol` (guarded preflight),
  `run.sh` (preflight + dry-run fork tests; broadcast requires confirmation/key/Pyth fresh), `submit.sh`, `tx_unsigned.json`
  (replayed Arbitrum Pyth Core update template expected to revert `InvalidWormholeVaa`), `README.md`, `foundry.toml`.
- **Exact commands:** see `broadcast/README.md`. Dry-run: `RPC_URL=https://mainnet.unichain.org bash run.sh`.
  Guarded dry-run: `forge script script/PanopticV11Guard.s.sol:PanopticV11Guard --rpc-url "$RPC_URL" -vv`.
  Broadcast is deliberately gated by `CONFIRM_BROADCAST=YES_EX254_NO_GO` + `PRIVATE_KEY` env **and** live Pyth
  freshness; it aborts today.
- **Expected output (dry-run):** preflight chain 130, pinned codehashes, `ed26_idle=1006513046490307 cc48_idle=22118
  6d12_idle=17788 pyth_fresh=0`; fork tests PASS with exact what-if profits and `testStalePythReverts` PASS (gate
  reverts); guard script logs `Pyth feeds STALE/UNREACHABLE` and NO-GO. No tx signed/sent.
- **Abort conditions:** wrong chain id; codehash/state changed; any Pyth feed not fresh; missing/wrong confirmation
  or key; sender balances below required principal; any revert unwinds atomically.
- **Private mempool:** Unichain OP Stack sequencer has no public pending-tx mempool; submit via dedicated/private RPC
  or direct sequencer; single atomic tx is the mitigation.
- **Rollback/exit:** if a tx lands, caller receives ETH/USD₮0/USDC/WBTC; swap to ETH on Uniswap v4 and Relay to
  Ethereum. Do not execute given NO-GO; if funding via Relay fails, cancel/unwrap through Relay status/fallback.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence **HIGH**.

- **Decisive blocker 1 (gate):** live Pyth ETH/BTC feeds are stale at fresh pin 67844641 (publishTimes 1782979802 and
  1756817007; ages 180.71 d / 483.52 d; maxAge 7200 s) and `getPriceNoOlderThan` reverts `StalePrice`. Current Pyth
  Core VAA replay fails `InvalidWormholeVaa` 0x2acbe915 on Unichain's old Wormhole core (guardian set 1 expired vs
  current set 7); Hermes returns 401/403 not entitled for crypto spot feeds. The permissionless "fresh VAA" path
  the dossier assumed is not available on Unichain today.
- **Decisive blocker 2 (economics):** even if the gate were solved, gross is **$3.1259 < $5**, in-chain net
  **$3.0461 < $5**, and all-in ETH-treasury net **$2.8970 < $5**. Max (100% of tracked `s_poolAssets` across all
  10 Unichain pools plus the 00349 $0.11 blocked dust) cannot reach $5; with zero gas/bridge/DEX costs it is still
  $3.24.
- **What would change the verdict:** (a) Pyth/Wormhole restore fresh-price support for Unichain (contract upgrade
  or a legacy-format VAA signed by current set 7 accepted), **and** (b) tracked `s_poolAssets` value rises to ≥
  $5.15 gross (~+65% from $3.13, via ETH/WBTC appreciation or ~$2+ new deposits into tracked idle balances of
  these pools). With both, category would be `executable_within_budget` (capital $12.87 << $500, atomic).
- **Residual caveats for parent:** dossier's "conditional: can manufacture trigger permissionlessly" is refuted;
  update `narrative` accordingly. The spread between dossier net $3.12 and our all-in $2.90 is bridge/DEX/gas.

## 11. Evidence index

- `evidence/live_state_unichain_pin67844641.json` — raw block header, code sizes/hashes, all 10 pools' `getPoolData`,
  assets, Pyth stored prices/reverts, wormhole core, PM balances.
- `evidence/pyth_gate_negative_controls.json` + `evidence/pyth_replay_fail.log` — Hermes 401/403, arbitrum VAA
  replay `InvalidWormholeVaa` trace, guardian set details.
- `evidence/fork_freshpin_ExploitAllUnichain.log` + `evidence/fork_ExploitAllUnichain.t.sol` — fresh fork proof.
- `evidence/broadcast_dryrun.log`, `guard_dryrun.log`, `runsh_dryrun.log` — package simulation output.
- `evidence/calculations.json` — full arithmetic (gross, gas, DEX, capital, Relay quotes, all-in net).
- `evidence/prices_defillama.json`, `exit_liquidity_unichain.json`, `bridge_quotes.json`,
  `siblings_base_ethereum_fresh.json`, `gas_prices_and_lenders.json`, `overlap_check.json`.
- Pinned blocks: Unichain 67844641; Base 77031550; Ethereum 26740054; Arbitrum 537903774 (replay VAA source).
- **UNVERIFIED:** no live accepted fresh VAA on Unichain (blocked as above); whether Pyth/Wormhole admin will upgrade
  Unichain; 00349 `ZeroLiquidity` not re-forked (dossier PoC + fresh `getPoolData`); Balancer `0xBA122...` on
  Unichain code 1,546 B not identified as Vault; Pyth feed existence/entitlement on other chains beyond Arbitrum
  replay not exhaustively tested.
