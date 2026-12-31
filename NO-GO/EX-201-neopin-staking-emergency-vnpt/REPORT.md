# EX-201 — NEOPIN Staking — Kaia (chain id 8217)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (bug live and repeatable; zero observable exit for vNPT) · **State checked at:** 2026-12-24T20:05:51Z (Kaia block 235936752)
**Dossier:** `extractables/conditional/EX-201-neopin-staking-emergency-vnpt.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live at fresh Kaia block **235936752** (hash `0x63c089c3bbdf6a57b8bde0ffc7663afe6c721e76debca81572da919a2093afd3`, timestamp 2026-12-24T20:05:51Z): `emergencyWithdraw(0)` on `0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c` returns the user's NPT principal after the 172,800-block lock without burning the 1:1 `vNPT` receipt/voting token (`0xA3935a0A6546719502AA28BC32C623AB69bbE7b6`). Two fresh-pin fork cycles returned 100 NPT each time while retaining 200 vNPT (`vNPT.totalSupply` +200e18, staking NPT balance unchanged at 900,175.796338417513683006 NPT).
- However, **vNPT has no observable cash exit**: NEOPIN DEX factory has 31 pairs and 0 involve vNPT; KlaySwap V3 has 0 pools for vNPT/WKLAY at all 4 fee tiers; DexScreener returns `pairs: null`; no CEX/redemption venue exists outside an active stake (`leaveStaking` requires `userInfo.amount >= amount`). Realizable profit now and maximum realizable profit are **$0.00**.
- Notional unbacked-vNPT creation is linear in locked NPT and repeats every 2 days (172,800 blocks at verified 1.000 s/block), but locking 100 NPT costs **$0.2147** (8.060669639610408108 WKLAY from the live NPT/WKLAY pair at pin) plus ~$0.0006 gas and ~$0.0016 DEX round-trip friction. Principal is recoverable; the unbacked vNPT itself cannot be sold or redeemed.
- **NO-GO reason:** the state-accounting bug is deterministic, but there is no on-chain market, lending/collateral venue, redemption path, or bridge route that converts unbacked vNPT into ≥$5. Realized value is $0 and the exploit is non-atomic (172,800-block block-number lock), so no flashloan can finance or extract it.

## 1. Dossier re-derivation against live state

- **Chain/contracts:** Kaia chain id 8217. Primary staking `0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c` runtime size 10,857 bytes, SHA-256 `6de5f0c4bfa60d877cd27fe12650ac4339419674d5767f1d009343e370589d4e`, keccak `0x20d96520544fac8b73534ff54d09f64195b7461ec0e94583dfd0dbae635230a4` — matches dossier code hash. `vNPT` `0xA3935a0A6546719502AA28BC32C623AB69bbE7b6` size 10,056 bytes, SHA-256 `9cd18c4cf6a00d00eaa026023a2d3f67bea5cd26e66c4a25f120c199d15dbbdd` — matches dossier. NPT `0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815` size 3,137 bytes; IPV `0x02E973155b1f5f60A1Ff1c4E8E7f371C89526cbC` size 15,152 bytes.
- **Dossier pin vs live pin:** dossier pinned block `235872800`; our fresh pin is `235936752` (fresh header and raw RPC calls in `evidence/live_state_kaia.json`). The archive header for block 235872800 returns hash `0xc9fab815317ddaefb5610e99e180c65dd3e2a125e975aefd66ccab03830f23ad` and timestamp **1798078794** (2026-12-24T02:19:54Z), not the dossier's stated 1798023433 (2026-12-23T10:57:13Z) — a 55,361-second timestamp error in the write-up; state values are identical.
- **Live state at pin 235936752:** `poolLength()=2`; `owner()=0x24bfC8f64733e169C2c2e8B527c16AFaa080DDe9`; `paused()=false`; `initialized()=true`; staking NPT balance `900175796338417513683006`; staking IPV balance `19976665007000000000000`; `vNPT.totalSupply=900033474843812749089415`; vNPT contract holds `14594715612296677888281` NPT and `1970333657238736505902` IPV; vNPT decimals 18; NPT symbol `NPT`, decimals 18; `vNPT` symbol `vNPT`.
- **Exact path:** `NPT.increaseAllowance(STAKE, max)` (NPT `approve(STAKE,100e18)` reverts `ERC20: transfer amount exceeds allowance` at zero allowance; verified in fork test) → `enterStaking(100e18)` transfers 100 NPT from user to `0x306ee...` and calls `vNPT.mint(user,100e18)` (staking contract has `MINTER_BURNER_ROLE` and `REWARDER_ROLE` on vNPT; deployer EOA has `DEFAULT_ADMIN_ROLE`; attacker has none) → `userInfo(0,user)[3] = depositBlock + 172800`; before unlock both `emergencyWithdraw(0)` and `leaveStaking(100e18)` revert with exact string `withdraw locked` → at `block.number > unlockBlockNumber`, `emergencyWithdraw(0)` zeroes `userInfo[0][user].amount`, transfers `amount` NPT back, and does **not** burn vNPT. Repeating with the same NPT yields +100e18 vNPT per 2-day cycle; staking contract NPT balance returns to `900175796338417513683006` every cycle.
- **Rewards/drain check:** decompilation of `0x306ee...` (`evidence` not required for main proof) shows `poolInfo` reward-per-block field is 0 at both pools; `pendingReward(0, sample)=0`; vNPT reward-bar `safeRewardTransfer` is restricted to the staking contract's REWARDER_ROLE; no unprivileged way was found to extract the 14,594.7156 NPT / 1,970.3337 IPV reward budget. Admin ownership is an EOA trust boundary; attacker has no admin role.
- **Difference table:**

| Item | Dossier claim | Live at pin 235936752 | Difference |
|---|---|---|---|
| Pinned block/time | 235872800 / 1798023433 (2026-12-23 10:57:13Z) | Header 235872800 at 1798078794 (2026-12-24 02:19:54Z); fresh pin 235936752 at 1798142751 (2026-12-24 20:05:51Z) | Dossier timestamp for block 235872800 is off by 55,361 s (15.38 h); state unchanged |
| Staking NPT / vNPT supply | 900175796338417513683006 / 900033474843812749089415 | Identical live values | None; `state_snapshot.json` typo omitted a digit, markdown was correct |
| Lockup | 172,800 blocks (~2 days at ~1 s/block) | `userInfo` unlock = deposit+172800; recent chain avg 1.000 s/block | Confirmed exactly 2.0 days from pin → 2026-12-26T20:05:51Z |
| NPT `approve` quirk | `approve` reverts; `increaseAllowance` works | Fork call reverted `ERC20: transfer amount exceeds allowance`; `increaseAllowance` succeeded | Confirmed |
| vNPT market | No NEOPIN/KlaySwap/DexScreener pairs | NEOPIN factory 31 pairs, 0 vNPT; KlaySwap V3 4 tiers 0; DexScreener null | Confirmed; no new market |
| Realized profit | `net_usd: 0`; notional only | $0 realized; 100 NPT cost $0.2147 principal (recoverable) | Confirmed; remains NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kaia:** two viable routes. (1) **CEX:** deposit ETH/USDT on OKX/Binance/Bybit/Gate/MEXC/Bitget/HTX, sell for KAIA spot, withdraw KAIA on Kaia network (chain 8217). CEXQA snapshot 2026-12-25 03:33 Beijing lists KAIA on 8/8 major venues; example OKX Kaia-network withdrawal fee 0.0037 KAIA, min 0.1 KAIA (~$0.0027); some venues publish larger minimums (e.g. Binance 0.005 KAIA/min 100 KAIA; Gate min ~184 KAIA). KYC/custody risk. (2) **Bridge aggregator / LI.FI:** Kaia Bridge Aggregator (portal.kaia.io; docs.kaia.io/build/tools/cross-chain/kaia-bridge-aggregator) routes Ethereum USDT to Stargate-USDT on Kaia via providers Rhino.fi/Layerswap/RocketX/Wormhole/Chainlink CCIP. Step Exchange live check 2026-11-26: 1,002.07 USDT Ethereum → 999.57 USDT Kaia, fee **$3.75**, ~3 min; provider minimums (Kaia docs: around $50 usually gets offers from all providers); Wormhole requires a second claim tx ~20 min after Ethereum deposit. LI.FI `/chains` confirms support for Ethereum (1) and Kaia (8217).
- **Kaia → ETH:** swap NPT→WKLAY on the live NEOPIN pair `0x645Be3e348758559d7be2975e2ef4307CE50456b` (reserves at pin 13,329.668504 WKLAY / 165,964.356628 NPT), unwrap WKLAY→KAIA, then either CEX deposit on Kaia network → sell KAIA/USDT→ETH→withdraw, or Kaia Bridge Aggregator/LI.FI Kaia→Ethereum USDT (Step Exchange 2026-11-26: 1,031.42 USDT → 1,028.22 USDT, fee **$4.14**, ~10 min) then swap to ETH.
- **Gas token acquisition:** KAIA is native on Kaia. Acquire via CEX withdrawal on Kaia network (cheapest listed: OKX 0.0037 KAIA) or bridge USDT→Kaia then swap to KAIA/WKLAY. Gas price at pin 27.5 gwei; one exploit cycle costs ~0.0006 USD gas.
- **Repatriation math:** principal 100 NPT costs **8.060669639610408108 WKLAY = $0.214666** at live KAIA $0.026631345; after lock it can be swapped back subject to ~0.3% DEX fee + ~0.06% price impact (~$0.0016) and gas (~$0.0006). The extracted vNPT cannot be sold, so net repatriated value from the exploit is **$0.00**; realized net for one cycle is a small loss (~$0.002 before fixed CEX/bridge fees). Fixed CEX/bridge fees ($3.75–$4.14 if bridging; KYC if CEX) would dominate any dust cycle. Sources in `evidence/bridge_routes.json`.

## 3. Private mempool / front-running

- **Kaia:** no public Flashbots Protect/MEV Blocker relay service exists for chain 8217; there is no private bundle marketplace verified. Transactions can be submitted directly through the user's own/validator RPC or standard Kaia RPC; Kaia orders transactions by block proposer. Because the exploit is split across a 172,800-block wait, a copycat seeing `enterStaking` cannot steal the position or the NPT principal; they can only stake their own NPT and wait the same two days. `emergencyWithdraw` is caller-scoped (`userInfo[0][caller]`) and transfers only the caller's principal. Copycat/front-run risk is negligible; worst case is losing ~$0.0006 gas on a reverted/stale tx.
- Non-atomicity means no bundle can atomically capture vNPT market value even if a venue later appeared; timing is a 2-day lock, not a mempool race.

## 4. Flashloan feasibility

Hypotheses tested against live state and fork-proved lock:

1. **Atomic flashloan of required asset (NPT):** impossible regardless of provider. Any EVM flashloan must be repaid within one transaction; both `emergencyWithdraw(0)` and `leaveStaking(100e18)` revert `withdraw locked` until `block.number > depositBlock + 172,800` (fork proven at fresh pin). A single transaction cannot advance 172,800 blocks. Therefore no provider/interface/fee/liquidity can make an atomic NPT flashloan feasible. Kaia does have lending venues (DefiLlama lists KlayBank, Rhombus/Avalon/Morpho-family, etc. — `evidence/kaia_lending_dex_bridge_protocols.json`), but exact addresses/rates/NPT reserve listings were not needed because the time-lock is a decisive protocol invariant; no provider is claimed to hold NPT liquidity.
2. **Acquisition-only flashloan:** borrowing NPT to buy/stake fails for the same reason: the borrowed NPT is locked for 2 days and cannot be repaid in-tx. Borrowing KAIA/WKLAY to buy NPT also fails because repayment must come from the same tx while NPT is locked; the buyer could sell NPT only to recover the same NPT amount, leaving no profit to repay fee/interest (and no vNPT exit). Not feasible.
3. **LP/receipt/PT token flashloan:** vNPT is the receipt token itself, is not accepted as collateral in any verified lending venue, and has no LP/PT market (0 pairs). Borrowing NPT/WKLAY LP tokens or vNPT cannot satisfy the 172,800-block lock/repayment. Not applicable/impossible.
4. **Flashloan + collateralized loop:** no verified lender accepts NPT/vNPT as collateral; even if one did, the 2-day lock prevents atomic repayment and no cash proceeds exist to service debt. Not feasible.
5. **Cross-chain / non-atomic substitute:** only non-atomic funding works: acquire KAIA (CEX or bridge), buy NPT on NEOPIN DEX (~8.0607 WKLAY per 100 NPT), stake, wait 172,800 blocks (2.0 days at 1 s/block, maturity 2026-12-26T20:05:51Z from pin), call `emergencyWithdraw(0)`, optionally sell returned NPT back to WKLAY. No atomic route; principal risk is price movement during the 2-day lock plus smart-contract/admin risk.
6. **Final determination:** **impossible atomically** (block-number lock > 1 tx); no flashloan fee incurred; non-atomic acquisition-only capital is ~$0.215 for 100 NPT plus ~$0.0006 gas; realizable value remains $0 because vNPT has no exit.

## 5. Minimum capital and loopability

- **All-in minimum (single 100-NPT cycle, on-chain from KAIA):** NPT purchase `8.060669639610408108 WKLAY` = **$0.214666** at $0.026631345/KAIA; gas estimate ~550k gas (buy deposit+swap, increaseAllowance, enterStaking measured 185,683 gas, emergencyWithdraw measured 81,999 gas, sell round trip) × 27.5 gwei ≈ 0.0151 KAIA ≈ **$0.0004–0.0006**; DEX round-trip fee/impact ~$0.0016. Minimum capital ~**$0.22** (principal is recoverable; net cost ~$0.002 before fixed external fees). This fits the $500 budget easily, but produces $0 revenue.
- **From ETH treasury:** adding CEX trading/withdrawal (OKX Kaia withdrawal 0.0037 KAIA, min 0.1 KAIA; other venues min 100+ KAIA) or bridge aggregator fixed fee ~$3.75 (provider minimums up to ~$50) raises all-in capital to roughly $0.25–$50+, still ≤$500 on CEX route, but uneconomic against $0 realized reward.
- **Loopability:** technically repeatable every 172,800 blocks (~2 days) with the same NPT principal, minting another 100 vNPT per cycle (linear, unbounded in supply). Economically **not loopable**: 0 vNPT exit, 0 cash per cycle; each loop binds capital for 2 days and incurs gas/DEX round-trip cost. Binding constraint = absence of a vNPT buyer/redemption/lending market, not capital. `loopable=false, loops=0` in verdict.

## 6. Maximum profit and siblings

- **Optimized realizable profit:** $0. No vNPT market exists; maximum notional unbacked vNPT minted per cycle is bounded only by NPT available to lock (staking contract holds 900,175.8 NPT, DEX pair holds 165,964.4 NPT; 100 NPT cycle mints 100 vNPT notional at NPT parity ~$0.204, but valuation is not cash). If a vNPT market appeared at NPT parity, 900,000 NPT lock (~$1,840 capital) could mint ~900,000 vNPT notional per 2-day cycle, but this is **not** an observable exit and is not counted. Max verified extractable USD = **$0**.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| NEOPIN Staking pool0 (NPT) | Kaia 8217 | `0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c` | 900,175.796338 NPT + 19,976.665007 IPV staked; vNPT supply 900,033.474844 | $0 (bug live, unbacked vNPT no exit) | Live at pin 235936752; 2-cycle fork PoC passes; `evidence/live_state_kaia.json`, `evidence/fork_fresh_verify.log` |
| NEOPIN pool1 (IPV) | Kaia 8217 | same staking contract pid 1 | 19,976.665007 IPV staked | $0 | `deposit/withdraw` path; probe shows no vNPT minted for IPV; no bug found |
| vNPT/reward-bar token | Kaia 8217 | `0xA3935a0A6546719502AA28BC32C623AB69bbE7b6` | holds 14,594.715612 NPT (~$29.83) + 1,970.333657 IPV; role-gated REWARDER/MINTER_BURNER | $0 unprivileged | Roles verified live; pendingReward sample=0; pool reward-per-block=0; safeRewardTransfer role-gated; no claim path found |
| NEOPIN DEX factory pairs | Kaia 8217 | factory `0x1a1F14ec33BF8c2e66731f46D0A706e8025b43e9` | 31 pairs; 0 vNPT pairs; NPT/WKLAY pair 13,329.67 WKLAY / 165,964.36 NPT | $0 vNPT | Scanned all 31 pairs fresh pin; `live_state_kaia.json`, `fork_fresh_verify.log` |
| KlaySwap V3 pools vNPT/WKLAY | Kaia 8217 | factory `0xA15Be7e90df29A4aeaD0C7Fc86f7a9fBe6502Ac9` | 0 pools at fee 100/500/3000/10000 | $0 | Fresh on-chain `getPool` all zero |
| Reward vault / BonusChef siblings | Kaia 8217 | `0xf93623657af14dd2766decdbd2e050fbf1d539fd` / `0x6f051c4b20131aa721bc4c8a1397057e48d12718` | 265,104.188194 NPT vault; 30-pool LP farm | $0 unprivileged | Role-gated (REWARDER_ROLE only staking/BonusChef; owner admin EOA); not same bug |
| Duplicate/overlap | all 223 dossiers | `pocs/INDEX.csv` | — | — | Only EX-201 matches NEOPIN/vNPT; no other EX report overlaps |

- Cap: no vNPT buyer/lender/redemption exists; the 14,594 NPT reward budget is role-gated and cannot be farmed (reward-per-block=0, pending sample=0); admin EOA is trusted.

## 7. Timing, locks and maturity

- **Gate:** `block.number > userInfo[0][user].unlockBlockNumber`, where `unlockBlockNumber = depositBlock + 172,800`. Verify live block time from 2,000-block and 20-block samples: exactly **1.000 s/block** (`evidence/block_time_kaia.json`). Lock = **172,800 s = 2.0 days**. Pin block 235936752 at 2026-12-24T20:05:51Z has earliest post-deposit unlock at `236109552`; if deposited at pin, earliest `emergencyWithdraw` block is 236109553, estimated **2026-12-26T20:05:52Z** (about 2 days and 1 block).
- **Can the gate be shortened/manufactured?** No permissionless way found. `leaveStaking` also enforces the same lock; no admin bypass/early exit; `emergencyWithdraw` still reverts `withdraw locked` before unlock. Only waiting (or a hypothetical admin/upgrade, not available to attacker) advances the lock. No secondary market for vNPT exists to sell the receipt early.
- **Dated calendar:** T0 = acquire KAIA/NPT and call `enterStaking` (day 0) → lock 172,800 blocks (~2 days) → T+2 days `emergencyWithdraw(0)` returns NPT and keeps vNPT → optional DEX NPT→WKLAY→KAIA exit (same day). No cash realization at any date from vNPT; recurring cycles every 2 days add unbacked vNPT only.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hidden role/pause/admin upgrade, vNPT burn fix, reward path change | L | H | Fresh pin code-hash/pool/owner/paused checks; fork two-cycle proof; abort if codehash/state changes | Admin EOA can upgrade/fix or pause; attacker cannot prevent |
| Market/liquidity: no vNPT buyer/redemption; NPT price falls during 2-day lock; DEX slippage | H | H | Verified 0 vNPT venues; discounted vNPT to $0; small 100 NPT size; principal recoverable; abort if no pair/liquidity | Principal mark-to-market risk; unbacked vNPT may be unsellable forever |
| Execution/gas: tx failure, wrong chain, RPC failure, nonce mismatch; 27.5 gwei gas | L | L | `run.sh` chain-id 8217 check, owner/pool preflight, dry-run default, CONFIRM_BROADCAST gate; gas cost ~$0.0006 | Stuck tx costs gas only; no principal loss if preflight passes |
| MEV/front-running: copycat stakes own NPT or races emergencyWithdraw | L | L | Caller-scoped accounting; 2-day lock; no private relay on Kaia needed; single EOA flow | Copycat cannot steal principal or vNPT; worst-case gas loss |
| Bridge/CEX funding: fixed fee $3.75–4.14 or CEX KYC/withdrawal minimum 100–184 KAIA; wrapped USDT mapping | H | M | Use CEX only if needed, verify Kaia network support; keep principal small; no need to bridge profit because profit $0 | Funding cost exceeds any $0 reward; bridge/CEX counterparty risk |
| Regulatory/legal: unbacked governance/voting token minting; securities/governance/AML exposure | M | M | Do not mint/broadcast unsolicited; authorized research only; no KYC-free cash exit exists | Governance manipulation could be illegal/actionable if used; report disclosure |
| Counterparty/admin: owner EOA `0x24bfC8...` can pause, change lock, blacklist or upgrade vNPT | M | H | Verified owner is EOA trust boundary; monitor owner actions; abort if paused/owner changes; no admin key needed for repro | Protocol can neutralize exploit at any time |

- **Worst-case loss:** principal exposure $0.215 for 100 NPT during 2-day lock (NPT could drop 100% → max loss ~$0.22) plus gas ~$0.0006 plus optional bridge/CEX fees ~$3.75–$4.14 if funded from ETH treasury; no debt/liquidation. Zero upside.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/EX201Stake.s.sol`, `broadcast/unsigned_txs.json`, vendored `broadcast/lib/forge-std/` (unlisted).
- **How it works:** `EX201Stake.s.sol` is a Foundry script reading `RPC_URL` via `--rpc-url` and `PRIVATE_KEY` only in broadcast mode (from env, never stored). `STAGE=enter` (default) buys NPT from the live WKLAY/NPT pair if needed, uses `increaseAllowance`, calls `enterStaking`; `STAGE=exit` checks `block.number > unlockBlockNumber` and calls `emergencyWithdraw(0)`, asserting NPT principal restored and vNPT retained. Dry-run funds the simulated sender via local `vm.deal` cheatcode and executes with `--skip-simulation` (no on-chain broadcast, no state changes).
- **Exact commands (env names only; never include key values in files):**
  ```sh
  cd execution-campaign/reports/EX-201-neopin-staking-emergency-vnpt/broadcast
  export RPC_URL=<Kaia archive/read RPC>
  # Dry-run (default; simulates enter with local cheat-funded sender; no broadcast)
  ./run.sh --stage enter
  # After lock (~2 days), broadcast live only when intentionally reproducing:
  export CONFIRM_BROADCAST=YES
  export PRIVATE_KEY=<env only>
  ./run.sh --stage enter --broadcast
  # Wait until block > depositBlock+172800, then:
  ./run.sh --stage exit --broadcast
  ```
- **Preflight checks:** chain id == 8217; `owner() != 0`; `poolLength() == 2`; live NPT balance/vNPT supply read; broadcast requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env, sender balance ≥0.001 KAIA; exit requires `block.number > unlockBlockNumber`. Abort if chain id/owner/pools change, balance insufficient, allowance/pair orientation wrong, amount bounds fail, unlock not reached, or NPT principal not restored / vNPT burned unexpectedly.
- **Expected output (fresh dry-run evidence):** `Preflight OK: chain=8217 stage=enter owner=0x24bf... pools=2 stakingNPT=900175796338417513683006 vNPTsupply=900033474843812749089415`; logs `bought NPT with WKLAY 8060669639610408108`, `entered staking NPT 100000000000000000000`, `unlockBlockNumber <pin+172800>`, `vNPT minted balance 100000000000000000000`, `vNPT totalSupply 900133474843812749089415`; `evidence/broadcast_dryrun.log`. On exit: `emergencyWithdraw restored NPT 100e18`, `vNPT retained (unbacked)`, `staking NPT balance 900175796338417513683006`.
- **Explorer links:** staking `https://kaiascan.io/address/0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c`; vNPT `https://kaiascan.io/address/0xA3935a0A6546719502AA28BC32C623AB69bbE7b6`; NPT `https://kaiascan.io/address/0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815`; pair `https://kaiascan.io/address/0x645Be3e348758559d7be2975e2ef4307CE50456b`.
- **Private mempool:** no private relay on Kaia; submit via direct/own node. The two-stage flow is lock-gated and caller-scoped, so public mempool exposure is not a theft vector.
- **Rollback/exit plan:** if stage `enter` succeeds, NPT is locked in `0x306ee...` until unlock+1; no early withdraw except waiting (or admin action). After lock, stage `exit` returns NPT; if `exit` reverts before unlock, wait more blocks; failed `exit` costs gas only. If a vNPT market never exists, principal recovery via `emergencyWithdraw` then manual NPT→WKLAY swap is the exit; no vNPT sale possible.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive fact: vNPT has **zero observable exit** — 0/31 NEOPIN pairs, 0/4 KlaySwap V3 pools, DexScreener null, no redemption outside active stake, no lending/collateral venue — so realized USD profit is **$0.00**, and max realizable USD is **$0.00**, far below the $5 GO threshold. The bug is genuine and HEAVY-verified live + fork, but value is only unbacked voting/receipt supply with no buyer.
- **Capital/loop:** minimum local all-in capital ~$0.22 (principal recoverable); not capital-gated. Technical repetition every 2 days exists but no economic loop because proceeds $0.
- **What would flip:** (a) a credible DEX/CEX/OTC market, lending collateral market, or on-chain redemption for vNPT with ≥$5 net exit liquidity after gas/fees; or (b) governance acceptance of vNPT voting power that can be monetized/used to extract value ≥$5 — neither exists at pin. Any such venue would need fresh live liquidity/collateral verification before a GO. Admin/owner pause/fix would nullify the bug.

## 11. Evidence index

- `evidence/live_state_kaia.json` — raw RPC calls/responses at pin 235936752 (block header/hash/timestamp, code, code hashes, balances, poolInfo, roles, 31-pair factory scan, KlaySwap V3 getPool checks, vNPT/NPT/IPV views).
- `evidence/block_time_kaia.json` — 2,000-block and 20-block samples proving 1.000 s/block; pin→maturity calculation.
- `evidence/market_prices_and_venues.json` — live DefiLlama/CoinGecko prices, DexScreener vNPT null, CoinGecko search, LI.FI chain support, DefiLlama protocol metadata (KAIA $0.026631345, NPT $0.00204402).
- `evidence/calculations.json` — exact 100-NPT acquisition math, gas/round-trip, min capital, lock/maturity, flashloan conclusion.
- `evidence/bridge_routes.json` — ETH→Kaia and Kaia→ETH CEX/bridge routes, fees/time/minimums, fallbacks, sources.
- `evidence/kaia_lending_dex_bridge_protocols.json` — DefiLlama Kaia/Klaytn lending/DEX/bridge list (context; no NPT/vNPT market).
- `evidence/fork_fresh_poc.log` — `NeopinExploitPoC` 3 tests PASS at pin 235936752 (2-cycle + 1,000-run fuzz).
- `evidence/fork_fresh_verify.log` — fresh `NeopinFreshVerify` 5 tests PASS: live state, real DEX swap buy of 100 NPT for 8.060669639610408108 WKLAY, `approve` revert, two cycles, normal `leaveStaking` burn control, market scans, lock/emergency revert strings.
- `evidence/NeopinFreshVerify.t.sol` — fresh verification harness source.
- `evidence/broadcast_dryrun.log` — dry-run output of `broadcast/run.sh --stage enter` (exit 0).
- **UNVERIFIED / blockers:** exact lender addresses/fees/reserves on Kaia not enumerated because atomic flashloan is decisively impossible due 172,800-block lock (no lender can bridge a multi-day block lock in one tx); vNPT has no market/exit at pin; no live explorer check beyond RPC for third-party UI. No secrets/keys in any file.
