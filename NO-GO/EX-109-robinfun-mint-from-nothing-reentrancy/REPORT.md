# EX-109 — RobinFun — Robinhood Chain (4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:28:51Z (block 145,900,999, hash `0x058834e5c3c063feda114a131aa0ab3c9342b30d1949420b9f2e9abf1117d250`)
**Dossier:** `extractables/conditional/EX-109-robinfun-mint-from-nothing-reentrancy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed pre-V3 `RobinToken` **mint-from-nothing reentrancy is real and still live**
at fresh Robinhood Chain pin 145,900,999. A fork test at that exact pin sends the V1
factory `0x653a…` through create → buy-to-graduation → `graduate()` → fee accrual → tiny
sell → `feeRecipient.receive()` reentrancy, duplicating the attacker contract's token
balance and draining the WETH pair. **However it is NO-GO because the gate is
victim-dependent and cannot be manufactured permissionlessly.** The attacker must
create a *new* token with `feeRecipient = attacker contract` and a **third-party buyer
must fund ~5.5 ETH of the ~5.80 ETH curve cost** to make it ready/graduate. When the
same actor self-funds the whole raise (no victim), the exploit **loses 2.077331534 ETH**
at fresh pin (theoretical floor loss ≥ **0.243238530 ETH** before gas because the pair
only receives `lpEth = 5.557064882 ETH` while the raise costs `5.800303412 ETH` gross).
The dossier also overstates the victim-case profit by 0.3 ETH: its PoC omitted the
0.3 ETH initial buy from attacker-side accounting. Corrected victim-dependent net is
**+1.496539288 ETH** (≈$2,307 at live WETH/USD $1,541.90), not +1.796539288 ETH/$2,910.
Realizable now = **$0**; no existing graduated pre-V3 token is reenterable by a third
party (feeRecipients are deployer EOA / deployer-owned MEV bot; V6b/V7 use the fixed
template).

## 1. Dossier re-derivation against live state

Fresh pin **145,900,999** (`eth_blockNumber` → `0x8b24299` was latest; we pinned block
145,900,999, hash `0x058834e5…`, timestamp 1798144131 = 2026-12-24T20:28:51Z, baseFee
0x1312d00 = 20,000,000 wei, `eth_gasPrice` = 20,006,000 wei). Chain id 4663 confirmed.
All nine factory contracts still have code of the same byte sizes as dossier; V1 code
15,898 B (`sha256 03c8e115…`), V1b 16,423 B, V2 17,463 B, V3 23,571 B, V4 23,583 B, V5
24,915 B, V6 25,390 B, V6b 25,062 B, V7 18,272 B (raw in `evidence/live_chain_state.json`).

Live factory state at pin: V1 `0x653a69C1Fc844bf6596A322a05E07151E36F46f4` balance
**0.747574955454258511 ETH**, `ethUsdPrice = 1,619.56`; V1b balance 0.111104755998472172
ETH; V2 0.042229207997079338 ETH; V3/V4 0.00099 ETH each; V5/V6 0; V6b
**3.986592138823180726 ETH** (down 0.000226616145177637 ETH from dossier pin); V7
0.477839235176240115 ETH. Sum of live real ETH across all 9 factories =
**5.3673202934492314 ETH**. `owner()` = deployer EOA `0xf94a68…` on V1–V7; V1 `WETH` =
`0x0bd7d308…`; router `0x89e5db8b…`; UniV2 factory `0x8bceaa40…`.
`RobinStakingETH` `0x2ce2…` at pin: balance 0.000020242336645 ETH, `totalEthOwed()` =
1.120449571596060720 ETH, `rewardsDistribution()` = `0xf94a68…` (same insolvency; privileged
admin recall, not part of finding).

The V1 factory is verified at `0x653a…`, and a fresh fork test at exact pin 145,900,999
reproduced the full bug using live bytecode/state (test `SelfFunded.t.sol`, output
`evidence/forge_self_funded_and_victim.txt`). Live V1 graduated `ROBINFUN`
`0x36b4c795d171b713b5f04c4972b83487ec6a0e8e` has `realEth 5.742300377880411963`,
`graduated=true`, feeRecipient = creator/deployer EOA `0xf94a68…`; V1b `0x56a98db…`
feeRecipient EOA `0xf94a68…`; V2 `SHERWOOD` `0xe1352b01…` feeRecipient
`0x7a869280…` (deployer-owned MEV-bot contract); V6b tokens `0x1d3430…`, `0x167dad…`
use the fixed V4 template (`curves` returns extra supply, V6b/V7 design). Existing
graduated pairs at fresh pin: V1 pair 0x75a8… WETH reserve only 70,000,778,163 wei
(7e-8 ETH; nearly empty); V1b pair 0xe533… reserves 4.076979508 WETH / 602,122,771.44
tokens; V2 pair 0x8edb… 0.095892894 WETH; V6b pairs 0.073758679 / 0.047070922 WETH.
None has an attacker-controlled callback, so existing LPs cannot be reentered.

### Dossier vs live difference table

| Dossier claim (pin 144,800,000) | Fresh live observation (pin 145,900,999) | Difference / assessment |
|---|---|---|
| Pin 144,800,000 | pinned 145,900,999 (hash `0x058834e5…`, ts 1798144131) | fresh state |
| V1 balance 0.747574955454258511 ETH; 9 factories 5.367546909594408499 ETH | V1 same; **5.3673202934492314 ETH** total; V6b lower by 0.000226616 ETH | minor outflow (someone graduated/withdrew); V1 unchanged |
| V1 factory `ethUsdPrice` $1,619.56 used for USD profit | on-chain V1 oracle still $1,619.56; V2+ oracle $2,249.46; live WETH/USDG DEX on Robinhood Chain ~$1,541.90 (CoinGecko ETH $1,537.90) | dossier USD uses stale factory oracle; market USD differs; $5 threshold still uses V1 oracle |
| PoC attacker net ETH delta +1.796539288 ETH | corrected victim baseline at pin: **+1.496539288232840604 ETH** | **dossier overstates by 0.300000000 ETH**; PoC's 0.3 ETH initial buy was funded by the test contract, not counted in initial attacker-side balance |
| "Self-funded/self trade not profitable" implied by gate; PoC only victim path | fork test self-funded (no victim) at pin: **net −2.077331533960478412 ETH**; theoretical floor loss ≥0.243238530 ETH (pair lpEth 5.557064882 < gross raise cost 5.800303412) | confirms victim cannot be replaced by attacker capital |
| Existing graduated V1/V1b/V2 cannot be reentered (EOA/deployer feeRecipients) | verified live: V1/V1b feeRecipients EOA `0xf94a68…`; V2 deployer MEV bot `0x7a86…`; V6b/V7 fixed template; V1 pair now ~0 WETH | unchanged; no third-party reentry of existing pairs |
| `allTokens()` enumeration 23/31/7/... tokens | fresh `eth_call` of selector `0x6ff97f1d` reverted on all nine factories; dossier token lists/state used for siblings; 5 graduated pair checks re-read live | selector/ABI discrepancy labeled UNVERIFIED; does not affect V1 exploit proof |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum is treasury; Robinhood Chain (Orbit L2, chain 4663) uses native ETH for gas.

- **ETH → Robinhood Chain:** canonical Arbitrum Orbit bridge
  `https://portal.arbitrum.io/bridge?destinationChain=robinhood-chain&sourceChain=ethereum`
  (ETH deposit, ~10 min; retryable ticket if L2 leg fails; leave L1 gas + destination
  gas). Fast alternatives: Relay (seconds; small fee + destination gas), Across (intents,
  seconds), LayerZero/Stargate OFT route, Chainlink CCIP/Transporter, LiFi aggregator.
  Fallback: CEX withdrawal to chain 4663 (KYC). Gas-token acquisition: native ETH arrives
  via bridge; no separate gas token.
- **Robinhood Chain → ETH:** canonical withdrawal is L2 initiate + ~7-day challenge
  period + L1 claim gas; fast route Relay/Across/LiFi avoids 7-day wait for a small fee;
  fallback CEX deposit (ETH/ERC-20). Exit WETH via on-chain WETH/USDG pools (top pool
  ~$573k liquidity), unwrap/swap to ETH, then bridge.
- **Net repatriated value:** for NO-GO expected net $0. If victim path were possible,
  +1.496539288 ETH = ~$2,307.5 at $1,541.90; bridge round-trip fixed costs (~$0.5–2 via
  fast bridge; L1 gas on canonical deposit/withdraw ~$0.10–1) would still leave >$2,300.
  Self-funded path repatriates nothing and loses −2.0773 ETH (~−$3,203) before bridge.

## 3. Private mempool / front-running

Robinhood Chain is an Arbitrum Orbit rollup with a **centralized Robinhood sequencer**.
There is **no public Flashbots-style mempool** and no documented private relay/builder
endpoint for Robinhood Chain; transactions are submitted to the sequencer RPC
(`https://rpc.mainnet.chain.robinhood.com` or listed RPC endpoints). Mitigation: single
atomic transactions, low slippage, direct submission to the sequencer, submit the
launch/buy/graduate/trigger sequence promptly; no Jito/Flashbots equivalent documented.
Copycat analysis: a searcher seeing `createToken` with a contract `feeRecipient` could
attempt to copy the launch or front-run the attacker's token sells, but the attacker's
profit comes from the third-party buyer's curve contribution; a copycat cannot steal the
attacker contract's reentrancy (different feeRecipient/contract) and cannot force the
victim to buy. Sequencer ordering/censorship is a residual risk (likelihood M, impact M
if a searcher delays txs). Worst-case execution loss is gas + any token stake
(0.001 ETH ≈ $1.54 to 0.3 ETH ≈ $462.57) if the victim never arrives.

## 4. Flashloan feasibility

All hypotheses tested against live Robinhood Chain state and fork at 145,900,999:

1. **Atomic flashloan of required asset (ETH):** Aave V3 Pool `0x87870Bca…`,
   Aave Provider `0x2f39d2…`, Morpho Blue `0xBBBBBb…`, Euler connector `0x0C9a3d…` all
   have **zero code** on chain 4663 at pin (fresh `eth_getCode`); canonical Balancer
   Vault / Uniswap V3 Factory addresses contain 2,109 B of unverified code (not assumed
   lenders). Uniswap V2 pairs exist and can flash-swap WETH: V1b pair holds 4.076979508
   WETH, V2 pair 0.095892894 WETH, V6b pairs ~0.0738/0.0471 WETH, V1 ~7e-8 WETH — **no
   single pair holds the 5.8003 ETH needed** to self-fund the curve, and even with
   infinite flash liquidity the arithmetic is negative: pair receives only `lpEth =
   5.557064882 ETH` while the full curve raise costs `5.800303412 ETH` gross (gross
   buys = raiseTarget/0.99 + 0.3? exact: 0.3 ETH initial buy gives 0.297 realEth, buyer
   spends 5.500303412 ETH to reach raiseTarget 5.742300378, total gross 5.800303412 ETH).
   Max recovery from the pair ≤5.557064882 ETH; loss ≥ **0.243238530 ETH** (~$375.05)
   plus flash fee (V2 0.3% of 5.8 = ~0.0174 ETH) + gas (~0.0001285 ETH) → **impossible**.
2. **Acquisition-only flashloan (borrow ETH to buy the new token / create stake):**
   Token is created by attacker with zero capital (createToken initial=0 succeeds on
   fork at pin, test `InitialVariants.t.sol`), and a tiny 0.001 ETH stake + victim buy
   yields +0.0353 ETH net (fork `VictimSizing.t.sol`). Flashloan is unnecessary for the
   victim-dependent path (capital ~$1.74 + gas), and without a victim the same negative
   bound applies; flashloaning the stake does not create a victim.
3. **LP/receipt/PT token flashloan:** The only LP token is the canonical Uniswap V2
   pair LP (OpenZeppelin-style pair token); no lending/derivative market to borrow it,
   no receipt/PT token. Flash-borrowing pair LP or tokens cannot extract more than the
   pair's 5.557 ETH and cannot turn the raise cost positive; no PT/LP flashloan exists.
4. **Flashloan + collateralized loop:** No lending market (Aave/Morpho/Euler absent) or
   collateral venue accepts the new token/pair LP to loop; no loop feasible, and the
   underlying self-funded NPV is negative.
5. **Cross-chain/non-atomic variant:** The gate is a third-party buyer on the same
   launchpad contract/chain; cross-chain funds cannot manufacture demand. Best
   non-atomic funding is attacker-owned ETH (loses −2.0773 ETH); a victim cannot be
   bridged or forced. Existing graduated V1/V1b/V2 LPs have non-attacker feeRecipients
   (EOA/deployer bot), so no non-atomic reentry of existing liquidity.
6. **Final determination:** **unnecessary** for the victim-dependent path (attacker
   needs only ~0.001 ETH ≈ $1.54 + ~0.00013 ETH gas; no flashloan needed) and
   **impossible** for the self-funded path (math shortfall ≥0.2432 ETH + fees/gas).
   `flashloan_feasible=false`, `flashloan_provider="none (no Aave/Morpho/Euler on chain 4663; V2 pair WETH flash-swap insufficient and economically negative)"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- Victim-dependent path (if a third-party buyer existed): attacker createToken with
  initial 0 is permissionless and gas-only (~1.35M gas); a 0.001 ETH stake yields
  +0.035317638 ETH net after selling duplicated tokens when a buyer spends 5.5 ETH
  (fork test). Attacker capital = 0.001 ETH ($1.54) + ~0.00013 ETH gas ($0.20) + bridge
  ~$0.50 ≈ **$1.74–2.50**, below $500; the **victim must fund 5.500303412 ETH ≈
  $8,480** gross (buyer pays 5.5 ETH net after refund) — that is the real gate.
- Self-funded path: requires **5.800303412 ETH** ($8,943) and loses at least 0.243238530
  ETH; observed loss −2.077331534 ETH ($3,203) in the exact fork test (gas not included;
  add 0.0001285 ETH = $0.20 at 20.006 gwei). Capital-gated is not the binding issue;
  the negative NPV and lack of victim are.
- Loopability: **not loopable.** Each exploit needs a brand-new token and a new victim
  buyer; existing graduated vulnerable tokens have EOA/deployer feeRecipients and
  cannot be reentered by a third party; V6b/V7 use fixed template. There is no repeat
  loop on current state. Binding constraint = third-party demand/victim action, not
  capital. `loopable=false`, `loops=0`.

## 6. Maximum profit and siblings

At current state, **realizable profit now = $0** (no new victim has acted; existing
tokens not reenterable). Conditional victim-case maximum (if a third-party buyer funded
the curve and attacker stake is sized optimally): our exact fork test at pin with 0.3
ETH attacker stake gives **+1.496539288 ETH** = **$2,307.51** at WETH/USD $1,541.90
(victim loses ~5.5 ETH and receives diluted tokens). Sizing table from fork
`VictimSizing.t.sol`: 0.001 ETH stake → +0.035317638 ETH ($54.45); 0.01 ETH → +0.091049958
ETH ($140.36); 0.1 ETH → +0.554368640 ETH ($854.68); 0.3 ETH → +1.496539288 ETH
($2,307.51). Self-funded (no victim) at 0.3 ETH → **−2.077331534 ETH (−$3,203.04)**;
theoretical loss floor ≥0.243238530 ETH (−$375.05 before gas).

| Target | Chain | Address | TVL / live liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| RobinFun V1 factory (new token, victim required) | Robinhood 4663 | `0x653a69C1Fc844bf6596A322a05E07151E36F46f4` | 0.747574955 ETH factory balance; 23 dossier tokens | +1.4965 ETH victim case / −2.0773 ETH self-funded | **live, fork-verified**; victim gate NO-GO |
| RobinFun V1b factory (new token, victim required) | Robinhood 4663 | `0xD952A74C85a2221a7DaB185c62cfD7EBa8C94AFC` | 0.111104756 ETH | same template; 0 now | live, pre-V3 family; feeRecipient chosen at create |
| RobinFun V2 factory (new token, victim required) | Robinhood 4663 | `0xD69A9fDee44a42c8E614128FEda486128cB27222` | 0.042229208 ETH | same template; 0 now | live verified old ordering; victim required |
| V1 graduated ROBINFUN pair | Robinhood 4663 | `0x75a8abebfd846ac3aba07c466dfc8a2c4e7334e5` | 70,000,778,163 wei WETH (nearly empty) | $0 | non-attacker EOA feeRecipient; no reentry |
| V1b graduated token pair | Robinhood 4663 | `0xe53377eb912d08e1b0160e5ea0c626cf162870ff` | 4.076979508 WETH + 602.12M tokens | $0 third-party | feeRecipient EOA `0xf94a68…`; no callback |
| V2 graduated SHERWOOD pair | Robinhood 4663 | `0x8edb596cb90d338fff673c64f9fe6fa34eb6d33b` | 0.095892894 WETH | $0 third-party | feeRecipient deployer MEV bot `0x7a86…` |
| V6b graduated pairs | Robinhood 4663 | `0x...` live pairs | 0.073758679 / 0.047070922 WETH | $0 | fixed V4 template (CEI) |
| V7 factory / V7 tokens | Robinhood 4663 | `0x4f85392EeFCC26775dA9D9bEc36f07d1B26E434B` | 0.477839235 ETH | $0 | fixed template + privileged stock paths |
| RobinStakingETH (secondary, privileged) | Robinhood 4663 | `0x2ce2b3b7bc9a0093681fc280b1bf77c30db3f1a3` | balance 0.000020242 ETH vs owes 1.120449572 ETH | $0 unprivileged | only `rewardsDistribution` EOA can arm; not finding |

Duplicate/overlap check: `pocs/INDEX.csv` has only EX-109 for RobinFun; no
`execution-campaign/reports/EX-01…EX-83` covers RobinFun. No cross-chain sibling found
(Robinhood only; GitHub `fourtisf/robinfun` rewrite not deployed V1–V7). Total live
factory ETH 5.3673 ETH is mostly existing curve/graduation ETH not stealable by a fresh
third party without a victim.

## 7. Timing, locks and maturity

No lock or maturity. `createToken` is permissionless (tested at pin; initialBuyEth=0
works), `buy`/`graduate` are permissionless, fee auto-swap threshold uses V1 factory
oracle `ethUsdPrice = $1,619.56` and `SWAP_THRESHOLD_USD = $5`; selling ~$500-equivalent
tokens (about 1/3 of contract's balance) accrues 357,872.235… fee tokens, enough to arm
the trigger. **Gate = a third-party buyer must spend ~5.5 ETH to push the curve to
ready/graduate** (or a victim buys enough volume). That cannot be manufactured by an
unprivileged actor without paying the entire raise and losing money. No dated maturity;
execution calendar if a victim were to appear: T0 deploy Exploiter + create token
(initial 0–0.3 ETH) → T_victim (unknown, not manufacturable) buyer buys to `ready` →
permissionless `graduate` (same tx/next block) → sell 1/3 to accrue ≥$5 fee tokens →
tiny sell triggers `receive()` duplicate → sell duplicated + remaining tokens → unwrap
WETH → bridge ETH to Ethereum (Relay/Across seconds or canonical ~7 days + L1 claim).
Since T_victim is a third-party action and not forceable, `maturity_days = 0`,
`maturity_date = ""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: token/reentrancy path works only on new pre-V3 tokens; existing tokens not reenterable | H | H | Fork-test at pin; verify factory code/template; do not touch existing graduated LPs with EOA/deployer feeRecipients | V1b/V2 parity not fork-tested individually (same family); V7/V6b fixed |
| Market/victim: no third-party buyer appears; attacker cannot force victim | **H** | **H** | Do not self-fund; preflight/user guard; NO-GO verdict | Decisive blocker; victim may never act |
| Market/price: WETH/USD and token price impact; ETH price difference | M | M | Use live WETH/USDG pool ~$1,541.90; exact fork math; never use stale V1 oracle $1,619.56 for USD claim | Price moves between fork and live; small size |
| Execution: gas/L1 data fee, RPC/sequencer failure, revert | M | L | gasPrice 20.006 gwei, test gas 6.42M → 0.0001285 ETH ($0.20) + L1 fee; simulate before send | Failed tx costs gas; no partial state |
| MEV/front-running: sequencer ordering/copycat launch | M | M | No public mempool; direct sequencer submission; atomic steps; minimal stake; submit promptly | Centralized sequencer can reorder/censor; no private relay documented |
| Bridge: Arbitrum Orbit canonical deposit/withdraw or fast bridge failure/lock | L | M | Small size; use canonical or Relay/Across/LiFi; canonical withdrawal 7 days + L1 claim | Bridge contract/liquidity/time risk; retryable ticket if L2 leg fails |
| Regulatory/legal: Robinhood Chain tokenized-stock geo restrictions; MEV/exploit legal exposure | M | M | Chain rails open; avoid restricted stock products; legal review before any mainnet action | Jurisdiction/ToS/legal risk dominates for an intentional exploit |
| Counterparty/admin: factory owner `0xf94a68…`; V1 oracle stale; upgrades/params | M | M | Read-only preflight checks factory code/balance/oracle; no admin role assumed | Owner could upgrade/pause factories; oracle could change |
| Token behavior: 1% fee-on-transfer, fee threshold, pair tax/auto-swap; self-funded pair only 5.557 ETH | H | H | Exact curve math: gross cost 5.8003 ETH vs max pair 5.5571 ETH; never self-fund | Structural loss floor ≥0.2432 ETH |

Worst-case loss: if attacker self-funds, observed **−2.077331534 ETH ≈ −$3,203**
(theoretical floor −0.243238530 ETH ≈ −$375 before gas; plus ~$0.20 gas and bridge).
If attacker launches with tiny stake and no victim, loss is gas + stake (0.001 ETH ≈
$1.54 + gas/bridge ≈ $2–3). If victim appears, upside +1.4965 ETH ($2,307.5) for 0.3 ETH
stake; with 0.001 ETH stake +$54.45. No flashloan loss if unused.

## 9. Execution package

`broadcast/` contains `script/RobinFunExploit.s.sol` (Foundry Script reading
`PRIVATE_KEY` and `RPC_URL` from env, `vm.startBroadcast(pk)`, chain-id guard 4663,
self-funded reproduction with explicit negative-EV warning), `foundry.toml`, vendored
`lib/forge-std/` (not listed in verdict.files), `run.sh` (dry-run default `forge script
… -vvvv`), `submit.sh` (requires `CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK` and
`ALLOW_SELF_FUNDED_LOSS=YES_ACK_NEGATIVE_EV`, adds `--broadcast`), `unsigned_tx.json`
(unsigned EIP-1559 template for V1 `createToken`; replace placeholder feeRecipient with
deployed Exploiter; no signature/key), and `README.md` with exact commands/addresses/
abort conditions.

- Preflight: chain id 4663; V1 factory code/ethUsdPrice/totalLiveRealEth; sender balance
  >= initialBuy + 5.9 ETH (self-funded path); no broadcast without confirm envs; no
  secret/URL with key in any file (RPC_URL/PRIVATE_KEY env names only).
- Expected dry-run output at pin: script logs creation/graduation/WETH reserves and final
  attacker net ≈ **−2.0773 ETH**; fork evidence in `evidence/forge_self_funded_and_victim.txt`
  (victim baseline +1.496539288 ETH; self-funded −2.077331534 ETH) and
  `evidence/forge_victim_sizing.txt`.
- Private-mempool route: none documented (centralized Orbit sequencer; direct RPC; see
  §3). Rollback/exit plan: if create succeeds without a victim, do not buy to graduate
  (loss = gas + initial stake); if a victim appears but graduation/trigger fails, tokens
  remain illiquid/new curve ETH is at risk; no admin rescue. Exit plan is sell duplicated
  tokens via router, unwrap/swap WETH to ETH, bridge via Relay/Across (fast) or canonical
  and fallback CEX.
- `unsigned_tx.json` is a template only; Foundry script handles deploy/exploit sequence.

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH). Decisive verified blocker: the bug is
**victim-dependent** — the only live vulnerable tokens are created by the attacker with
attacker-chosen `feeRecipient`, and a third-party buyer must fund the ~5.5 ETH curve
graduation before the reentrancy can duplicate tokens and drain the pair. No
permissionless trigger can manufacture that buyer. Self-funding the raise is
structurally negative: gross cost 5.800303412 ETH vs maximum pair WETH 5.557064882 ETH
(floor loss ≥0.243238530 ETH before gas); fresh fork test at pin 145,900,999 observed
**−2.077331534 ETH** self-funded vs **+1.496539288 ETH** with a victim (corrected from
dossier's overstated +1.796539288 ETH). Existing graduated V1/V1b/V2 tokens have
non-attacker feeRecipients (EOA `0xf94a68…` / deployer MEV-bot `0x7a86…`) and cannot be
reentered; V6b/V7 use the fixed template. Realizable now **$0**; expected net now **$0**;
max realized now **$0** (conditional victim-case upper bound $2,307.51 at live
WETH/USD); min capital if a victim existed **$1.74–2.50** (0.001 ETH stake + gas + bridge);
not loopable; no maturity. What would flip the verdict: a trusting third-party buyer
already committed to buy any launched token, an existing live pre-V3 graduated token
with an attacker-callable feeRecipient contract, or a permissionless way to force curve
graduation with external funds. None exists at fresh pin.

## 11. Evidence index

- `evidence/live_chain_state.json` — fresh pin 145,900,999 raw RPC: block hash/time/
  baseFee/gasPrice, chain id, all 9 factory code lengths/sha256/balances/owner/oracle,
  graduated token `curves` + pair reserves/token0/token1, staking ETH state.
- `evidence/lender_and_router_code.json` — live code presence checks on chain 4663:
  Aave V3/Morpho/Euler zero code; Balancer/UniV3 canonical addresses 2,109 B unverified;
  Uniswap V2 factory 13,859 B; WETH 2,202 B; router 21,902 B.
- `evidence/forge_self_funded_and_victim.txt` — exact pin fork output: self-funded
  `attacker net ETH delta -2077331533960478412` (gas excluded) and victim baseline
  `+1496539288232840604`, plus WETH reserves/fee token logs.
- `evidence/forge_victim_sizing.txt` — victim-dependent sizing at 0.001/0.01/0.1 ETH
  attacker stakes; confirms capital small if victim exists but profit requires victim.
- `evidence/SelfFunded.t.sol`, `VictimSizing.t.sol`, `InitialVariants.t.sol` — exact
  Foundry tests (initialBuyEth=0 and 0.001 both create successfully; pin 145,900,999).
- `evidence/calculations.json` — ETH/USD conversions (live WETH/USDG $1,541.90; CoinGecko
  $1,537.90; stale factory oracles $1,619.56/$2,249.46), gas 6,424,499 × 20,006,000 wei =
  0.000128529 ETH ($0.20), profit/loss/floor arithmetic, factory ETH sum.
- `evidence/external_prices.json` — CoinGecko/DexScreener price snapshots (ETH/SOL).
- `evidence/robinfun_live.py` — fresh read-only RPC script.
- `broadcast/README.md`, `script/RobinFunExploit.s.sol`, `foundry.toml`, `run.sh`,
  `submit.sh`, `unsigned_tx.json` — guarded reproducible package.
- `UNVERIFIED`: fresh `allTokens()` enumeration reverted with selector `0x6ff97f1d` on all
  nine factories (dossier token counts/lists used for siblings; V1 exploit fork-tested
  live at pin; 5 graduated pairs re-read live); exact L1 data fee component for an Orbit
  tx not separately broken out (L2 gas exact 0.000128529 ETH; canonical bridge L1 gas
  additional, immaterial to NO-GO); whether canonical Balancer/UniV3 2,109 B code on
  4663 is a genuine lender (not assumed; no Aave/Morpho/Euler code). None changes the
  decisive victim-gate NO-GO.
