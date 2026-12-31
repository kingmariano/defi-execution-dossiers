# EX-355 — Boxa V2 — Elysium

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:48:44Z / Elysium block 33384421 (`0x2047df28d923dc05782a4c1c437461a25b67709e1703dfa7b59f1bb7bd27bdbd`)
**Dossier:** `extractables/executable_now/EX-355-boxa-v2-zero-holder-reward-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is live and fork-proven: on zero-holder Boxa V2 pools (`earningSupply()==0`) a dust buyer becomes the sole earning holder (3e11 wei total = 0.0000003 HYPE), then `claimRewards` (itself calling token `distribute(pending)`; or `releaseHolderRewards` then `claimRewards`) pays the entire pending holder balance in native HYPE.
- Live extractable pending across all 46 launcher pools at fresh pin 33384421 is **4,610,475,000,000,000 wei = 0.004610475 HYPE** across exactly CHUTORO, NONONO, AMU (unchanged to the wei from dossier pin 32783000; 30 zero-holder pools; 0 new launches, 0 swap logs in 1.491 days). Gross USD = **$0.299** at HYPE $64.9535.
- After the 3e11 wei dust cost (0.0000003 HYPE), gas ~1.93M × 0.50015 gwei = **0.000965 HYPE ($0.063)** for deploy+buyAll+claimAll, on-chain net = **0.003644756 HYPE = $0.237** — **16.7× below the $5 threshold** even before exit costs. Expected all-in net from ETH treasury = **$0.00**.
- Exit is blocked/uneconomic: Synthra `ElysiumExitGateway 0x84169F…C638` is **paused=true**, `instantCapacity()=0`, `minExit()=0.01 HYPE` > our 0.003645 HYPE holding; HyperEVM reserve holds only **0.0160786 HYPE**; canonical Orbit withdrawal needs parent confirm (live `confirmPeriodBlocks=86,400` HyperEVM blocks) + HyperEVM→ETH ~0.58% (fixed 0.0025 HYPE) — fixed bridge costs exceed the whole prize. Realizable value = **$0**.
- Not loopable: pending accrues only from third-party swap fees on dead pools (0 swaps since dossier pin; 0 new pools); self-trading loses 45% holder share minus 55% fees/LP+buyback (0.55% of volume without LP, 0.18% with own LP plus price impact) — no permissionless positive stream. No maturity date.
- Dossier nuances corrected: it omitted USD valuation (0.00461 HYPE ≈ $0.30 gross / $0.24 net, decisively <$5); its gas estimate (~0.00053 HYPE / 1.06M gas) omitted contract deployment (848,835 gas) and measured higher per-pool gas (~369k–377k), so true all-in net is $0.237 not implied $0.265; fresh trace shows `claimRewards` alone already distributes pending (release is redundant but harmless); `releaseHolderRewards` with no holder moves pending to buyback (not stolen/lost).
- **NO-GO** single blocking fact: total live prize **$0.299 gross / $0.237 net on-chain** < $5, with exit blocked and no stream; what would flip it: pending ≥ ~0.08 HYPE (≈$5) from actual swap volume, or gateway unpaused with min exit lowered and prize > costs, or a genuinely active pool with external fee flow.

## 1. Dossier re-derivation against live state

- Chain: Elysium **99901** (Arbitrum Orbit L3 on HyperEVM 999; native HYPE, 18 decimals). Dossier pin 32783000 hash `0x517c7834…5e388`, timestamp 1798473685 = 2026-12-28T16:01:25Z, base fee 500,000,000 wei. Fresh pin **33384421** hash `0x2047df28…27bdbd`, timestamp 1798602524 = **2026-12-30T03:48:44Z**, base fee 500,150,000 wei (0.50015 gwei), `eth_gasPrice` 500,000,000 wei; delta +601,421 blocks (1.491 days).
- Code hashes/sizes identical at both pins (`evidence/raw_elysium_boxa_v2_fresh.json`) and no EIP-1967 implementation slot for hook/launcher/PM/gateway:

| Contract | Address | Size | Codehash |
|---|---|---:|---|
| `BoxaUniHookV2` | `0x5125Be1752dE3c7dC16D68Fa10b2D6236697eAeC` | 17,855 B | `0x47aec2855e286fc715f90e7c1f0f86120abc82cedabc4bcd012a78e5d24fa1e2` |
| `BoxaUniLauncherV4` | `0x5999C897033a2425aAc81aB2a2DE85e5c6350194` | 17,520 B | `0x563b6d9e4802f7acdb0040f5239063cf6ed1595537bddbc703c97d8739650664` |
| Official Uniswap v4 PoolManager | `0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1` | 24,009 B | `0xbb5fb2091cfd38e71f56d14a2b6b5e71a22ac2b8e5881faa422ccf92b40df7a1` |
| Synthra `ElysiumExitGateway` | `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638` | 7,067 B | `0x551d7c57…a97ac` |
| CHUTORO token | `0xfE00d1B15c57E5Fb79e2cdBFBb2d626D83694e69` | 4,548 B | `0x68b40cf2…40af87` |

- Bug path verified from deployed bytecode/traces on fresh fork (`evidence/fork_boxa_fresh_1.log`, `fork_boxa_fresh_2.log`):
  1. `BoxaUniHookV2` accrues holder rewards in `pendingHolderRewards(bytes32)` (`0xa9f9795b`) and buyback in `0x13d142f3`; `claimRewards(address,address)` (`0xf1e42ccd`) reads pending, calls token `distribute(pending)` (`0x91c05b0b`), then token.withdraw + `PoolManager.unlock` burn/take native HYPE. `releaseHolderRewards(bytes32)` (`0xae632950`) is permissionless and does the same `distribute`; calling it before `claimRewards` is harmless, but a fresh trace shows `claimRewards` alone also distributes pending (dossier's 2-step release+claim is redundant in principle but works).
  2. A dust buyer swaps 1e11 wei native HYPE through official V4 PoolManager pool `(address(0), token, fee 0, tickSpacing 200, hooks 0x5125…)` and receives ~3.25e18 raw tokens, becoming the sole `earningSupply`. For dust 1e11 at CHUTORO, holder share was +449,999,999 wei pending (0.45% of trade) and buyback +180,000,000 wei (0.18%).
  3. Calling `releaseHolderRewards(poolId)` / `claimRewards(token, attacker)` then credits the entire pending holder balance (plus dust-buy holder share minus 1–3 wei rounding) to the sole holder and pays native HYPE up to 4,610,475,449,999,997 wei across 3 pools.
  4. **Same-call-frame restriction confirmed:** a single contract call doing `PM.unlock` swap then `releaseHolderRewards`/`claimRewards` in the same call frame returns token `distribute` status `2` and reverts `NothingToClaim` (`fork_boxa_fresh_1.log`, `testFork_single_tx_attackOneTx`). Two separate external call frames (buy then claim) in the same fork test tx succeeded; separate real transactions are safest and what the package uses (deploy → buyAll → claimAll). Fresh fork negative controls: claim before holding reverts and pending unchanged; `releaseHolderRewards` with no holder moves pending to buyback (CHUTORO pending 4.41e15 → buyback 8.064e15+4.41e15=12.474e15; attacker gets 0).
- Live state all pools: 46 launcher pools scanned at both pins; **30 zero-holder** at fresh pin; only 3 have pending >0 (CHUTORO 4,410,000,000,000,000; NONONO 178,200,000,000,000; AMU 22,275,000,000,000 wei). All 3 values are **exactly identical** to dossier pin. Zero new launch logs from launcher `0x5999…` between 32783000 and 33384421; **zero PoolManager Swap logs** for the 3 poolIds between pins. `E` (existing-holder pool) has pending 1,211,760,000,000 wei HYPE (0.0000012 HYPE, negligible pro-rata); LLM/UNBOX pending is 60.7 / 3,799.9 units of **BOXA** (non-native quote, not HYPE). No pause/upgrade/guard appeared.

**Dossier vs live difference table**

| Item | Dossier said | Live at fresh pin 33384421 | Difference / reconciliation |
|---|---|---|---|
| Pin | 32783000 (2026-12-28T16:01:25Z) | 33384421 (2026-12-30T03:48:44Z) | +601,421 blocks / 1.491 days; codehashes identical |
| Hook/launcher/PM codehashes | `0x47aec285…`, `0x563b6d9e…`, official PM | Exact match | No code change |
| Zero-holder pending | CHUTORO 4,410,000,000,000,000; NONONO 178,200,000,000,000; AMU 22,275,000,000,000; total 4,610,475,000,000,000 wei | **Exact same to the wei** | State frozen; 0 new launches, 0 swaps in 1.491 days |
| Claim receipts | 4,410,000,449,999,999 + 178,199,999,999,999 + 22,274,999,999,999 = 4,610,475,449,999,997 wei | Same exact in fresh fork (`fork_boxa_fresh_1.log`) | Match |
| Net before gas | +4,610,175,449,999,997 wei = 0.00461017545 HYPE | Same | Match |
| USD value | Not stated | HYPE $64.9535 (Hyperliquid; CoinGecko $65.03): gross 0.004610475 HYPE = **$0.29945**; net before gas **$0.29944** | **Dossier omitted that this is ~$0.30**, 16.7× below $5 |
| Gas cost / net after gas | ~0.000177 HYPE/pool, ~0.00053 HYPE for 3 pools; "net ≈0.00408 HYPE" | Fresh fork: per-pool buy+attack gasleft 377,298 / 369,345 / 369,345; deploy 848,835; broadcast 3-tx total estimate 1.93M gas × 0.50015 gwei = **0.000965 HYPE ($0.063)**; net **0.003644756 HYPE ($0.2367)** | Dossier omitted deployment gas and used optimistic per-pool gas; corrected net 0.003645 HYPE vs implied 0.00408 |
| Release/claim semantics | requires releaseHolderRewards then claimRewards | Fresh trace shows `claimRewards` alone calls `distribute(pending)`; release with no holder moves pending to buyback (attacker gets 0) | Dossier imprecise on necessity of separate release; exploit path still works |
| Exit/bridge | Not analyzed in dossier | Gateway live `paused()=true`, `minExit=0.01 HYPE`, instantCapacity=0, reserve 0.01608 HYPE; net 0.003645 < minExit; canonical confirmPeriodBlocks=86,400 | New decisive bridge blocker (exit impossible/uneconomic) |
| Existing-holder pools | "not currently profitable" | E pending 1.21e12 wei HYPE; LLM/UNBOX pending in BOXA (non-native, ~$0); 30 zero-holder pools but only 3 pending | Consistent; BOXA exit valuation not re-verified (UNVERIFIED, immaterial) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- ETH → Elysium: Ethereum → HyperEVM (999) via **LI.FI Relay Deposit** live quote (2026-12-30, `evidence/bridge_quotes_lifi.json`): 1 ETH → **23.5133876 HYPE**, fees $6.9503 (0.45%) + gas $0.0149, ~2 s; 0.06 ETH → **1.4088326 HYPE**, fees $0.4363 + gas $0.0146, ~2 s. Fallback: Relay/Symbiosis/deBridge/CEX to HyperEVM. Then HyperEVM official Inbox `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff` `depositEth()` payable (selector `0x439370b1`) credits same EOA on Elysium ~1–3 min, HYPE is native gas on both; user pays HyperEVM gas + retryable submission (ticket valid 7 days; contracts get aliased address).
- Elysium → HyperEVM: **Synthra gateway `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638` is live `paused()=true`** at pin, `instantCapacity()=0`, `minExit()=0.01 HYPE`, `instantFeeBps=200` (2%), `regularFeeBps=30` (0.3%), owner timelock `0xb5C9…8a33`. So instant/regular exits via the gateway are **currently blocked**; even if unpaused, held net 0.003645 HYPE < 0.01 HYPE minExit. HyperEVM reserve `0x18a70381030a90A46c8B8E4363d2732545827945` holds only **0.01607858 HYPE**. Canonical fallback: ArbSys `0x…64` `withdrawEth` on Elysium, wait live parent `confirmPeriodBlocks=86,400` HyperEVM blocks (docs previously 483,840; live Rollup `0x508C…D217` returned 86,400), then Outbox `0xec6b106dfa14428fe5eec2a4065a7be599f02728` claim on HyperEVM (pay HyperEVM gas + proof) — permissionless but >24 h and parent gas.
- HyperEVM → Ethereum: LI.FI `1 HYPE → 0.0418040144 ETH` (fees $0.3862 = fixed 0.0025 HYPE + service 0.003346 HYPE + gas; ~0.58% all-in, 4 s). For our 0.003645 HYPE net, fixed 0.0025 HYPE fee alone is ~69% and destination gas further reduces;
  after Elysium exit constraints, **repatriated net = $0** (negative on canonical path once HyperEVM gas is included).
- Gas-token acquisition: HYPE is native on both HyperEVM and Elysium; acquire via ETH→HyperEVM LI.FI then Inbox. Practical minimum funding ~$0.5–$1; on-chain exploit capital is dust $0.063. Full route JSON in `evidence/bridge_quotes_lifi.json`, `evidence/mempool_chain.json`, `evidence/raw_elysium_boxa_v2_fresh.json`.

## 3. Private mempool / front-running

- **Elysium has no public mempool:** single sequencer Arbitrum Orbit L3; no Flashbots Protect/MEV Blocker/builder relay exists. Submit directly to sequencer-backed RPC with priority fee (`cast send --priority-gas-price ...`); prior EX-48 live research also documents single-sequencer/no privileged lanes.
- **Mitigation:** two-step exploit must be two transactions (buyAll then claimAll) because a single call-frame buy+claim returns distribute status 2 / `NothingToClaim` (fork-proven). Deploy+buy+claim should be submitted promptly; copycats cannot see pending txs, but if another actor has already bought the dust token or called release first, pending is one-shot and transfers to buyback/other holder and `claimAll` reverts `NothingToClaim`; your only loss is dust/gas (~$0.06).
- **Copycat analysis:** an observer of your confirmed `buyAll` sees you now hold the token; if they have not yet claimed they could try to call claimRewards themselves—but it pays only the holder (`withdraw(to)` credits msg.sender/holder), so they cannot steal your holder reward; they could instead race to call release before you, which moves pending to buyback and denies both (fork control). Because total prize is $0.24, competition is negligible; atomicity limits exposure but separate txs required.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount | Fee | Feasible? | Proof / reason |
|---|---|---|---|---|
| Atomic flashloan of required asset (native HYPE) | Probed Elysium canonical lenders at pin 33384421: Aave V3 Pool (Ethereum/Arbitrum addresses), Balancer V2 Vault, Uniswap V3 Factory/Router, Morpho Blue all **codesize 0**. Official V4 PoolManager `0xE2e1…23F1` holds 77,613.26 native HYPE in pool accounting (same-tx flash custody only). No external lender exists. | 0 if none/v4 | **Unnecessary (capital is dust)** | Required principal is 3 × 1e11 wei = **3e11 wei HYPE = 0.0000003 HYPE = $0.0000195** (0.000004% of $500 budget). No loan needed; flashloan fee would exceed the entire principal's value and all external lender probes return no code. |
| Acquisition-only flashloan (borrow HYPE to buy dust tokens) | none on chain | — | **Unnecessary** | Same dust arithmetic; even if borrowing 3e11 wei, repayment from claim 4.61e15 wei feasible only if lender existed; no lender live, capital $0.00002. |
| LP / receipt / PT token flashloan | none | — | **N/A** | No LP/receipt/PT position is acquired; token dust is bought from the official V4 pool, not borrowed; PM token balance can't be borrowed externally except same-tx flash accounting; not needed. |
| Flashloan + collateralized loop | none | — | **N/A** | No lending/collateral market on Elysium (Aave/Morpho code 0); no loop; one-shot pending. |
| Cross-chain / non-atomic substitute | ETH→HyperEVM→Elysium via Inbox for gas/dust; no principal loan | — | **Best available: own dust** | 0.000965 HYPE gas + 0.0000003 HYPE dust = ~$0.063 on-chain; fund from ETH treasury via LI.FI (~$0.5–$1 practical incl bridge) — far under $500; no atomic flashloan needed or possible. |

**Final determination: `unnecessary` — capital is dust ($0.0000195 principal; $0.063 incl gas), no external lender exists on Elysium (all probes 0 code), and v4 PM flash custody is unnecessary.** `flashloan_feasible=false`, provider "none needed (dust $0.00002; no Elysium lenders)", fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** dust principal 3e11 wei = 0.0000003 HYPE ($0.00002) + gas for deploy/buyAll/claimAll ≈1.93M × 0.50015 gwei = 0.000965 HYPE ($0.063) = **0.000966 HYPE ≈ $0.063 on-chain** (≈$1 practical including ETH→HyperEVM→Elysium funding and HyperEVM gas). Fits $500 with >99.8% headroom. No lock in the exploit itself; cross-chain canonical exit would lock 86,400 parent blocks.
- **Loopability: not loopable (`loopable=false`, `loops=0`).** Binding constraint = total live prize 0.004610475 HYPE ($0.299 gross), not capital. Pending did not move at all over 1.491 days (0 swap logs, 0 new pools). No epochs/emissions/streams exist; reward accrual is strictly a share of third-party swap fees.
- **Cumulative / loop math:** measured fee split from dust buys: 1% total swap fee → 0.45% holder pending, 0.18% buyback, 0.37% LP. As sole holder, third-party volume V yields 0.45%·V in HYPE pending. To accrue $5 at HYPE $64.9535 needs 0.07698 HYPE pending ⇒ external volume V = 0.07698/0.0045 = **17.11 HYPE ≈ $1,111** of genuine third-party volume on dead pools (zero now). Manufacturing that volume yourself loses the 0.55% non-holder share (or 0.18% buyback + LP price impact if you own all LP); e.g. 17.11 HYPE self-volume loses ≥0.0308 HYPE (0.18%) = ~$2 plus price impact, and you only capture your own fee back, so no positive loop. Cumulative curve is flat at 0.004610475 HYPE absent external volume; break-even/earliest $5 date is undefined/unsupported (no volume). Stop condition = all 3 pending released (one-shot).

## 6. Maximum profit and siblings

- **Optimized maximum at live state:** constrained by pool pending, max is simply all three pending minus dust/gas = **4,610,175,449,999,997 wei = 0.00461017545 HYPE gross-before-gas; net after gas 0.003644756 HYPE = $0.237** (gross $0.299; dust $0.0000195; gas $0.063). No size optimization possible: 1e11 wei dust per pool already exceeds holder eligibility threshold and larger buys only add negligible holder share (0.45% of own buy) while paying price impact/fees; buying bigger does not increase share of existing pending once sole holder (any dust >= threshold captures 100%). Checked all 46 pools: 30 zero-holder but 27 have zero pending; existing-holder E has 0.0000012 HYPE pending pro-rata (negligible); LLM/UNBOX pending in BOXA worthless/non-native (~$0; BOXA exit valuation UNVERIFIED); all-pools native pending = 4,611,686,760,000,000 wei = $0.2996 gross, still < $5.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---:|---|
| Boxa V2 zero-holder native pools (CHUTORO/NONONO/AMU) | Elysium 99901 | hook `0x5125…7eAeC`; tokens in §1 | PM holds ~99.9999999% token supply; pending 4.610475e15 wei HYPE | **$0.299 gross / $0.237 net on-chain; $0 realizable** | Live, code unchanged, fork-proven at pin 33384421 |
| All other 27 zero-holder pools | Elysium | same hook | 0 pending | $0 | live read; no pending |
| E existing-holder pool | Elysium | token `0xe1070e03…59a5` | earningSupply 53,938.7 tokens; pending 1.21e12 wei HYPE | ~$0.00008 pending; not worth acquiring | negligible |
| LLM / UNBOX existing-holder pools | Elysium | `0xb399…c346` / `0x491e…306d` | pending 60.7 / 3,799.9 BOXA (quote token BOXA `0xa3c1…d95d7`) | ~$0 (BOXA ~7.87e-7 HYPE from EX-48; not re-verified) | non-native; not HYPE prize |
| Boxa V1 hooks (EX-48) | Elysium | `0xBCc1…`, `0xB3E2…`, `0xD2F8…`, `0x00c0…` | separate hooks; EX-48 total $5.38 gross | $0 new here | prior report EX-48 NO-GO; overlap family only |
| Boxa V2 hook/launcher on other chains | HyperEVM/Robinhood/Ethereum | same addresses | 0 code | $0 | `evidence/siblings_overlap.json` cross-chain probes |
| Overlap/dupes | EX-48 same chain/protocol, different V1 hooks/atomic transient bug; EX-355 is distinct settled-holder path on audited V2 hook; no duplicate GO | — | — | — | EX-48 report explicitly marked V2 fixed for transient path only |

- What caps total: live pending + exit constraints; no protocol TVL to drain beyond pending (dust capture only redirects holder share that would go to buyback; no LP principal at risk).

## 7. Timing, locks and maturity

- **Gate:** none needed; exploit is permissionless now (claim callable anytime). Deposit/claim step has no oracle/keeper/epoch/victim. Best window is immediately after any volume accrual; currently no volume accruing.
- **Locks >24 h:** none for claiming on Elysium; candidate cross-chain exit via canonical Orbit withdrawal locks ~86,400 HyperEVM blocks (live Rollup `confirmPeriodBlocks`, ~? time; docs earlier 483,840); Synthra gateway instant exit would be ~1 min if unpaused but is paused and min 0.01 HYPE.
- **Ways to shorten/bypass:** Synthra instant gateway is currently paused; no secondary market for Elysium HYPE claim; net 0.003645 HYPE below min exit 0.01 HYPE. Could wait for pending to grow >0.01 HYPE only if external volume returns (0 now); would still need >~$5 value for GO.
- **Dated calendar:** T0 2026-12-30T03:48:44Z (pin) → execute deploy/buy/claim immediately if ever (net $0.24) → exit blocked (gateway paused, min 0.01 HYPE); no maturity date / no stream. If future external volume accrues, re-scan pending and re-evaluate threshold ≥$5 (≈0.08 HYPE) with ≥$1,111 cumulative pool volume.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hook/token/PM upgrade/pause or `distribute` status 2 | L | M | Codehash checks, earningsSupply==0 checks, fork tests; separate txs | Low; immutable code |
| Market: prize tiny and no volume; HYPE price moves (<$0.30) | H | L | Measured live USD; NO-GO | Decisive economic blocker |
| Execution: gas/RPC/nonce; 3-tx sequence; deployment cost | M | L | Preflight dry-run; envelope gas; separate txs | Low; loss ≤$0.06 |
| MEV/copycat: another actor releases first → pending to buyback; or buys dust first | L | M | Private mempool, direct RPC priority fee, immediate txs; check pending before each step | Low–M; only dust at risk |
| Bridge/exit: Synthra gateway paused, min exit 0.01 HYPE, reserve 0.0161 HYPE, canonical 86,400-block confirm | H | H | Do not bridge/exit for $0.24; keep on Elysium as gas; monitor unpause | **Decisive exit blocker** |
| Regulatory/legal: launchpad token/reward accounting; compliance filtering | L | L | Standard DEX/holder flow, no mixer; not legal advice | Low |
| Counterparty/admin: Boxa/Uniswap/HyperEVM chain liveness; timelock could change fees/gateway | M | L | Immutable hook/PM; gateway not needed for on-chain claim | Low |
| Token behavior: dust token transfer restrictions/rebase; BOXA non-native | L | L | Fork-tested actual tokens; BOXA excluded from valuation | Low |

- **Worst-case loss:** dust 3e11 wei ($0.00002) + gas ~$0.063 + any funding bridge fee ~$0.5–$1 = **≤$1.1** if claim fails/competitor takes pending; on-chain loss without bridge ~$0.063. No LP principal, no approvals, no flashloan repayment risk.

## 9. Execution package

- Files: `broadcast/script/Capture.s.sol` (`BoxaV2Runner` owner-gated buyAll/claimAll/rescue; `CaptureScript` preflight with exact codehash, pending>0, earningSupply==0 checks; default preflight only), `broadcast/tx_unsigned.json` (deploy bytecode + buyAll/claimAll calldata; 3 tx templates), `broadcast/run.sh` (dry-run default; chain-id check), `broadcast/submit.sh` (explicit env gate), `broadcast/foundry.toml`.
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX355_BROADCAST`. Never put keys in files.
- Exact commands: `cd execution-campaign/reports/EX-355-boxa-v2-zero-holder-reward-capture/broadcast && export RPC_URL=https://rpc.elysium.kinetiq.xyz && bash run.sh` (dry-run; no key). Broadcast (NO-GO): `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX355_BROADCAST PRIVATE_KEY=… bash submit.sh` — script sends deploy, buyAll(3e11 wei), claimAll(3 pools) as sequential txs.
- Preflight checks: chain id 99901; hook/launcher/PM code size+hash; all three pending >0; earningSupply==0; logs pending/total/dry_run. Abort if any pending=0, earningSupply!=0, codehash mismatch, wrong chain, or insufficient HYPE.
- Expected output: `evidence/broadcast_dryrun.log` (`pending_wei` 4.41e15 / 1.782e14 / 2.2275e13, `earning_supply` 0, `total_pending_wei=4610475000000000`, `dry_run=1`). Fork evidence: `evidence/fork_boxa_fresh_1.log`, `evidence/fork_boxa_fresh_2.log`, harness sources `evidence/fork_BoxaFresh.t.sol`, `fork_BoxaFresh2.t.sol`.
- Private-mempool submission: no public mempool/Flashbots on Elysium; direct sequencer RPC with priority fee; do not split deployment/claim unnecessarily; submit buyAll then claimAll promptly.
- Rollback/exit: if deploy succeeds, runner holds no funds besides dust tokens until buyAll; if buyAll lands and claimAll fails, dust loss 3e11 wei (~$0.00002); `claimAll` can be retried while pending>0 (if not released by competitor); `rescueToken(token)` owner-only recovers dust tokens to owner; no approvals/allowances. Native HYPE swept to owner in `claimAll`.

## 10. Verdict and reasoning

- **NO-GO.** Decisive verified blocker: total live pending across all 46 pools is **0.004610475 HYPE = $0.299 gross**; after dust and gas **0.003644756 HYPE = $0.237 net on-chain**, 21× below $5 net; all-in realizable from ETH treasury **$0** because Synthra gateway is paused, min exit 0.01 HYPE > holding, reserve 0.0161 HYPE, and canonical exit costs/fixed HyperEVM bridge fee exceed the prize. No loop/stream (0 swaps in 1.491 days, 0 new launches).
- Not a false negative: exploit path, codehashes, exact pending and fork receipts all re-derived at fresh pin; even ignoring every exit cost, gross $0.30 < $5. If the parent wants an on-chain-only valuation, max is $0.24; all-in realizable is $0.
- What would flip verdict: zero-holder pool pending ≥ ~0.08 HYPE (≈$5 net after gas/exit; ~$1,111 cumulative third-party volume) or gateway unpaused with lower min exit and net ≥$5; or a pool with large pending in a liquid native quote. No such state now. If it appears, re-scan and consider `executable_within_budget` (capital ~$0.07 on-chain / ~$1 funded) or `maturity_gated` if exit min/lock binds.
- Residual caveats for parent: BOXA-valued pending LLM/UNBOX not independently priced (immaterial ~$0); gas estimate conservative 1.93M includes deployment and calldata; fork logs show same-call-frame restriction; previous EX-48 already covered Boxa V1 and did not double-count.

## 11. Evidence index

- `evidence/raw_elysium_boxa_v2_fresh.json` — headers/pins, code sizes/hashes, impl slots, all 46 pools state dossier vs fresh, launcher launch-log scan (0 new), Swap-log scan for zero-holder pools (0), gateway reads, HyperEVM reserve/rollup reads, gas/L1 fees.
- `evidence/fork_boxa_fresh_1.log` — fresh-pin fork test: 3 pools net before gas 4,610,175,449,999,997 wei; same-call-frame failure `NothingToClaim`; negative controls (claim before holder reverts; release no holder routes to buyback; claimRewards alone works after dust buy).
- `evidence/fork_boxa_fresh_2.log` — fresh-pin fork tests: buyAll then claimAll success; release no holder to buyback equality; claim before buy revert; claim-only after buy.
- `evidence/fork_BoxaFresh.t.sol`, `evidence/fork_BoxaFresh2.t.sol` — fork harness sources.
- `evidence/bridge_quotes_lifi.json` — ETH↔HyperEVM live quotes; route notes.
- `evidence/lenders_elysium.json` — lender probes (all canonical 0 code; PM 77,613 HYPE) + gateway probe.
- `evidence/mempool_chain.json` — Elysium single-sequencer/no-mempool facts, gateway live state, canonical fallback, docs sources.
- `evidence/siblings_overlap.json` — EX-48 overlap, cross-chain probes, existing-holder sibling valuation.
- `evidence/prices.json` — HYPE/ETH live price sources.
- `evidence/calculations.json` — exact wei/USD arithmetic, gas, exit shortfall, loop analysis, sensitivity.
- `evidence/broadcast_dryrun.log` — guarded dry-run output at fresh pin.
- `broadcast/*` — README, foundry.toml, run.sh, submit.sh, script/Capture.s.sol, tx_unsigned.json.

**UNVERIFIED:** BOXA price/exit for LLM/UNBOX pending (immaterial; excluded from HYPE valuation); HyperEVM block time for 86,400-block canonical withdrawal (live block count verified, wall-time estimate depends on parent block cadence); exact LI.FI quote for tiny 0.0036 HYPE exit (rate-limited; fixed 0.0025 HYPE fee from live 1 HYPE quote confirms it exceeds holding). Core NO-GO blockers (prize <$5, no volume, gateway paused/min exit) are fully verified.
