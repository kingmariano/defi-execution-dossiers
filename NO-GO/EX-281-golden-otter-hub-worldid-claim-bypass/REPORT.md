# EX-281 — Golden Otter Hub (daily BOTR World ID claim bypass) — World Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:37:59Z / World Chain block 39629520 (`0x647e24ba…ef8c`)
**Dossier:** `extractables/conditional/EX-281-golden-otter-hub-worldid-claim-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The daily claim function selector `0x752d7b7c` on `0xE970563e587fD975E38260df145EedA0fFa3341B` really does ignore the failed WorldIDRouter `verifyProof` staticcall and mint exactly `1e18` BOTR to `msg.sender` with arbitrary dummy proof bytes — proven again on a fresh fork at World Chain block 39629520. **But a claim costs $0.0003024 (130,079 L2 gas at 1.5M wei + 905,227,438 wei L1 data fee) while 1 BOTR realizes only $1.841e-6 in the sole liquid BOTR/WLD pool: −$0.0003006 per claim, ≈164× negative.** Global cap 20,000 BOTR/day grosses $0.0368/day but costs $6.05/day in gas+L1 (net −$6.01/day), and the cumulative stream only becomes more negative every day — it never reaches +$5. **NO-GO / no_go**, decisive verified economics blocker; code path remains live for audit reproduction only.

## 1. Dossier re-derivation against live state

- **Chain/addresses:** World Chain chainId 480. Daily claim `0xE970563e587fD975E38260df145EedA0fFa3341B` = 5,590 B, keccak `0x28aea5ba422a783819e3f59c1a7dfd5137f33c46b549117bd861c2c21ed4fd35` (matches dossier length; source unverified); BOTR `0x00471C596755C5EB197a3e43683534b4858C2c0f` = 6,144 B, keccak `0x9e028350f4be476d872f5ec286b24d5fd01d049740c2855fe59559b54a78ff06`; WorldIDRouter proxy `0x17b354dd2595411ff79041f930e491a4df39a278` (177 B, hash `0x1b5988…fe1f`); BOTR/WLD pair `0x22181A38Dd008Db4CFF15bf4A8C7b95333Db3E05` (11,293 B, hash `0x5b83bd…9ce5`). All code/read evidence in `evidence/rpc_state.json`.
- **Fresh pin:** block 39629520, hash `0x647e24ba10834b957a4fa032d77ee35da4ae478f9b50fb03b544e1491671ef8c`, timestamp 1798594679 (2026-12-30T01:37:59Z). Dossier pin was 39547155 (timestamp 1798429949, ~1.9 days earlier). Top-level state unchanged.
- **Bug path:** decompiled bytecode (`recon/decomp/e970563/decompiled.sol`) shows `store_b` reentrancy guard (slot1 = 1 normal), `storage_map_a` lastClaim mapping (slot2), `store_c` dailyMinted (slot3 = 15e18 stale from day 20808), `store_d` lastMintDay (slot4 = 20808), `dailyLimit = 20,000e18`, `claimAmount = 1e18`. The claim branch checks cooldown `block.timestamp >= lastClaim[msg.sender] + 86400`, resets `dailyMinted` when `block.timestamp/86400 != lastMintDay`, calls WorldIDRouter `0x3bc778e3` via low-level **STATICCALL** and ignores success/revert, then (per fresh trace/fork test) invokes `BOTR.mint(msg.sender, 1e18)` and updates lastClaim/dailyMinted. It never stores/consumes nullifierHash.
- **Live/fork proof (`evidence/world_fork.log`, harness `evidence/world_fork_harness.t.sol`):** direct WorldIDRouter call with dummy args reverts custom error `0xddae3b71` (`NonExistentRoot()`); claim through DAILY with `(1,2,[0]*8,"")` succeeds on fork at pin: BOTR totalSupply 144,380,102,936,331,319,145,255,304 → +1e18, attacker BOTR 0 → 1e18, `lastClaim=1798594679`, `dailyMinted=1e18`, `lastMintDay=20817`, claim gas 136,449 first new-day call / 130,079 fresh user. Same user second call reverts `Daily limit exceeded` (gas 38,024); fresh user succeeds. State-override at `dailyMinted=20000e18`, current day => claim reverts `Contract daily limit reached`. BOTR `paused=false`, `hasRole(MINTER_ROLE, DAILY)=1`, `hasRole(MINTER_ROLE, OTTER_ST)=1`, `hasRole(MINTER_ROLE, GOTR_ST)=0`.
- **Dossier difference table:**

| Claim | Dossier (pin 39547155) | Live (pin 39629520) | Reconciliation |
|---|---|---|---|
| Timestamp/day | 1798429949 / day 20815 | 1798594679 / day 20817 | ~1.9 days elapsed; stale dailyMinted still resets on next claim |
| BOTR/WLD reserves | 14,531,513.78 BOTR / 111.9118 WLD; price ~$1.88e-6 at WLD $0.2435 | 14,517,761.7356 BOTR / 112.0184 WLD; WLD $0.2386 => BOTR $1.84103e-6 (Dexscreener $1.85e-6) | Minor market move; still ~164× negative |
| Claim gas / cost | 133,763 first /129,897 warm; ~$0.00032 at 1.5M wei ETH $1575 | 136,449 first /130,079 fresh user; L2 $0.0003010 + L1 $0.0000014 = $0.0003024 (first $0.0003172) at ETH $1542.79 | Within 2%; best-case cost used; negative 164.3× |
| BOTR bytecode | 6,143 bytes | 6,144 bytes, codehash `0x9e0283…ff06` | 1-byte count typo; runtime behavior live verified |
| Daily cap / pool drain | 20,000 BOTR/day = $0.0375/day; draining 50% pool ~725 days | 20,000 BOTR/day = $0.03682/day at $1.841e-6; gas $6.048/day; net −$6.0116/day; $5 gross via constant-product needs 3.3509M BOTR = 167.55 days at cap with ~$1,013 gas; selling one full reserve (14.5178M BOTR) returns only ~$13.34 due slippage | Dossier conclusion NO-GO correct; day math mixed 50%-reserve with $5 target; exact curve confirms never +$5 net |
| BOTR minter roles / GOTR staking | DAILY/OTTER_ST minters; GOTR_ST revoked | DAILY=1, OTTER_ST=1, GOTR_ST=0; paused=0; totalSupply and stale dailyMinted identical | Matches |
| WorldID verification | STATICCALL failure ignored; dummy proof mints | Confirmed fresh fork; direct staticcall reverts `0xddae3b71`; mint succeeds | Matches |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> World Chain:** native OP Stack bridge. Ethereum L1StandardBridgeProxy `0x470458C91978D2d929704489Ad730DC3E3001113` (2,472 B, hash `0xc7b46f…056f`), OptimismPortalProxy `0xd5ec14a83B7d95BE1E2Ac12523e2dEE12Cbeea6C` (2,059 B), L1CrossDomainMessengerProxy `0xf931a81D18B1766d15695ffc7c1920a62b7e710a` (799 B); World Chain L2StandardBridge `0x4200000000000000000000000000000000000010` (2,059 B, hash `0xfa8c9d…7998`). Fee: L1 deposit gas (~150k gas at 0.0854 gwei ≈ $0.02) + L2 gas; ETH is gas token; deposit fills in ~2s after L1 inclusion; no protocol bridge fee. **Fallback:** Across (supports World Chain per docs), Superbridge/Alchemy bridge interface, CEX. ChainId 480; World Chain has a single Alchemy-hosted sequencer and 3-of-8 upgrade multisig.
- **World Chain -> ETH:** swap BOTR→WLD on `0x22181…` (only $53.7 liquidity; 112.018 WLD reserve), swap WLD→USDC on the $178k WLD/USDC Uniswap pool (Dexscreener `0x610E31…ba39`), bridge USDC via Across/CCTP or swap WLD→ETH via the $115k WETH/WLD pool and bridge ETH; canonical OP withdrawal requires prove + ~7-day challenge. Fixed bridge/CEX fees (>$0.01) are **4 orders of magnitude above one claim's $1.85e-6 gross**, so net repatriated value of one claim = **$0**. Fallback: CEX deposit (if listed) also fixed fee >> value.
- **Gas-token acquisition:** World Chain uses ETH itself; no separate gas token. Funding from ETH treasury via L1StandardBridge/Across; funding costs alone exceed any single-claim reward, and even at the 20,000/day cap gas is $6.05/day vs $0.0368/day revenue.

## 3. Private mempool / front-running

- **World Chain ordering:** OP Stack single Alchemy-hosted sequencer, 2 s blocks, plus World Chain Builder / Priority Blockspace for Humans (PBH) lane that orders verified World ID txs first and regular txs by standard fee market. There is **no Flashbots Protect / public MEV relay** on World Chain. Submit a single atomic tx directly to the sequencer RPC (Alchemy public/private endpoint or own node): `cast send --private-key $PRIVATE_KEY --rpc-url $RPC_URL 0xE970563e587fD975E38260df145EedA0fFa3341B <data>`. PBH ordering is unavailable to this bypass (no valid World ID proof) and irrelevant.
- **Copycat/front-run analysis:** each claim mints 1 BOTR worth $1.841e-6 to `msg.sender`; per-address cooldown 86400 s does not prevent fresh-address copying, but copycat profit is tiny and below gas. An attacker could copy your calldata with a different sender, taking only their own 1 BOTR; no funds/approvals of yours are at risk. Value at risk per tx = gas+L1 ~$0.00030; no private route needed because value is negative.

## 4. Flashloan feasibility

1. **Hypothesis 1 — atomic flashloan of required asset:** required principal is **zero**; the only cost is gas+L1 ($0.0003024), which a flashloan cannot pay. No token needs to be borrowed. Canonical lender probes at pin: Aave V3 Pool `0x87870Bca…4E2` code=0 B; Morpho Blue `0xBBBBBbb…FCb` code=0 B; canonical Balancer Vault address `0xBA1222…B2C8` has 1,456 B of non-canonical/other code (canonical Vault is ~24.5 KB, so not the Balancer V2 Vault); canonical Uniswap V3 Factory `0x1F98431…F984` is 2,109 B (not canonical mainnet 24,535 B). BOTR/WLD pair `0x22181…` has only 14.518M BOTR/112.018 WLD and no flash loan would change mint economics: even borrowing BOTR/WLD to sell cannot increase revenue above the finite pool and costs fees; WLD/BOTR borrowed capital cannot pay gas. No profitable flashloan hypothesis.
2. **Hypothesis 2 — acquisition-only flashloan:** not applicable; no asset acquisition is required — BOTR is minted to caller for free. Exit/swap of BOTR is economically negative vs gas and cannot be improved by borrowing.
3. **Hypothesis 3 — LP/receipt/PT token flashloan:** claim mints 1 BOTR directly to msg.sender and produces no LP/receipt/PT token; BOTR/WLD Uniswap V2 LP token has no role in the claim and no lending/PT market exists for it. Not applicable.
4. **Hypothesis 4 — flashloan + collateralized loop:** no lending market on World Chain accepts BOTR as collateral (no Aave/Balancer/Morpho canonical deployments; no observed BOTR lending market); no positive carry; looping claims requires fresh addresses and pays gas each time (net negative per claim). Not applicable.
5. **Hypothesis 5 — cross-chain/non-atomic variant:** claim is a single-chain, single-tx action; the only "repeatable" dimension is daily per-address claims / fresh addresses. That stream is analyzed in §5/§7: cumulative net is negative every day (per-address −$0.000301/day; cap −$6.012/day), so non-atomic repetition worsens losses and never reaches $5.
6. **Final determination: unnecessary (zero principal, gas-only) and economically impossible.** No flashloan provider is needed or helps; even with zero gas, $5 net would require selling 3.3509M BOTR into the pool (167.55 days at the 20k/day cap) while minting that many BOTR costs ~$1,013 in current gas, and finite-pool slippage caps one-reserve sales at ~$13.34.

## 5. Minimum capital and loopability

- **All-in minimum:** zero principal; one claim costs 130,079 gas × 1.5M wei = 195,118,500,000 wei + L1 fee 905,227,438 wei = 0.0000001960 ETH = **$0.0003024** (first claim $0.0003172). From ETH treasury, bridge deposit gas/minimum > $0.01, so all-in funding cost is >> claim value. Fits the $500 budget trivially but EV is negative; min_capital_usd recorded as $0.0003024 (direct gas-only).
- **Loopability / time-accruing stream:** *not profitable*. Per address: 1 BOTR/day = $1.841e-6, gas+L1 $0.0003024 => **−$0.0003006/day per address; cumulative net(d) = −0.0003006·d, never reaches +$5**. At global cap 20,000 BOTR/day: revenue $0.03682/day, gas+L1 20,000 × $0.0003024 = $6.04847/day => **net −$6.01165/day; cumulative −$180.35 after 30 days, −$2,194.25 after 1 year; never +$5**. Break-even requires BOTR price **$0.0003024** (164.27× current AMM price; still 95.4× above dossier's $3.17e-6 marketplace rate) or L2 gas price ≤ **2,214 wei** at current L1 fee (678× below live 1,500,000 wei; if L1 fee were zero, ≤9,174 wei = 164× below live). No loop count yields positive cumulative profit; stop condition is never execute. Binding constraint: gas/L1 vs token value/liquidity.

## 6. Maximum profit and siblings

- **Maximum at current state:** realizable net is **$0** (any claim loses money). Gross per claim $1.841e-6; gross daily cap $0.03682/day; gross value of the entire BOTR/WLD pool if all 14.52M BOTR were sold is at most ~$13.34 (selling one reserve; theoretical asymptotic max $26.7 requires infinite tokens) but minting that supply costs ~$4,390 in gas at current rate. No positive max; `max_profit_usd=0`.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Daily BOTR claim | World Chain | `0xE970563e…341B` | mints 1 BOTR/address/86400s; cap 20k/day | $0 net (gross $0.0368/day at cap, gas $6.05/day) | live/fork-verified; NO-GO economics |
| BOTR/WLD pair | World Chain | `0x22181A38…3E05` | 14.518M BOTR / 112.018 WLD ($53.7) | max gross ~$13.34 selling one reserve; gas dominates | only liquid exit |
| BOTR/USDC pair | World Chain | `0x5f7657…42B5` | 4,266.5 BOTR / 7,896 raw quote | ~$0 | dust |
| BOTR/WETH pair | World Chain | `0x63c97D…696B8` | 3.86 BOTR / 4,571,714,031 wei WETH (~$0.000007) | $0 | dust |
| Other BOTR pairs 0x921f/0xb6E8 | World Chain | — | no reserves | $0 | uninitialized/empty |
| OTTER staking proxy | World Chain | `0x566c54…1e982` | formula-exact principal+reward | $0 | dossier 1000-run fuzz + logic checked; no excess |
| GOTR staking | World Chain | `0xc631A1…aEb` | 3,155,140 GOTR; BOTR minter role revoked | $0 | claim/unstake revert; owner-only rescue |
| BOTR token direct mint | World Chain | `0x00471C…c0f` | MINTER_ROLE held by DAILY/OTTER_ST/deployer | $0 | grantRole/mint require roles |

- **Caps:** finite BOTR/WLD liquidity ($53.7), per-address cooldown, 20k/day global cap, and gas/L1 cost. **Duplicates:** 416-row `pocs/INDEX.csv` has only EX-281 for Golden Otter/BOTR/0xE970563e; no prior/local report targets it (`evidence/siblings_duplicates.json`); no other chain deployment found.

## 7. Timing, locks and maturity

- **Gate:** per-address `lastClaim + 86400 s`; daily reset by `block.timestamp/86400` (UTC-day boundary, can be reset by waiting for next day or using fresh addresses). Permissionless; no victim/privileged action needed; global cap resets daily. Next usable claim for a fresh address is immediate; same address next UTC day boundary after cooldown.
- **Locks/maturity:** none; claim is atomic single tx. No maturity path reaches profit: per-day net negative forever; exact break-even requires 164.27× price or 678× lower gas at current L1 fee; even zero-gas theoretical $5 needs 167.55 days at cap (≈2027-06-15 from 2026-12-30) and ~$1,013 gas to mint, so no maturity date yields ≥$5. `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** T0 now: claim path works but negative EV; do not execute. T0+1 day: same state (unless BOTR price rises 164× or gas/L1 drops 678×; monitor BOTR/WLD price/liquidity and World Chain gas price); no capital lock or planned exit.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner `0x8afa…` revokes DAILY MINTER_ROLE, pauses BOTR or changes state | L | H | Preflight codehash `0x28aea5…`, hasRole/paused reads; monitor; abort if changed | Low; live now |
| Smart contract: reentrancy/guard or hidden cap blocks bulk claims | L | L | ReentrancyGuard present; cap verified live via fork + state override revert `Contract daily limit reached` | Low |
| Market: BOTR price/liquidity collapse/thin exit (only $53.7 BOTR/WLD) | H (already dust) | M | Treat max exit $13.34; no realizable value now | Decisive NO-GO blocker |
| Execution: gas/L1 fee exceeds reward; failed tx burns gas | H | M | Measured 130,079 gas + 905,227,438 wei L1 = $0.0003024 vs $1.841e-6 revenue; do not broadcast | Net −$0.00030 per claim; NO-GO |
| MEV/front-running: copycat copies dummy calldata with own sender | M | L | Value per claim $1.84e-6 below gas; no approvals/funds at risk; direct sequencer tx | Negligible |
| Bridge/cross-chain: fixed bridge/CEX fees >> claim value; 7-day canonical exit | H | H | Do not bridge for this finding; if price changes 164×, use Across/Superbridge and batch; fallback CEX | Decisive for dust |
| Regulatory/legal: airdrop/tax/World ID terms; sybil address farming | L | L | On-chain permissionless; no KYC/CEX required; legal review if farming at scale (uneconomic) | Low |
| Counterparty/admin: single Alchemy sequencer, 3-of-8 multisig upgrade, WorldID router changes | L | M | Sequencer RPC fallback/own node; codehash checks; no value locked | Low for dust |
| Token behavior: BOTR standard ERC20PresetMinterPauser, pause/admin, no transfer tax observed | L | L | Verify paused=false and BOTR transfer on fork; treat any pause as abort | Low |

- **Worst-case loss:** zero if not executed. If a claim is broadcast, loss ≈ $0.0003024 (gas+L1, more for first claim $0.0003172) plus any bridge/funding overhead if funds were bridged from Ethereum (≥$0.01, order 30× the reward). No principal is locked or lost; no approvals.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh` (dry-run default; broadcast requires `CONFIRM_BROADCAST=YES`), `broadcast/submit.sh` (chain 480/code preflight; warns NO-GO), `broadcast/foundry.toml` (solc 0.8.20, evm_version cancun — required for local simulation of this bytecode), `broadcast/script/ClaimDaily.s.sol` (self-contained Foundry script reading `PRIVATE_KEY` only when confirmed; preflight codehash/chainid; logs supply/balance before/after), `broadcast/unsigned_txs.json` (unsigned World Chain claim calldata template, chainId 480, selector `0x752d7b7c` with dummy args).
- **Commands:**
  ```bash
  cd execution-campaign/reports/EX-281-golden-otter-hub-worldid-claim-bypass/broadcast
  export RPC_URL="https://worldchain-mainnet.g.alchemy.com/public"
  ./run.sh                      # dry-run, no key, no tx
  # NOT RECOMMENDED (NO-GO):
  export PRIVATE_KEY="<key from env>"
  CONFIRM_BROADCAST=YES ./submit.sh --broadcast
  ```
- **Preflight/expected:** chainId 480; DAILY codehash equals `0x28aea5ba…fd35`; `submit.sh` checks `cast code` and reads `dailyMinted` (`0x0d5c4430`); script requires `DAILY.call` success; abort if codehash changed, cooldown active, daily cap reached, or RPC wrong chain. Dry-run expected (`evidence/broadcast_dryrun.log`, simulated at pin 39629520): `BOTR supply before 144380102936331319145255304`, `BOTR balance before 0`, `BOTR supply after 144380103936331319145255304`, `BOTR balance after 1000000000000000000`. Measured gas 136,449 first / 130,079 fresh; L1 fee 905,227,438 wei.
- **Private mempool:** none needed; World Chain single sequencer/OP ordering + PBH lane, no Flashbots/MEV relay; submit direct atomic tx to sequencer RPC (`RPC_URL`), no public-mempool front-run value. Do not attempt PBH without valid World ID proof.
- **Rollback/exit:** claim is one-way mint of 1 BOTR to sender; no approvals/state to revert. To stop, simply do not broadcast. If broadcast accidentally, sell BOTR if desired is net negative; leave/ignore. No secrets in files; no broadcast/sign/transfer was performed.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The bug is live and fork-proven at block 39629520: arbitrary dummy proof mints 1 BOTR per eligible address/day, cap 20,000/day. **Decisive verified blocker:** each claim costs **$0.0003024** (130,079 gas × 1.5M wei + 905,227,438 wei L1 fee at ETH $1542.79) while 1 BOTR is worth **$1.841e-6** in the only liquid BOTR/WLD pool — **−$0.0003006 net per claim, 164.27× negative**; even the 20,000/day cap nets **−$6.0116/day** (30-day −$180.35; 1-year −$2,194.25), and per-address/cap cumulative profit never reaches +$5. Break-even needs BOTR at $0.0003024 (164×) or gas/L1 678× lower (2,214 wei at current L1 fee; 9,174 wei even if L1 fee were zero). Even zero-gas $5 requires 3.3509M BOTR = 167.55 days at cap with ~$1,013 gas to mint, while finite pool slippage caps one-reserve sales at ~$13.34. **What would change verdict:** BOTR price ≥ ~$0.00030 with real exit liquidity, or World Chain gas+L1 ≤ ~2,214 wei equivalent with unchanged price, or a permissionless path minting >~164× more BOTR per gas (none found). Residual caveats: dossier marketplace rate unverified (still 95× negative), bridge quotes not API-quoted (immaterial).

## 11. Evidence index

- `evidence/rpc_state.json` — pinned block header, code/keccak for DAILY/BOTR/WLD/WorldID/pair/gas oracle, raw getter/storage calls, all 5 BOTR pair reserves, 388-byte claim calldata & `getL1Fee` raw result, lender probes, Dexscreener snapshots, bridge code probes.
- `evidence/world_fork.log` + `evidence/world_fork_harness.t.sol` — fresh-block fork tests: dummy claim mints 1 BOTR, same-user cooldown revert, fresh-user success, 3-contract batch gas per claim 258,569, cap-override revert `Contract daily limit reached`, WorldID direct `NonExistentRoot()` revert, cap gas measurements.
- `evidence/broadcast_dryrun.log` — Foundry dry-run of `broadcast/script/ClaimDaily.s.sol` at pin 39629520 (supply/balance +1e18).
- `evidence/calculations.json` / `calculations.md` — exact DEX price, gas+L1, per-claim/day/cap net, cumulative stream curve, break-even price/gas, zero-gas theoretical, AMM slip math.
- `evidence/reconciliation.json` — dossier-vs-live difference table; `evidence/siblings_duplicates.json` — 416 INDEX + reports scan + siblings.
- `evidence/bridge_and_private.json` — exact bridge contracts/code probes/fees/times/fallbacks + World Chain ordering/private route; `evidence/unverified.md` — UNVERIFIED items (marketplace rate, live bridge fill, external archive duplicate scan).
- **UNVERIFIED:** Otterverse Marketplace $3.17e-6 frozen rate (dossier; immaterial — still 95× negative); live Across/canonical bridge quote/fill (docs/contract code live-verified, fee > value); earlier-campaign archive not local (local 416 INDEX/reports scanned).
