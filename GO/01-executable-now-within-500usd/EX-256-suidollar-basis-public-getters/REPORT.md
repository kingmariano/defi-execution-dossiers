# EX-256 — SuiDollar Basis — Sui

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:53:12Z (checkpoint 361436953; claim simulation 2026-12-30T03:14:18Z at checkpoint 361442156)
**Dossier:** `extractables/executable_now/EX-256-suidollar-basis-public-getters.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The SuiDollar Basis v2 package still exposes the unauthenticated public getter
`suidollar::get_account_cap(&MyStruct) -> &AccountCap`. All four SuiDollar
`Treasury<…>` objects are zero (the historical 2026-08-02 exploit drained
30.783409 USDC from `Treasury<USDC>`), but the wrapped NAVI AccountCap
`0x70b4…28f6` still has **84.694332162 vSUI stored** and live simulation at fresh
checkpoint 361442156 claims **84.694332195 vSUI** (+33 raw via live index update)
from NAVI v3 `RewardFund<CERT>` (balance 388,823.465 vSUI). The claim is one
gas-only atomic PTB: exact simulated net gas **0.007922002 SUI (~$0.0044)**. After
Cetus vSUI→SUI→USDC exit and CCTP USDC→Ethereum, conservative net is
**$49.67**, peak float ~$5, no lock, no role, no victim. **Verdict: GO** —
executable now within the $500 budget.

## 1. Dossier re-derivation against live state

**Chain / pin.** Sui mainnet. Dossier pinned checkpoint **360689393**
(`4n6hbv9z…`, 2026-12-28T00:43:20Z). Fresh pin used for state:
**361436953** digest `CheKaMuDLjRWhYPu8naxF1MNhd9UtvRQahyhfZUVzUx8`
(2026-12-30T02:53:12.400Z). Claim simulation ran at checkpoint **361442156**
(2026-12-30T03:14:18Z, after 361442167) and succeeded. Raw reads are in
`evidence/sui_live_pinned.json` and `evidence/sui_claim_simulation.json`.

**Deployed code.** `package(address: 0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb)`
resolves to package version **2** with modules `suidollar` and
`suidollar_navi_incentive_v3`; original package is
`0xe8087c2b86351ce15e8d72e83a39c5772c0b1d054015ae9671305e686cef5034`.
Function visibility at the pin:
`get_balance: PUBLIC`, `get_fee_balance: PUBLIC`, `get_account_cap: PUBLIC`.
No upgrade/pause was observed; the same v2 code found by the dossier is live.

**Exact bug path.** `suidollar::get_account_cap` returns `&AccountCap` from the
shared `MyStruct` without `check_allowed`. The public
`lending_core::incentive_v3::claim_reward_with_account_cap<RewardCoinType>`
takes `&AccountCap` and returns `Balance<RewardCoinType>` to the caller; it does
not require the AccountCap owner to sign. The PTB then calls
`0x2::coin::from_balance<CERT>` and transfers the Coin to the sender. The
sibling `suidollar_navi_incentive_v3::claimRewards` is guarded by
`check_allowed`, but direct NAVI `incentive_v3::claim_reward_with_account_cap`
is `public` and needs only the leaked reference.

**Live state read (raw in evidence).**
- Four `Treasury` objects (type filter `…::suidollar::Treasury`) — all `balance=0`, `fee_balance=0`:
  USDC `0x2bac…5281` (version 957025854), SUI `0x6ca3…1d2e`, wUSDC `0x67c4…aa6b`, WETH `0xe34f…aba4`.
- `MyStruct` objects of this package: count **1** (`0x34817d…eee2`), containing NAVI AccountCap id/owner `0x70b4dc…28f6`.
- NAVI `UserInfo` for `0x70b4…28f6`: `collaterals = []` (`AA==`), `loans = []` — no open positions.
- All NAVI v3 pools scanned: **24 pools / 43 rules**; only **3** rules have nonzero user rewards for this account:
  - USDC supply rule `0xae82946d…ab9da`: total 8,131, claimed 0
  - USDC borrow rule `0xcff23ed9…8318d`: total 7,148,344, claimed 0
  - SUI supply rule `0xd483f186…07e5a`: total 84,687,175,687, claimed 0
  - stored total **84,694,332,162 raw = 84.694332162 vSUI**.
- `RewardFund<CERT>` `0x7093cf75…3b5c` balance at pin: **388,823.465113539 vSUI** (388,823,465,113,539 raw) ≥ claim; active and sufficient.
- PTB simulation at fresh checkpoint: **SUCCESS**, `RewardClaimed.total_claimed = 84694332195` raw = **84.694332195 vSUI**; gas `computationCost=100000`, `storageCost=175826000`, `storageRebate=168003998`, `nonRefundableStorageFee=16802`, net **7,922,002 MIST = 0.007922002 SUI**.

**Dossier vs live difference table.**

| Item | Dossier (block/checkpoint 360689393) | Live (checkpoint 361436953 / sim 361442156) | Difference |
|---|---:|---:|---|
| Sui checkpoint | 360689393 (2026-12-28T00:43:20Z) | 361436953 (2026-12-30T02:53:12Z) | 2 days later |
| Treasury<USDC> | 0 / fee 0 (post-exploit v957025854) | 0 / fee 0 v957025854 | unchanged |
| All 4 Treasuries | all 0/0 | all 0/0 | unchanged |
| Stored claimable | 84,694,332,162 raw | 84,694,332,162 raw | unchanged |
| Simulated claim | not simulated (dossier state proof) | 84,694,332,195 raw | +33 raw (0.000000033 vSUI) from live reward-state update during claim; negligible |
| RewardFund<CERT> | 397,362,574,944,836 raw | 388,823,465,113,539 raw | others claimed ~8.54k vSUI; fund still >4,500× claim |
| vSUI value | ≈$52 at ~$0.61–0.62 | $0.58665 (DefiLlama) / 1.07117 SUI × $0.54987 = $0.5889 | price moved; value ~$49.7 |
| Claim call path | dossier path lists `incentive_v3` generically | must call latest NAVI package `0xb3e30ea2…bbc0089` (v27); type-origin `0x81c408…` (v22) aborts `version::pre_check_version 1400` | **dossier omission — fixed in broadcast** |
| Pool key strings | dossier says pool keys USDC/SUI | actual Move strings are without `0x` and 64-hex zero-padded (`dba346…::usdc::USDC`, `000…0002::sui::SUI`) | **dossier omission — fixed in broadcast** |
| Public getters | get_balance/get_fee_balance/get_account_cap PUBLIC | same | unchanged |

No dossier factual error on the value, address, code hash or reachability; the
main missing execution detail was the NAVI package-version / key-string format
needed for a direct PTB (found and fixed by simulation).

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → Sui (gas float + optional).** Treasury is on Ethereum. Cheapest route:
swap ~$5 of ETH→USDC on Ethereum (Uniswap/CoW, gas ~$0.02 at 0.076 gwei), then
Circle **CCTP V2 standard** USDC transfer Ethereum domain **0** → Sui domain **8**:
Ethereum `TokenMessengerV2` `0x28B5a0e9C621a5BAAdA536219b3a228C8168cf5d`
(burn; approve + `depositForBurn`), poll Circle Iris
`GET /v2/messages/8?transactionHash=<digest>`, receive on Sui via CCTP V2
packages (`MessageTransmitterV2 0x16bcfcfc465f96281663a344641c017de84529370e11aa3879d0dce43ad6db87`,
`TokenMessengerMinterV2 0xeb14978abfe93a37c5d5bf86a0623b923553a5f0e794daac7724f1e2fdbfb830`,
`StablecoinHandler 0x185ed207c4d64fc594882ab927f9f3c6ff957aad03df8a731ba64378faeeb2bf`).
Standard transfer has **no protocol fee** (Circle docs 2026; Sui is Standard
source/destination only, no Fast Transfer); time ~15–30 min; minimum ~1 USDC.
Gas-token acquisition: swap ~$1 USDC→SUI on Cetus USDC/SUI pool
`0x51e883…d2ab`. Fallbacks: Wormhole Connect/Portal, deBridge/Stargate, or CEX
withdrawal to Sui; worse on setup cost only.

**Sui → ETH (profit repatriation).**
1. Swap 84.694 vSUI → SUI on Cetus vSUI/SUI pool
   `0x6c545e78638c8c1db7a48b282bb8ca79da107993fcb185f75cedc1f5adb2f535`
   (0.01% fee; live CLMM at pin: `coin_a` 7,452.335 vSUI, `coin_b` 54,116.27 SUI;
   exact out for claim amount = **90.712478535 SUI**; price impact 0.027 bp + 1 bp fee).
   Optional split with Ferra vSUI/SUI pool `0xa10aa449…b98a` (7,540 vSUI / 87,577 SUI)
   if splitting reduces impact further.
2. Swap SUI → native USDC on Cetus USDC/SUI pool
   `0x51e883ba7c0b566a26cbc8a94cd33eb0abd418a77cc1e60ad22fd9b1f29cd2ab`
   (~$690k liquidity; 0.05% fee; ~$49.85 at conservative prices).
3. Bridge native USDC Sui → Ethereum with CCTP V2 standard (domain 8 → 0):
   Sui burn PTB (`TokenMessengerMinterV2` `0xeb14…` / `StablecoinHandler` `0x185e…` /
   `CctpExtensions 0x194c593691aed72b23b967cacad967a93c0b17ff98180d417e91ac503ce3597d`),
   Iris attestation, then Ethereum `MessageTransmitterV2`
   `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64` mints native USDC. No protocol fee;
   ~15–30 min; Ethereum mint gas ~$0.03–0.10 at 0.07–0.1 gwei.
   Fallbacks: Wormhole Token Bridge (wrapped SUI/USDC), Stargate/LayerZero, or CEX
   (Coinbase/Binance) sell SUI/USDC and withdraw USD/ETH; each adds hours/fees or
   wrapped-asset risk.

**Costs / net.** Conservative price + exit:
84.694332195 vSUI → 90.712478535 SUI → × $0.549868864 (conservative of DefiLlama
$0.54987 / Gecko pool $0.55003) = $49.88 → after 0.05% SUI/USDC fee + 0.01%
slippage = **$49.85 USDC**. Costs: claim gas $0.00436; Sui swap/burn gas ~$0.03;
Ethereum gas (burn + mint) ~$0.10; ETH→USDC swap fee ~$0.05; **total ~$0.184**.
**Net ≈ $49.67.** Exact entries in `evidence/calculations.json`. Live prices saved
in `evidence/market_prices.json` (timestamp 2026-12-30T03:15:46Z).

## 3. Private mempool / front-running

Sui has **no public mempool and no Flashbots-style private relay**. Transactions
are submitted directly to validators/consensus via gRPC/GraphQL; there is no
Ethereum-style public transaction pool. Submission command: `broadcast/run.sh`
(dry-run) and `broadcast/submit.sh` (guarded broadcast) via
`SUI_GRAPHQL_URL=https://graphql.mainnet.sui.io/graphql`; use a direct
low-latency fullnode/gRPC endpoint or your own node if possible.

Copycat analysis: the leaked `&AccountCap` is a shared-object capability usable
by *any* sender, and the returned `Balance<CERT>` is paid to the caller. A
searcher who sees the PTB before finality can submit the identical four-command
PTB and take the entire 84.694 vSUI. The claim has remained unclaimed since the
2026-08-02 exploit (~5 months) at the pinned state, so passive competition is
low; the main exposure is RPC/validator observation during our submission. Mitigation:
single atomic PTB, direct node, no sharing of unsigned bytes, no split txs,
simulate immediately before submit. Worst-case loss if front-run: gas
~$0.005 + lost opportunity $49.67 (not principal).

## 4. Flashloan feasibility

**Required asset and amount.** The claim needs **no principal**; the only wallet
resource is the SUI gas coin. Exact simulated net gas: **0.007922002 SUI**
($0.00436). Claim pulls 84.694 vSUI directly from NAVI `RewardFund<CERT>`
(388,823.465 vSUI live balance ≥ claim).

Hypotheses tested:
1. **Atomic flashloan of required asset:** required asset is 0; gas cannot be
   flashloaned because the gas payment coin must be owned by the sender at
   transaction start (a borrowed coin cannot fund the gas object in the same
   PTB). Sui flashloan venue exists in principle — the historical exploit used
   DeepBook v3 pool `0xe05dafb5133bcffb8d59f4e12465dc0e9faeaa05e3e342a08fe135800e3e4407`
   (`Pool<SUI,USDC>`) to borrow 1 SUI and repay it — but even a 1 SUI flashloan
   does not remove the need for a gas coin. **Unnecessary, not impossible:**
   capital required is 0.007922002 SUI = $0.00436.
2. **Acquisition-only flashloan:** not applicable. No token is acquired to
   initiate the claim; vSUI is the *output* pulled from RewardFund. No
   acquisition principal.
3. **LP/receipt/PT token flashloan:** not applicable. The leaked value is a
   shared `MyStruct` containing an `AccountCap` object reference, not an LP,
   receipt, or PT token; no such token is needed.
4. **Flashloan + collateralized loop:** not applicable. There is no collateral
   or principal loop; the claim is a one-time pull from NAVI's prefunded reward
   tables. After claim, `user_rewards_claimed` is set to `user_total_rewards`;
   the account has zero NAVI supply/borrow positions, so no new reward accrues.
5. **Cross-chain / non-atomic variant:** not needed; the claim itself is a single
   atomic PTB. Funding the tiny gas float from Ethereum (CCTP/CEX) is non-atomic
   but only ~$5 float and does not affect claim atomicity.

**Final determination:** **unnecessary (capital is dust)**. No flashloan
provider is needed; `flashloan_feasible=false`, `flashloan_provider=""`,
`flashloan_fee_usd=0`. Exact numbers above.

## 5. Minimum capital and loopability

- Principal: **$0**.
- Gas: claim 0.007922002 SUI = $0.00436 (at reference gas price 100 MIST, checkpoint 361436953 epoch 1357); swaps/burn ~0.03 SUI (~$0.016); Ethereum gas ~$0.10; ETH→USDC swap fee ~$0.05. Total cost stack ~**$0.184**.
- Peak working capital (if funding from ETH treasury): **~$5** (bridge a small USDC float to Sui, swap ~$1 to SUI for gas; remainder recoverable). This is **≤ $500**; no shortfall.
- Loopability: **not loopable**, `loops=1`; after one claim the owner's reward claimable is 0 and the account has no active supply/borrow balance to accrue new rewards. There is no time-accruing stream, epoch, referral or compound loop. Maturity: **0 days** (immediate).
- Stop condition: `RewardClaimed.total_claimed` differs from ~84.694 vSUI or simulation fails -> abort.

## 6. Maximum profit and siblings

**Maximum at current state** is the entire remaining unclaimed balance for the
only leaked account: 84.694332195 vSUI → **net $49.67**. Exit liquidity is not
the binding constraint (selling 84.69 vSUI is ~1.1% of Cetus pool vSUI balance
but only 0.027 bp active-liquidity price impact; USDC/SUI pool has ~$690k TVL).
Theoretical cap is the 84.694 vSUI table entry, not the huge RewardFund balance
(388,823 vSUI) because no other account or CoType has a claimable balance.

**Siblings scanned.**

| Target | Chain | Address / scope | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| SuiDollar Treasury<USDC> | Sui | `0x2bacbc6b…5281` | 0/0 | $0 | drained historical | `sui_live_pinned.json` |
| SuiDollar Treasury<SUI> | Sui | `0x6ca3fa89…1d2e` | 0/0 | $0 | empty | `sui_live_pinned.json` |
| SuiDollar Treasury<wUSDC> | Sui | `0x67c4e948…aa6b` | 0/0 | $0 | empty | `sui_live_pinned.json` |
| SuiDollar Treasury<WETH> | Sui | `0xe34f0361…aba4` | 0/0 | $0 | empty | `sui_live_pinned.json` |
| Other MyStruct objects | Sui | count 1 | n/a | $0 other | only leaked one | `sui_live_pinned.json` |
| NAVI v3 all other pools/rules | Sui | 24 pools / 43 rules | reward fund 388,823 vSUI | 0 for this account | only 3 rules nonzero | `navi_all_rules_scan.json` |
| Other SuiDollar chains | — | Sui-only package | n/a | $0 | no cross-chain deployment found | dossier/package scan |

**Duplicate/overlap check.** `pocs/INDEX.csv` has only **EX-256** for SuiDollar
Basis; no prior EX-01…EX-223 report covers SuiDollar. No duplicate GO.
Sibling bug class (public `&mut Balance` getters) is fixed/zero on this protocol;
no other value-bearing Treasury found.

## 7. Timing, locks and maturity

No lock, epoch, oracle, keeper or victim dependency. The claim is live at the
fresh pin and is a single atomic PTB. Best execution: immediate T0.

Dated calendar:
- **T0 (now, 2026-12-30T02:53Z+):** simulate (`broadcast/run.sh`), verify
  `RewardClaimed.total_claimed ≈ 84.694 vSUI` and sender gas ≥ 0.2 SUI.
- **T0 + seconds:** broadcast one PTB (`broadcast/submit.sh` guarded); vSUI Coin
  lands in wallet.
- **T0 + minutes:** swap vSUI→SUI→USDC on Cetus.
- **T0 + 15–30 min:** CCTP standard USDC Sui→Ethereum; receive native USDC on
  Ethereum.
- No maturity date; `maturity_days=0`. Any failure before finality is atomic
  revert (only gas lost). If a competing claim lands first, value becomes $0;
  check simulation immediately before broadcast.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: public getter/state changed or package upgraded (UpgradeCap held by single EOA `0xeef2…`) | L | H | Re-check package/function visibility and re-simulate immediately before broadcast; execute now | M |
| Smart contract: wrong NAVI package version (type-origin v22 aborts 1400) or key-string encoding | L | M | Broadcast uses latest v27 package `0xb3e30…` and exact Move strings; simulation aborts on failure | L |
| Market: vSUI/SUI price moves or depegs during exit | M | L | Immediate swap; deep Cetus/Ferra pools; conservative 1% slippage buffer; USDC output | L |
| Market: SUI/USDC exit slippage/liquidity | L | L | Cetus USDC/SUI pool ~$690k; 90 SUI is tiny; split/7k aggregator if desired | L |
| Execution: Sui gas/RPC failure, object version change | L | L | Gas buffer 0.2 SUI; direct node; retry; PTB atomic | L |
| MEV/front-run: copycat replays the permissionless PTB and takes reward | L | H | Sui has no public mempool; single atomic PTB via direct/low-latency validator/RPC; unclaimed ~5 months; monitor before submit | M |
| Bridge: CCTP attestation delay/failure, Ethereum mint gas spike | M | M | Standard CCTP no protocol fee; wait/poll Iris; fallback Wormhole/Stargate/CEX; only $50 at risk | L |
| Regulatory/legal: sanctions/KYC/tax on permissionless claim | L | M | Public Move call has no KYC/allowlist; obtain jurisdiction advice; keep records | L |
| Counterparty/admin: NAVI owner can withdraw RewardFund before claim; SuiDollar upgrade key | L | H | Execute immediately; verify RewardFund ≥ claim and simulate; no lock | M |
| Token behavior: vSUI staking token depeg/redemption | L | M | vSUI is Volo staked SUI, liquid on Cetus/Ferra; swap immediately | L |

**Worst-case loss:** out-of-pocket gas/bridge attempt ~**$0.20** plus, only if
front-run, the lost $49.67 opportunity (no principal at risk). If swaps/bridge
fail after claim, the wallet still holds ~$49.67 of liquid vSUI/SUI/USDC.

## 9. Execution package

`broadcast/` contains:
- `README.md` — exact commands, addresses, expected output, abort conditions, explorer links, private route, exit/rollback plan.
- `run.sh` — dry-run runner (installs `@mysten/sui@3.2.0` under `/tmp/ex256-suidollar-sdk`, never inside the folder; no key needed).
- `submit.sh` — guarded broadcast requiring `EXPLICIT_BROADCAST=YES`, `CONFIRM_EX_256=YES`, `SUI_PRIVATE_KEY` in env.
- `claim.mjs` — builds the exact 4-command PTB, preflights package visibilities/RewardFund, simulates via Sui GraphQL, logs only public data, signs/broadcasts only when explicitly confirmed.
- `unsigned_ptb.json` — unsigned manifest of objects/commands/type args/rule IDs.
- `package.json` — pinned dependency.

Exact commands:
```bash
cd broadcast
chmod +x run.sh submit.sh
export SUI_GRAPHQL_URL="https://graphql.mainnet.sui.io/graphql"   # optional; public default
./run.sh                    # read-only dry-run
# Only if you explicitly choose to broadcast:
export SUI_PRIVATE_KEY="suiprivkey1..."   # env only; never echo/save
export EXPLICIT_BROADCAST=YES CONFIRM_EX_256=YES
./submit.sh
```
Expected dry-run output: `simulation status=SUCCESS claimed_raw=84694332195
claimed_vSUI=84.694332195 net_gas_MIST=7922002`. Preflight aborts if getters are
not PUBLIC, RewardFund < expected, simulation fails, claimed < 84.69 vSUI, or
confirmation env missing. Simulation evidence: `evidence/sui_claim_simulation.json`
(and `evidence/simulate_claim.mjs` used for the fresh pin run).

Rollback/exit plan: PTB is atomic — if any command fails before success, no
reward is claimed and only failed-tx gas is spent. After success there is no
revert; if the vSUI swap/bridge fails, vSUI stays in the wallet and can be
retried on Cetus/Ferra/CCTP/Wormhole/CEX. If a copycat claims first, simulation
checks will show 0 and the script aborts before signing.

## 10. Verdict and reasoning

**GO — executable_within_budget.** Decisive numbers: live PTB simulation success
at fresh checkpoint 361442156, claimed **84.694332195 vSUI**, exit **90.712478535
SUI → $49.85 USDC**, costs **~$0.184**, **net $49.67** net now, peak capital
**$5 ≤ $500**, no lock/maturity, one-time claim (`loops=1`). The path is live,
gas-only, and has remained unclaimed for ~5 months. Residual caveats for parent:
CCTP/USDC bridge latency/fee is documented but not live-executed in this
read-only campaign; MEV/copycat race is the main execution risk (Sui has no
private mempool); SuiDollar upgrade authority is a single EOA and could patch
the getter at any time.

## 11. Evidence index

- `evidence/verify_sui_live.py`, `verify_sui_live.log`, `sui_live_pinned.json` — pinned checkpoint 361436953 raw GraphQL reads: package functions, all 4 Treasuries, MyStruct/FeeConfig, NAVI pools/rules, RewardFund, Cetus/Ferra pools, epoch gas price.
- `evidence/fetch_sui_state.py`, `fetch_sui_state.log`, `sui_state_raw.json` — earlier fresh pin (361413429/451) with historical exploit-tx fields and initial state cross-check.
- `evidence/scan_navi_all_rules.py`, `scan_navi_all_rules.log`, `navi_all_rules_scan.json` — all 43 NAVI v3 rules scanned; only 3 nonzero for the leaked account.
- `evidence/simulate_claim.mjs`, `simulate_claim.log`, `sui_claim_simulation.json` — exact PTB simulated at checkpoint 361442156; status SUCCESS, RewardClaimed 84,694,332,195 raw, gas 7,922,002 MIST.
- `evidence/market_prices.json` — live DefiLlama/GeckoTerminal prices (2026-12-30T03:15:46Z).
- `evidence/calculations.json` — full all-in arithmetic.
- `evidence/negative_controls.json` — zero Treasuries, single MyStruct, only 3 nonzero reward rules, RewardFund sufficiency, simulation status.
- Dossier evidence read-only: `research/campaigns/remaining-defi-categories/waves/wave_34/work/suidollar-basis/` (repro, exploit tx 5qQ4…, source/disasm).

**UNVERIFIED:** exact live CCTP attestation latency and final Ethereum mint gas
for this specific tx (Circle docs state standard transfer has no protocol fee;
we read live Ethereum gas ~0.076 gwei and Sui reference gas 100 MIST; cost
rounded up to $0.10–0.18 in the model). No material blocker; even a $5 bridge
cost leaves net >$44. No live broadcast/sign/transfer performed.
