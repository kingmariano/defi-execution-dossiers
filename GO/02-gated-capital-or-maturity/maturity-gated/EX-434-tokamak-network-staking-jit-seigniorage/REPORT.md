# EX-434 — Tokamak Network Staking — Ethereum

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-31T00:18:11Z / Ethereum block 26,746,640 (hash `0x913efb3124f3510dd6dc8e0812e1ac15e78e3af2f675c3d27ef08082edc84b1f`)
**Dossier:** `extractables/conditional/EX-434-tokamak-network-staking-jit-seigniorage.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Tokamak's `SeigManagerV1_3` commits historical seigniorage into each layer2's coinage **factor** only when
`updateSeigniorage()` is called; deposits made before that commit mint coinage at the stale factor and then
share the entire uncommitted `TOT` backlog when the commit happens. At fresh block **26,746,640** the
`tokamak1` layer (`0xf3B17...07DF`) still has **1,064,756.3046555517 WTON** uncommitted (unchanged since
block 25,909,662) and `paused=false`. An atomic helper (`deposit 2,500 TON → updateSeigniorage →
requestWithdrawal`) was executed on a fresh fork: after the **93,046-block (12.92-day)** withdrawal delay,
`processRequests` paid **2,700.672 TON** for 2,500 TON in, for a gross profit of **200.672 TON**. At live
TON **$0.1929** (XT.COM) with conservative **1 gwei gas, 0.4% CEX trading and $4 fixed exit costs**, expected
net now is **+$28.68** (at live 0.23 gwei basefee: $31.44). Minimum all-in capital is **~$102** (sibling
`0x06D3` at 526 TON) or **~$170** on tokamak1, both within the $500 budget. **GO — maturity_gated**
(maturity **2027-01-12T22:27:23Z**). Confidence MEDIUM because TON has **zero Ethereum DEX pools** and
exit/entry is CEX-only (withdrawal fee/KYC unverified).

## 1. Dossier re-derivation against live state

- Chain id 1; pin **26,746,640** (2026-12-31T00:18:11Z), hash `0x913efb31...c84b1f`, basefee
  **228,771,439 wei** (0.2288 gwei), gasLimit 60,000,000. Dossier pin was 26,746,000.
- Deployed code (lengths/codehashes in `evidence/raw_block_and_code.json`): TON 7,642 bytes,
  WTON 10,911 bytes, DepositManagerProxy 6,501, SeigManagerProxy 8,670, TOT 8,258, tokamak1 CandidateProxy
  6,785, tokamak1 Coinage 8,258, Layer2RegistryProxy 7,187, SeigManager V1_2 impl 24,371, V1_3 impl 15,862,
  DepositManager impl0 12,804, impl2/V1_1 8,328.
- Live selector routing (`evidence/raw_registry_and_routing.json`): `updateSeigniorage()` `0x764a7856` and
  `updateSeigniorageLayer(address)` `0x1e1f0b60` on SeigManagerProxy route to **`0xce18C6F84F10881eA47A43AF7311A29bb116F628`**
  (V1_3); `requestWithdrawal(address,uint256)` `0xda95ebf7` on DepositManagerProxy routes to
  **`0x74bC3031b9369e6b898e82784106257D4D37Eac5`** (V1_1); `deposit` `0x47e7ef24` and `processRequests`
  `0xfb0713b1` route to default **`0x76C01207959DF1242C2824B4445CdE48eb55D2f1`**. All match dossier.
- Verified source (Etherscan V2; snippets in `evidence/source_snippets.md`): `SeigManagerV1_2.onDeposit`
  checks operator collateral then `_tot.mint(layer2, amount); _coinages[layer2].mint(account, amount);`
  **without** calling update/commit. `SeigManagerV1_3._updateSeigniorage` (only callable via the layer2
  CandidateProxy's `updateSeigniorage()`) calls `_increaseTot()`, then computes
  `seigs = _tot.balanceOf(msg.sender) − coinage.totalSupply()` and `coinage.setFactor(...)` across all
  current coinage holders (including the fresh attacker deposit), mints 2.5% to operator and mints
  `seigs` WTON to DepositManager. `DepositManagerV1_1.requestWithdrawal` pushes a request with
  `withdrawableBlockNumber = block.number + getDelayBlocks(layer2)` and calls `onWithdraw` (burns coinage
  and matching TOT). `processRequests` after maturity swaps WTON→TON 1:1 and pays.
- Live state at pin: `tokamak1` coinage `totalSupply=13,054,811.039231233 WTON`; `TOT.balanceOf(tokamak1)=
  14,119,567.343886785 WTON`; **U = 1,064,756.3046555517 WTON**; `lastSeigBlock=26,738,772` (7,868 blocks
  behind pin); `lastCommitBlock(tokamak1)=25,909,662` (unchanged from dossier); `paused=false`;
  `commissionRates=2.5%` positive; `minimumAmount=1000 WTON`; tokamak1 operator
  `0xEA8e2eC08dCf4971bdcdfFFe21439995378B44F3` has 566,875.34 WTON ≥ min; `withdrawalDelay=93,046`
  blocks (global). Sum of U across all 15 registered layer2s = **1,478,640.702335262 WTON**.
- Fresh fork tests (deployed bytecode at block 26,746,640, `evidence/fork_fresh_test.log`,
  `evidence/JitFresh.t.sol`): all PASS —
  tokamak1 A=2,500 TON profit **200.672338277629393593 TON** (attack gas 921,674; claim 230,861; deploy
  1,271,574); tokamak1 A=500 TON profit **40.140585274823295835 TON**; `0x06D3` A=500 profit
  **66.999903716823180323 TON**; `0xC42C` A=500 profit **43.152122772423268811 TON**; `0x3610` A=500
  profit **47.520350820271410605 TON** after permissionless 1,000,000-raw-WTON operator top-up.
  Delay always 93,046 blocks; final TON paid 1:1.
- Difference table:

| Dossier claim (pin 26,746,000) | Live at 26,746,640 | Difference |
|---|---|---|
| U(tokamak1)=1,064,756.304655552 WTON | 1,064,756.3046555517 | none |
| lastCommitBlock 25,909,662; lastSeigBlock 26,738,772 | same | no commit/keeper since |
| paused false; commission 2.5%; delay 93,046 | same | none |
| TON price $0.213635 (mcap/supply) | $0.1929 XT.COM / $0.1942 CoinGecko/DefiLlama / $0.1945 Upbit | ~9-10% lower |
| exit liquidity not assessed | **ZERO Ethereum DEX pools** (DexScreener 0, GeckoTerminal [], Uniswap V2/Sushi/V3 factory = 0x0) | dossier omitted exit route; CEX-only |
| 0x3610 listed vulnerable U=196.773 | operator balance 1,000 WTON−1 raw (1 raw below minimum); update reverts until dust top-up | dossier missed 1-wei gap; permissionless fix |
| only tokamak1 commission stated | 0x2B67 and 0x2c25 have 10% commission | sibling ratios lower |
| 100,000 TON example ($21k capital, $1,700) | still valid at live price $1,546 gross, but capital > $500 | sized down to 2,500 TON / $482 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Target chain **is Ethereum mainnet**, the treasury chain: **ETH → target = no bridge**, ETH pays gas
  directly (first cycle 2,470,109 gas: deploy 1,271,574 + approve ~46,000 + attack 921,674 + claim 230,861).
  Gas cost at live basefee 0.229 gwei ≈ **$0.90**; at conservative 1 gwei ≈ **$3.95** (ETH $1,600).
- **Target → ETH:** profit is TON ERC-20 `0x2be5e8c109e2197D077D13A82dAead6a9b3433C5`. There is **no
  on-chain DEX exit**: Uniswap V2 factory, SushiSwap factory and Uniswap V3 factory (fees 100/500/3000/10000)
  return `0x0` for TON vs WETH/USDC/USDT/DAI; DexScreener returns 0 pairs; GeckoTerminal returns `[]`.
  Only CEX markets exist: **XT.COM TOKAMAK/USDT** (last $0.1929, 24h $18.5k, spread 0.93%),
  **Upbit KRW-TOKAMAK** ($0.1945, $52.3k/24h, Korean account/bank), **Bithumb KRW** (small $2.6k/24h).
  Route: buy TON ERC-20 on XT.COM with USDT (KYC), withdraw to attacker Ethereum wallet, attack, send TON
  ERC-20 back to XT.COM, sell to USDT, withdraw/sell USDT for ETH on Ethereum/CEX. Costs modeled: **0.2%
  taker each side** ($2.08 on $482 capital + $38.7 profit) + **$4 fixed** withdrawal/off-ramp buffer
  (token withdrawal fee/minimum **UNVERIFIED** without an account). Fallback: Upbit/Bithumb KRW (Korean
  KYC); no DEX fallback; if XT.COM TON deposit/withdrawal is suspended, **do not execute** (NO-GO).
- **Gas-token acquisition:** ETH is already the treasury asset; no bridge/gas-token conversion needed.
  Worst fixed exit cost > profit only for small sizes; at 2,500 TON net is $28.68 (still positive).

## 3. Private mempool / front-running

Ethereum mainnet supports **Flashbots Protect** (`REDACTED`) and **MEV Blocker**
(`https://rpc.mevblocker.io`). Recommended submission: `PRIVATE_RPC_URL=REDACTED` with
`forge script ... --broadcast` (`run.sh --broadcast` uses it), or `cast send --rpc-url
REDACTED --private-key "$PRIVATE_KEY" <to> <calldata>`. Attack is a single atomic helper
tx: `TON.transferFrom → WTON.swapFromTON → DM.deposit → Candidate.updateSeigniorage() →
DM.requestWithdrawal`. Copycat analysis: a searcher who sees the calldata in a public mempool can
front-run by calling `updateSeigniorage(tokamak1)` (consuming U for existing holders) or by depositing a
larger amount with a higher tip and committing in the same block. Because deposit and commit are atomic in
our tx, no one can interleave between them; private submission hides it until inclusion. U has been
uncommitted since block 25,909,662 (~115 days), so no active keeper/competition observed. Worst case if
front-run: our attack captures near-zero backlog and locks 2,500 TON for 12.9 days; loss is gas +
opportunity (~$4), not principal (1:1 redeemable).

## 4. Flashloan feasibility

Exact checks in `evidence/flashloan_checks.json` and `evidence/prices_markets.json`:

1. **Atomic flashloan of required asset (TON/WTON):** **impossible** for a structural reason: the exploit
   requires `deposit → updateSeigniorage → requestWithdrawal`, and `requestWithdrawal` burns the coinage
   and locks the principal for **93,046 blocks (~12.9 days)**; `processRequests` can only pay after that
   block height. No flashloan can span 93,046 blocks, and repayment is due in the same tx/block. Even if
   atomic, live lenders have zero liquidity: Aave V3 ProtocolDataProvider `0x41393e...8CBD`
   `getReserveTokensAddresses(TON)` and `(WTON)` return all-zero addresses (not listed); Aave Pool
   `0x87870B...A4E2` holds **0 TON** and **0 WTON**; Balancer V2 Vault `0xBA1222...F2C8` holds **0 TON** and
   **0 WTON**; no Uniswap V2/V3 TON/WTON pairs exist. Morpho/Euler were not exhaustively enumerated, but
   the 93,046-block lock kills any atomic lender regardless.
2. **Acquisition-only flashloan:** borrowing TON/WTON to buy/fund the deposit still cannot be repaid until
   the 93,046-block withdrawal delay elapses; unrepayable in-block. Not feasible.
3. **LP/receipt/PT token flashloan:** none exists. Staked coinage is a non-transferable internal balance
   (`RefactorCoinageSnapshot` mint/burn restricted to SeigManager; no ERC20 receipt/LP/PT token for the
   staked position). WTON is a 1:1 wrapper, not a yield claim; borrowing WTON still must be repaid atomically.
4. **Flashloan + collateralized loop:** no lending market lists TON/WTON or the coinage as collateral
   (Aave/Balancer checks above; no Morpho/Euler market found); loop also cannot repay within a block.
5. **Cross-chain / non-atomic substitute:** no atomic path; the only funding route is **own capital / CEX
   purchase of TON** (non-atomic, 1-day+ funding), which is affordable: all-in minimum **$101.52** on
   sibling `0x06D3` (526 TON) or **$170.49** on `tokamak1` (884 TON), and recommended **$482.25** (2,500
   TON) — all ≤ $500. Flashloan unnecessary at this size and impossible atomically.

**Final determination: impossible atomically (93,046-block withdrawal lock; no TON/WTON lender liquidity);
own capital is within the $500 budget so a flashloan is unnecessary. `flashloan_feasible=false`,
`flashloan_provider=none feasible (structural 93,046-block lock; Aave V3/Balancer V2 have 0 TON/WTON;
no Uni pairs; own capital within $500)`, `flashloan_fee_usd=0`.**

## 5. Minimum capital and loopability

All-in cost model at conservative **1 gwei gas** (ETH $1,600), **0.2% CEX taker each side**, **$4 fixed
withdrawal/off-ramp** (UNVERIFIED, conservative), TON $0.1929:
- **Minimum capital for ≥$5 net:** on `0x06D3` (highest small-size ratio) **526.29 TON = $101.52**
  (profit 69.51 TON = $13.41 gross; gas $3.95; CEX $0.46; fixed $4; net $5.00). On `tokamak1` minimum is
  **883.8 TON = $170.49** (profit 70.95 TON; net $5.00). At live 0.3 gwei gas the minimums fall to ~$75–$125.
  **Both fit the $500 budget.**
- **Recommended size:** 2,500 TON on `tokamak1` = **$482.25** principal; profit **200.672 TON = $38.71**
  gross; gas **$3.95** (1 gwei; $1.19 at 0.3 gwei); CEX trading $2.08; fixed $4 → **net $28.68**
  ($31.44 at live basefee). All-in $492 fits $500.
- **Loopability: true.** The first cycle captures the one-time backlog U (200.67 TON). After claim, the
  helper can be reused every 93,046 blocks: waiting un-staked lets new global seig accrue; depositing just
  before commit captures it again. Fresh fork 3-cycle proof (`evidence/fork_loop_test.log`):
  cycle 1 deposit 2,500 → profit **200.672 TON**; cycle 2 deposit 2,700.672 → profit **22.4957 TON**
  (attack gas 809,689 + claim 179,561); cycle 3 deposit 2,723.168 → profit **22.5136 TON**; total 245.682 TON
  over ~38.8 days. Per subsequent cycle net at 1 gwei gas ≈ 22.5×$0.1929 − 0.989M×1e-9×1600 = **$4.34 −
  $1.58 = +$2.76**; at live 0.3 gwei ≈ +$3.86. Cumulative net at 1 gwei: cycle 1 **$28.67**, cycle 2
  **$31.43**, cycle 3 **$34.19**. Binding constraint: 93,046-block lock and finite backlog (cycle 1 only);
  subsequent cycles are smaller but positive. Stop condition: stop if operator collateral falls below
  1000 WTON, SeigManager paused/upgraded, or reward rate/lock economics turn net-negative. **Cumulative net
  crosses ≥$5 at the first maturity (T0 + 12.92 days = 2027-01-12T22:27:23Z)**; it is already $28.67.
  28 cycles fit in 365 days at 12.92 days each; no decay below zero unless gas spikes >~$20/tx or CEX fixed costs spike.

## 6. Maximum profit and siblings

- **Optimized size within $500:** profit as a function of allocation A across layers is
  `A/(S+A) × seigs_eff × (1−commission)`. Fresh fork-measured effective seigs (include the one `_increaseTot`
  at pin): tokamak1 1,074,969.9 WTON (2.5% comm), 0x06D3 242.999 WTON (0%), 0x3610 198.426 WTON (0%),
  0xC42C 298.290 WTON (0%). With 2,500 TON total capital, water-filling allocation is tokamak1 1,067.9,
  0x06D3 680.6, 0x3610 393.4, 0xC42C 358.2 TON → total profit **240.30 TON = $46.35 gross**; costs: gas
  5,277,574 units (deploy 1.27M + approve 46k + 4×(attack+claim ≈990k)) = $8.44 at 1 gwei; CEX trading
  $2.11; fixed $4 → **max net ≈ $31.80** (conservative, at 1 gwei). At live 0.3 gwei max net ≈ $37.0.
  Single-layer tokamak1 at 2,500 TON yields $28.68 net; single-layer 0x06D3 at 2,500 TON yields $20.73 net.
- **Sibling table (all 15 registered layer2s at block 26,746,640; full decoded data `evidence/layers_decoded.json`):**

| Target (layer2) | Chain | S (WTON) | U (WTON) | Comm | Small-A eff. ratio | Fork-tested profit @500 TON / note | Status / evidence |
|---|---|---:|---:|---:|---:|---|---|
| `0xf3B17FDB808c7d0Df9ACd24dA34700ce069007DF` tokamak1 | Ethereum | 13,054,811.04 | 1,064,756.30 | 2.5% | 7.95% | 40.14 TON (8.03%) | **primary GO** (largest absolute U; fork PASS) |
| `0x06D34f65869Ec94B3BA8c0E08BCEb532f65005E2` | Ethereum | 1,313.43 | 241.513 | 0% | 18.39% | 67.00 TON (13.4%) | **GO sibling** (best small-capital/min-capital; fork PASS) |
| `0x36101b31e74c5E8f9a9cec378407Bbb776287761` | Ethereum | 1,587.80 | 196.773 | 0% | 12.39% | 47.52 TON after 1e6 raw WTON operator dust gift | **GO sibling**; operator 1 raw unit below min 1000 WTON, permissionless dust top-up; fork PASS |
| `0xC42cCb12515b52B59c02eEc303c887C8658f5854` | Ethereum | 2,956.26 | 295.576 | 0% | 10.00% | 43.15 TON (8.63%) | **GO sibling**; fork PASS |
| `0x0F42D1C40b95DF7A1478639918fc358B4aF5298D` | Ethereum | 11,810,572.85 | 412.396 | 0% | 3.49% | not fork-tested (inferior to tokamak1) | conditional, below top-4 optimizer |
| `0x2B67D8D4E61b68744885E243EfAF988f1Fc66E2D` | Ethereum | 29,586.86 | 545.951 | 10% | 1.66% | not tested | conditional, marginal |
| `0xbc602C1D9f3aE99dB4e9fD3662CE3D02e593ec5d` | Ethereum | 4,578.71 | 85.119 | 0% | 1.86% | not tested | conditional, low value |
| `0xf3CF23D896Ba09d8EcdcD4655d918f71925E3FE5` | Ethereum | 4,104.54 | 76.303 | 0% | 1.86% | not tested | conditional, low value |
| `0x44e3605d0ed58FD125E9C47D1bf25a4406c13b57` | Ethereum | 4,855.07 | 46.984 | 0% | 0.97% | not tested | conditional, low value |
| `0x2c25A6be0e6f9017b5bf77879c487eed466F2194` | Ethereum | 45,305.64 | −0.0000000000000027 | 10% | negative/zero | none | not extractable (TOT < supply by rounding) |
| `0xd584d24A...ded81` / `0x96287343...2883` | Ethereum | 2.72 / 7.51 | 0.149 / 0.353 | 0% | 5.5% / 4.7% | none | operator 0 WTON: needs 1000 WTON (~$195) gift to unlock <$0.1 of U -> not economic |
| `0xEda03592...48EC` / `0xC50A174F...03c` / `0xd7bf3986...6d8E` | Ethereum | 0.12 / 0.31 / 1.0 | 0.005 / 0.014 / 0.005 | 0% | ~4.7% | none | not candidate proxies / operator far below min -> not economic |

- **Caps:** total uncommitted across all layers 1,478,640.70 WTON ≈ $287k gross if all were captured
  with infinite capital; within $500 budget the binding cap is capital + per-layer gas; top-4 optimized net
  ~$31.8. CEX depth ($18.5k/24h XT, $52k/24h Upbit) is far above $500.
- **Overlap check:** `pocs/INDEX.csv` has only EX-434 for Tokamak Network Staking; no EX-01..EX-416 report
  covers Tokamak/TON staking. The sibling layers are the same root cause on distinct layer2s; documented
  as siblings, not separate duplicate EX reports; no double count.

## 7. Timing, locks and maturity

- **Gate:** no privileged gate; `CandidateProxy(tokamak1).updateSeigniorage()` is permissionless. The only
  gate is first-to-commit race; atomic helper + private mempool secures it. `lastCommitBlock` has been stale
  since block 25,909,662 (~115 days / 829k blocks), so the backlog is live now.
- **Lock:** 93,046 blocks from request tx inclusion (`getDelayBlocks(layer2)` global = 93,046). At Ethereum's
  12-second slot time = **12.9230556 days**. Pinning timestamp 2026-12-31T00:18:11Z + 12.9231d =
  **2027-01-12T22:27:23Z**. No early exit: withdrawal requests are per-account/non-transferable; coinage is
  non-transferable; no secondary market or borrow market. Cannot shorten (only wait).
- **Dated calendar:** T0 **2026-12-31T00:30Z** deploy helper/approve (or use direct helper) → **2026-12-31
  ~00:35Z** atomic attack (deposit + updateSeigniorage + requestWithdrawal; block N; request withdrawable at
  N+93,046) → wait 12.92 days → **2027-01-12T22:27Z** `claim()` (processRequests pays 2,700.672 TON) →
  same day CEX deposit/sell TON→USDT (XT.COM) → USDT→ETH → optional loop 2 attack immediately at claim
  (claim again ~2027-01-25T10:42Z), loop 3 ~2027-02-07T~22:57Z. Loop 2/3 each add ~22.50 TON (~$4.34 gross /
  ~$2.76 net at 1 gwei).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade/pause, hidden guard, code change | L | H | codehashes/selector routing verified at pin; `paused=false`; source verified; fork executes deployed bytecode; preflight aborts if changed | governance upgrade risk over 12.9d |
| Smart contract: `MinimumAmountError` if operator collateral < 1000 WTON | L | M | tokamak1 operator 566,875 WTON; script pre-checks `opBal>=minimumAmount`; for 0x3610 explicit dust gift | small |
| Market: TON price drop / CEX spread / USDT depeg during 12.9d lock | M | M | 1:1 TON/WTON redemption protects token amount; 12.9d price exposure on ~$482; spread 0.9%; accept or hedge | price move on $482 |
| Execution: missed claim / wrong helper address / RPC failure | L | M | pending request persists indefinitely; claim anytime after block N+93,046; persisted helper/README; preflight logs | gas waste only |
| MEV/front-run: public-mempool copycat commits U first or deposits larger | M if public, L if private | H | private Flashbots Protect/MEV Blocker; atomic deposit+commit; preflight aborts on lastCommitBlock change; worst case principal still 1:1 redeemable | inclusion/bundle risk |
| Bridge/exit: NO Ethereum DEX pool; CEX-only XT.COM/Upbit/Bithumb; withdrawal fee/KYC unverified | H dependency | H | verified live CEX prices/volumes; budgeted 0.2%×2 + $4; fallback Upbit/Bithumb; abort if CEX unavailable | **main residual: MEDIUM confidence** |
| Regulatory/legal: CEX KYC/AML, KRW Korean residency, token classification | M | M | use compliant KYC venue; non-custodial protocol interaction; XT.COM global/USDT route | access restrictions |
| Counterparty/admin: Tokamak governance can pause/upgrade SeigManager or change reward rate | L | H | 12.9d window only; monitor ownership/proxy events; no pause at pin | upgrade risk |
| Token behavior: WTON/TON 1:1 redemption, no blacklist found | L | L | WTON.swapToTONAndTransfer path verified in fork; TON is standard ERC20 | none observed |

**Worst-case loss:** principal is 1:1 redeemable, so loss is gas (~$1-4), CEX trading (~$2), potential TON
price decline over 12.9 days on $482 (e.g. 10% = $48), or if a malicious upgrade/pause blocks
`processRequests` (full $482). Exit may also fail if XT.COM suspends TON. Do not risk funds you cannot hold
through 12.9 days.

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh` (guarded, dry-run default), `submit.sh`, `TokamakJit.s.sol`
(self-contained; script + `JitHelper`; no keys), `unsigned_tx.json`, `foundry.toml`.
- Preview (no key): `export RPC_URL=<Ethereum RPC>; ./run.sh --dry-run` → logs all live values and projected
  understated profit (198,803.60 TON for 2,500 TON using U only; fork actual 200.672 TON after `_increaseTot`).
  Output saved in `evidence/broadcast_dryrun.log`.
- Broadcast sequence (with `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`):
  `STAGE=deploy ./submit.sh` → copy helper address → `STAGE=attack HELPER=<addr> TON_AMOUNT_WEI=2500000000000000000000 ./submit.sh`
  → wait block N+93,046 → `STAGE=claim HELPER=<addr> ./submit.sh`.
- Preflight/abort: codehash/routing checks, paused=false, `totBal > supply`, `operator balance >= minimum`,
  `lastSeigBlock < block.number`, `lastCommitBlock` unchanged, `CONFIRM_BROADCAST=YES`; script reads key only
  in non-preview and only from env.
- Private mempool: `PRIVATE_RPC_URL=REDACTED` (or MEV Blocker); `cast send` fallback.
- Rollback/exit: attack atomic; revert loses gas only. If attack lands, wait 93,046 blocks; claim is
  anytime. Exit TON→XT.COM TON/USDT→USDT→ETH; if CEX unavailable, do not attack. No on-chain DEX exit.

## 10. Verdict and reasoning

**GO — category `maturity_gated`**, confidence **MEDIUM**. Decisive numbers: live stale backlog U =
1,064,756.30 WTON on `tokamak1`; 2,500 TON atomic attack fork-verified to pay 2,700.672 TON after 93,046
blocks; gross profit 200.672 TON = $38.71; conservative net after 1 gwei gas, 0.4% CEX trading and $4
fixed = **+$28.68** (live 0.23 gwei: $31.44); minimum all-in capital **$101.52** (0x06D3) / $170.49
(tokamak1) ≤ $500; maturity **2027-01-12T22:27:23Z** (12.92 days). Loopable: 3 cycles fork-verified, each
subsequent ~22.5 TON (~$2.76 net at 1 gwei), cumulative net $28.67→$31.43→$34.19. Category is
maturity_gated (not executable_within_budget) because the 93,046-block lock exceeds 24 h; not
capital_gated because small sizes fit $500; not triggerable_conditional because no victim/privileged trigger
is needed. Residual caveats: exit is CEX-only (no Ethereum DEX pool), CEX withdrawal fee/KYC unverified,
hence MEDIUM confidence; gas/price variance; 12.9-day price exposure. What would flip to NO-GO: CEX
TON withdrawal/deposit disabled or KYC inaccessible; TON price crash > ~85% before exit; SeigManager
paused/upgraded or U committed by a front-runner before private bundle lands (then only gas lost).

## 11. Evidence index

- `evidence/raw_block_and_code.json` — pin block header (26,746,640, hash, timestamp, basefee),
  eth_getCode lengths + keccak codehashes for TON, WTON, DepositManager/SeigManager proxies+impls, TOT,
  tokamak1 Candidate/Coinage, Layer2Registry.
- `evidence/raw_calls_26746640.json` — raw eth_call results for all 15 layers (coinage, operator,
  commission, lastCommit, TOT balance, coinage supply/factor, operator balance) and globals
  (`lastSeigBlock`, `minimumAmount`, `paused`, `seigPerBlock`, `relativeSeigRate`, `globalWithdrawalDelay`,
  WTON/TON balances/supply).
- `evidence/raw_registry_and_routing.json` — layer2ByIndex 0..14, numLayer2s, selector routing for
  updateSeigniorage/requestWithdrawal/deposit/processRequests, proxyImplementation indices.
- `evidence/layers_decoded.json` — decoded layer table with U, S, commission, operator shortfall,
  eligibility, small-A ratios.
- `evidence/source_snippets.md` — verified Etherscan V2 source excerpts: onDeposit/onWithdraw,
  `_updateSeigniorage`, `_calcSeigsDistribution`, `_increaseTot`, `_deposit`, `requestWithdrawal`,
  `processRequests`, RefactorCoinageSnapshot balance/factor.
- `evidence/prices_markets.json` — CoinGecko tickers (Upbit/XT/Bithumb), Upbit ticker, DefiLlama prices,
  DexScreener 0 pairs, GeckoTerminal [] pools.
- `evidence/flashloan_checks.json` — Aave V3 data provider/pool balances, Balancer Vault balances, H1–H5
  reasoning.
- `evidence/bridge_routes.json` — same-chain ETH treasury, CEX-only TON exit route and cost model.
- `evidence/calculations.json` — exact fork measurements, gas, cost model, min capital, optimization,
  loop curve, maturity timestamp, dossier price comparison.
- `evidence/JitFresh.t.sol`, `evidence/fork_fresh_test.log`, `evidence/fork_loop_test.log` — fresh fork test
  suite (5/5 PASS) and 3-cycle loop test PASS at block 26,746,640.
- `evidence/broadcast_dryrun.log` — `./run.sh --dry-run` output at block 26,747,717.
- `evidence/reconciliation.json` — dossier-vs-live table and dossier errors.
- `evidence/UNVERIFIED.md` — CEX withdrawal fee/KYC, priority fee, minor items.
