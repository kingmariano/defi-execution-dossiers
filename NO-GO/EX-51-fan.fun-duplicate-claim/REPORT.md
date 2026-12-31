# EX-51 — fan.fun `Keys` — HyperEVM (chain id 999)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:50:27Z / HyperEVM block **54541115**
**Dossier:** `extractables/executable_now/EX-51-fan.fun-duplicate-claim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The duplicate-subscriber `claim()` bug is real in the deployed `Keys` bytecode
(`0x1Ce252...4eA44`, keccak `0xfc5cbb91...c6d9a54` unchanged at dossier pin and live).
At live block **54541115** there are **34** unlocked creators with pending decayed
keys, including the top target `0x3905F9b4...65b5A3487b4F96566` (`totalSupply=183`,
99 decayed keys across 2 subscribers, 84 remaining keys). The path is permissionless
(attacker buys 1 key then calls `claim` with duplicate self entries), and a fork at
the live pin proves it (7/7 tests).

**But it is a decisive NO-GO:** current HyperEVM block `gasLimit` is **3,000,000**
(the dossier's live bot tx at block 54,504,488 used 27.49M gas in an earlier
30M-gas block), so the maximum in-block copy list is ~150–160 entries. The optimized
top target yields **+$0.611 net** at N=150 (claim gas 2,735,571; net after buy cost
and gas). Total across all positive live creators is **≈$0.98** — below the $5
floor. Even ignoring the 3M block gas cap, the theoretical sum is only ≈$4.42.
Repatriation is also uneconomic: HyperEVM has no private mempool and HYPE→USDC
(0.3% HyperSwap fee) then HyperCore/CCTP or legacy Bridge2 (5 USDC minimum /
~0.20 USDC forwarding fee) costs more than the ~$0.6–$1.0 profit. Complete guarded
broadcast package is included in `broadcast/`.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned blocks, code
| Item | Value |
|---|---|
| Chain | HyperEVM / Hyperliquid L1, chain id **999** |
| Live pin | block **54541115**, hash `0xf29d31f6...45c91ca`, ts `1797904227` = **2026-12-22T01:50:27Z**, gasLimit **3,000,000**, baseFee 100,000,000 wei (0.1 gwei) |
| Dossier pin | block **54504487** (dossier/pocs print `5,450,487`; RPC block number is 54,504,487 — leading-digit formatting typo; hash `0xbc9aea45...21e93d`), ts `1797868200` = 2026-12-21T15:50:00Z |
| `Keys` | `0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44`, runtime **22,858 B**, keccak `0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54` (identical at dossier pin 54,504,487 and live pin 54,541,115) |
| Owner / fee destination | `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e` (unchanged) |
| Fee params | `protocolFeePercent=200`, `decayProtocolFeePercent=1000`, `decaySubscriberFeePercent=1000`, `PERIOD_DURATION=86400` (all live-verified) |
| Verified source | `evidence/source/Keys.sol` + `KeysLibrary.sol` (Etherscan V2 verified solc 0.8.28, optimizer off, cancun, viaIR; runtime unchanged) |
| Explorer | https://hyperevmscan.io/address/0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44 |

### 1.2 Bug path in deployed code
`claim(address creator, address[] subscribers)` is public (and batched via
`claim(address[],address[][])`). In `evidence/source/Keys.sol`:
1. First loop: for each array entry `i`, computes
   `periodsElapsed = (block.timestamp - subscriber.lastPurchaseTimestamp) / 1 days`,
   `decayed = min(periodsElapsed, subscriber.balance)`, subtracts it and stores
   `subscriberRemainingKeys[i] = subscriber.balance`.
2. It never deduplicates `subscribers` and never checks completeness.
3. After `totalDecayedKeys > 0`, it computes `totalDecayedValue = getSellPrice(creator,totalDecayedKeys)`,
   `subscriberFeeAmount = 10% * totalDecayedValue`.
4. Second loop sets `totalRemainingKeys += subscriberRemainingKeys[i]` for **every**
   array entry, then pays every listed entry `subscriberFeeAmount * remaining[i] / totalRemainingKeys`.
   - Duplicating the attacker address N times inflates numerator and denominator by
     N × attacker remaining keys, taking a larger share than its economic stake.
   - Subscribers omitted from the array are not counted in `totalRemainingKeys`, so
     the attacker can exclude non-decayed holders too.
5. The attacker only needs to hold a key. If `unlockedBuys[creator] == true`, anyone
   can call `buyKeys(creator,1)` (payable) and be minted 1 key; fresh keys do not
   decay in the same claim. No role/owner/timelock is required.

### 1.3 Live state at pinned block 54541115 (fresh reads)
Raw RPC responses are in `evidence/raw_rpc.json`, full state in
`evidence/live_state.json`, code hash in `evidence/code_hash.json`.

| Call / target | Live result at 54541115 |
|---|---|
| `Keys.owner()` / fees / period | `0x25b6...dd0e`; 200 / 1000 / 1000; 86400 |
| `unlockedBuys(top creator)` | `true` |
| `totalSupplies(0x3905F9b4...65b5A3487b4F96566)` | **183** |
| `subscriberInfo(creator, creator)` | balance **182**, lastPurchase **1789398380** → 98 periods elapsed → decay 98, remaining **84** |
| `subscriberInfo(creator, 0xfd113e7c...C92FC6a)` | balance **1**, lastPurchase **1789453680** → 97 periods → decay 1, remaining **0** |
| `getBuyPriceAfterFee(creator,1)` | base `2223333333333333` + protocol fee `44466666666666` = **2267799999999999 wei HYPE** |
| `getSellPrice(creator,99)` at pin | `187110000000000000` wei (=0.18711 HYPE; after adding attacker key supply=184, fork-measured subscriber fee total = 0.018777 HYPE) |
| Pending-decay scan over full KeySubscription history (361 creators, 38 supply+unlocked, 1,876 subscriber pairs) | **34** creators with pending decay; top 3: `0x3905...` (99 keys, 84 remaining), `0xdc6b...` (63 keys, 24 remaining), `0xd65e...` (50 keys, 3,388 remaining) |
| Dossier creator `0x6159...` | `totalSupplies=25`; 3 holders (12, 12, 1) all with `<1 day` elapsed at pin; **no pending decay** until ~`1797949486` (2026-12-22T14:24:46Z) |
| Current block gasLimit | **3,000,000** (10 recent sampled blocks all 3M; base fee 0.1 gwei) |

### 1.4 Fork verification at pin 54541115 (`evidence/fork_verify.log`)
All 7 tests pass:
- `test_pin_state`: code size/hash, owner, fees, creator supply 183, subscriberInfo
  values, buy cost 2,267,799,999,999,999 wei, timestamp 1797904227.
- `test_exploit_duplicate_claim_live_pin`: buy 1 key + claim `[creator,fd113e]` +
  100 copies of attacker. Fee received **0.0102048913043478 HYPE**; fixed buy cost
  0.0022678 HYPE; net before gas **0.007937091304347801 HYPE**; claim gas
  **1,933,763** (EAO two-tx claim); atomic executor (deployment+buy+claim) gas
  **2,845,449**; N=150 claim gas **2,735,571**; N=180 reverts on the 3M block limit.
- `test_negative_control_single_entry_loses`: honest single entry (no duplication)
  net **−2,046,894,117,647,058 wei** (negative).
- `test_negative_control_no_pending_decay`: creator `0x6159` (no pending decay at
  pin) buy+claim returns 0 fee, net **−1,193,400,000,000,000 wei**.
- `test_negative_control_180_copies_exceeds_block_gas_limit`: N=180 reverts.
- `test_gas_curve_by_copies`: N=10/50/100/150 → claim gas 490,972 / 1,132,165 /
  1,933,783 / 2,735,571.

### 1.5 Difference table: dossier vs live
| Claim / item | Dossier | Live at pin 54541115 | Difference / explanation |
|---|---|---:|---|
| Block numbers | `5,450,487` / `5,450,488` | RPC block **54,504,487** / **54,504,488** | Dossier/INDEX formatting dropped a leading digit; tx hash `0xa8b6...49e7` decodes at block 0x33fac28 = 54,504,488 |
| Code | verified `Keys` 22,858 B | identical hash `0xfc5cbb91...c6d9a54` at both pins | unchanged |
| Dossier creator `0x6159` | live tx decays 140 keys, leaves 25 supply; exploit net $1.18 at HYPE $66.7 | supply still 25; remaining holders 12/12/1 all <1 day; next decay at ~1797949486 | exploit already consumed; no pending decay on this creator now; new pending decay exists on 34 other creators |
| Top live creator | not analyzed | `0x3905...` supply 183, 99 decayed keys, 84 rem; buy 0.0022678 HYPE; N=150 net **$0.611**; total positive **~$0.98** | dossier did not scan current state or $5 floor; dossier's own live tx $1.18 was already <$5 |
| Block gasLimit | 30M at live tx block 54,504,488 (gasUsed 27.49M) | **3,000,000** at pin; N=180 reverts | large duplicate lists (~1,700) no longer fit; max ~150 copies |
| HYPE price | $66.7 | **$64.375** (DefiLlama 2026-12-22T01:25Z) | lower USD value |
| Profit now | dossier claims live net $1.18 | optimized total **$0.98**, top single **$0.611** | below $5 floor and below exit costs |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → HyperEVM (gas token acquisition):** Ethereum is treasury chain. Route:
  ETH→USDC on Ethereum/Arbitrum (Uniswap/Across/CCTP, 0.05–0.2% + L1 gas) → USDC to
  HyperEVM/HyperCore via Circle CCTP (HyperEVM USDC `0xb88339CB7199b77E23DB6E890353E22632Ba630f`,
  CCTP domain 19; `CoreDepositWallet` `0x6B9E773128f453f5c2C60935Ee2DE2CBc5390A24`)
  or legacy Arbitrum Bridge2 `0x2Df1c51E09aECF9cacB7bc98cB1742757f163dF7`
  (native Arbitrum USDC; **min 5 USDC**). On HyperEVM swap USDC→HYPE/WHYPE via
  HyperSwap V3 pool `0xe712D505572b3F84C1B4deB99E1BeAb9dd0E23c9` (fee 3000 =
  0.30%, pool balances ≈7,476.7 WHYPE / 339,826 USDC, ~$822k liquidity) to obtain
  gas + the ~0.0023 HYPE key cost. Fallback: Stargate/deBridge HyperEVM route or
  CEX HYPE/USDC withdrawal (support UNVERIFIED). Minimum practical funding cost is
  ~$0.5–$5 depending on route/minimum, already comparable to/exceeding profit.
- **HyperEVM → Ethereum (repatriate):** profit is native HYPE (~0.009–0.012 HYPE
  per creator). Wrap to WHYPE `0x5555...5555`, swap to USDC on HyperSwap V3
  `0xe712...23c9` (0.30% fee; 0.01 HYPE ≈ $0.64 gross, negligible price impact on
  $822k pool). To exit chain: move USDC HyperEVM→HyperCore via
  `CoreDepositWallet.deposit/depositFor` (`0x6B9E...0A24`; plain USDC transfer gets
  stuck), then withdraw via CCTP to Arbitrum/Ethereum (docs quote ~0.20 USDC
  forwarding fee) or legacy Bridge2 on Arbitrum (min **5 USDC**, ~3–4 min
  validators). Fallback CEX deposit. **Net repatriated value after all bridge/swap
  costs is negative/zero** for <$1 profit; exact live quote/fees not executed
  (`UNVERIFIED`, see `evidence/unverified.json`).
- **Gas-token acquisition:** buy HYPE with USDC on HyperSwap as above; keep ~0.01
  HYPE for the buy+claim txs (actual gas at pin ~0.00019–0.00028 HYPE). Native HYPE
  can also be moved HyperCore→HyperEVM via `sendAsset` / system address
  `0x2222222222222222222222222222222222222222` (8 decimals on Core, 18 on EVM).
- **Fallbacks:** accumulate HYPE on HyperEVM until above bridge minimum/fees (but
  daily decay collapses after first claim; see §5), or CEX withdrawal (HYPE listing
  and HyperEVM withdrawal support not verified). No economically viable exit at
  current profit.

## 3. Private mempool / front-running

- **HyperEVM has no public P2P mempool / Flashbots Protect / MEV Blocker.** Txs
  are forwarded to Hyperliquid validators/sequencer in plaintext. Mitigation:
  submit through your own/trusted dedicated HyperEVM RPC (`PRIVATE_RPC_URL`,
  default `$RPC_URL`); use the **atomic constructor executor**
  `src/FanFunAtomic.sol` so buy+claim execute in one tx with no intermediate
  state to sandwich; send immediately. Exact command:
  `CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh` (which runs
  `forge script script/FanFunExploit.s.sol:FanFunExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv`).
  Or direct: `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`.
- **Copycat/front-run analysis:** an observer/validator seeing the plaintext tx
  could order its own buy+claim first for the same creator (needs ~0.0023 HYPE key
  cost + gas and same subscriber list). Because the atomic constructor does both
  buy and claim in one transaction, a searcher cannot interleave *inside* the
  exploit, but it can replace/front-run the whole tx before inclusion. With
  <$5 (actually <$1) profit, race risk is high relative to gain; submit via
  trusted RPC and do not expose to public orderflow. If the tx lands, the fresh
  key decays after 1 day and cannot be sold same-day (`MidPeriodLimitExceeded` with
  1 key).

## 4. Flashloan feasibility

- **Hypothesis tested:** atomic HYPE flashloan for key purchase (cost ~0.00227 HYPE
  ≈ $0.146) and gas. **Flashloan unnecessary:** working capital is dust (~$0.17
  on-chain) and fits the $500 budget with huge margin. No lender is needed.
- **Atomic flashloan math if attempted:** Aave/Balancer/HyperEVM lender interface
  would need 0.00227 HYPE + fee; even 5 bps is <$0.00001 and can be repaid from
  claim proceeds in the same tx; but no provider verification was required because
  capital is dust and **flashloan feasibility is false/unnecessary** (see
  `verdict.json`). Any HYPE/WHYPE pool flashloan fee >0 would only reduce the
  already-negative net; no acquisition-only or collateralized loop is useful.
- **Variants:** acquisition-only flashloan unnecessary (buy HYPE/USDC from ETH
  treasury); LP/receipt token flashloan N/A (no receipt token needed; key is
  minted by `buyKeys` to msg.sender); collateralized loop N/A (no lending market
  for fan.fun keys); non-atomic substitute N/A (path is atomic within one tx;
  the only external dependency is that pending decay exists and remains unclaimed).
- **Verdict:** `flashloan_feasible=false`, `flashloan_provider=""`,
  `flashloan_fee_usd=0` — capital is dust, flashloan unnecessary.

## 5. Minimum capital and loopability

- **All-in minimum capital (on-chain at pin):**
  - key purchase `getBuyPriceAfterFee(creator,1)` = `2,267,799,999,999,999` wei
    = **0.0022678 HYPE ≈ $0.146**;
  - gas: N=100 two-tx claim 1,933,763 gas + buy tx ~0.2M gas ≈2.1M gas × 0.1 gwei
    = 0.00021 HYPE ≈ **$0.0135**; N=150 claim 2,735,571 gas + buy ≈2.94M × 0.1 gwei
    ≈ 0.000294 HYPE ≈ **$0.0189**; atomic N=100 deployment+claim 2,845,449 gas
    ≈0.000285 HYPE ≈$0.0183;
  - total on-chain capital ≈ **$0.17** (plus any HyperEVM funding/bridge overhead
    of ~$0.5–$5 depending on route/minimums; no lock beyond the key which decays
    after 1 day). Fits $500 comfortably — capital is **not** the blocker.
- **Loopability:** **not loopable.** For top creator `0x3905`, after the first
  claim its balance drops 182→84 (and fd113e 1→0); next day only **1** key decays
  from creator (periodsElapsed=1), `subscriberFee` ≈0.000097 HYPE ≈$0.006 vs fresh
  key buy cost 0.00227 HYPE ≈$0.146 (plus gas) → repeat is negative. The 84
  remaining keys decay only 1/day, so the large opportunity is one-shot accumulated
  decay; 34 pending creators are one-shot too; top two/three positive total ~$0.98
  right now, not a durable loop. Binding constraint: 3M block gas limit + one-shot
  accumulated decay + sub-$5 economics. Loops=0; stop condition: no pending decay
  or bot claims first.

## 6. Maximum profit and siblings

- **Optimized size against live state:** with current 3M gas limit, max claim
  entries ≈165; top profit at N=150:
  - subscriberFee total after buy (fork) = **0.018777 HYPE** ($1.2088);
  - attacker share = fee × 150/(150+84) = **0.0120365 HYPE** ($0.7749);
  - minus buy cost 0.0022678 HYPE ($0.1460), minus claim gas 2,735,571 × 0.1 gwei
    (0.0002736 HYPE = $0.0176) = **0.009495 HYPE ≈ $0.6113**.
  - N=100 (fork exact): fee received 0.0102049 HYPE, buy 0.0022678, claim gas
    1,933,763 × 0.1 gwei =0.0001934 HYPE → net **0.0077437 HYPE = $0.4985**
    (two-tx) / $0.4926 (atomic gas 2,845,449).
  - second creator `0xdc6b...` N=150 estimated net ≈**$0.357**; two tiny creators
    `0x099a...`/`0x2b9...` N=1 ≈$0.0053 each; all other 29 pending creators are
    negative after buy cost/gas at 3M cap. **Total positive current ≈$0.983.**
  - Even ignoring the 3M block cap and optimizing N without limit, theoretical sum
    of positive creators ≈**$4.42**, still <$5.
- **Sibling table** (`evidence/live_state.json`; 403? fan.fun is independent):
  | Target | Chain | Address | TVL / liquidity | Estimated extractable (current) | Status | Evidence |
  |---|---|---|---|---:|---|---|
  | fan.fun creator `0x3905...` | HyperEVM 999 | `0x3905F9b4...65B66` | 183 keys, 99 decayed | $0.611 (N=150) | top live target; sub-$5 | `live_state.json`, `fork_verify.log` |
  | fan.fun creator `0xdc6b...` | HyperEVM 999 | `0xdc6b533b...438` | 87 keys, 63 decayed | ~$0.357 (N=150) | positive, sub-$5 | `live_state.json` |
  | fan.fun creator `0xd65e...` | HyperEVM 999 | `0xd65e36f7...206` | 3,438 keys, 50 decayed (3,388 rem) | negative at 3M cap | buy cost 0.0244 HYPE > share | `live_state.json` |
  | 32 other pending creators | HyperEVM 999 | see `live_state.json` | pending decay small | sum ~$0.015 or negative | sub-$5 | `live_state.json` |
  | fan.fun only HyperEVM deployment | — | DefiLlama slug `fan.fun` | TVL ~$27.5k (DefiLlama) | — | no cross-chain siblings found | dossier/DefiLlama |
  | EX-56 fan.tech (Mantle) / EX-62 Alt Fun (HyperEVM) | — | distinct protocols/contracts | — | — | class/name only, no duplicate/overlap; different bug/addresses | grep `extractables/` |
  | Historical bot claim `0x6159...` | HyperEVM 999 | tx `0xa8b6...49e7` | 140 decayed keys, 0.2287 HYPE value | dossier net $1.18 at old price; already consumed | historical only | `claim_tx_evidence.json` |
  | **Cap on total:** current 3M block gas limit; per-creator pending decay; one-shot (daily decay 1 key/day after claim); exit/bridge minimum > profit. | | | | | | |
- **Arithmetic:** shown above; no dossier profit accepted. Historical tx decoded from on-chain calldata confirms 1,700 subscriber entries / 6 unique addresses / 1,695 duplicates of `0xc0D155...` (`evidence/claim_tx_evidence.json`).

## 7. Timing, locks and maturity

- **Best execution window:** now at pin for the 34 creators with pending decay, but
  any permissionless observer/bot can claim first; no private mempool hides it.
  The dossier creator `0x6159` is not armed until next day (`lastPurchase
  1797863086 + 86400 = 1797949486` = **2026-12-22T14:24:46Z**); top creator
  `0x3905` next 1-key decay is ~`1797951980` (2026-12-22T15:06:20Z) and is tiny
  (~$0.006 fee before $0.146 key cost → negative).
- **Locks >24h:** none for the claim itself; bought key decays after 1 day and
  cannot be sold same-day. No maturity/epoch gate; no way to shorten or bypass the
  3M gas cap (block gasLimit is network parameter, observed 3M at pin and 10 recent
  blocks; can't manufacture larger blocks).
- **Dated calendar:** T0 = 2026-12-22T01:50Z pin → execute atomic claim now (if
  overriding) → immediate recipient HYPE balance → swap USDC and bridge exit only
  if accumulated > bridge min (would need many days / not economic); alternative
  wait until ~2026-12-22T14:24–15:06Z for next decay (profit negative after key
  cost) → no maturity/exit event. Gate cannot be economically manufactured.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/state changes (owner fee change, claim consumes decay, `getSellPrice` revert) | M | H | Preflight codehash 0xfc5c..., owner, fees, creator state, pending decay check; script reverts on mismatch | State can change before inclusion; sub-$5 loss cap |
| Market: HYPE price falls, HyperSwap slippage/LP | M | L | Pool ~$822k; trade ~0.01 HYPE negligible slippage; price captured at pin | HYPE price move small relative to $0.6; still below $5 |
| Execution: gas spike, RPC failure, nonce/ordering, EOA key handling | M | M | Chain-id/codehash/preflight, trusted RPC, gasLimit 3M cap, no keys in files | Tx revert loses ~$0.02 gas; private key handling user responsibility |
| MEV/front-running: plaintext validator sees tx, copycat claims first | H | M | Atomic buy+claim constructor; own/trusted RPC; immediate submission; maximize speed | HyperEVM has no private mempool; copycat race real; sub-$1 value |
| Bridge/repatriation: HyperEVM→HyperCore/CCTP/Bridge2 min/fees > profit; stuck USDC if plain transfer | H | H | Do not bridge at <$5; accumulate; use CoreDepositWallet.deposit + CCTP/Bridge2; fallback hold HYPE | No economic exit now; exact fees UNVERIFIED |
| Regulatory/legal: HYPE/token sale, sanctions, jurisdiction | L | M | Public permissionless contracts; no KYC; user legal review; tiny size | Applicable law/sanctions screening user-side |
| Counterparty/admin: owner multisig/EOA can change fees/owner (no pause) | L | M | Owner is EOA `0x25b6...` nonce1; preflight owner/fee match; no admin path used | Owner could change params; currently unchanged |
| Loop/decay: after first claim daily decay value < key cost; bot claims first | H | H | One-shot scan; no looping claimed; abort if pending decay zero | Not loopable; one-shot only |

- **Worst-case loss including gas/bridge:** on-chain attempt ~$0.17 (key 0.00227 HYPE
  + gas) if it reverts after buy/claim; if funding/bridging from ETH treasury and
  then abandoning, up to ~$0.5–$5 in gas/bridge/minimums (depending route); not
  principal-scale. Exception: sending plain USDC to `CoreDepositWallet` without
  calling deposit can strand funds (avoid). No contract vulnerability allowing
  attacker funds to be stolen beyond claimed key cost.

## 9. Execution package

- **Files:** see `broadcast/README.md` and list in `verdict.json`:
  `foundry.toml`, `src/FanFunAtomic.sol`, `script/FanFunExploit.s.sol`,
  `test/FanFunFork.t.sol`, `run.sh`, `submit.sh`, `unsigned_tx.json`.
- **Commands:** `export RPC_URL="<HyperEVM RPC>"`; `./run.sh --dry-run` (preflight +
  7 fork tests); exhaustive real broadcast guarded by `PRIVATE_KEY`,
  `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` and interactive prompt;
  `./submit.sh` same gates using own/trusted `PRIVATE_RPC_URL`.
- **Preflight/expected/abort:** chain id 999, head age ≤600s, codehash, owner,
  fee params, creator supply 183, pending decay >0, copy count 1..180,
  `maxShare > buyCost + MIN_PROFIT_WEI`. Expected dry-run: 7/7 tests pass, N=100
  claim gas 1,933,763, N=150 2,735,571, N=180 reverts, single-entry net negative,
  no-decay net negative. Abort on any state/code/owner/fee mismatch, no pending
  decay, wrong chain, or stale head. Script `FanFunExploitScript` also requires
  `CREATOR==0x3905...` (fixed verified target); emits preflight details.
- **Simulation/fork evidence:** `evidence/fork_verify.log`, `evidence/dry_run.log`,
  `evidence/negative_controls.log`, `evidence/calculations.json`.
- **Private-mempool submission:** no HyperEVM private mempool; use `submit.sh`
  with own/trusted RPC; atomic executor; exact forge command copied in README and
  script invocation uses `--rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation`.
- **Rollback/exit plan:** if atomic deploy reverts, no key/fee state changed, only
  gas lost; if succeeds, proceeds sent to `vm.addr(PRIVATE_KEY)`; key stays with
  executor/EOA and decays after 1 day; cannot sell 1 key same day due mid-period
  guard. If exit bridge fails, keep HYPE on HyperEVM; do not retry blind; stop if
  bot claimed pending decay.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The exploit is live and fork-proven at block 54541115, but:
1. **Economics fail the $5 floor:** optimized top creator net **$0.611**; total all
   positive live creators **≈$0.983**; dossier's own live tx was only $1.18 at
   $66.7/HYPE (now $64.38/HYPE). Even ignoring the 3M block gas cap, theoretical
   current sum is ≈$4.42 <$5.
2. **3M block gas limit blocks the dossier's large duplicate lists** (N=180
   reverts; 1,700-entry historical tx used a 30M-gas block not available now).
3. **Repatriation costs exceed profit** (HyperSwap 0.3% + HyperCore/CCTP or 5 USDC
   legacy Bridge2 minimum + L1 gas) and HyperEVM has no private mempool.
4. **Not loopable:** after first accumulated decay, daily decay is 1 key/subscriber,
   worth far less than a fresh key.
- **What would change the verdict:** a creator with a much larger pending decay
  pool and low remaining-key denominator (would need >$5 net after 3M-gas claim +
  exit), a material increase in effective block gas limit plus >$5 profit, or a
  material HYPE price/exit-cost change. None exists at pin.
- **Residual caveats:** exact bridge/CCTP fee quotes not executed
  (`UNVERIFIED`); future block gasLimit change; bot race timing; independent source
  recompilation not redone (runtime hash matches verified dossier artifact).

## 11. Evidence index

- `evidence/block_header.json` — pinned block 54541115 raw header (hash, ts,
  gasLimit 3,000,000, baseFee 0.1 gwei) + latest recheck.
- `evidence/code_hash.json` — Keys runtime size/hash (identical at dossier pin
  54,504,487 and pin 54,541,115), owner, fees, source sha256.
- `evidence/raw_rpc.json` — raw RPC calls/responses at pin (eth_getCode, eth_call
  fee params/owner/creator/subscriberInfo/buy/sell, creator states).
- `evidence/live_state.json` — all 34 pending-decay creators, top subscribers,
  current top creator state, historical tx note.
- `evidence/claim_tx_evidence.json` — historical tx `0xa8b6...49e7` fields and
  ABI-decoded calldata (1,700 subscriber entries, 6 unique, 1,695 duplicates of
  `0xc0D155...`; on-chain block 54,504,488).
- `evidence/prices.json` — DefiLlama HYPE $64.375012635, ETH $1478.48854725,
  USDC $0.999844 timestamp 1797902719.
- `evidence/calculations.json` — full arithmetic, gas/profit tables, loop decay,
  exit cost, discrepancy reconciliation.
- `evidence/exit_liquidity.json` — HyperSwap V3 WHYPE/USDC pool slot0/liquidity/
  balances, spot price 64.548 USDC/WHYPE, fee 0.3%.
- `evidence/fork_verify.log` — 7/7 forge tests at block 54541115 (live exploit,
  atomic executor, gas curve, negative controls).
- `evidence/negative_controls.log` — separate negative-control run (3 tests).
- `evidence/dry_run.log` — run.sh --dry-run preflight + fork output.
- `evidence/unverified.json` — UNVERIFIED blockers: exact Quoter quote, live
  bridge/CCTP quote, future gasLimit, bot claim timing, independent source compile;
  HyperEVM private mempool absence verified.
- `evidence/source/Keys.sol`, `KeysLibrary.sol` — verified contract source.
- **UNVERIFIED summary:** (a) exact on-chain QuoterV2 swap quote for ~0.01 HYPE
  (spot from slot0 used; slippage negligible); (b) exact live CCTP/HyperCore exit
  fee/min quote (docs values; profit <$1 uneconomic regardless); (c) future
  block gasLimit changes; (d) bot/other actor claim timing; (e) independent
  recompilation of source (deployed codehash unchanged from dossier verified
  artifact).
