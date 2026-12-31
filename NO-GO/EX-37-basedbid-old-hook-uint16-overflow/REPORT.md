# EX-37 — BasedBid — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:25:35Z (pin block 26682336; latest recheck block 26682467 at 2026-12-22T00:51:59Z)
**Dossier:** `extractables/executable_now/EX-37-basedbid-old-hook-uint16-overflow.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The old Ethereum `BasedBidHook` (`0xe4544f99e39B0d120366814F9C84a6BeAb2350CC`) still has the live `uint16` BPS-sum overflow in `BasedBidHookLib.validateAndSetDistribution` and the reentrant reward-callback/config reset path. It is permissionless, atomic within `run()`, and fork-reproduces at fresh state. The hook's global ERC-6909 native claim balance at pin 26682336 is **1,204,111,561,594,564 wei** (identical to the dossier's block 26679025 and to latest recheck block 26682467); no prior exploitation or state change occurred.

Re-derived optimized extraction drains `1,204,104,671,969,233 wei` = **0.001204104671969233 ETH** gross (~**$1.788** at ETH $1,485.28), gas 4,113,894 at live base fee 0.0839 gwei ≈ **$0.51**, **expected net now ≈ $1.28** (max theoretical net ≈ $1.28; gross cap C ≈ $1.788). Minimum all-in capital is **~$0.84** (seed 0.0002212 ETH returned in same tx + gas), well under $500 — the dossier's ~1 ETH liquidity sizing is unnecessary; a liquidity L=1e12 works.

**NO-GO** because profit is below the binding $5 threshold (even gross $1.79 < $5) and the exploit is one-shot: residual hook claims after one run are 6,889,625,330 wei (~$0.01), far below gas. To flip to GO, claims must grow ~3.08x to ≥3,711,541,566,418,623 wei at current ETH/gas, or ETH must exceed ~$5,821 with current claims and gas (or gas→0 with ETH >~$4,153).

## 1. Dossier re-derivation against live state

- **Protocol/chain:** BasedBid permissionless launchpad fee hook; Ethereum mainnet chain id 1. Target old `BasedBidHook` `0xe4544f99e39B0d120366814F9C84a6BeAb2350CC`; Uniswap v4 `PoolManager` `0x000000000004444c5dc75cB358380D2e3dE08A90`; WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`.
- **Code hash/size:** runtime bytecode at dossier pin 26679025, fresh pin 26682336, and latest recheck 26682467 is identical: 24,568 bytes, keccak `0x3fc025faafda8a240f1a6c62765bb8f694ba988ac3a80ed7574ec33e711de912` (`evidence/deployed_code.json`, `evidence/live_rpc_reads.json`). Etherscan-verified source archived in `research/.../waves/wave_10/work/basedbid/raw/hooksrc_ethereum_0xe4544f99e39b0d120366814f9c84a6beab2350cc/`.
- **Exact bug path in deployed code:**
  - `BasedBidHookLib.validateAndSetDistribution`: `uint16 total = liquidityFeeBps + buybackFeeBps + rewardFeeBps;` then `unchecked { total += customWalletBps[i]; }` and `if (total != BPS) revert`. `rewardFeeBps=65535` + `customWalletBps=[10001]` sums to 75,536 mod 65,536 = 10,000 = BPS, passing validation (`evidence/source_old_hook_validateAndSetDistribution.txt`).
  - `BasedBidHookLib.distributeFees`: with `nonLiqBps = 10000 - liquidityFeeBps = 10000`, `rewardAmt = amount * rewardFeeBps / nonLiqBps = 6.5535 * amount`; `_distributeRewardNP` with zero `rewardSwapPoolKey` calls `poolManager.take`/WETH wrap and sends WETH to `projectToken.dividendTracker()` (attacker contract), then calls `distributeRewardDividends(amount)` **before** the custom-wallet loop (`evidence/source_old_hook_distributeFees.txt`). The callback reenters `batchSetPoolFeeAndDistributionConfig` as pool owner (attacker's new pool) and resets config to `liquidityFeeBps=10000`, zero custom wallets; outer loop sees length 0 and skips the `amount - taken` underflow revert. Over-sized `rewardAmt` settles against the hook's **global** ERC-6909 native claim balance, draining other pools' fees.
- **Live state read (raw RPC):** `PoolManager.balanceOf(0xe454...,0)` = `1204111561594564` at blocks 26679025, 26682336 and latest 26682467 (`evidence/live_rpc_reads.json`, `evidence/pin_block.json`). WETH-claim id balance = 0. Hook code unchanged, chain live (latest block 26682467 at 00:51:59Z; chain id 1).
- **Reachability / guards:** old hook has no `notDuringDistribution` guard and no pause/upgrade path used; anyone can initialize a new pool with the old hook as `PoolManager.initialize` caller (becomes pool owner) and set configs; `batchSetPoolFeeAndDistributionConfig` only checks `_requirePoolOwner` for attacker's own pool. Fork execution at fresh pin 26682336 confirms the full path (`evidence/fork_original_poc.log`, `evidence/fork_optimized_and_controls.log`, `evidence/fork_final_contract.log`).
- **Independent negative controls (fork-proven):**
  1. Invalid split `reward=65535 + custom=10000` (wrap lands 9,999) → `run()` reverts with `InvalidFeeSplit()` selector `0x0601f697`.
  2. Valid split `reward=9999 + custom=1`, no reentrant reset → attacker net `-1,083,700,405,436` wei (only own admin cut loss), hook claims unchanged/increase; no over-settlement.
  3. Same overflow config but **no** reentrant callback reset → reverts with Panic 0x4e487b71 (underflow in last custom wallet `amount - taken`).
  4. Normal no-attack control: hook claims remain `C`; no positive delta.

**Difference table: dossier claim vs live observation**

| Item | Dossier said | Live/re-derived | Difference |
|---|---|---|---|
| Hook code hash | old hook verified source, vulnerable | keccak `0x3fc025...e912`, 24,568 bytes at 26679025/26682336/26682467 | unchanged; vulnerable |
| Hook global native claims | 1,204,111,561,594,564 wei at 26679025 | 1,204,111,561,594,564 wei at 26682336 and 26682467 | unchanged; no exploitation |
| PoC block | 26679025 | fresh fork 26682336 PASS, same state | 3,311 blocks later, still live |
| PoC profit | 1,190,545,679,508,163 wei (X=0.18C, L=1e18) | optimized X=0.18205C, L=1e12 → 1,204,104,671,969,233 wei | +13,559,089,619,070 wei (+1.14%) vs dossier; close to C cap |
| Capital sizing | ~1 ETH full-range liquidity + ~0.000217 ETH swap | L=1e12 (0.000001 ETH) works; seed = 221,208,509,788,290 wei ($0.329) returned in same tx; all-in ~$0.84 with gas | Dossier overstated liquidity requirement; still <$500 either way |
| Gas / net | 3,054,046 gas @0.274 gwei = ~$1.25 gas; net ~$0.52 at ETH ~$1,490 | Forge 4,113,894 gas @0.0839 gwei = $0.513; gross $1.788; net **$1.28** (at dossier 0.274 gwei net ~$0.60) | Gas cheaper now, but gross still < $5; NO-GO remains |
| Sibling balances | other old hooks dust; Ethereum 0xe454 meaningful | live recheck confirms target 1.204e15 wei; Base/BSC/Robinhood vulnerable hooks dust; Ethereum 0x72ec/0x558c and Arc hooks fixed-source | dossier correct on vulnerable siblings; fixed hooks hold larger claims but no overflow |
| Source↔bytecode | verified source | Etherscan-verified source archived; not locally recompiled (deps missing) → **UNVERIFIED** equivalence claim, but behavior directly fork-verified on deployed bytecode | exact blocker: full dependency tree not archived; deployed behavior proven |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ethereum mainnet:** target chain **is** Ethereum (the treasury chain). No bridge needed. If capital starts on another chain, bridge ETH via **Across** (`https://app.across.to`, ~1–10 min, fee ~0.05–0.2%, min ~dust) or **Stargate** (`https://stargate.finance`, USDC/ETH, ~minutes, fee ~0.05–0.1%) or the canonical rollup bridge (L2→L1: ~1–15 min for Arbitrum/Base/Optimism withdrawals typically ~7 days for optimistic proving; L1→L2 ~minutes). Fallback: CEX withdrawal of ETH to Ethereum mainnet (CEX fee/time varies; KYC required).
- **Gas-token acquisition:** gas token is ETH, native to target chain; no acquisition swap needed. Minimum Ethereum balance: seed `0.000221208509788290 ETH` (returned in same tx) + gas `~0.000345 ETH` at recheck base fee; keep ~`0.0006 ETH` buffer.
- **Ethereum mainnet → ETH treasury:** same chain; profit is native ETH returned to the owner EOA inside `run()`, no swap/bridge. Fallback: hold WETH (unwrapped automatically in contract) or send ETH to CEX/bridge.
- **Fees/time/minimum:** zero bridge/swap fees on primary route. If from another chain, total bridge cost is ~$0.01–0.20 and ~1–10 min (fast bridge) or days (canonical optimistic L2); negligible relative to the ~$1.28 net but still must be counted if user is cross-chain: a $0.20 bridge fee cuts net to ~$1.08; a slow bridge is irrelevant to maturity (no lock). If funding via CEX, withdrawal fee (~$0.50–2) can exceed the entire profit — a further reason this is only marginally extractable.
- **Net repatriated value after bridge/swap costs:** $1.28 when already on Ethereum; no bridge/swap cost. Minimum capital all-in ~$0.84 (seed + gas), fits $500.

## 3. Private mempool / front-running

- **EVM private route:** Ethereum mainnet. Exact builder/private RPC: **Flashbots Protect** `REDACTED/fast` or **MEV Blocker** `https://rpc.mevblocker.io`; alternatives: bloXroute, Merkle, Titan. Submission command: `PRIVATE_RPC_URL=REDACTED/fast CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$RPC_URL" ./submit.sh --send` (runs `forge script script/Exploit.s.sol:ExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vv`).
- **Bundle/order requirement:** script sends two txs (deploy `BasedBidExploit`, then `run()`). `run()` is `onlyOwner` and sends seed+profit to owner in same tx; a copycat cannot steal from the deployed contract, but after seeing the deployment can deploy/copy the exploit and drain the hook claims first. Best practice: **same-block Flashbots bundle** containing both signed txs (`eth_sendBundle` to `https://relay.flashbots.net`, requires your own Flashbots auth key/signature — never put keys in files). Preferred order: deploy → `run()` in same block; `run()` must be first use of hook claims.
- **Copycat/front-run analysis:** Any searcher can see the hook's public claim balance and the old hook's verified vulnerable source; a public-mempool deployment reveals the exploit bytecode and gives a searcher time to copy it or front-run `run()` in the next block. The attack is atomic only within `run()` (after deployment), not across both txs unless bundled. Because net is tiny (~$1.28), rational MEV extraction incentive is low, but the hook is one-shot and a copycat costs only gas to steal all claims. Use private submission; never public mempool.
- **Non-EVM:** N/A (Ethereum mainnet EVM).

## 4. Flashloan feasibility

- **Hypothesis / provider / asset / fee:** capital is dust (<$500), so flashloan is **unnecessary**. For completeness: Aave V3 Ethereum ETH reserve flashloan premium 0.05% (5 bps) on ~0.00022 ETH = ~0.00000011 ETH (~$0.00016) + gas for flashloan wrapper (~100k+ gas); Balancer V2 flashloan fee 0% but requires receiver contract and gas; Uniswap V3 WETH flash 0.01% (1 bp) on ~0.00022 ETH = ~2.2e-8 ETH. Any flashloan contract could call `BasedBidExploit.run()`? Owner restriction and deployment complicate; an attacker could adapt contract to take flashloan and execute, but not needed because capital is $0.33 seed.
- **Atomic / acquisition-only / LP-receipt / collateralized loop / non-atomic:**
  - Atomic flashloan of ETH: feasible in principle via Balancer V2/Aave V3 with exact repayment (fee ≥0 on dust), **not needed**; would add contract approval/receiver complexity and gas, reducing net; no economic gain.
  - Acquisition-only flashloan: N/A; project token is self-minted by exploit contract (no need to acquire).
  - LP/receipt token flashloan: N/A; pool liquidity is attacker-owned and self-funded, no receipt token needed; no external LP token borrowed.
  - Collateralized loop: N/A; no collateral/debt, one-shot claims drain.
  - Non-atomic substitute: not needed; `run()` is atomic and resettles/removes liquidity in same tx; the only non-atomic part is deploy tx → run tx (can be bundled same block).
- **Verdict:** **unnecessary (capital is dust)**; fork proof with own capital at pin 26682336 in `evidence/fork_final_contract.log` (seed 0.0002212 ETH returned; no loan). No lender proof required; exact math above.

## 5. Minimum capital and loopability

- **All-in minimum:**
  - Principal/seed: `swapInput + liquidity + buffer = 219,208,509,788,290 + 2e12 = 221,208,509,788,290 wei` = `0.000221208509788290 ETH` = **$0.3286** at $1,485.28. Liquidity L=1e12 (self-owned full range) and swap X=219,208,509,788,290 wei are recovered/returned; only hook fee `totalFee` is lost and offset by over-sized reward; residual ETH including seed + profit returned to owner in `run()`.
  - Gas: 4,113,894 gas (Forge dry-run estimate) + tx intrinsic ~? conservative estimate in economics; at recheck block base fee 83,904,188 wei (0.083904188 gwei) = `0.000345172935588072 ETH` = **$0.5127**. At pin base fee 57,150,810 wei = $0.3492.
  - Slippage/token acquisition/bridge/flashloan fee/lock: $0 (no DEX sale, self-minted token, same-chain ETH, no flashloan, no lock; seed returned same tx).
  - **Total all-in minimum = $0.84** (seed $0.33 + gas $0.51) — **fits $500** with no shortfall. Even with conservative Forge max-fee estimate 0.16–0.19 gwei, total <$1.2.
- **Loopability:** **not loopable / one-shot**. Binding constraint is the old hook's **global ERC-6909 native claim balance C = 1,204,111,561,594,564 wei** (hard cap; attacker-funded swap fees cannot amplify because reward=6.52*totalFee and solvency requires totalFee ≤ C/5.52). After one run at optimized X, hook claims left = `6,889,625,330 wei` = `0.000000006889625330 ETH` (~$0.0102), below the ~$0.51 gas cost for a second run; a second attempt on residual claims would net negative (~$0.01 gross vs >$0.3 gas). Stop condition: first successful run; revisit only if new external pool fees accrue enough that `C * 1485.28/1e18 - gas > 5` (see §10 thresholds). Number of loops = 0 (single execution; not repeatable); per-loop profit at current state = $1.28; cumulative maximum = $1.28 net; decay = depletion of C to ~0.57% residual, no geometric growth.

## 6. Maximum profit and siblings

- **Optimized size / arithmetic:** Hook takes `totalFee = floor(X*9950/10000)`; admin amount = `floor(totalFee*50/9950)`; `A = totalFee - adminAmount`; `reward = floor(A*65535/10000)`; profit (hook claims drained) = `reward - totalFee` (liquidity + swap round-trip returns everything except totalFee; fork confirms 1 wei rounding). Solvency requires `reward <= C + totalFee`. Exact integer binary search gives max safe `X = 219,209,764,051,757 wei` with `totalFee=218,113,715,231,498`, `admin=1,096,048,820,258`, `A=217,017,666,411,240`, `reward=1,422,225,276,826,061`, profit `1,204,111,561,594,563 wei` = C−1 wei (theoretical max; liquidity removal rounding costs ~1–2 wei). Script uses robust `X = floor(0.18205*C) = 219,208,509,788,290 wei` → fork-measured attack profit `1,204,104,671,969,233 wei` (C − 6,889,625,331 wei; 99.99943% of C). Gross USD at $1,485.28 = **$1.7884**; net after live gas = **$1.2758 → $1.28**; max net with theoretical optimum = **$1.28** (difference <$0.00002).
- **What caps total:** old hook global native claim balance C (~0.001204 ETH), ETH/USD price, and gas cost. No exit liquidity cap because profit is native ETH from WETH unwrap inside hook; no bridge.
- **Sibling table (all live reads in `evidence/siblings_live.json`; source status in `evidence/siblings_source_checks.txt`):**

| Target | Chain | Address | Live native claim balance / TVL | Est. extractable (net) | Status / evidence |
|---|---|---|---|---|---|
| Old BasedBidHook (target) | Ethereum | `0xe4544f99e39B0d120366814F9C84a6BeAb2350CC` | 1,204,111,561,594,564 wei (0.0012041 ETH, ~$1.79) | ~$1.28 net now (gross $1.79) | **Live vulnerable**, fork PASS at 26682336; one-shot; NO-GO <$5 |
| Old BasedBidHook | Ethereum | `0x72ec860218a711e54c7ca5a390c9a625947890cc` | 44,207,942,959,446 wei (0.0000442 ETH) | 0 | Fixed source: `BasedBidHookViewLib.validateAndSetDistribution` uses uint256 checked sum + per-field ≤ BPS; not vulnerable |
| Consolidated hook | Ethereum | `0x558c8768a17ddcabbdbdd75a99433609933fdacc` | 31,940,253,119,599,784 wei (0.03194 ETH) | 0 | Fixed source F-01 (uint256 checked + caps); not vulnerable; large claim balance not extractable |
| Old hook | Base | `0x4d667e420bd4a42969cb27251a3f9a24661fd0cc` | 58,484,712 wei native | ~$0 (dust 5.8e-11 ETH) | Vulnerable uint16 source, live; dust balance |
| Old hook | Base | `0xea6e57d5fa362c1fba4f52ee19138a4e79f310cc` | 10,008 wei native | ~$0 | Vulnerable uint16, live; dust |
| Old hook | BSC | `0x80daefefb1fc0942c7ac6cc65766a9bb085990cc` | 0 wei native | $0 | Vulnerable uint16, live; no claims |
| Old hook | BSC | `0x8e6b0a1b73f8ecf08bbb910c283cb3f4077d50cc` | 90,896,090,117 wei BNB (~$0.00004) | ~$0 | Vulnerable uint16, live; dust |
| Old hook | Robinhood Chain | `0x2485f30207230128276da25ca030c77ea3ddd0cc` | 3,183,863,930,145 wei native (~$0.0047) | ~$0 | Vulnerable uint16, live; dust |
| Older/current hooks | Arc | `0x2ff97f...`, `0x543651...`, `0x0be4c8...` | 31.463e18 / 7.778e18 / 1.087e18 native claim units | 0 | Fixed uint256 validation F-01 (source), not vulnerable |
| Other network hooks | Base/BSC/Robinhood | 0xcb9d..., 0x30f2..., 0x6b71..., 0x7358... etc. | various (e.g. Base 0xcb9d 338e12 native claims, Robinhood 0x037b 0.1929 native) | 0 | Fixed source generations (same F-01 fix); not vulnerable |
- **Duplicate/overlap check:** No other EX dossier targets BasedBid or this hook (only EX-37). EX-66/EX-41/EX-80/EX-35 are arbitrary-call/allowance findings on other protocols/chains; distinct. No cross-chain duplicate worth listing as actionable because vulnerable sibling claims are dust and current-generation large claims are fixed.

## 7. Timing, locks and maturity

- **Best execution window:** any block while claim balance C remains (permissionless, no gate). No oracle/epoch/keeper/liquidation/victim gate; the only trigger is attacker's own pool initialization/config/swap/distribute in one `run()`.
- **Next gate/event:** none required; no permissionless trigger to manufacture; hook claims accrue only from existing live pool fee activity (unknown, tiny; current balance unchanged over 3,311+ blocks since dossier pin).
- **Locks >24h:** none; maturity 0 days. Seed and profit returned in same `run()` tx; deployment tx must be followed by `run()` (bundle same block recommended).
- **Dated calendar (UTC):**
  - `2026-12-22T00:25:35Z` (T0, pin block 26682336): live re-derivation + fork tests completed; claims C fixed; price $1,485.28 quote at 00:49:58Z.
  - `T0 + 0–5 min`: `./run.sh` dry-run/preflight; verify hook code hash and claims; check gas/ETH price vs $5 threshold.
  - `T0 + ~5 min`: if proceeding despite NO-GO, submit deploy+`run()` bundle privately; expected inclusion next block (~12 s).
  - `T0 + ~1 block`: hook claims burned to ~6.89e9 wei; owner receives seed+0.001204 ETH; no maturity/exit step.
  - `T0 + 1 day / maturity`: none; one-shot complete/expired by claim depletion; revisit only if new fees raise C above threshold.
  - No bridge repatriation step on mainnet; if cross-chain treasury, return ETH via CEX/bridge same day (not required for verdict).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: reentrant callback/config mechanics revert or behave differently on live state | L | M | Fork-proven at fresh pin 26682336 on deployed bytecode; negative controls cover invalid split/no-reentry; preflight checks code hash | Low; 1-wei rounding only |
| Smart contract: old hook owner/admin changes fee/claims state; no pause/upgrade on old hook code but admin config could affect | L | L | Code hash checked; only swaps in attacker's own pool; claims are global ERC-6909; no admin function removes claims except distribution? | Low; claims held in PoolManager |
| Market: ETH/USD price falls; profit in ETH < $5 even more | H (already <$5) | M | Verdict already NO-GO; threshold check in report ($5 requires ETH>$5,821 at current C/gas) | High — decisive NO-GO factor |
| Market: liquidity/gas cost exceeds profit; gas price spike makes net negative | M | M | Live gas 0.0839 gwei yields $1.28 net; dossier gas 0.274 gwei yields ~$0.60; abort if gas too high; one-shot; no DEX liquidity needed | Medium; even best case <$5 |
| Execution: deploy succeeds but `run()` fails/reverts; nonce/order issues; RPC failure | L | L | Seed attached only to `run()` and returned on revert; only gas lost (~$0.51); owner-only retry if claims remain; preflight aborts on code/claims mismatch | Low (~$0.5 worst case) |
| MEV/front-running: copycat copies exploit or drains claims after seeing deploy; public mempool exposure | M | H (if public) | Private RPC Flashbots Protect/MEV Blocker; bundle deploy+run same block; owner-only run prevents theft from deployed contract but not copycat deployment; tiny profit limits incentive | Medium residual if sequential private txs; low if bundled |
| Bridge: no bridge used (Ethereum treasury same chain); cross-chain funding failure if user starts elsewhere | L (none on primary) | L | Same-chain; fallback CEX/Across/Stargate; verify chain id 1 | None on primary |
| Regulatory/legal: MEV/exploit activity jurisdiction, sanctions, exchange off-ramp | L | M | Self-custody, no KYC on-chain; user responsible for jurisdiction/legal advice; profit native ETH; no securities/token sale | Medium legal uncertainty; user decision |
| Counterparty: PoolManager/Uniswap v4 dependency, hook project token | L | M | PoolManager canonical immutable; attacker controls token; no external oracle; old hook immutable code | Low |
| Pricing/quote/accounting: source↔bytecode compile not locally recompiled | L | L | Deployed bytecode fork-tested directly; archived Etherscan source hashes in `evidence/deployed_code.json` | UNVERIFIED equivalence only; behavior proven |

- **Worst-case loss:** deposit/seed is returned on revert; worst case is gas for deploy and/or run: `4,113,894 gas * 83,904,188 wei ≈ 0.000345 ETH ≈ $0.51` at recheck; at Forge max-fee 0.194 gwei ~$1.19; if forced retry twice ~$1–2. No principal, bridge, or slippage loss; no funds locked. Worst-case loss < **$2**.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/BasedBidExploit.sol`, `broadcast/script/Exploit.s.sol`, `broadcast/unsigned_tx.json`; vendored `broadcast/lib/forge-std/` (not listed in verdict files).
- **Exact commands (env names only; no keys in files):**
  ```bash
  cd execution-campaign/reports/EX-37-basedbid-old-hook-uint16-overflow/broadcast
  export RPC_URL="<Ethereum mainnet RPC>"
  ./run.sh                                  # dry-run default, fork 26682336
  # Only if user independently decides to proceed after reading NO-GO:
  export CONFIRM_BROADCAST=YES PRIVATE_KEY="<your key>"
  export PRIVATE_RPC_URL="REDACTED/fast"
  ./submit.sh --send
  ```
- **Preflight checks:** chain id 1; hook runtime code hash matches `0x3fc025...e912`; `PoolManager.balanceOf(hook,0) > 1e12`; broadcast gate `CONFIRM_BROADCAST=YES`; broadcast RPC chain id 1.
- **Expected output:** preflight prints claims `1204111561594564`; dry-run prints `Script ran successfully`, `Estimated total gas used for script: 4113894`, `SIMULATION COMPLETE` (`evidence/dry_run.log`); broadcast prints deploy tx + `run()` tx hashes; hook claims after `run()` ~`6889625330` wei; owner ETH increases by attack profit ~`1204104671969233` wei minus gas.
- **Simulation/fork evidence:** `evidence/fork_original_poc.log` (dossier PoC at fresh pin PASS, gas 3,054,046, profit 1,190,545,679,508,163 wei); `evidence/fork_optimized_and_controls.log` (L optimization, X optimization, 4 negative controls); `evidence/fork_final_contract.log` (final package contract at pin: claims 1,204,111,561,594,564 → 6,889,625,330; attack profit 1,204,104,671,969,233 wei; gas deploy 2,097,124 + run 1,232,805 = 3,329,929 simulation gas; note test deploy address had prefunded 577,021,548,053,172 wei dust on mainnet fork, excluded from attack profit calculation).
- **Private-mempool submission command:** `PRIVATE_RPC_URL=REDACTED/fast CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$RPC_URL" ./submit.sh --send`; or Flashbots bundle `eth_sendBundle` with deploy+run signed txs same block (two txs, owner-only run).
- **Rollback/exit plan:** On revert of deploy+run, only gas lost; no approval/allowance/seed locked. If deploy lands and run reverts, retry owner-only `run{value: seed}()` while claims remain >1e12. If another actor drains claims, abort; owner recovers nothing because no funds were sent except gas. If run succeeds, seed+profit transferred atomically; contract retains only worthless project token dust. No second tx/exit needed.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive numbers at current state (block 26682336 / recheck 26682467, ETH $1,485.28, gas 0.0839 gwei): gross attack profit `1,204,104,671,969,233 wei` = `0.001204104671969233 ETH` = **$1.788**; max theoretical gross `C = 0.001204111561594564 ETH` = $1.788; gas `~$0.51`; **expected net now = $1.28** (max net $1.28); minimum capital **$0.84 ≤ $500** (so capital is not the blocker). Single decisive blocker: **profit < $5** (binding NO-GO rule) and **one-shot** with residual claims 6,889,625,330 wei (~$0.01) below gas. Loopable false, loops 0, maturity 0 days.

- **What flips a NO-GO:** (a) hook global native claim balance grows to ≥ `3,711,541,566,418,623 wei` (~3.08x current C) at current ETH price and gas (or ≥ `3,372,000,000,000,000 wei` ~2.80x if gas→0); or (b) ETH/USD rises above ~`$5,821` at current C and gas (above ~`$4,153` if gas→0); or (c) policy threshold is lowered/truly profitable loop found. Claims are not attacker-inflatable profitably because extra swap fees add only `totalFee` against 6.52× over-allocation requirement; new external fees from the existing pool would have to accrue ~3x, with no evidence of such activity since pin (balance unchanged).
- **Residual caveats for parent:** broadcast package is complete and dry-run tested, but must not be represented as GO; source↔bytecode compile equivalence is `UNVERIFIED` (behavior fork-verified directly on deployed bytecode); no mainnet broadcast/sign done; no keys in files; private bundle not executed; sibling fixed-source hooks hold larger balances (Ethereum 0x558c 0.03194 ETH, Arc hooks) but are not vulnerable to this bug; vulnerable siblings on Base/BSC/Robinhood are dust.

## 11. Evidence index

- `evidence/pin_block.json` — raw `eth_getBlockByNumber` for block 26682336 (hash `0x403f...e1`, timestamp 2026-12-22T00:25:35Z, baseFee 57,150,810 wei).
- `evidence/live_rpc_reads.json` — exact RPC reads/selectors/results at blocks 26679025, 26682336, latest 26682467 and chain id/gas price/Sushi raw reads.
- `evidence/latest_recheck.json` — block 26682467 header/hash/baseFee 83,904,188 wei and unchanged hook claim/code hash.
- `evidence/deployed_code.json` — runtime code keccak/size at three blocks, source archive SHA256 hashes, source↔bytecode UNVERIFIED note.
- `evidence/source_old_hook_validateAndSetDistribution.txt`, `evidence/source_old_hook_distributeFees.txt` — exact vulnerable code excerpts.
- `evidence/fork_original_poc.log` — dossier PoC re-run at fresh pin 26682336 (PASS, 1,190,545,679,508,163 wei).
- `evidence/fork_optimized_and_controls.log` — liquidity optimization (L=1e18..1e11), X optimization (0.18–0.18206C; 0.18206 reverts), 4 negative controls.
- `evidence/fork_final_contract.log` — final broadcast contract execution at pin (attack profit 1,204,104,671,969,233 wei; claims after 6,889,625,330; gas deploy/run).
- `evidence/dry_run.log` — guarded `./run.sh --dry-run` preflight + Forge simulation log (4,113,894 gas).
- `evidence/siblings_live.json`, `evidence/siblings_source_checks.txt` — live sibling hook balances/chains and fixed/vulnerable source statuses.
- `evidence/calculations.json` — all arithmetic, optimal X, gas/ETH sensitivity, min capital, thresholds, loop analysis.
- `evidence/price_quote.json` — CoinGecko ETH/USD quote ($1,485.28 at 2026-12-22T00:49:58Z).
- **UNVERIFIED blockers:** (1) Etherscan source↔deployed bytecode compile equivalence not locally recompiled (blocker: full dependency tree not archived in wave artifacts); mitigated by direct fork execution against deployed bytecode. (2) Exact rational MEV/copycat behaviour/private-bundle inclusion not tested on live mainnet (read-only rule); no broadcast performed. (3) Future hook claim accrual rate from the single existing pool unknown; balance unchanged through 26682467 so no observed fresh fees.
