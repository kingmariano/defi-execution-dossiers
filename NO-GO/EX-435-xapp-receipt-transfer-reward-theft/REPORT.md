# EX-435 — xApp — CrossFi

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:33:36Z / Tendermint height 10,748,935 (block time 2026-09-15T22:00:11.471677161Z)
**Dossier:** `extractables/executable_now/EX-435-xapp-receipt-transfer-reward-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real in the deployed runtime: `StakingRewardsNative` at
`0xBA9826C84304118bd444EFC6980753aA8083b4A4` lets a transferable `slpUSD` receipt be moved to a
fresh address whose `userRewardPerTokenPaid == 0`, so `getReward()` pays the full historical
`rewardPerTokenStored` on the transferred balance without the fresh address ever staking.
Fresh ABCI/LCD reads at height **10,748,935** reproduce every dossier value exactly: max `T =
2,357,113,441,022` LP raw, payout **145.502950933771649672 XFI**, residual **13,431,966 wei**;
our fresh etched-runtime Foundry suite (6 tests, 1,000 fuzz runs) passes.

**However the finding is not executable and not economic:** CrossFi mainnet has been **halted**
at height 10,748,935 since 2026-09-15T22:00:11Z (**106.1 days** at check); canonical EVM RPC
`rpc.mainnet.ms` returns HTTP 525, `xfiscan.com` 403, thirdweb `-32603`, and the chain is not
producing blocks. No transaction can be included. Even if the chain resumed, the maximum
**USDC-realizable** exit at pinned xSwap reserves is **$4.030293** (direct USDC route $3.971877,
two-hop XUSD route $4.001493, optimized split $4.030293) — below the $5 floor. Even adding the
WETH/WXFI pool marked at live ETH spot (before any bridge cost) gives an upper bound of only
**$4.416662**. External spot mark at $0.00461955/XFI is **$0.672159**. One-shot finite pool;
`periodFinish` is past so `rewardPerToken()` is frozen; no loop/stream. On-chain min capital is
**$6.86** (<$500; flashloan unnecessary). Net to ETH treasury now is **$0**. **Verdict NO-GO
(`no_go`); expected net now $0; max realizable $4.03; confidence HIGH.**

## 1. Dossier re-derivation against live state

- **Protocol / chain:** xApp (DefiLlama id 6131, Staking Pool, chain CrossFi only), CrossFi
  Mainnet chain id **4158** (`crossfi-mainnet-1`), native gas XFI (18 decimals).
- **Fresh pin:** Tendermint/ABCI height **10,748,935**, block time
  **2026-09-15T22:00:11.471677161Z**, `catching_up=false`; latest REST block has same height/time;
  block hash base64 `WIQu7njxXRL8LmiQbDJQphVCV5zqWBSFeE0N7wpoxv4`. Observed at 2026-12-31T00:26Z
  and re-checked 00:33Z; height unchanged (stalled **106.1 days / 9,167,604 s**). EVM RPC probes:
  `https://rpc.mainnet.ms/` HTTP 525; `xfiscan.com` HTTP 403; thirdweb `4158.rpc.thirdweb.com`
  error `-32603`; publicnode 404; drpc/1rpc/blast fail (raw in `evidence/raw_evm_rpc_probes.json`).
- **Deployed code:** ABCI `abci_query path="/store/evm/key" data=0x01||codeHash height=10748935`
  returns the 7,927-byte runtime; keccak256
  **`0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10`** equals the LCD
  account `code_hash` and the dossier. It is not a proxy; `_owner=0x840ac87f...`, `_status=1`,
  `_paused=0`. Source `crossfichain/staking-xfi@audit/fixes` fetched and saved; logic matches.
- **Bug path in deployed code:** `StakingRewardsNative` inherits OZ `ERC20` with a transferable
  receipt token (`slpUSD`). `earned(account) = balanceOf(account) * (rewardPerToken() -
  userRewardPerTokenPaid[account]) / 1e18 + rewards[account]`. `stake`, `withdraw`, `getReward`
  use `updateReward(account)` which sets `userRewardPerTokenPaid[account] =
  rewardPerTokenStored`; inherited `transfer`/`transferFrom` move `balanceOf` with **no** reward
  checkpoint update. A brand-new address has `userRewardPerTokenPaid == 0`, so after receiving
  T receipt it can call `getReward()` and be credited `T * rewardPerTokenStored / 1e18`.
- **Live state (ABCI/LCD, exact):**
  - native XFI balance `145502950933785081638` wei (`145.502950933785081638 XFI`);
  - `_totalSupply` slot2 = `85076665833395`, equal to pair `balanceOf(staking)` = `85076665833395`;
  - slot8 `periodFinish = 1753784611`; slot11 `lastUpdateTime = 1753784611`; slot9
    `rewardRate = 8674688143004`; slot10 `rewardsDuration = 1728000`;
    slot12 `rewardPerTokenStored = 61729294993406982647924909`;
  - pinned timestamp `1789509611` > `periodFinish`, so `lastTimeRewardApplicable = periodFinish =
    lastUpdateTime` and `rewardPerToken() == rewardPerTokenStored` (zero accrual; verified in
    harness);
  - fresh-sample mapping slot13 (`userRewardPerTokenPaid`) = 0 and slot14 (`rewards`) = 0;
  - lpUSD pair `0xae5b...` totalSupply `116954370527771`; reserves USDC `168017423` raw
    (168.017423) and XUSD `90625599069969055674` raw (90.62559906996906); token0 USDC
    `0x7bbc...`, token1 **XUSD** `0x8bd5...` (name/symbol `XUSD` read from OZ namespaced storage).
- **Payout arithmetic:** `T = floor(145502950933785081638 * 1e18 / 61729294993406982647924909)
  = 2,357,113,441,022`; `earned = floor(T * RPT / 1e18) = 145,502,950,933,771,649,672` wei;
  residual `13,431,966` wei. Fresh Foundry harness (`evidence/poc_harness_fresh.sol`) with the
  exact runtimes etched and exact pinned storage: 6/6 tests pass (exploit, 1,000-run fuzz,
  patched-paid control, no-receipt control, transferFrom-allowance control, pinned-state check);
  log `evidence/poc_test_fresh.log`.
- **Path reachable?** Code/state-wise yes if chain is live: no role, signature, allowlist or
  oracle gate; owner pause only blocks `stake` (currently unpaused; owner could pause before
  execution — risk row below). Execution-wise **no**: chain is halted, no mempool/RPC.

**Dossier differences (full table in `evidence/dossier_reconciliation.md`):**

| Dossier claim | Fresh live observation | Difference |
|---|---|---|
| Chain height 10,748,935 stalled as of 2026-12-30 | Same height, still stalled 2026-12-31; EVM RPC 525, explorer 403 | Confirmed; now 106.1 days stale |
| Code hash, slots, balance, max payout/residual | Identical via LCD/ABCI + fresh harness | Confirmed exact |
| lpUSD token0 "minimal-proxy-8bd5" | Token is **XUSD** (`0x8BD5Fe...`, name/symbol XUSD); pair is USDC/XUSD | Minor omission; enables exit analysis |
| Net ≈ $0.6718 at DefiLlama WXFI $0.004618989; gas <$0.001; "net positive" | Spot mark $0.672159 is not the exit; xSwap USDC exit at pin is **$3.971877 direct / $4.030293 optimized split**; WETH-mark upper bound $4.416662; gas at fresh 500 gwei base fee ≈ **$0.003465** @1.5M gas | Dossier **understates** stale-DEX exit ~6×, ignores that max exit is still <$5, and materially understates gas (still negligible); "net positive" disregards $5 floor and chain halt |
| "No capital lockup ... one transaction sequence" | True if chain live; LP principal recovered (round-trip cost ~$0.01995), but no tx can be included now | Execution blocker not reflected in dossier verdict |

## 2. Cross-chain funding and repatriation (ETH treasury)

Full detail and raw probes: `evidence/bridge_routes.md`, `evidence/bridge_routes_fresh.json`,
`evidence/raw_evm_rpc_probes.json`.

- **ETH → CrossFi (gas XFI + working USDC/XUSD):** No working route at check.
  - Official CrossFi bridge hosts `bridge.crossfi.org`, `get.crossfi.org` (redirects
    `getmpx.crossfi.org`), `xfibridge.crossfi.org/evm-to-cosmos` all return **HTTP 521**;
    docs/search title "CrossFi Bridge | Coming soon". IBC `client_states: []` and no connections.
  - deBridge: xApp/CrossFi docs describe deBridge for XFI bridging and deBridge deployed-contracts
    docs list CrossFi, but the live DLN `supported-chains-info` API (2026-12-31) lists 17 chains
    and **omits CrossFi (4158)**. Live route/fee/min is **UNVERIFIED** and cannot settle while
    CrossFi is halted.
  - CEX fallback (crossfi.org lists MEXC/HTX): ETH/USDT → CEX → XFI on CrossFi, KYC, ~5–30 min;
    live status/fee/min **UNVERIFIED**; fixed fee/min likely ≥$1–10 > exit value.
- **CrossFi → ETH (repatriation):** Sell XFI→WXFI (wrap 1:1; WXFI impl has `deposit`/`withdraw`
  and native backing = totalSupply 1,196,586.901027801436289820 XFI), then on xSwap:
  direct USDC/WXFI pair `0x8d1a...` pays **$3.971877 USDC**; two-hop WXFI→XUSD→USDC pays
  **$4.001493**; optimized split **$4.030293**. Bridging USDC/XFI back to Ethereum requires the
  dead official bridge/UNVERIFIED deBridge or CEX; fixed costs ≥$1–10 exceed the ~$4 exit, so
  **net repatriated value to ETH treasury ≤ $0**.
- **Gas token acquisition:** XFI is native; fee market base_fee = min_gas_price = **500 gwei**
  (`/evmos/feemarket/v1/params`, `/base_fee`), no L1 data fee. 1.5M gas ≈ 0.75 XFI ≈ **$0.003465**;
  add ~1 XFI buffer ($0.00462). On-chain min capital ≈ **$6.86**, under the $500 budget, but
  cannot be delivered to the halted chain.
- **Net repatriated value after all costs:** **$0** at current state (no bridge/exit can settle;
  even if live, max exit $4.03 and funding/exit fixed costs make net ≤ $0).

## 3. Private mempool / front-running

- **CrossFi EVM has no Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan relay or
  sequencer private endpoint.** It is a Cosmos/Tendermint EVM chain; transactions only enter via
  a validator JSON-RPC node. No private mempool exists.
- **Mitigation:** the broadcast helper executes the entire sequence atomically in one
  transaction (USDC→XUSD swap, LP mint, stake, receipt transfer to freshly deployed claimer,
  `getReward`, `withdraw`, LP burn, XUSD→USDC swap, forward USDC/XFI). Submit only to a
  trusted/own node with immediate fresh preflight; do not split txs. Chain is halted, so no
  submission is possible now (`run.sh` aborts unless block > 10,748,935 and age ≤ 120 s).
- **Copycat:** anyone seeing the tx in gossip can copy the exact sequence with their own fresh
  claimer and drain the 145.5 XFI first; our tx then reverts at `getReward`/transfer and loses
  only gas (~$0.0035 at 1.5M gas). Prize is <$5 gross and chain halted, limiting rational MEV
  incentive, but the race cannot be eliminated without a private relay.

## 4. Flashloan feasibility

Raw hypothesis-by-hypothesis evidence: `evidence/flashloan_hypotheses.json`,
`evidence/lenders_fresh.json`.

1. **Atomic flashloan of required asset (stakeable lpUSD pair token `0xae5b...` / receipt
   `slpUSD`):** No lender/market. The stakeable asset is the xSwap lpUSD pair LP token
   `T = 2,357,113,441,022` raw (2.0154% of supply). No lending market on CrossFi lists it; xSwap
   pairs do not hold their own LP; the 85,076,665,833,395 receipt supply is held by stakers with
   no allowance/lending contract. No PT token exists.
2. **Atomic flashloan of underlying USDC/XUSD via xSwap V2 flash-swap:**
   - xSwap pair runtime code hash `0x94422cba...` contains `swap(uint256,uint256,address,bytes)`
     selector `0x022c0d9f`; factory `0x3ca837...` allPairs length = 14 at pin.
   - Provider pair for USDC: `0x8d1afcee42c72fb3344e87a5abc5a1b7bbd20cb1` (USDC/WXFI), live USDC
     reserve **19,251.749077** (raw 19,251,749,077), enough for 3.386245 USDC. Provider pair for
     XUSD: `0x90b71b077bd5b7ae47a19153cd8e7bb5b8077e80` (XUSD/WXFI), reserve **123.399742029586357356**
     XUSD, enough for 1.8264799913379188 XUSD.
   - Borrow need: `need0 = ceil(T*R0/S) = 3,386,245` raw USDC; `need1 =
     ceil(T*R1/S) = 1,826,479,991,337,918,817` raw XUSD. 0.30% fee = `10,159` raw USDC +
     `5,479,439,974,013,757` raw XUSD ≈ **$0.01564**; repayment `3,396,404` USDC +
     `1,831,959,431,311,932,574` raw XUSD (`1,826,479,991,337,918,817 +
     5,479,439,974,013,757`). Callback `uniswapV2Call`; repay in the same pair (or in the
     other asset). **Feasible in principle if chain live; unnecessary and not fork-tested** because
     no healthy EVM RPC exists to fork (recorded UNVERIFIED) and capital is only ~$6.86.
3. **Acquisition-only flashloan (borrow 6.851132 USDC to buy XUSD + add liquidity):** fee 0.30%
   = `20,554` raw USDC ($0.02055); repay `6,871,686` raw. Post-exploit LP unwind returns
   `6,831,183` raw USDC; verified optimized XFI exit adds `4,031,142` raw USDC → `10,862,325`
   raw vs repayment `6,871,686` (net before gas ≈ $3.9898); **feasible but unnecessary**
   (capital $6.86 << $500).
4. **LP/receipt/PT token flashloan:** not applicable — no PT and no lender/secondary market for
   `slpUSD` or lpUSD LP; see (1).
5. **Flashloan + collateralized loop:** no verified lending market on CrossFi. Canonical
   Aave V3 Pool/provider, Balancer V2 Vault, Morpho Blue, Euler V2, Uniswap V3 factory, Compound
   Comptroller addresses all have **no CrossFi LCD account/code**; DefiLlama lists only PhoLend
   (TVL $0, no verified addresses) plus xSwap/xAssets/xApp/XFI staking. No collateral loop exists.
6. **Cross-chain / non-atomic substitute:** exploit is single-chain and would be atomic in one
   tx; no cross-chain message. Official bridge 521 / DLN omits CrossFi / IBC empty, and chain
   halted → no non-atomic funding can land. Best hypothetical pre-funding if resumed: ~$6.86
   USDC + ~1 XFI gas via CEX/bridge; no atomic cross-chain flashloan exists or is needed.
- **Final determination:** **unnecessary** (capital $6.86 << $500 budget; exact numbers above;
  xSwap flash-swap alternative fee ~$0.0156–$0.0206 if desired). `flashloan_feasible=false`,
  `flashloan_fee_usd=0` (not used; no lender needed).

## 5. Minimum capital and loopability

- **All-in minimum (on-chain):** `U = 6,851,132` raw USDC = **$6.851132** needed to swap
  3,396,435 raw USDC→1,790,396,594,448,335,174 XUSD and add liquidity to mint T LP (exact
  simulation in `evidence/economics_calc.json`); round-trip LP unwind yields 6,831,183 USDC
  (swap fees/slippage/rounding loss **$0.019949**); gas 1.5M × 500 gwei = 0.75 XFI = **$0.003465**;
  ~1 XFI gas buffer **$0.00462** → **min_capital_usd ≈ $6.86** on-chain, far under the **$500**
  budget. Any CEX/bridge fixed funding fee (UNVERIFIED, likely $1–10) is additive but still far
  below $500 if a route existed. Flashloan not required.
- **Loopability:** **not loopable; loops = 0.** The reward pool is a finite balance
  (145.502950933785081638 XFI); `periodFinish = 1,753,784,611 < pinned timestamp`, so
  `lastTimeRewardApplicable = lastUpdateTime` and `rewardPerTokenStored` never grows (dt=0).
  After one claim, fresh receiver's `paid = RPT`; residual `13,431,966 wei` is less than one LP
  unit step `RPT/1e18 = 61,729,294 wei` (`T+1` would earn 145,502,950,933,833,378,966 wei >
  contract balance, so `getReward` would revert; splitting T across addresses cannot beat
  `floor(T_total*RPT/1e18)`). No stream, epoch, vesting or compounding path is net-positive
  here; secondary v1/v2 `compoundBP` phantom-share issue has expired reward periods and only 405
  XFI in v1 (not claimable via receipt transfer; minimum vest wait 1 year with ~0.3–1% yield).
  Cumulative net can never reach $5 from this pool.

## 6. Maximum profit and siblings

- **Optimized exit at pinned reserves** (`evidence/economics_calc.json`,
  `evidence/exit_liquidity_fresh.json`; UniswapV2 constant-product fee 0.30%, exact integer/Decimal
  math on raw reserves):
  - Direct WXFI→USDC pair `0x8d1a...`: 3,972,715 raw USDC = **$3.971877**.
  - Two-hop WXFI→XUSD (0x90b7) → USDC (0xae5b): 4,002,337 raw USDC = **$4.001493**.
  - **Optimized split** direct/two-hop: **$4.030293** (best USDC-realizable exit).
  - WETH/WXFI pair `0xbbf79...`: 2,576,640,362,517,669 wei WETH marked at ETH $1603.6665 =
    **$4.132072** before any bridge/exit cost; 3-way split with WETH mark = **$4.416662** upper
    bound. Still < **$5** in every case.
  - External spot mark 145.502950933771649672 × $0.004619554838360864 = **$0.672159**.
  - Other WXFI pairs: FOMO (`0x608a...`), BZR (`0xf11c...`), 14.24-supply XUSD clone
    (`0x979b...`), and four 806-byte deBridge-proxy tokens (`0x417c...`, `0x38e8...`, `0x40f6...`,
    `0x5b9b...`) have no verified USD exit/price; per brief their realizable value is **$0**.
  - **max_profit_usd = $4.030293** (realizable USDC); upper bound including WETH mark $4.416662
    still fails $5. At current state **expected_profit_now_usd = $0** (chain halted, no tx can
    execute; cannot count any exit).
- **Sibling table** (detailed in `evidence/duplicate_overlap_check.md`,
  `evidence/sibling_deployer_scan_fresh.json`, `evidence/sibling_staking_state_fresh.json`):

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| StakingRewardsNative lpUSD (this EX) | CrossFi | `0xBA9826C8...` | 145.503 XFI + 85,076,665,833,395 LP receipt | **$4.03** max USDC exit (if live) | Vulnerable runtime verified; **chain halted, <$5** |
| Staking lpXFI v1 | CrossFi | `0x96500a43...` | 404.990618 XFI + 209,156.172827 LP | $0 direct (receipt transfer gives no claim) | Uses `userVariables` not `balanceOf`; expired periodFinish 1,753,784,617; latent compoundBP not currently profitable |
| Staking lpXFI v2 | CrossFi | `0x85ad90c6...` | 1.0 XFI + 651,817.029229 LP | $0 direct | Same `Staking` accounting family; expired periodFinish 1,763,803,401 |
| 34 other deployer-created contracts | CrossFi | 37 contracts/26 code-hash clusters total | 0 xApp LP balances | $0 | Fresh 268-nonce re-derivation + pair `balanceOf` scan |
| xApp on other chains | — | none | — | $0 | DefiLlama chains only CrossFi; historical adapter only CrossFi pairs |
| xSwap other WXFI pools | CrossFi | 8 other pairs | see `exit_liquidity_fresh.json` | $0 verified | only USDC/XUSD/WETH routes priced; others unpriced/dead |

- **Cap:** exit liquidity is the binding cap ($4.03 USDC at pin); finite pool caps gross at
  145.5 XFI. No duplicate GO/NO-GO for same target in `pocs/INDEX.csv` or prior reports.

## 7. Timing, locks and maturity

- **No permissionless trigger / no maturity:** the "gate" is simply a fresh receiver address
  (`userRewardPerTokenPaid == 0`), which is free and immediate in the same atomic sequence. There
  is **no time lock** if the chain is live: LP mint → stake → receipt transfer → `getReward` →
  `withdraw` → LP burn all in one transaction. `periodFinish` already passed (1,753,784,611 =
  2025-07-29); `dt=0`; nothing accrues and no epoch can be manufactured.
- **Hard blocker is chain liveness:** CrossFi height has been frozen at 10,748,935 since
  2026-09-15T22:00:11Z (106.1 days at check). No block can include a tx; no T0 exists now.
- **Dated calendar if chain resumes (hypothetical):**
  - `T0` (unknown resume date/time; requires fresh block > 10,748,935 and age ≤ 120 s):
    run preflight (`./run.sh` offline, then `RPC_URL=... ./run.sh --simulate-rpc`); confirm code
    hash, paused=0, periodFinish<now, `rewardPerToken()==stored`, reserves/exit DEX live, and
    USDC exit ≥$5 (currently $4.03 -> abort).
  - `T0` same block: fund owner with ~6.86 USDC + ~1 XFI gas; `./run.sh --broadcast` deploys
    helper and atomically completes exploit + unwind; forward USDC/XFI to owner.
  - `T0 + minutes`: exit XFI via USDC/WXFI or two-hop; repatriate USDC/XFI to ETH only if
    bridge/CEX route is live and net ≥ cost (currently none; net $0).
  - `maturity_date` = ""; `maturity_days` = 0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code change/upgrade, hidden guard, pause, owner action, reward-period restart | M | H | Runtime non-proxy 7,927 B; fresh code hash `0xec77897a...`; slot7 paused=0; script checks paused, periodFinish<now, `rewardPerToken()==stored`, balance/T; owner only pause/notify/setDuration, no arbitrary drain | M |
| Market/exit: XFI price/exit < $5; stale DEX pool re-prices on resume; unpriced tokens; WETH bridge cost | H | M | Live reserves read; exact USDC exit $4.030293 max; WETH mark $4.416662 only upper bound; excluded unpriced tokens; NO-GO unless exit ≥$5 | H |
| Execution: RPC 525/dead, chain halt, nonce/gas/revert, LP rounding, helper bug | H | H | Chain halted verified; broadcast wrapper aborts if block ≤10,748,935 or stale; atomic helper reverts all on failure; `MAX_USDC_RAW` cap; exact pinned harness passes 6 tests/1,000 fuzz | H |
| MEV/front-run: no private mempool; copycat races to drain 145.5 XFI | M | M | Single atomic tx; submit direct to trusted/own node only; if copycat wins our tx reverts and loss is gas ~$0.0035; prize <$5 limits incentive | M |
| Bridge/funding: official bridge 521/coming soon; DLN omits CrossFi; IBC none; CEX KYC/fee/min unverified | H | H | Do not fund while halted; verify live route/quote after resume; fixed fees ≥$1–10 exceed $4 exit; fallback CEX/other bridge only if economic | H |
| Regulatory/legal: KYC/AML/sanctions, token classification, jurisdiction | L | M | Use compliant KYC venue; small value; document on-chain tx; no securities or sanction evasion; no guarantee of venue access | L |
| Counterparty/admin + token behavior: deployer proxy owners on WXFI/XUSD/USDC, XUSD/USDC depeg, fresh receiver is contract | M | M | Code hashes verified; WXFI wrap backing checked totalSupply==native balance; USDC/XUSD prices/pools checked; FreshClaimer has receive() and only-helper once; no reliance on owner action | M |

- **Worst-case loss:** if an operator funds the chain and broadcasts now, funds can be stranded
  on a halted chain: worst-case **principal ~$6.86 + funding fixed fee (~$1–10) + gas ~$0.0035**
  (about **$8–17**; bridge/CEX quote unverified). If the tx lands but reverts, atomicity returns
  the USDC and loss is gas only (~$0.0035); if it succeeds but exit collapses, XFI mark could be
  ~$0.67 or $0. Net expected profit is never ≥$5.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, env names, addresses, aborts, private-mempool
  note, rollback); `broadcast/script/XAppExploit.s.sol` (`XAppExploit` atomic helper +
  `FreshClaimer` + `XAppExploitScript` with `vm.startBroadcast(pk)` reading `PRIVATE_KEY`,
  `MAX_USDC_RAW` from env); `broadcast/test/PinnedStatePoc.t.sol` (offline exact-runtime proof,
  6 tests/1,000 fuzz); `broadcast/runtime/*.hex` (ABCI runtimes); `broadcast/foundry.toml`;
  `broadcast/run.sh` (default dry-run); `broadcast/submit.sh` (guarded broadcast);
  `broadcast/unsigned_txs.json` (reference unsigned envelopes/calldata).
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-435-xapp-receipt-transfer-reward-theft/broadcast
  ./run.sh                       # default offline dry-run: 6 passed, stolen 145502950933771649672 wei
  # RPC simulation/broadcast only if CrossFi resumes and RPC_URL is healthy:
  # export RPC_URL=<healthy CrossFi EVM RPC>; export PRIVATE_KEY=<from secret store>
  ./run.sh --simulate-rpc
  export CONFIRM_BROADCAST=YES; ./run.sh --broadcast   # or ./submit.sh
  ```
  Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `MAX_USDC_RAW` (default
  `8000000`), `RPC_MAX_BLOCK_AGE` (default 120). No key or key-bearing URL is in any file.
- **Preflight / abort conditions:** chainid 4158; latest block > 10,748,935 and fresh ≤120 s
  (currently abort: chain halted); code hash `0xec77897a...`; paused=0; periodFinish<now;
  `rewardPerToken()==rewardPerTokenStored()`; T computed floor; pair orientation USDC/XUSD;
  total USDC ≤ MAX_USDC_RAW; fresh claimer unused; any failure reverts atomically (gas only).
  `run.sh --broadcast` without `RPC_URL`/`CONFIRM_BROADCAST=YES`/`PRIVATE_KEY` refuses (exit 2).
- **Simulation/fork evidence:** `evidence/poc_test_fresh.log` (fresh harness), 
  `evidence/broadcast_dry_run_output.json` (default dry-run output + guard refusals),
  `evidence/state_snapshot_fresh.json`, `evidence/raw_*`. No live fork possible (EVM RPC 525).
- **Private-mempool submission:** none exists on CrossFi; use own/trusted node and atomic helper
  tx; never split into public txs.
- **Rollback/exit plan:** atomic tx reverts all state/USDC pull on any failure; if it lands,
  USDC/XFI are forwarded to owner; sell XFI→WXFI→USDC via deepest verified pair only if exit meets
  threshold, otherwise hold/no-op; repatriate via live bridge/CEX only when net positive.
  Current verdict NO-GO: do not broadcast.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Chain halted:** CrossFi latest height **10,748,935** / block time
   **2026-09-15T22:00:11.471677161Z**, unchanged for **106.1 days** at 2026-12-31 check;
   `catching_up=false`; `rpc.mainnet.ms` HTTP 525, explorer 403, thirdweb `-32603`, bridge hosts
   521. No transaction can be included now; `live=false`.
2. **Hard capped below $5:** max extraction is **145.502950933771649672 XFI**. Spot mark
   $0.672159; best **USDC-realizable** on-chain exit at pinned reserves **$4.030293** (direct
   $3.971877 / two-hop $4.001493 / optimized split $4.030293); even WETH-mark upper bound only
   **$4.416662** before bridge cost. All < $5.
3. **One-shot finite pool, no loop/stream:** reward period finished, `dt=0`, residual
   13,431,966 wei below one LP-unit step (61,729,294 wei) and unclaimable; no repeat/epoch can
   reach $5 cumulatively; no matureable position.
4. **No economic exit/repatriation:** official CrossFi bridge dead (521), DLN omits CrossFi, IBC
   empty, CEX fees/min unverified and likely >$4 exit; net to ETH treasury $0.
5. **No flashloan needed or helpful:** $6.86 on-chain capital under $500; xSwap flash-swap
   exists in principle (~$0.016–$0.021 fee) but is unnecessary and no lender can fix chain halt
   or sub-$5 exit.

**What would change the verdict:** CrossFi must resume block production with a healthy EVM RPC,
AND a real exit must clear **$5 net** after all costs. At current 145.502950933771649672 XFI,
that requires ≥$0.03436/XFI (~7.44× current $0.00462 spot), or a larger funded reward balance /
additional vulnerable pool; the capital $500 is not the constraint (min $6.86). Even on resume,
arbitrage would likely move stale DEX pools toward spot and lower exit toward ~$0.67 unless the
attacker is first. If any of these change, re-run preflight and `/evidence/calculations.py`;
until then do not broadcast or fund.

## 11. Evidence index

- `evidence/live_checks.py`, `evidence/supplementary_checks.py`, `evidence/sibling_scan.py`,
  `evidence/calculations.py` — reproducible read-only scripts.
- `evidence/live_checks_meta.json`, `evidence/raw_chain_status.json` — Tendermint status,
  latest/pinned block headers, chain halt proof.
- `evidence/raw_evm_rpc_probes.json` — EVM RPC/explorer/bridge HTTP probe results.
- `evidence/raw_lcd_accounts.json`, `evidence/code_hashes_fresh.json`,
  `evidence/state_snapshot_fresh.json` — LCD accounts/balances, code hashes, decoded slots,
  max T/payout/residual, pair state.
- `evidence/runtime_staking_lpusd.hex`, `evidence/runtime_pair_lpusd.hex`,
  `evidence/runtime_staking_v1.hex`, `evidence/runtime_staking_v2.hex`,
  `evidence/runtime_wxfi.hex`, `evidence/runtime_wxfi_impl.hex`, `evidence/runtime_usdc.hex`,
  `evidence/runtime_weth.hex`, `evidence/runtime_token0.hex` — exact ABCI runtimes.
- `evidence/raw_abci_target_lpusd.json`, `evidence/raw_abci_pair_lpusd.json`,
  `evidence/raw_abci_pair_lpxfi.json`, `evidence/raw_abci_factory_pairs.json` — raw ABCI
  storage reads and all 14 xSwap pairs.
- `evidence/poc_harness_fresh.sol`, `evidence/poc_test_fresh.log`,
  `evidence/broadcast_dry_run_output.json` — fresh etched-runtime tests (6 pass/1,000 fuzz) and
  dry-run/guard outputs.
- `evidence/prices_fresh.json`, `evidence/economics_calc.json`,
  `evidence/exit_liquidity_fresh.json`, `evidence/flashloan_hypotheses.json` — prices, exact
  exit/min-capital math, route optimization, flashloan proofs.
- `evidence/wxfi_wrap_proof.json`, `evidence/lenders_fresh.json` — WXFI wrap backing/selectors
  and canonical lender absence / DefiLlama CrossFi protocols.
- `evidence/sibling_deployer_scan_fresh.json`, `evidence/sibling_staking_state_fresh.json` —
  268-nonce deployer scan (37 contracts/26 hashes; only 3 hold xApp LP) and v1/v2 fresh state.
- `evidence/bridge_routes.md`, `evidence/bridge_routes_fresh.json`,
  `evidence/dossier_reconciliation.md`, `evidence/duplicate_overlap_check.md`,
  `evidence/UNVERIFIED.md` — route/overlap/reconciliation and exact UNVERIFIED blockers.
- `evidence/source_StakingRewardsNative.sol`, `evidence/source_Staking.sol` — public
  `crossfichain/staking-xfi@audit/fixes` sources (sha256
  `f34bf5a2...` / `5a2accf5...`).
- Any unverified item (live bridge quote, fork of xSwap flash-swap, post-resume prices, PhoLend
  contracts, four unpriced bridged tokens) is listed with exact blocker in `evidence/UNVERIFIED.md`;
  none changes the NO-GO.
