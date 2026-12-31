# EX-32 — Arena SocialFi (StarsArena legacy proxy) — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:25:48Z / Avalanche block `103755248`
**Dossier:** `extractables/executable_now/EX-32-arena-socialfi-old-proxy-reentrancy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is live and independently reproduced on the current Avalanche C-Chain fork: old TransparentUpgradeableProxy `0x7aacf52EA985a98220D395DD162194521704bd82` (impl `0xef2e...`) still holds **0.81 AVAX**, and `buySharesWithReferrer` pays the subject fee before committing share state, allowing a callback to `setWeights(1624337000×4)` and then an inflated `sellShares`.
- Optimized single-transaction `ArenaRunner` fork at live pin: victim drops from 0.81 AVAX to `173,149,993,200 wei`; gross extracted `0.7655998337760065 AVAX`; gas `644,754` @ `7,589,992,188 wei` = `0.004893677823181752 AVAX`; **net on Avalanche = 0.760706155952824776 AVAX = $4.34135** at AVAX $5.707. All-in ETH round-trip via LI.FI is **≈$4.07–$4.15**.
- **NO-GO:** the absolute victim balance ceiling is `0.81 AVAX × $5.707 = $4.62267`, below the $5 threshold even with zero fees and zero gas; actual net is $4.34 on-chain / ~$4.1 repatriated. The dossier's own $4.21 net was already below $5; we re-derived and confirmed it, corrected capital downward (~0.17 AVAX, not 1 AVAX), and corrected the legacy fee split (4%/5%/1%, not active 2%/7%/1%).
- Sibling legacy proxies are not vulnerable (selectors / owner-gated buy / helpers owner-only); active proxy `0xC605...` uses fixed constants + `nonReentrant`; no loop/second target. Worst-case loss from a failed attempt is gas (~$0.03) plus tiny bridge round-trip fees (~$0.10).

## 1. Dossier re-derivation against live state

- **Chain / addresses at pinned block `103755248`** (`2026-12-22T00:25:48Z`, hash `0xe8828095f9367c8bf544fb28e71fb64f130931ab49c38f1d3f657690e95ffb1f`, Avalanche C-Chain ID 43114):
  - Victim proxy `0x7aacf52EA985a98220D395DD162194521704bd82`: proxy code size 2227; EIP-1967 impl slot `0xef2e3887bc063375078cb9f5d92f81d504f81875`; admin slot `0x87a610e176731ad38da8ab88e0b82aca234a3a9b`; owner `0xA2A951B2ed1b4020a931BdeBcEC1f7c4358CCcC4`; balance `810000000000000000 wei` (0.81 AVAX).
  - Impl `0xef2e...`: 15,170 bytes; runtime keccak `0xea68251336e794b13a55b867d4c1266cf7210573acd3a3cb415089dca5dfac49`; selectors include `0x5632b2e4` (weight setter), `0xe9ccf3a3` (buySharesWithReferrer), `0xb51d0534` (sellShares).
  - Live fee/price storage (derived live, dossier did not state old values): `initialPrice=0.1 AVAX`, `protocolFeePercent=4%`, `subjectFeePercent=5%`, `referralFeePercent=1%`; `getBuyPrice(attacker,1)=0.15 AVAX` → total buy payment `0.165 AVAX`; `getSellPrice(attacker,1)=0` before issue.
  - Active main proxy `0xC605C2cf66ee98eA925B1bb4FeA584b71C00cC4C`: balance 15,942.225214959401169684 AVAX; impl `0x478eebc8c643992246788c2df5debc0a3b43a86b` (runtime hash `0x7e1581...3bb6`), 75 selectors, **no** `0x5632b2e4` setter (fixed constants + `nonReentrant`).
- **Bug path confirmed on deployed bytecode:** `buySharesWithReferrer(attackerContract,1,referrer)` sends the subject fee to `sharesSubject=attackerContract` before committing `sharesIssued` / `sharesBalance`; the callback calls `setWeights(1624337000,1624337000,1624337000,1624337000)` while `sharesIssued[msg.sender]` is false; after the buy, `sellShares(attackerContract,1)` prices using attacker-chosen weights (`~0.96 AVAX` for 1 share), is capped by victim balance, and pays out. Weight `1,624,337,000` leaves `173,149,993,200 wei`; `1,624,338,000` reverts.
- **Live state vs dossier:** victim balance still 0.81 AVAX (unchanged since dossier pin 103711846); proxy code size 2227/impl same; no state change or prior drain observed. Active proxy balance fell slightly from dossier 15,949.646279 to live 15,942.225215 AVAX (normal protocol activity, not relevant). Live AVAX price $5.707 vs dossier $5.782; gas at pin 7.5 gwei base (`eth_gasPrice` 7.5 gwei) vs dossier assumption ~25 nAVAX.
- **Sibling / prior exploitation checks:**
  - `0x1b59...e336` (0.48728 AVAX) impl `0xd97a...` and `0x1fe1...bc3c` (0.15625 AVAX) impl `0x7a74...` have **no** `0x5632b2e4` selector (selectors in `evidence/implementation_selectors.txt`); dossier's fair-curve/no-drain check stands.
  - `0xa481...8cec` (0.01277 AVAX) impl `0x44c3...` has `0x5632b2e4` and buy selectors, but both `buySharesWithReferrer` and `buyShares` called by a non-owner revert `Ownable: caller is not the owner` on fork (`evidence/fork_sibling_a481.log`); not exploitable.
  - Helpers `0x4cee...` (0.265776 AVAX) and `0x9948...` (0.086016 AVAX) have owner/executor-only `withdrawMoney` (hardcoded `0x66122c...` / owner storage); not unprivileged.
  - Active `0xC605...` has no weight setter; fixed constants + `nonReentrant`; prior 1000-run fuzz found no unprivileged path.
  - All 107 created inventory addresses checked for native balance at pin: only the 8 holders listed in `evidence/live_state.json` (above + impl dust 50 wei); no additional value-holding proxy found.
- **Post-pin recheck:** latest Avalanche block `103757649` (timestamp `2026-12-22T01:05:57Z`); victim balance still `810000000000000000 wei`; no state change (`evidence/post_pin_recheck.txt`).

### Difference table (dossier vs live pin)
| Item | Dossier claim (pin 103711846) | Live observation (pin 103755248) | Difference / assessment |
|---|---|---|---|
| Victim proxy balance | 0.81 AVAX | 0.81 AVAX (`810000000000000000`) | unchanged; still live |
| Proxy code size / impl | 2227 / `0xef2e...` | 2227 / `0xef2e...`, impl hash `0xea6825...ac49` | unchanged |
| Active main proxy | 15,949.6462791066 AVAX at 103711288 | 15,942.2252149594 AVAX; impl `0x478e` | -7.421 AVAX normal; active not vulnerable |
| Fee split | PoC implied 7%/2%/1% context from active code | Legacy live storage: protocol **4%**, subject **5%**, referral **1%** | dossier did not state legacy split; PoC still exact because on-chain measured |
| Required capital | ~1 AVAX working capital | exact buy total **0.165 AVAX**; min **0.1698937 AVAX** incl. gas; 1 AVAX works only due refund | dossier overstated min capital by ~5.9× |
| Gas | 695,903 gas @ ~25 nAVAX ≈0.0174 AVAX (~$0.10) | Single-tx gas 644,754 @ 7.58999 gwei = 0.0048937 AVAX ($0.0279) | gas cheaper; actual single tx |
| Profit | +0.7461281592 AVAX gross; net ~$4.21 | Gross 0.7655998 AVAX (with referee=same EOA capturing 1% referral); net after gas **0.7607062 AVAX = $4.3414** | dossier's profit understated by referral fee; still < $5 |
| All-in ETH net | not priced | LI.FI round-trip ≈$4.07–$4.15 | < $5 |
| Sibling `0xa481` | not mentioned in state reconciliation | impl has weight setter, but buys owner-gated (`Ownable` revert) | not exploitable |
| Prior exploitation | none claimed | victim balance still exactly 0.81 AVAX; no change/prior drain | no prior exploit |
| AVAX price | $5.782 | $5.707 (DefiLlama ts 1797899810) | -1.3%; absolute ceiling $4.6227 < $5 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche (native AVAX):**
  - **Primary cheap route (live LI.FI quote):**
    - `0.0008 ETH` ($1.1883) via **LayerSwap** → **0.20420074 AVAX** ($1.1660), 17s, fees $0.02219 + Ethereum source gas $0.0637.
    - `0.0007 ETH` ($1.0398) via **MayanFastMCTP** → **0.17352274 AVAX** ($0.9908), 35s, fees $0.0445 + source gas $0.0997 (enough for 0.1699 AVAX minimum).
    - Quotes and fee breakdown in `evidence/prices_and_quotes.json`; both deliver native AVAX (no separate gas purchase needed).
  - **Fallback canonical Avalanche Bridge (Core):** ETH/WETH → WETH.e `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`; fee 0.025% with **$3 minimum** (max $250), 96 Ethereum confirmations ~20 min, then swap WETH.e→AVAX; no AVAX gas delivered below $75 transfer airdrop threshold, so for ~$1 capital you still need AVAX; uneconomic for this size.
  - **CEX fallback:** buy AVAX on an exchange and withdraw to C-Chain; withdrawal fee/time platform-dependent (UNVERIFIED exact; typically <$0.10 + minutes).
- **Avalanche → ETH (profit/capital):**
  - **Primary cheap route (live LI.FI quote):**
    - 0.760706155952824776 AVAX ($4.3436) via **LayerSwap** → 0.00283529 ETH ($4.2116), 25s, fees $0.130088 + source gas $0.0224.
    - 0.930706155952824776 AVAX ($5.3143) via **Near Intents** → 0.00351962 ETH ($5.2281), 44s, fees $0.0716 + source gas $0.0224. Full ~0.9649 AVAX final path uses same Near route (~$5.43 estimated).
  - **Fallback canonical Avalanche Bridge:** WETH.e/ETH out 0.1% with **$12 minimum** (max $1,000), ~20 min + destination gas — uneconomic for ~$4.
  - **CEX fallback:** deposit AVAX, sell to ETH/USD, withdraw; KYC/counterparty risk, fees platform-specific (UNVERIFIED exact).
- **Gas token acquisition:** use native AVAX output from LI.FI route; canonical bridge WETH.e alone does not give AVAX. Exchange AVAX for WETH.e/ETH only after gas reserved.
- **Net repatriated value:** all-in ETH round-trip ≈ **$4.07–$4.15** net profit after inbound fees/source gas, attack gas, and outbound fees/gas (`evidence/calculations.md`). The absolute 0.81 AVAX ceiling is $4.62, so no route can reach $5 at live price.

## 3. Private mempool / front-running

- **EVM Avalanche C-Chain:** AvalancheGo runs a gossiped C-Chain mempool (push/pull transaction gossip; no canonical Flashbots Protect/MEV-Boost builder API on Avalanche, and no standard `eth_sendPrivateTransaction` endpoint). There is no named private-mempool relay to use by default; public RPC submission is visible to searchers/validators.
- **Copycat / front-run analysis:** once `setWeights` bug and victim address are known, any searcher can deploy the same `ArenaRunner` bytecode and drain 0.81 AVAX. Our single-transaction constructor pattern bundles child deployment + attack so there is no deploy→call window, and `attack` forwards everything to the deployer in the same tx; however, a searcher seeing the pending tx in a public mempool can still copy the code and race with their own tx. If they use our already-deployed `ArenaRunner`, there is no function left to call and zero balance; they must deploy their own copy. **Mitigation:** submit via a locally-trusted/own AvalancheGo RPC (local tx-pool priority) or a private bundle relay if one can be independently verified; check victim balance immediately before sending; there is no guaranteed private mempool on C-Chain, so front-running risk is real and should be accepted only if the user chooses to proceed. The verdict is NO-GO on economics anyway.
- **Dossier/private route:** none stated; our package documents the absence and uses single-tx atomicity as the only structural mitigation.

## 4. Flashloan feasibility

- **Hypothesis A — atomic flashloan of required asset (0.165 AVAX / WAVAX):** **not needed**; capital is dust ($0.97 on Avalanche). If desired, Aave V3 on Avalanche could flash-loan WAVAX (fee 0.05% = 0.0000825 AVAX ≈ $0.00047 on 0.165 AVAX) and unwrap to AVAX, but the exploit requires `msg.value`/native AVAX in the buy call and a contract that can repay; unnecessary complexity and extra gas/callback surface.
- **Hypothesis B — acquisition-only flashloan (borrow AVAX to acquire funds/gas):** not needed; 0.165 AVAX principal returns inside sell proceeds in the same tx; gas is 0.0049 AVAX. No flash.
- **Hypothesis C — LP/receipt/PT token flashloan:** **N/A**; target is a legacy bonding-curve proxy with native AVAX balance, no AMM LP or receipt token involved. No AMM price manipulation needed.
- **Hypothesis D — collateralized loop / leveraged position:** **N/A**; no lending market/collateral path and no repeat (one-shot drain).
- **Hypothesis E — non-atomic / cross-chain:** **not needed**; exploit is single-chain atomic. No non-atomic variant.
- **Verdict:** `flashloan_feasible = false` (unnecessary; capital dust). `flashloan_provider = none needed`; `flashloan_fee_usd = 0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - On Avalanche with AVAX already held: buy payment `0.165 AVAX` + gas `0.0048937 AVAX` = **0.1698937 AVAX = $0.9696** at $5.707. A 1 AVAX over-send works because the contract refunds excess, but minimum is ~0.17 AVAX.
  - From ETH treasury via LI.FI: 0.0007 ETH ($1.0398) + source gas $0.0997 = **$1.1395** total outlay (0.173522 AVAX delivered); or 0.0008 ETH + $0.0637 gas = **$1.2520**. Both far below $500; **not capital-gated**.
- **Loopability: none.** After one attack victim balance is 173,149,993,200 wei (~0.000000173 AVAX), no second sell; sibling legacy proxies are not drainable (`0x1b59`, `0x1fe1` lack weight setter; `0xa481` buys owner-gated; helpers owner-only; active proxy fixed constants+nonReentrant). Loops = 0; no decay curve; stop condition is victim balance exhausted. The attack is one-shot per target and there is only one vulnerable target.

## 6. Maximum profit and siblings

- **Optimized extraction at live pin:** weights `1,624,337,000` (all four) drain victim from 0.81 AVAX to 173,149,993,200 wei; gross 0.7655998337760065 AVAX; net after gas **0.760706155952824776 AVAX = $4.34135** on Avalanche. Weight 1,624,338,000 reverts; grid in `evidence/fork_grid_optimized.log`; single-tx anvil receipt in `evidence/anvil_fork_receipt.json`.
- **Cap:** `0.81 AVAX` is the complete contract balance; absolute gross ceiling at $5.707 is **$4.62267**, before fees/gas; the exploit cannot exceed the contract balance. At current AVAX price, $5 is unreachable even if fees/gas were zero (would require AVAX > $6.1728).
- **Verdict-field note:** `verdict.json` `max_profit_usd = 4.15` and `expected_profit_now_usd = 4.10` are the all-in ETH-repatriated net range (0.0007–0.0008 ETH inbound quotes, attack gas, outbound LI.FI fees/gas); the on-chain Avalanche-only net is `$4.34135` (`$4.62267` zero-cost ceiling). All are below $5.
- **Sibling table** (full detail in `evidence/source_hashes_and_sibling_check.md`):

| Target | Chain | Address | Balance / TVL | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| EX-32 old proxy | Avalanche 43114 | `0x7aacf52EA985a98220D395DD162194521704bd82` | 0.81 AVAX | gross 0.7656 AVAX / net $4.34 | live exploitable, one-shot | fork + receipt |
| Legacy proxy | Avalanche | `0xa481b139a1a654ca19d2074f174f17d7534e8cec` | 0.01277 AVAX | $0 | impl `0x44c3` has setter but buy entries owner-gated; fork revert `Ownable: caller is not the owner` | `fork_sibling_a481.log` |
| Legacy proxy | Avalanche | `0x1b59355e4a9dd923a29f09cff74908f706b7e336` | 0.48728 AVAX | $0 | impl `0xd97a` no weight setter; fair curve | selectors.txt |
| Legacy proxy | Avalanche | `0x1fe12f036a9c3bab5e85ac5d9f4a190f4c7abc3c` | 0.15625 AVAX | $0 | impl `0x7a74` no weight setter; fair curve | selectors.txt |
| Helpers | Avalanche | `0x4cee...45df`, `0x9948...da7f` | 0.265776 / 0.086016 AVAX | $0 | owner/executor hardcoded withdraw only | decomp evidence |
| Active main proxy | Avalanche | `0xC605C2cf66ee98eA925B1bb4FeA584b71C00cC4C` | 15,942.225 AVAX | $0 | impl `0x478e`: immutable curve + `nonReentrant`; no weight setter; prior fuzz 1000 runs no path | code hash + selectors |
| Cross-chain siblings | other chains | none found | — | $0 | Avalanche-only lineage per DefiLlama/lineage inventory; no duplicate EX target | duplicate check |

- **Duplicate/overlap check:** `pocs/INDEX.csv`, `extractables/README.md`, and `execution-campaign/reports/` show only EX-32 for Arena SocialFi/StarsArena/`0x7aac...`; no other EX dossier touches these addresses.
- **Arithmetic shown:** in `evidence/calculations.md`.

## 7. Timing, locks and maturity

- **Gate:** none beyond current live state — victim proxy is already deployed, initialized, unpaused at target, holding 0.81 AVAX, with impl unchanged since 2023. Exploit is executable in a single transaction now; no oracle print/epoch/keeper/victim.
- **Lock >24h:** none. Buy and sell occur in the same tx; AVAX proceeds are immediately available to deployer (minus gas). No maturity date. `maturity_days=0`.
- **Best execution window:** now while balance remains 0.81 AVAX and impl/proxy admin unchanged; but earn <$5. Existing target has been untouched since deployment; no decay. Risk is only protocol admin upgrade/pause (owner can upgrade implementation through ProxyAdmin `0x87A6...`; owner `0xA2A9...`; no pause observed).
- **Dated calendar:** T0 now (pin 2026-12-22T00:25Z) → flash/own capital 0.165 AVAX + gas → single tx deploy `ArenaRunner` → same tx buy/reenter/setWeights/sell/sweep → T0+seconds DEX swap AVAX if desired → LI.FI bridge out 25–44s → ETH arrival ~1 min after submission; no waiting/lock. If not executed, economics stay negative relative to $5 threshold unless AVAX rises >$6.17 or a new larger vulnerable target is found.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: victim upgraded/paused/changed before tx | M | H (exploit reverts) | Preflight checks EIP-1967 impl `0xef2e`, balance >=0.81, code; abort if changed | M |
| Smart contract: reentrancy/weight math revert at different weight/gas | L | L (gas only) | Dry-run, fixed optimized W=1624337000, preflight; exact_165 test | L |
| Smart contract: other unprivileged path/victim interaction | L | L | State unchanged; no other target; one-shot | L |
| Market: AVAX price falls / USD net declines | M | M (already <$5) | No size dependence; proceeds in AVAX; can bridge immediately | M |
| Execution: gas spike / wrong chain / nonce / key handling | L | L | Chain-id check 43114; `maxFee` cap; env-only key; dry-run; single tx | L |
| MEV/front-running: searcher copies public mempool tx and drains victim first | H | H (profit lost) | Single-tx constructor; own/local RPC or verified private relay; no canonical private mempool on Avalanche C-Chain | H |
| Competition: any other actor drains 0.81 first | M | H | Monitor victim balance; act quickly; private submission if available | M |
| Bridge (LI.FI LayerSwap/Mayan/Near Intents) solver/path failure; canonical min $3/$12 | M | M | Small size; retry; fallback canonical bridge or CEX; verify quote; never bridge principal without quote | M |
| Bridge: canonical Avalanche Bridge fees/min/time | H (if used) | H (would erase profit) | Avoid canonical for ~$1–$5; use LI.FI route with min ~$0.02–$0.05 | L |
| Regulatory/legal: sanction/AML/KYC on exchange fallback; token status | L | L | On-chain DEX/bridge path, small size; CEX fallback only with KYC | L |
| Counterparty/admin: proxy admin `0x87a6...`/owner `0xA2a9...` upgrade; helper immutability | L | H | Check impl slot; no reliance on admin; tiny one-shot | M |
| Counterparty: attacker key custody; script/bytecode supply chain | L | M | User signs locally; no secrets in repo; verify unsigned tx JSON/bytecode; use guarded submit.sh | L |

**Worst-case loss:** if tx reverts/races, loss is gas only ≈0.0049 AVAX (~$0.028) on Avalanche. If bridged in 0.0007–0.0008 ETH and exploit fails, funds remain as AVAX in your EOA; return round-trip costs ~$0.08–$0.14 in fees/gas, so maximum realistic loss with capital in place is **< $0.20** (not counting key compromise). No scenario where victim principal is lost.

## 9. Execution package

- `broadcast/README.md` — exact addresses, env var names, commands, expected outputs, abort conditions, explorer link, bridge routes, private-mempool explanation.
- `broadcast/script/ArenaExploit.s.sol` — `ArenaAttacker` + `ArenaRunner` (single-tx constructor attack) + `ArenaExploitScript` with `vm.startBroadcast()` reading `PRIVATE_KEY` and `RPC_URL` from env; asserts chain 43114 and victim balance.
- `broadcast/submit.sh` — default dry-run; `--preflight` read-only; `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_43114_ARENA`; chain-id 43114, impl slot and balance checks; never echoes key/RPC secrets.
- `broadcast/run.sh` — wrapper with same CLI.
- `broadcast/foundry.toml` — solc 0.8.7 optimizer 200 london, no libs.
- `broadcast/unsigned_tx.json` — unsigned EIP-1559 contract-creation tx JSON (`chainId 0xa86a`, `to: null`, `value: 0x24a32a033f08000` = 0.165 AVAX, data = creation bytecode, nonce placeholder).
- `broadcast/create_bytecode.hex` — 1503-byte creation bytecode matching `unsigned_tx.json`/measured receipt.
- **Exact commands:**
```bash
cd execution-campaign/reports/EX-32-arena-socialfi-old-proxy-reentrancy/broadcast
RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./submit.sh --preflight
RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="0x..." ./submit.sh        # dry-run default
RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="0x..." \
CONFIRM_BROADCAST="YES_BROADCAST_43114_ARENA" ./submit.sh --broadcast
```
- **Expected output:** preflight prints `chain=43114 block=... victim=... impl=0xef2e... balance=810000000000000000`; dry-run simulation succeeds with gas estimate ~838k max / actual 644,754; broadcast tx hash and receipt gas ~644,754, victim balance becomes 173,149,993,200 wei, deployer gains ~0.760706 AVAX net.
- **Abort conditions:** wrong chain; no code; impl slot not `0xef2e...`; victim balance <0.81 AVAX; preflight/failed simulation; missing `CONFIRM_BROADCAST` for broadcast; forge error.
- **Simulation evidence:** `evidence/fork_baseline.log`, `evidence/fork_grid_optimized.log`, `evidence/fork_sibling_a481.log`, `evidence/anvil_fork_receipt.json`, `evidence/broadcast_dryrun_anvil.log`.
- **Private-mempool submission:** none canonical on Avalanche C-Chain; use own/local AvalancheGo RPC or verified private relay if available; single-tx design eliminates deploy/call gap.
- **Rollback/exit plan:** if tx reverts, no state change, gas only; if execute succeeds but bridge/swap fails, AVAX remains in deployer EOA on Avalanche — retry LI.FI/canonical/CEX; if bridge in funds then decide not to attack, return via LI.FI (small round-trip cost).

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH), pinned block `103755248`.

Decisive facts:
1. **Profit below $5 threshold even with zero costs:** the victim's entire on-chain balance is 0.81 AVAX = **$4.62267 at $5.707**; actual optimized net after gas is **0.760706155952824776 AVAX = $4.34135** on Avalanche, and ~$4.07–$4.15 all-in after ETH bridge round trip. No size optimization, fee routing, flashloan, or sibling target bridges the gap: all other legacy value holders are not vulnerable (`0x1b59`/`0x1fe1` lack setter; `0xa481` buys owner-gated; helpers owner-only; active `0xC605` fixed/nonReentrant).
2. **One-shot, no loop:** victim drained to dust; no second target. Capital is dust (0.17 AVAX/$0.97 on Avalanche; ~$1.14–$1.25 from ETH) so category is not `capital_gated`; no lock/maturity, so not `maturity_gated`; it is executable now but economically covered by the explicit NO-GO “profit < $5 (unless a trivial loop clearly exceeds it)” rule. There is no loop.
3. **Threshold flip:** AVAX would need >$6.1728 for 0.81 AVAX to reach $5 gross (current $5.707), or a new sibling target with ≥~$0.38 additional drainable value; neither exists at pin. A trivial repeat loop is impossible because the victim balance is one-time and other proxies are non-drainable.
4. **Operational risk:** public C-Chain mempool has no canonical private relay, so if economics ever flip, MEV/copycat risk is high; single-tx runner mitigates but does not remove it.

**Residual caveats for parent:** dossier understated fees/overstated capital but did not materially overstate profit; our measured net ($4.34 on-chain) is still below $5. `0xa481` was not in dossier's explicit exclusion list; we tested it and it is owner-gated (not exploitable). Cross-chain net uses LI.FI quotes at ~00:26Z; prices moved <0.5% by 01:03Z, no verdict change.

## 11. Evidence index

- `evidence/live_state.json` — raw Avalanche RPC at pinned block 103755248: block header, code hashes/sizes, balances, EIP-1967 slots, owner/fee params, getBuyPrice/SellPrice, positive-holder inventory.
- `evidence/implementation_selectors.txt` — selector lists for victim and sibling/active implementations (absence/presence of `0x5632b2e4`, buy/sell selectors).
- `evidence/fork_baseline.log` — baseline 1 AVAX PoC reproduction at live pin (profit 0.7461281592 AVAX; victim after 0.008812464 AVAX).
- `evidence/fork_grid_optimized.log` — weight grid maximizing drain (W=1,624,337,000; exact_165_ok; revert at 1,624,338,000).
- `evidence/fork_sibling_a481.log` — sibling `0xa481` buy paths revert `Ownable: caller is not the owner` (selected trace lines).
- `evidence/anvil_fork_receipt.json`, `evidence/anvil_fork_summary.txt` — actual single-tx `ArenaRunner` deployment+exploit on anvil fork: status 1, gas 644,754, effective gas price 7,589,992,188 wei, victim after 173,149,993,200 wei, deployer net +0.760706155952824776 AVAX.
- `evidence/broadcast_dryrun_anvil.log`, `evidence/broadcast_dryrun_anvil_tail.log` — `submit.sh` dry-run output against anvil fork (no broadcast).
- `evidence/prices_and_quotes.json` — AVAX/ETH price context, gas, LI.FI quotes inbound/outbound, canonical Avalanche Bridge fees/times.
- `evidence/calculations.md` — all arithmetic (fees, gas, net, caps, bridge round trip).
- `evidence/post_pin_recheck.txt` — latest block 103757649 check; victim still 0.81 AVAX unchanged.
- `evidence/fork_commands_and_results.md` — exact fork/anvil commands and results.
- `evidence/source_hashes_and_sibling_check.md` — code hashes, live fees/params, sibling/duplicate table and checks.
- **UNVERIFIED:** exact CEX AVAX/ETH withdrawal fees/time and exact KYC/jurisdiction; exact LI.FI quote for final ~0.9649 AVAX outbound was rate-limited after 00:26Z quote (estimated from 0.9307 AVAX quote); active proxy prior fuzz result relies on dossier wave-9 evidence (active source/hash verified unchanged; we did not re-run its 1000 fuzz runs); exact private RPC availability on Avalanche C-Chain (none canonical documented; availability of third-party private relays not independently verified at pin).
