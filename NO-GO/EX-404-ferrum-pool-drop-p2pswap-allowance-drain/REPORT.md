# EX-404 — Ferrum (legacy PoolDrop / P2pSwap allowance drain) — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:42:11Z / block `26740804` (`0x3392861e3f0511b84b0fb78d42458e076bcd9326cd950c700e933db0a01964b9`)
**Dossier:** `extractables/conditional/EX-404-ferrum-pool-drop-p2pswap-allowance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Legacy Ferrum PoolDrop and P2pSwap contracts expose permissionless `transferManyFrom` / arbitrary `_aliceAddress`+`_bob` swap paths that let any caller pull standing ERC-20 approvals from victims to an attacker contract. At fresh pin **26740804** the vulnerable bytecode and all 23 live allowances are byte-for-byte identical to the dossier pin: the drainable live balances are only **6,000 raw USDT (0.006), 6,375 raw USDC (0.006375), 100 FRM, 188.666600666666666666 2KEY, 666,666,666,666 raw 2KEY and 600,046,064,540 raw PHNX**. The fresh fork drain succeeds and reproduces the exact victim deltas, but total gross exit value is **$0.06442** (`0.0000337620 ETH = $0.05205` after Uniswap V2 sales plus `$0.012375` stablecoins).

Full-cycle gas is **1,510,686** (deploy + drain 1,002,730; sell 465,956; two 21k intrinsic tx bases). At the pinned base fee of 0.06806 gwei / modelled 0.07 gwei, gas costs **$0.1630**, so **net now is −$0.0986**. Even with zero gas the absolute maximum is **$0.0644**, 77.6× below the $5 floor and far below the $500 budget. The only ways to turn positive are a gas price below **0.02766 gwei** (which still yields at most ~$0.04 at 0.01 gwei) or new approvals/balances to these spenders. There is no live repeatable stream and no role/victim action can be manufactured. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet chain id 1. Dossier pin 26,736,138 → fresh pin **26,740,804** (+4,666 blocks; timestamps 2026-12-29T13:01:35Z → 2026-12-30T04:42:11Z, 56,436 s). Fresh block hash `0x3392861e...01964b9`, base fee **68,061,868 wei** (0.06806 gwei).
- **Deployed code unchanged at both pins** (`evidence/reconciliation.json`):
  - PoolDrop old `0x953816f333952F2132f132df8EDd9B703582B30F`: 584 B, sha256 `0x38ff3c8e...2e717e`; `transferManyFrom(address,address,address[],uint256)` is public with no caller/operator check and loops `Token.transferFrom(_from,_tos[i],_value)`.
  - PoolDrop new `0x9AaB2992923F5a744Dd770ee63D3D08c23bD7941`: 1,088 B, sha256 `0x97e35701...f308162`; same public function using SafeERC20 (accepts USDT empty-return).
  - P2pSwap `0xe65D22fA1b79f98e2336CF37B60C045E0d9bFDbB`: 1,941 B, sha256 `0xa6ca73b7...5c07624a`; `registerSwap` accepts arbitrary `_aliceAddress` and attacker-controlled `_token2`, `executeSwap` pulls `_token1` from alice to `_bob` and calls FakeToken's `transferFrom` returning `true` without moving value.
  - Other variants `0xaC9726...`, `0xd579d4...`, `0x390C8B...`, `0x3aC588...` (1,682/1,510/1,508/1,508 B) only expose USDT allowances (1.5 + 0.01 + 0.01 + 0.01 USDT) whose `transferFrom` returns no bool; old variants decode bool/revert. Safe controls `0x6aCC52...` (2,078 B) and `0xDa3C8a...` (1,941 B) cannot pull a victim.
- **Live approval state (`evidence/fresh_state_raw.json`):** all **23** allowance/owner pairs re-read at 26740804 match the dossier exactly; **10** have nonzero owner balance. The six drainable balances are identical: `0x9aab` PoolDrop pulls **USDT 6,000** and **USDC 6,375** from victim `0x304a1A97...`; old PoolDrop pulls **2KEY 666,666,666,666** from `0x1354D7Ae...` and **PHNX 600,046,064,540** from `0xfC9440AC...`; P2pSwap `0xe65d` pulls **FRM 100,000,000** from `0xBbd32C3e...` and **2KEY 188,666,600,000,000,000,000** from `0x47DE4206...`. Spender token dust balances are zero.
- **Fresh fork proof (`evidence/fork_fresh_log.txt`, `evidence/FerrumFresh.t.sol`):** at fork block 26740804, `FerrumDrainer` construction + 6 drains produced attacker raw deltas `USDT 6000`, `USDC 6375`, `FRM 100000000`, `2KEY 188666600666666666666`, `PHNX 600046064540`; victim `0x304a` USDT/USDC went 6000/6375 → 0. `sellAll()` sold FRM/2KEY/PHNX via Uniswap V2 router and realised **33,762,048,551,651 wei** (`0.0000337620 ETH`): FRM quote 5,854,666,383,984 wei, 2KEY 27,907,382,140,379 wei, PHNX 27,288 wei. Negative controls passed: safe PoolDrop cannot pull victim; old PoolDrop over-balance reverts; old PoolDrop USDT path reverts; P2pSwap `0xac9726` USDT path reverts and victim `0x921f` USDT stays 2,990,000. `0x3ac588` live USDT allowance is 10,000 raw (`evidence/extra_spender_3ac588.json`) and non-executable for the same USDT empty-return reason.
- **Dossier-vs-live difference table:**

| Item | Dossier at 26,736,138 | Live at 26,740,804 | Difference |
|---|---|---|---|
| Contract bytecode / sizes | 584/1088/1941 B | identical sha256 at both pins | unchanged |
| 23 allowances / 10 funded | all match | all 23 live, 10 funded, exact raw amounts | unchanged |
| FRM/WETH, 2KEY/WETH, PHNX/WETH reserves | 0.0174101541 WETH / 296,380.449805 FRM; 0.1307035924 / 880,776.805; 0.3238586589 / 7,100,083.231 | identical | unchanged |
| ETH/USD (Uniswap V2 WETH/USDT) | $1,549.7434 | **$1,541.6622** | −0.52% |
| Gas price | 106,535,019 wei (0.1065 gwei) | pinned base fee **68,061,868** wei (0.06806 gwei) | −36% |
| Gas used | 879,822 test + 21,000 = 900,822; no sale gas | **1,510,686** (deploy+drain 1,002,730 + sell 465,956 + 42,000 intrinsic) | +609,864 gas; dossier omitted FakeToken deploy and sell tx |
| Gross USD | $0.0646975 | **$0.0644247** ($0.0520497 ETH + $0.012375 stables) | −$0.00027 |
| Gas cost / net | $0.1487 → net −$0.084; break-even 0.0463 gwei | **$0.1630** at 0.07 gwei → net **−$0.0986**; break-even **0.02766 gwei** | more negative than dossier |
| Non-Ethereum family | 55 Polygon + 11 Arbitrum non-spender contracts | `addresses/ferrum.json` classifies all vulnerable allowance-spender contracts as Ethereum-only | no additional spender target |

Dossier errors found: (1) it understated gas by omitting FakeToken deployment and token-sale transaction; (2) its break-even gas price 0.0463 gwei assumed 900,822 gas and $1,549.74 ETH; full-cycle break-even at fresh gas/ETH is **0.02766 gwei**; (3) gross at fresh ETH is $0.064425 not $0.0646975. The core exploit state, addresses, drained amounts and pool reserves are exactly reproduced.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** target is **Ethereum mainnet**, the treasury chain itself. No bridge, no wrapped-asset route, no gas-token acquisition. User needs only native ETH in the attacker EOA for gas (minimum **0.0001057 ETH = $0.163** at 0.07 gwei); no principal is required.
- **Target chain → ETH:** proceeds are already on Ethereum. The attacker contract holds `USDT 0.006`, `USDC 0.006375` (direct ERC-20 cash) and sells FRM/2KEY/PHNX to native ETH through Uniswap V2 router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` paths `[FRM,WETH]`, `[2KEY,WETH]`, `[PHNX,WETH]` using pairs `0x92330d88...`, `0x63e7aa05...`, `0xdfe317f9...`. Fork-realised total **33,762,048,551,651 wei ETH** (~$0.05205) plus stables. USDT/USDC could also be swapped to WETH/ETH on deep V2/V3 pools but are only $0.0124; no bridge/CEX needed (and none economical).
- **Net repatriated:** $0.064425 gross before gas; after $0.1630 gas at 0.07 gwei = **−$0.0986**. There is no lock or withdrawal delay. Fallbacks: hold USDT/USDC directly, or swap FRM/2KEY/PHNX on V2 (only observable on-chain exit; if pools disappeared, FRM/2KEY/PHNX value would be $0, making gross $0.0124 — still far below $5).

## 3. Private mempool / front-running

- **Ethereum private route:** Flashbots Protect RPC `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io`). The package's `submit.sh` requires `PRIVATE_RPC_URL` and `CONFIRM_BROADCAST=YES` and never puts keys or key-bearing URLs in files. Exact command: `CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=drain ./submit.sh` (not recommended; NO-GO). For a private bundle, Flashbots Protect transaction via `cast`/wallet to `REDACTED` is sufficient; no bundle needed because the drain is a single constructor deployment transaction (atomic), followed by the sale transaction.
- **Copycat/front-run analysis:** standing allowances and victim balances are public, so any searcher could construct the same drain. But the value is $0.064 total and gas costs $0.16; front-running it is economically negative for a copycat too. The drain is atomic: if a copycat lands first, the victim balances become zero and our transaction either reverts on over-balance (constructor) or drains zero; worst-case loss is gas only (~$0.16). No victim signature or private data is involved.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** the exploit requires **zero principal** — it pulls existing victim tokens via permissionless `transferFrom`. The only asset needed is ETH for gas, which cannot be paid from a flashloan unless repaid from proceeds; total proceeds ($0.0644) are less than gas cost ($0.163), so any gas flashloan plus fee would be unrepayable and merely worsen the negative net. No token flashloan is needed or useful; exact lender fee drag would be ≥0.05–0.3% of a borrow and cannot increase a $0.064 gross. Determination: **not required / not beneficial**.
2. **Acquisition-only flashloan:** no token/position acquisition is needed; tokens are pulled directly from victims. Not applicable; any borrowed acquisition capital adds fee and must be repaid from $0.064 gross.
3. **LP/receipt/PT token flashloan:** no LP/receipt/PT token is involved; exit pools are only sales venues, not collateral. Not applicable (no receipt token exists in this path).
4. **Flashloan + collateralized loop:** no leverage or loop exists; the drain consumes standing allowances once. Adding a loop adds gas and flash fees against $0.064 gross. Not viable.
5. **Cross-chain / non-atomic substitute:** same-chain atomic transaction on Ethereum; no cross-chain route needed. Future new approvals are speculative and not a deterministic non-atomic funding path.
6. **Final determination:** **unnecessary / not applicable** (`flashloan_feasible=false`, provider empty, fee $0). Exploit is gas-only with a zero-principal path; exact own-capital minimum $0.163 gas, and net is negative at pinned gas.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal $0 (victim tokens are pulled); gas = **1,510,686 gas × 70,000,000 wei = 0.000105748 ETH = $0.1630** (at pinned base fee 68,061,868 wei: $0.1585). Fits the $500 budget with huge headroom. There are no bridge, token-acquisition, slippage or flashloan fees.
- **Loopability:** **false**. The exploit is a one-shot consumption of six standing allowances; after the drain the balances are zero. There is no reward/epoch/emission stream in PoolDrop/P2pSwap. New approvals or new user balances could create future one-shots, but that is not a live permissionless repeatable stream and cannot be manufactured by an unprivileged actor. `loops=0`.
- **Economics / break-even:** gross $0.064425; gas at pinned base fee $0.1585 → net **−$0.0941**; at modelled 0.07 gwei gas $0.1630 → net **−$0.0986**. Break-even gas price with 1,510,686 gas = **0.02766 gwei**. At 0.01 gwei gas cost $0.02329 → net **+$0.0411** (still 120× below $5). At 1 gwei gas $2.328 → net −$2.264. Absolute maximum with zero gas is **$0.06442**.

## 6. Maximum profit and siblings

- **Optimized size:** there is no size choice; the entire drainable live state is fixed at 0.006 USDT + 0.006375 USDC + 100 FRM + 188.666600666666666666 2KEY + tiny PHNX/2KEY. Total live-liquidity-capped max = **$0.06442 gross**, **−$0.0986 net now**. Even if gas were free, max is $0.0644 → NO-GO by the $5 rule.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| PoolDrop old `0x953816` | Ethereum | `0x953816f333952F2132f132df8EDd9B703582B30F` | 2KEY 666,666,666,666 raw + PHNX 600,046,064,540 raw | ~$0 (2KEY 6.67e-7 ≈ $1.5e-10; PHNX 6e-7 ≈ $4e-11) | live, drainable, exact fork proof; `fresh_state_raw.json` |
| PoolDrop new `0x9aab29` | Ethereum | `0x9AaB2992923F5a744Dd770ee63D3D08c23bD7941` | 0.006 USDT + 0.006375 USDC | $0.012375 | live, drainable; fork proof |
| P2pSwap `0xe65d` | Ethereum | `0xe65D22fA1b79f98e2336CF37B60C045E0d9bFDbB` | 100 FRM + 188.6666 2KEY | $0.05205 (via V2 exit) | live, drainable; fork proof |
| P2pSwap `0xac9726`, `0xd579`, `0x390c`, `0x3ac588` | Ethereum | listed in `fresh_state_raw.json` / `extra_spender_3ac588.json` | USDT allowances 1.5/0.01/0.01/0.01, all non-executable USDT empty-return | $0 | negative control reverts; victim unchanged |
| Safe PoolDrop `0x6aCC52`, Safe P2pSwap `0xDa3C8a` | Ethereum | — | 0 reachable victim | $0 | patched controls, fork proof |
| Polygon / Arbitrum Ferrum family (55 + 11 contracts) | Polygon, Arbitrum | `addresses/ferrum.json` | staking/token/factory; no vulnerable allowance-spender role on these chains | $0 (Ethereum-only spenders) | not re-scanned for approvals: UNVERIFIED, non-blocking |

- **Duplicate/overlap:** grep across 416 `pocs/INDEX.csv` dossiers, `extractables/`, and prior EX-01…EX-223 reports finds only EX-404 for Ferrum/PoolDrop/P2pSwap; no duplicate target. Sibling addresses in `addresses/ferrum.json` (137 deployments) were checked by role; all 7 vulnerable spenders are Ethereum-only. Historical family (Festaking/FestakingFarm/FestakedWithReward) has no unprivileged withdrawal/sweep path and no value in this path. What caps total: live victim balances ($0.064) and gas floor; cannot grow without new approvals.

## 7. Timing, locks and maturity

- **Gate:** permissionless and atomic; no oracle/epoch/keeper/victim action. The only economic gate is **gas price ≤ ~0.0277 gwei** for a positive net, or new approvals/balances to the exposed spenders; neither can be manufactured permissionlessly. No locks, no maturity; `maturity_days=0`.
- **Dated calendar:** T0 2026-12-30T04:42:11Z (fresh pin) — read state, fork-proven; T_exec any block — deploy `FerrumDrainer` (constructor drains) then `sellAll()`; T_exit same/next block — sell tokens to ETH; T_repatriation same chain, no bridge. Waiting is uneconomic because gas exceeds gross at current base fee and max value is fixed dust. If a new approval of ≥$5 value appears, re-evaluate; that is not a live stream.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy PoolDrop/P2pSwap code unchanged but no auth; USDT return semantics; possible unknown token behavior | L | M | Recheck codehash/size at pin; fork test exact; exclude USDT non-executable paths; abort on codehash mismatch | Verified unchanged; safety controls tested |
| Market: FRM/2KEY/PHNX exit pools thin; price/quote changes; stablecoin depeg | M | L | Live reserves/quotes read at pin; tiny size; hold USDT/USDC directly; if pools vanish asset value $0 | Gross is $0.064; negligible |
| Execution: gas price spike, transaction revert, nonce/key handling | H | L | Preview/dry-run; use private RPC; abort if gas > break-even or state changed; keys only from env | Gas cost could exceed gross; already negative at pin |
| MEV/front-running: copycat drains same victim allowances first; private mempool censorship | M | L | Atomic single tx; Flashbots Protect / MEV Blocker; worst case lose gas only | Copycat loss small; no profit to protect |
| Bridge: not applicable (Ethereum treasury same chain) | L | L | No bridge; native ETH proceeds; fallback hold stables | None |
| Regulatory/legal: sanctioned token? legacy tokens; tax reporting | L | L | Self-custody, small per-token amounts, comply with local law | Negligible |
| Counterparty/admin: no admin/owner needed; victim balances could be moved by victim before tx | M | L | Preflight reads live balances/allowances; abort if changed | Victim can withdraw; no loss beyond gas |
| Token behavior: USDT empty-return, decimals (USDT/USDC/FRM 6, 2KEY/PHNX 18), potential blacklist | L | L | Fork-tested exact raw amounts; exclude non-standard USDT paths; no reliance on transfers beyond standard ERC20 | Verified |

**Worst-case loss:** executing the package loses **$0.0986** at 0.07 gwei gas (or $0.0941 at pinned base fee) because gross $0.0644 < gas $0.163; if a transaction reverts, loss is gas only (~$0.16); no principal is at risk because none is required. If a copycat drains first, loss is gas only. There is no locked/collateral exposure. Never execute on a public mempool; current economics are decisively below $5.

## 9. Execution package

- **Files:** `broadcast/FerrumDrain.s.sol` (self-contained Foundry script: `STAGE=preview` read-only preflight; `STAGE=drain` deploys `FerrumDrainer`, drains six allowances via PoolDrop/P2pSwap, sells FRM/2KEY/PHNX to ETH, sweeps ETH to sender; reads `PRIVATE_KEY` from env only; `vm.startBroadcast` only in drain stage), `broadcast/run.sh` (dry-run default; `--broadcast` refused unless `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL` set), `broadcast/submit.sh` (guarded broadcast wrapper), `broadcast/foundry.toml`, `broadcast/unsigned_txs.json` (unsigned deployment/sell/sweep templates; no signatures), `broadcast/README.md`.
- **Commands (from `broadcast/`):**
  ```bash
  export RPC_URL=<mainnet RPC URL>            # env var name only; never store the value in files
  ./run.sh --dry-run                          # default STAGE=preview; sends nothing
  # NOT RECOMMENDED (NO-GO economics); only if state changes materially:
  CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=drain ./submit.sh
  ```
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`, `STAGE` (`preview|drain`).
- **Preflight / abort conditions:** chain id must be 1; block/pin codehash must match; victim balances and allowances must match `fresh_state_raw.json`; if any victim balance is zero or allowance insufficient, abort; never print key; reject `--broadcast` without `CONFIRM_BROADCAST=YES`; preview must show expected raw balances before drain.
- **Expected preview output (evidence `broadcast_dryrun.log`):** chainid 1, block 26740804, victim304a_USDT_raw 6000, victim304a_USDC_raw 6375, victimBBD3_FRM_raw 423133551, victim47DE_2KEY_raw 188666666666666666666, victim1354_2KEY_raw 666666666666, victimFC94_PHNX_raw 600046064540, quote_FRM_WETH_wei 5854666383984, quote_2KEY_WETH_wei 27907382140379, quote_PHNX_WETH_wei 27288.
- **Simulation evidence:** `evidence/fork_fresh_log.txt` (fork at 26740804: drain deltas, negative controls, gas 1,002,730 deploy+drain and 465,956 sell), `evidence/FerrumFresh.t.sol`.
- **Private-mempool submission:** use `PRIVATE_RPC_URL=REDACTED` (Flashbots Protect) or `https://rpc.mevblocker.io`; `submit.sh` will only call `run.sh --broadcast` with that URL. Do not use a public mempool for a transaction that can be copied.
- **Rollback/exit plan if drain tx lands and sale fails:** attacker contract already holds USDT/USDC/FRM/2KEY/PHNX; USDT/USDC are cash; retry `sellAll()` and `sweep(attacker)` with a new transaction (read `d.totalSoldEth()`); if deploy fails/reverts, no victim state changes (atomic revert), only gas lost. Contract owner is deployer; `sweep` sends ETH to owner.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers: (1) total drainable gross is **$0.064425** at fresh state, 77.6× below the $5 floor even with zero gas; (2) at pinned base fee 0.06806 gwei full-cycle gas costs **$0.1585** (equivalently $0.1630 at 0.07 gwei), making net now **−$0.0986**, and break-even requires gas price **≤0.02766 gwei** (at 0.01 gwei net is only +$0.0411); (3) the live state is a one-shot standing-allowance dust drain, not a live repeatable stream — no permissionless way to create ≥$5 of new approvals/balances exists, and all 23 allowances/10 funded balances are unchanged at the fresh pin. What would flip the verdict: a new approval or balance of at least **≥$5 worth** to one of `0x953816`, `0x9aab2992`, `0xac9726`, `0xd579`, `0x390c`, `0xe65d`, `0x3ac588`, or gas prices ≤0.02766 gwei combined with much larger live balances (gas floor alone still cannot lift $0.064 past $5). Residual caveats for parent: Polygon/Arbitrum approvals were not re-scanned (non-blocking, no vulnerable spender role there); gas price at execution could be lower than pin but the gross cap cannot reach $5.

## 11. Evidence index

- `evidence/fresh_state_raw.json` — raw RPC reads at pin 26740804 (block header/hash/timestamp/base fee, chain id, gas price/priority, token metadata, 9 contract codes+sizes+sha256, all 23 allowance/balance pairs, pool reserves, getAmountsOut quotes, USDT/USD prices via V2 WETH/USDT).
- `evidence/fork_fresh_log.txt` + `evidence/FerrumFresh.t.sol` — fork test at 26740804: `test_live_drain_and_gas` exact raw drains, victim deltas, gas 1,002,730 + 465,956, sale proceeds 33,762,048,551,651 wei; `test_negative_controls` USDT/safe/over-balance reverts.
- `evidence/calculations.json` — all-in arithmetic: gross $0.0644247, gas 1,510,686 at 70,000,000 wei = 0.000105748 ETH = $0.1630, net −$0.0986, base-fee net −$0.0941, break-even 0.02766 gwei, zero-gas cap $0.06442.
- `evidence/reconciliation.json` — pin comparison, code_unchanged true, 23 allowances match, dossier vs live difference table and dossier errors.
- `evidence/extra_spender_3ac588.json` — 0x3ac588 10,000 raw USDT allowance / non-executable.
- `evidence/broadcast_dryrun.log` — `forge script` preview at fork pin 26740804, no transaction sent.
- `evidence/prices.json` — ETH price and gas parameters at pin.
- `evidence/unverified.md` — Polygon/Arbitrum approval scan unverified (non-blocking), 0x3ac588 source unverified but 0.01 USDT non-executable, gas/ETH volatility sensitivity.
- `broadcast/FerrumDrain.s.sol`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/unsigned_txs.json`, `broadcast/README.md`.
