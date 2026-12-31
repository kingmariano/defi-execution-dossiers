# EX-199 — zkFox — zkSync Era

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:59:38Z (block 73512966, hash `0x83f7080267bfe57a3a255fe7af1d98db30c00dd085663d56adde8fd8e902b5a6`)
**Dossier:** `extractables/executable_now/EX-199-zkfox-proxysmartwallet-ctoken-takeover.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real, unprivileged and still live at the fresh pin: the zfcMUTE market `0xc97299abcbe1e40A75aCd42Bc4e80C0Cbcc95A23` delegates to `ProxySmartWallet` implementation `0x1836aDe5747a4E7a556Ca60F893A58F176a38E87`, whose `_becomeImplementation(bytes)` accepts a direct EOA call and overwrites slot-0 `owner`; `withdrawToken` then sweeps the market's `2,526.190003222138128024 MUTE`. At the fresh pin the live exact exit value is **$0.18919** via the MuteSwitch MUTE/WETH pool (`getAmountOut` = `0.000123721277247981 ETH` at ETH $1529.20), gas is **$0.00691** (99,898 gas actual trace; $0.0261 gas-limit bound), giving **expected net now $0.1823** on target chain ($0.1631 gas-limit-bound). That is far below the $5 minimum-profit threshold, one-shot, and uneconomic to bridge back to Ethereum. **NO-GO** despite the vulnerability being genuine; category `no_go`. No flashloan is needed (principal is 0 MUTE; only gas dust $0.0069). No transaction was signed or broadcast.

## 1. Dossier re-derivation against live state

Fresh pin: **block 73512966** (`0x461b806`), timestamp `1798142378` = **2026-12-24T19:59:38Z**, hash `0x83f7080267bfe57a3a255fe7af1d98db30c00dd085663d56adde8fd8e902b5a6`, chain id **324**; gas price `45,250,000 wei`. Raw calls in `evidence/live_state_pinned.json`; collected by `evidence/collect_live.py`.

Deployed code / state verified:
- `ProxySmartWallet` implementation `0x1836aDe5747a4E7a556Ca60F893A58F176a38E87`: runtime size **9,248 bytes**, runtime keccak **`0x6bbc12b0c1c00b8279586b73a5a5f783c92cb131f13600e6f37996f11691bf2d`** unchanged from dossier. (EraVM bytecode does not expose literal PUSH4 selectors, so selector-presence byte scan is false; behaviour is proven by trace and state-override calls below.)
- Comptroller `0xc3D157Ee5D602E9CEAF6eA4c15C9b52B313A1364` `getAllMarkets()` returns **8 markets**:
  - Affected (`implementation() = 0x1836...`, `admin() = 0xa7b558...`, `owner() = 0xa7b558...`):
    - zfcMUTE `0xc97299...`: MUTE balance **2,526,190,003,222,138,128,024 raw** = 2,526.190003222138128024 MUTE (unchanged from dossier).
    - zfcWETH `0x31e7a8...`: **2 wei WETH**.
    - zfcUSDC `0x528d7B...`: **0 USDC.e**.
    - zfcUSDT `0x1255d5...`: **3 raw USDT**.
  - Healthy (`owner()` call does not exist/returns revert): zfcVC `0x752e28...` impl `0x28581e...` holds 14,825.473463396003 VC; zfcOT `0x8b60Cf...` impl `0x9124Ae...` holds 7,862.773084969291 OT. Not affected by this path.
  - Old zero markets: `0x6c22724c...` (zfcUSDC impl `0x104acb...`, 0 supply, 0 underlying) and `0x45322b0a...` (zfcMUTE impl `0x2a4ce6...`, 0 supply, 0 underlying).
- Slot 0 at pin: `0x00000000000000000000a7b5583c01d3fbe1b856c8fb07f9abd36783d0600001` (owner at bytes 2..21, low flag byte `01`). MUTE token `0x0e97C7a0F8B2C9885C8ac9fC6136e829CbC21d42` unchanged.

Path proof at the pin (no transaction sent):
- **Tx1 takeover trace:** `debug_traceCall` from EOA `0x...bEEF` (`tx.origin = from`), `to = market`, data `_becomeImplementation(bytes)` with arg `abi.encode(attacker)` (calldata `0x56e67728...0020...0020...beef`), root **error = null, gasUsed = 49,492**, market subcall error = null (`evidence/live_state_pinned.json`). The plain `eth_call` control (no tx.origin) reverts with **`Only proxy can call this function`**, matching the source `require(msg.sender == tx.origin || msg.sender == address(this))`.
- **Tx2 withdrawal control:** unprivileged `withdrawToken(MUTE, attacker, 2526190003222138128024)` from attacker with original owner reverts **`Ownable: caller is not the owner`**. With slot-0 state override setting `owner` to attacker (stateDiff slot 0 = `0x...56 zeros + beef + 0001`), the same call returns **`0x` success**, and a `debug_traceCall` of the withdrawal under that override succeeds with root **gasUsed = 50,406**. This proves the two-step path end-to-end at deployed state without a broadcast.

Difference table (dossier vs live):

| Claim | Dossier | Live at fresh pin 73512966 | Difference / note |
|---|---|---|---|
| Pinned block | 73502219 | 73512966 | ~10.7k blocks later; implementation/owner/balance identical |
| Affected zfcMUTE implementation | 0x1836aDe... | 0x1836aDe... | unchanged |
| Market MUTE balance | 2,526,190,003,222,138,128,024 raw | 2,526,190,003,222,138,128,024 raw | unchanged |
| MUTE price / exit value | explorer $0.00007329 -> $0.18514; DEX $0.00007496 -> $0.18936 | MuteSwitch exact `getAmountOut` = 0.000123721277247981 ETH = **$0.18919** at ETH $1529.20 (pairFee=1 = 0.01%) | OK; dossier approximate; live exact |
| Gas / cost | ~80k gas * 0.04525 gwei = ~0.0000036 ETH ≈ $0.0055 | actual traces 49,492 + 50,406 = **99,898 gas** = 0.0000045204 ETH = **$0.00691**; `zks_estimateFee` limits 168,970 + 207,952 = 376,922 gas = **$0.0261** | Dossier slightly under-counted actual gas (~25% low) but still dust; net remains ~$0.16-0.18 |
| Net profit | ≈ +$0.18 | **+$0.1823** actual-gas / +$0.1631 gas-limit-bound (incl. $0.000003 dust from other 3 markets) | Positive but ~27-30× below $5 |
| Healthy VC/OT value | ~$9.6 VC / ~$6.3 OT; not drainable by this path | 14,825.473463396003 VC / 7,862.773084969291 OT | unchanged |
| Recovery strategy proxies | 4 proxies ~0/3/2 wei ETH, no token balances | live pin: all 4 ETH=0 and WETH/USDC/MUTE/VC/OT=0 (`evidence/siblings_extra.json`) | confirmed no residual |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → zkSync Era (gas token = ETH, no swap needed):**
  - Canonical zkSync Era bridge: L1 diamond proxy `0x32400084C286CF3E17e7B677ea9583e60a000324` (live L1 code size 4,247 bytes at L1 block 26,702,573, base fee 0.2562 gwei) and `l1SharedDefaultBridge` `0x8829ad80e425c646dab305381ff105169feece56` (2,143 B) → L2 shared bridge `0x0000000000000000000000000000000000010003` (from live `zks_getBridgeContracts`). Deposit ETH, ~15 min, L1 gas + small L2 fee, no protocol percentage; min any practical amount. Forced inclusion / withdrawal uses the same L1 diamond.
  - Live Across quote (saved `evidence/bridges_raw.json`): **0.01 ETH 1→324** returns `outputAmount 0.009985591355472661 ETH`, fee `0.000014408644527339 ETH` (~$0.022 at $1529), fill **2 s**, `minDeposit 0.000325262486826869 ETH` (~$0.50), spoke pool L1 `0x5c7BCd...` → destination spoke pool `0xE0B015...`. 0.0002 ETH 1→324 returns HTTP 400 `"Sent amount is too low relative to fees"`.
  - Fallback: Relay quote 1→324 simulation returned HTTP 400 `Destination transaction failed` for dummy recipient (UNVERIFIED); CEX withdrawal to zkSync Era (KYC/minimum); direct private/CEX-funded wallet.
- **zkSync Era → Ethereum L1:**
  - Canonical withdrawal via L2 shared bridge `0x0000...10003` → L1 diamond `0x32400084...`; current Era withdrawal delay at least **24 hours** (ZIP-17 increased execution delay from 3h to 24h in Oct 2026; docs also cite batching/proving extra time) plus L1 claim gas. For a $0.18 profit this is uneconomic and capital-locking.
  - Live Across quote: **0.0002 ETH 324→1** returns HTTP 400 `"Sent amount is too low relative to fees"`; **0.01 ETH** returns `outputAmount 0.009966403474098734 ETH`, fee `0.000033596525901266 ETH` (~$0.051), fill 6 s, minDeposit `0.000325262486826869 ETH` (~$0.50). Profit $0.19 is below minDeposit/fee economics.
  - Fallbacks: Relay/Orbiter/CEX (KYC/min); bridge nothing — leave ETH on zkSync Era or combine with a larger treasury withdrawal.
- **Net repatriated value:** if forced through Across at the 0.01 ETH minimum, fee 0.0000336 ETH ≈ $0.051 > net profit $0.182 only if you also bridge principal; bridging only $0.19 is impossible (HTTP 400). Canonical withdrawal gas+delay also kills it. Best realistic treasury outcome: keep the ~$0.18 as ETH on zkSync Era (already native gas asset), or treat as non-repatriable dust.

## 3. Private mempool / front-running

- zkSync Era is **sequencer-only with no public mempool/txpool** (Chainstack mempool config: `txpool_status` N/A; ZKsync docs describe L2 transactions entering the single sequencer via `eth_sendRawTransaction`/API). There is **no Flashbots Protect / MEV Blocker / bundle API** on Era. Submission route: send directly to the official sequencer RPC `https://mainnet.era.zksync.io` or a direct/private RPC/own node; no public peer gossip, but the sequencer can order/censor.
- **Copycat risk is real between tx1 and tx2:** `_becomeImplementation` has no “already owner” guard, so any other EOA can call it again and overwrite `owner` to itself before your tx2, then sweep MUTE itself. Because tx1 must be direct EOA (`msg.sender == tx.origin`), a contract cannot batch both calls. Mitigation: send tx1 and tx2 back-to-back with the same EOA via direct sequencer connection, pre-estimate gas and use adequate fee so tx2 lands in the next block; monitor `owner()` after tx1 and immediately submit tx2; worst-case if front-run is gas loss only (~$0.003-$0.007). L1 priority queue via diamond proxy can force inclusion but is slow/expensive and not worth $0.18.
- What a copycat sees: only after tx1 is included, market `owner()` changes to attacker. They cannot call `withdrawToken` as non-owner; they can only overwrite owner via same `_becomeImplementation` and then sweep. Atomic impossible, so minimize inter-tx latency.

## 4. Flashloan feasibility

Hypotheses tested with numbers at pin 73512966 (gas price 45,250,000 wei; ETH $1529.20; all raw in `evidence/`):

1. **Atomic flashloan of required asset (MUTE):** required principal **0 MUTE** — the vulnerable `withdrawToken` transfers the market's existing MUTE balance; attacker never supplies MUTE. Borrowing 0 MUTE has 0 fee/repayment; any positive flashloan only adds a fee and extra steps. Provider/interface not needed; no capital is locked.
2. **Acquisition-only flashloan:** not applicable — no token acquisition is needed to trigger ownership takeover; step 1 needs only gas, step 2 sweeps market-held MUTE.
3. **LP/receipt/PT token flashloan:** not applicable — path does not involve depositing LP/PT/receipt collateral or redeeming any pool share; ZKFOXPools fToken user deposits (`fMUTE` etc.) are not withdrawn by this hook.
4. **Flashloan + collateralized loop:** not applicable — no borrow/collateral/loop; ownership overwrite is one-shot per market and not repeatable once MUTE balance is zero.
5. **Cross-chain / non-atomic variant:** the exploit is two same-chain EOA txs, not atomic (contract wrapper fails `msg.sender == tx.origin`). No cross-chain funding is needed for principal; cross-chain route only matters for gas treasury funding/repatriation (§2). Non-atomicity is inherent to the hook condition and creates only the tx1→tx2 front-run window in §3.
6. **Final determination:** **unnecessary — capital is dust.** All-in min capital = gas only: actual 99,898 gas × 45.25M wei = **0.0000045203845 ETH = $0.00691** (gas-limit pre-fund 376,922 gas = 0.0000170557 ETH = **$0.02608**). No flashloan provider/asset/amount/fee applies; `flashloan_feasible=false`, `flashloan_provider="none — unnecessary (principal 0 MUTE; gas dust $0.0069)"`, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **0**; token acquisition **0**; flashloan fee **0**; bridge (if already on zkSync) **0**; slippage on exit included in exact `getAmountOut`; gas **$0.00691** actual (99,898 gas) or **$0.02608** using `zks_estimateFee` limits. Well within the $500 budget. If starting from Ethereum treasury, funding dust requires a bridge deposit ≥ Across min 0.000325 ETH (~$0.50) plus L1 gas (~$0.02+), making min incoming capital ~$0.52; still ≤$500 but bridge fixed cost exceeds profit.
- **Loopability:** **not loopable** (`loopable=false, loops=0`). After tx1+tx2, market owner = attacker and MUTE balance = 0; no repeated balance accrues. Other affected markets hold only 2 wei WETH + 3 raw USDT + 0 USDC (~$0.000003), one extra withdrawal each same ownership (owner can call `withdrawToken` on each market after separate ownership takeover? Each affected market has same implementation; owner takeover per market; total dust 3e-6 USD, not worth gas). Binding constraint = one-shot market balance capped at `$0.18919` gross; no market price/oracle gate.

## 6. Maximum profit and siblings

- **Optimized size:** withdraw all `2,526,190,003,222,138,128,024` raw MUTE from `0xc972...` at once; selling that full amount through MuteSwitch MUTE/WETH pool `0xb85feb6aF3412d690DFDA280b73EaED73a2315bC` `getAmountOut` returns `123,721,277,247,981` wei WETH = **$0.18919** at ETH $1529.20. Pool reserves at pin: 9,768,558.407974483 MUTE / 478.591054100086865 WETH ($~730k USD? wait 0.4786 ETH * 1529 = $732); trade is 0.026% of MUTE reserve and 0.026% of WETH reserve; exact quote includes 0.01% pairFee. MUTE/USDC.e alternative pool `0x1bb485...` gives 188,910 raw USDC.e = $0.18891 (pairFee=150 = 1.5%, deeper in MUTE reserve 1,961,051 MUTE / 149.07 USDC.e). Use MUTE/WETH.
- **Max extractable value at current state:** gross **$0.18919**; net after actual gas **$0.18229** (including $0.000003 dust); gas-limit-bound net **$0.16311**. Nothing else of value is reachable unprivileged.

Sibling table:

| Target | Chain | Address | Live value / liquidity | Est. extractable (gross) | Status | Evidence |
|---|---|---|---|---|---|---|
| zfcMUTE market | zkSync Era | `0xc97299abcbe1e40A75aCd42Bc4e80C0Cbcc95A23` | 2,526.190003222138128024 MUTE; MUTE/WETH pool ~$1.46k two-sided reserves, exact out 0.00012372 ETH | **$0.18919** | Vulnerable (ProxySmartWallet impl) | live_state_pinned.json |
| zfcWETH market | zkSync Era | `0x31e7a8961d0a403CdD451bf756Aa399F8694Dc0E` | 2 wei WETH | ~$0.000000000003 | Vulnerable (same impl) | live_state_pinned.json |
| zfcUSDC market | zkSync Era | `0x528d7Be22A51695973EDb29a7829D438Abd4737a` | 0 USDC.e | $0 | Vulnerable (same impl) | live_state_pinned.json |
| zfcUSDT market | zkSync Era | `0x1255d58D2eCf8fAa41f15b4ec5299f2DEc25CFb1` | 3 raw USDT | ~$0.000003 | Vulnerable (same impl) | live_state_pinned.json |
| zfcVC market | zkSync Era | `0x752E28ae434A30121b77F311E74f37abD875f42d` | 14,825.473463396003 VC (~$9.6) | not reachable | Healthy CErc20Delegate impl `0x28581e...`; `owner()`/owner hook absent | live_state_pinned.json |
| zfcOT market | zkSync Era | `0x8B60Cf9Da8f65363D63E6D12abe7DE041aA15701` | 7,862.773084969291 OT (~$6.3) | not reachable | Healthy CErc20Delegate impl `0x9124Ae...` | live_state_pinned.json |
| Old zero markets | zkSync Era | `0x6c22724c...` / `0x45322b0a...` | 0 underlying / 0 supply | $0 | Different impls; no balance | live_state_pinned.json |
| 4 recovery proxies | zkSync Era | `0x49c15e1E...`, `0x5D5EE24c...`, `0x509a8317...`, `0x7B04A2e0...` | ETH=0; WETH/USDC/MUTE/VC/OT=0 | $0 | Recovery completed; no residual | siblings_extra.json |
| Other chains | — | — | zkFox address set 144 deployments, `chains_claimed=['zkSync Era']`, `chains_covered=['zkSync Era']` | $0 | Single-chain protocol; no sibling deployments | addresses/zkfox.json |

- **Duplicate/overlap:** `pocs/INDEX.csv` contains only EX-199 for zkFox/ProxySmartWallet; `grep` over all extractables and reports found no other EX dossier/prior report covering zkFox or this market implementation. No overlap.

## 7. Timing, locks and maturity

- No oracle/epoch/keeper/epoch gate; only requirement is gas and owning `tx.origin` on the two calls, plus being first to overwrite owner between tx1/tx2.
- No token lock or vesting; `maturity_days=0`, `maturity_date=""`. Cooldown/accrual parameters of the lending markets do not affect `withdrawToken`.
- Execution calendar: T0 (already executable) → prepare private RPC, preflight `preflight.py` at latest block → tx1 `_becomeImplementation(attacker)` → immediately tx2 `withdrawToken(MUTE, attacker, balance)` in next block → approve MuteSwitch router / call swap MUTE→WETH on `0xb85f...` → unwrap WETH. Repatriation to L1 only if combining with larger treasury (canonical ≥24h + claim; Across min $0.50 > profit).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: admin upgrades one/both affected markets before tx; `_becomeImplementation` no longer reachable | L | H (kills path) | Preflight checks `implementation() == 0x1836...`, codehash and owner; abort if changed | Low; admin EOA is active historically (dossier shows impl changed in 2025) |
| Smart contract: `withdrawToken` path reverts / token transfer blocked / market balance changed | L | M | Preflight `withdrawToken` control + `debug_traceCall` takeover + state-override success; abort if MUTE balance 0 | Low |
| MEV/front-run: copycat calls `_becomeImplementation` between tx1 and tx2 and steals MUTE | M | H ($0.19) | zkSync sequencer-only no public mempool; send both txs back-to-back same EOA via direct RPC, adequate fee, monitor owner; worst loss gas only | Medium; no atomic bundle on Era |
| Execution: tx1 lands, tx2 fails/dropped/stuck nonce | L | M | Same EOA nonce management; retry tx2 immediately while owner; if another overwrites owner abort | Low; loss gas $0.007 |
| Market/oracle: MUTE price falls / exit pool liquidity dries up | M | M | Exact live `getAmountOut` at pin; exit immediately; MUTE/WETH pool $~730 liquidity vs $0.19 trade = 0.026% size | Low; net could shrink but still <$5 |
| Bridge/funding: ETH repayment/repatriation min $0.50, canonical ≥24h + L1 claim gas | H | H | Do not bridge profit; only execute from existing zkSync gas balance; keep proceeds on zkSync | High; treasury repatriation not economic |
| Execution gas: zkSync fee/L1 pubdata or gas-price spike | L | M | `zks_estimateFee` bound `0.0000171 ETH` ($0.026) still below gross; abort if gasPrice >0.1 gwei | Low |
| Regulatory/legal: exploit/unauthorized withdrawal classification, jurisdiction, CEX KYC | M | M | Small unauthorized state-change; avoid public promotion; legal review if scaling; only own key | Medium |
| Counterparty/admin: deployer EOA `0xa7b558...` could sweep/upgrade first | M | H | Execute promptly; preflight; accept one-shot nature | Medium |

- **Worst-case loss:** maximize gas spend only: ~99,898 gas actual = $0.0069 (or gas-limit pre-fund $0.026); if bridging from Ethereum, L1+bridge could add >$0.50-0.52, still well under $500. No principal is ever supplied; if front-run you lose gas and no MUTE. If executing attacker funds on zkSync, locked capital only gas.

## 9. Execution package

Files and purpose:
- `broadcast/README.md` — exact commands, env vars, addresses, expected output, abort/rollback, explorer links, private-mempool note.
- `broadcast/run.sh` — default `--dry-run`: runs `preflight.py` and prints `unsigned_tx.json`; never signs/broadcasts. `--broadcast` delegates to `submit.sh`.
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-199`, `PRIVATE_KEY`, `RPC_URL`; re-runs preflight then `forge script ... --broadcast --private-key "$PRIVATE_KEY"`.
- `broadcast/script/Exploit.s.sol` — Foundry script using `vm.startBroadcast(pk)`; checks chain 324, implementation, MUTE balance; executes tx1 `_becomeImplementation(abi.encode(attacker))` then requires `owner()==attacker`, executes tx2 `withdrawToken(MUTE, attacker, bal)`. Reads `PRIVATE_KEY` from env only.
- `broadcast/preflight.py` — read-only live checks (chainid, impl, owner, MUTE balance, control revert, takeover `debug_traceCall`).
- `broadcast/unsigned_tx.json` — exact two unsigned tx objects (calldata, gasLimit from `zks_estimateFee` 0x2940a / 0x32c50, maxFeePerGas 0x2b275d0, maxPriority 0, gasPerPubdata 0x7, chainId 324).
- `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/`.

Exact commands (env names only; no key values):
```bash
cd execution-campaign/reports/EX-199-zkfox-proxysmartwallet-ctoken-takeover/broadcast
bash run.sh --dry-run                 # preflight + print unsigned plan; no key
export RPC_URL="https://mainnet.era.zksync.io"   # env name; use private RPC if preferred
# export PRIVATE_KEY (only when broadcasting; never write it to a file)
export CONFIRM_BROADCAST=YES_BROADCAST_EX-199
bash run.sh --broadcast              # guarded submit.sh -> forge script --broadcast
```
Preflight output at pin recorded in `evidence/dryrun.log`; expected: implementation `0x1836...`, owner `0xa7b558...`, MUTE balance `2526190003222138128024`, control reverts `Ownable: caller is not the owner`, trace ok true. Abort if any check changes, gas price > 0.1 gwei, or another owner appears. Simulation evidence: `evidence/live_state_pinned.json` (debug_traceCall takeover success, state-override withdrawal success, control reverts). Private-mempool route: direct zkSync sequencer RPC; no Flashbots on Era.
Rollback/exit: if tx1 succeeds but tx2 fails, attacker remains `owner()`; retry `withdrawToken` immediately (only another `_becomeImplementation` can overwrite); if tx1 reverts, stop (gas only loss). After sweep sell MUTE via MuteSwitch MUTE/WETH pool `0xb85feb...` (`getAmountOut` exact; approve + swap) or hold; unwrap WETH to ETH. Do not attempt expensive bridge for $0.18; leave on zkSync.

## 10. Verdict and reasoning

**NO-GO · no_go · confidence HIGH.** The exploit is live, unprivileged, and verified against deployed bytecode and fresh state (block 73512966), but the maximum realizable value is only **$0.18919 gross / $0.1823 net** on target chain — ~27× below the campaign's $5 minimum-profit threshold — and it is one-shot with no loop. Gas alone is $0.0069 actual ($0.0261 gas-limit bound), principal is zero (flashloan unnecessary); token exit is live via MUTE/WETH; however repatriation to the Ethereum treasury is decisively uneconomic (Across min 0.000325 ETH ~$0.50, 0.0002 ETH quote HTTP 400; canonical withdrawal ≥24h + claim gas). What would change the verdict: MUTE price >~27× higher (or market MUTE balance >~$5.00 at exit) while implementation stays as is; or an unprivileged path to the healthy VC/OT/ZKFOXPools balances (not demonstrated here; not in this dossier). Residual caveats for parent: we did not re-enumerate all 144 lineage contract token balances live (dossier evidence shows no value besides the markets; 4 recovery proxies live-checked zero), and zkStorage state override simulation of withdrawal proves call success rather than an executed real transaction.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/live_state_pinned.json` | Raw JSON-RPC responses at block 73512966: block header/hash/timestamp, chainId 324, gasPrice, all 8 markets (implementation/admin/owner/underlying/balances/slot0), ProxySmartWallet code hash/size, MUTE metadata, takeover `debug_traceCall` (gasUsed 49,492), plain eth_call control, withdraw control revert, state-override withdraw success, `debug_traceCall` withdraw gasUsed 50,406. |
| `evidence/collect_live.py` | Reproducible read-only collector for the above. |
| `evidence/economics_raw.json` | Live DexScreener MUTE pairs, both MuteSwitch pool `getReserves`/`pairFee`/`stable`/`getAmountOut`, token metadata, CoinGecko ETH $1529.2, `zks_estimateFee` both txs, `zks_getBridgeContracts`, L1 balance/contract code sizes. |
| `evidence/collect_economics.py` | Script fetching exit/gas/bridge macro data. |
| `evidence/calculations.json` | Exact arithmetic: MUTE/WETH out `123,721,277,247,981 wei` = $0.1891946; MUTE/USDC out `188,910 raw` = $0.18891; trace fee 99,898 gas = $0.0069126; gas-limit fee $0.0260816; net $0.1822820 / $0.1631130; dust total $0.000003; pool reserves. |
| `evidence/bridges_raw.json` | Raw Across quotes (1→324 0.01 ETH success, 0.0002 low; 324→1 0.0002 low, 0.01 success), L1 bridge code checks. |
| `evidence/collect_bridges.py` | Script for bridge quotes/checks. |
| `evidence/siblings_extra.json` | Recovery proxies all zero ETH/WETH/USDC/MUTE/VC/OT; 8-market summary. |
| `evidence/dryrun.log` | `broadcast/run.sh --dry-run` output (preflight + unsigned plan). |

**UNVERIFIED:** exact sequencer mempool internals/private ordering (docs/third-party state sequencer-only, no public txpool; cannot introspect). Full 144-address lineage token sweep not re-run live; dossier evidence + live market/proxy checks show no material value. No transaction was signed or broadcast; all writes are read-only evidence inside this EX folder.
