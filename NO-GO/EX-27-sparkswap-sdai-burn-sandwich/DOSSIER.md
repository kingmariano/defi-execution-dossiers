# Sparkswap — permissionless SDAI minter burn-and-dump lets any searcher sandwich a 404k SPARK forced sale (EXTRACTABLE, HIGH)

**Target:** Sparkswap (`sparkswap`, DefiLlama category Farm, farm-leverage track; wave 8 agent 7, queue/audit rank 364).
**Chain:** PulseChain mainnet (chain ID 369). **Pinned block:** `28363000` (fork timestamp 1797847945).
**Verdict:** `EXTRACTABLE` / `HIGH`. **Dossier path:** `extractables/sparkswap-sdai-burn-sandwich.md`.

## 1. Protocol and deployed addresses

Sparkswap is a PulseChain AMM/yield farm (“AMM & Bridge”); DefiLlama counts the 152 SparkSwapFactory pairs plus the SPARK/SDAI staking contracts. Full discovery (`addresses/sparkswap.json`, `waves/wave_8/work/sparkswap/evidence/`) enumerated:

| Role | Address | Evidence |
|---|---|---|
| Factory | `0x955219A87eB0C6754fd247266af970F7D16906CD` | Blockscout verified source; owner wrapper `0xE9e8...`; feeToSetter `0x7c84...`; fee=30, protocolShare=100; `allPairsLength()=152` |
| SPARK token | `0x6386704cD6f7A584EA9D23cccA66aF7EBA5a727e` | Verified ERC20PresetMinterPauser; 18 decimals; MINTER_ROLE=MasterChef, DEFAULT_ADMIN_ROLE/PAUSER_ROLE count 0; not paused |
| sDAI token | `0x30fcb23a906493371b1721c8feb8815804808d74` | Verified source; owner `0x7c84...`; minters `0x7c84/0xbb3941/0xdb131a/0x99af68`; burners `0x17d131/0xbb3941/0xdb131a/0x99af68` |
| **SDAI minter/burner (exploit target)** | **`0x99Af6805aE3facA9aEc1987b4ba75868291D0Dcf`** | CreatorB `0x7c84...` at block 25156493; runtime 4,289 B sha256 `52366ab65d5290e8344de992929b2d19dfc00bf986a75d8de6adac4f9ed97950`; constructor fixed sDAI, bSpark, router `0x76C088...`, router `0x98bf93...`, treasury `0x3CD924...`; **no owner/access control** |
| SPARK/WPLS pair | `0x33208439e1B28B1d6fCfbB6334e9950027Ee3B52` | Verified SparkSwapPair; reserves at pin 44,322,655.445592306579002479 SPARK / 365,029,453.095159824212528836 WPLS; fee=50 |
| sDAI/SPARK pair | `0x9095D464A29Abd1B840C1C5205FB602ae5b011FF` | Verified SparkSwapPair; reserves at pin 723.091429452209598196 sDAI / 404,151.769779602760178365 SPARK; fee=50 |
| SparkSwap router | `0x76C08825b4A675FD6a17A244660BabeB4ADA79d5` | Periphery-whitelisted router used by the exploit trigger; router caller gate requires EOA (`msg.sender == tx.origin`) or whitelisted contract |
| Treasury EOA | `0x3CD924A1b850ecdB093D77B682150E29bE75C21e` | Fixed recipient of all forced-sale proceeds; no code |
| MasterChef | `0x63c2a0083861F8C4960A0A29BD8BA223E1180664e` | 22 pools, owner `0x7c84...`, sparkPerBlock 10e18, feeAddress=Sparkler; source of 2.02M SPARK used only as test capital |
| Sparkler | `0x44Ee223D0a9Eec269b1757685F438bddB311F1AE` | 2,284 users, total_balance 20,273,053.641390065419474904 SPARK, rewardsPerSecond 1.7313897e18, LP rewardToken `0x3320...` |

Deployer lineage: creatorA `0x3D38F97628117864f50dCB15323C4E949F516B94` (6,277 tx; 154 contracts) and creatorB `0x7c84F47216233b20e1c3e24C2Fb5EB75Ba401703` (989 tx; 128 contracts) → **282 unique created contracts / 211 runtime-codehash clusters**, plus 152 factory CREATE2 pairs. Full list in `addresses/sparkswap.json` and `work/sparkswap/evidence/state/created_contracts_clustered.json`.

## 2. Bug

`0x99Af6805aE3facA9aEc1987b4ba75868291D0Dcf` is a SparkSwap SDAI minter and burner. Its state-changing functions have **no access control**: arbitrary caller `0xBEEF` successfully executed selectors `0x13ef2625`, `0x4615cbbd`, `0xe1423962`, and `0xdef1b4aa(address)` via `eth_call`/`cast call --trace` at pinned block 28363000. The code decompiles to four public “rebalance/arbitrage” routines that use its privileged token roles and a hard-coded treasury EOA:

- `0xe1423962()`:
  1. `sDAI.mint(address(this), 1000e18)` — mints 1,000 sDAI unbacked via minter role;
  2. `sDAI.burn(pair9095, 723091429452209598195)` — burns 723.091429452209598195 sDAI held by the sDAI/SPARK LP pair (leaving 1 wei) via burner role;
  3. `pair9095.sync()` — forces reserves to `(1 wei sDAI, 404,151.769779602760178365 SPARK)`;
  4. swaps 1,000 sDAI through router `0x76C088...` on pair 9095 and receives **404,151.769779602760177958 SPARK** (essentially the pair’s entire SPARK reserve);
  5. swaps that SPARK to WPLS on pair `0x3320...` with `amountOutMin = 0` and sends the **WPLS proceeds to fixed treasury EOA `0x3CD924...`**.
- `0x13ef2625()` does the analogous burn/sync/swap on the sDAI/DAI pair `0xf32B...` and sends USDC to `0x3CD924...`.
- `0x4615cbbd()` mints `1e33` bSpark, syncs the bSpark/WPLS pair `0x8B951...`, swaps all bSpark to 2,583,352.898309186462866820 WPLS and sends WPLS to `0x3CD924...`.
- `0xdef1b4aa(address arg0)` pulls SPARK from `arg0` via `transferFrom` (requires allowance) and swaps it to WPLS for `0x3CD924...`.

No caller receives the treasury proceeds directly. However, because the trigger is permissionless and the second swap has `amountOutMin = 0`, an unprivileged searcher can **sandwich the forced sale** in three same-EOA nonce-ordered transactions (or a private bundle): sell SPARK before the trigger, call the trigger, buy SPARK back afterwards. The trigger is destroyed/one-shot for that pair state, but extraction is live at the pinned block.

The same public trigger also creates a **griefing/LP-destruction path** even without sandwiching: anyone can call `0xe1423962()` and permanently reduce the sDAI/SPARK pair from 723.09 sDAI + 404,151.77 SPARK to 1 wei sDAI + 407 wei SPARK while LP supply is unchanged, collapsing LP value for all LPs (including MasterChef pid16) and sending ~3.28M WPLS to the treasury.

## 3. Exploit path (unprivileged attacker)

Let `A = 2,020,758.848898013800000000 SPARK` (≈3,616 DAI at the pinned sDAI/SPARK price `723.091429452209598196 / 404,151.769779602760178365 = 0.00178859 DAI/SPARK`). The attacker acquires/borrows `A` SPARK outside the SPARK/WPLS pool (for example from an existing holder/OTC/loan; no flash loan source is assumed in the PoC). The attack uses the deployed router `0x76C088...` from the EOA so `msg.sender == tx.origin` passes the router caller gate:

1. **Tx 1 — front-run sell (same EOA nonce n):** call router `swapExactTokensForTokensSupportingFeeOnTransferTokens(A, 0, [SPARK, WPLS], attacker, deadline)`. Attacker receives **15,840,618.920577677033080428 WPLS**.
2. **Tx 2 — trigger (same EOA nonce n+1):** call `0x99af6805...` with calldata `0xe1423962`. The trigger mints/burns/syncs and market-sells 404,151.769779602760177958 SPARK for WPLS with minOut=0; treasury receives **3,003,915.303049307677860299 WPLS** (instead of 3,282,065.150502914086864986 WPLS without front-running).
3. **Tx 3 — back-run buy (same EOA nonce n+2):** call router `swapExactTokensForTokensSupportingFeeOnTransferTokens(15,840,618.920577677033080428, 0, [WPLS, SPARK], attacker, deadline)`. Attacker receives **2,035,682.522402014002684977 SPARK**.

End state: attacker has the same `A` SPARK plus **+14,923.673504000202684977 SPARK profit**, with zero WPLS left. At the pinned pool price that profit is **26.700811956286514422 DAI**.

Because all three calls are from the same EOA and nonce-ordered, they execute in relative order if included in the same block; a searcher can also submit a private bundle. The public trigger is not tied to any privileged keeper, so the “victim” transaction is the attacker’s own call to the permissionless function—no mempool race against a third party is required.

## 4. Economics (exact at block 28363000)

| Item | Value |
|---|---:|
| Attacker SPARK capital | `2,020,758.848898013800000000` SPARK |
| Capital value at pinned sDAI/SPARK price | ≈ `3,616.03` DAI |
| WPLS from first sell | `15,840,618.920577677033080428` WPLS |
| SPARK bought back with all WPLS | `2,035,682.522402014002684977` SPARK |
| **Net SPARK profit** | **`14,923.673504000202684977` SPARK** |
| Net DAI at pinned price | **`26.700811956286514422` DAI** |
| ROI on SPARK capital | ≈ **0.738%** |
| Pool fees | 0.5% SparkSwap pair fee on attacker sell, victim sale, attacker buy (all included in the fork test) |
| Treasury WPLS receipt under sandwich | `3,003,915.303049307677860299` WPLS |
| Treasury WPLS receipt without sandwich (trace) | `3,282,065.150502914086864986` WPLS |
| Treasury value displaced | ≈ `278,149.847453606...` WPLS (~61.8 DAI at 4,500 WPLS/DAI) |
| Gas | PulseChain gas is negligible (<$0.01 at normal gas price); exact gas of the combined fork test: 747,372 for all three calls |
| Gate / risk | Requires holding/borrowing ≈2.02M SPARK (~3,616 DAI) and inclusion of 3 same-EOA txs; no flash fee if capital owned; positive after all pool fees and gas. The trigger can be sandwiched once per pool state; after execution pair 9095 is drained, so it is one-shot until reseeded. |

The attacker profit is paid by the price impact that the forced sale would otherwise impose on the treasury/LP trade: the attacker sells SPARK before the victim sale and buys it back cheaper after the victim sells 404k SPARK. The victim’s WPLS output falls by ~278k WPLS. The public trigger also burns 723.09 sDAI of LP reserves, destroying LP principal.

## 5. Before / after state and reproduction

| State (block 28363000 fork) | Before | After trigger `0xe1423962` (with sandwich) |
|---|---:|---:|
| sDAI/SPARK pair sDAI reserve | `723.091429452209598196` sDAI | `1` wei (pair then receives 1000 minted sDAI in swap; final pair sDAI balance `1000.000000000000000001` sDAI) |
| sDAI/SPARK pair SPARK reserve | `404,151.769779602760178365` SPARK | `407` wei SPARK |
| SPARK/WPLS pair SPARK reserve | `44,322,655.445592306579002479` SPARK | reduced by attacker + victim SPARK sales then restored partially by attacker buy-back |
| SPARK/WPLS pair WPLS reserve | `365,029,453.095159824212528836` WPLS | increased by attacker sell + victim sell, decreased by attacker buy-back |
| Attacker SPARK | `2,020,758.848898013800000000` | `2,035,682.522402014002684977` (+14,923.673504000202684977) |
| Attacker WPLS | `0` | `0` |
| Treasury WPLS gain | — | `3,003,915.303049307677860299` (vs no-sandwich `3,282,065.150502914086864986`) |

**Reproduction (read-only fork):**

- Work harness: `waves/wave_8/work/sparkswap/fuzz/test/ExploitPoC.t.sol`.
- Fixed exploit log: `waves/wave_8/work/sparkswap/evidence/forge_exploit_poc.log` (`forge test --match-contract ExploitPoC --match-test test_eoa_cross_tx_sandwich -vv` → PASS, exact numbers above).
- Fuzz log: `waves/wave_8/work/sparkswap/evidence/forge_exploit_fuzz.log` (`forge test --match-contract ExploitPoC --match-test testFuzz_eoa_sandwich_profit --fuzz-runs 1000 -vv` → PASS 1,000 runs, A bounded 100,000–4,000,000 SPARK, every run profitable and treasury WPLS gain > 0).
- RPC fork: `http://rpc.pulsechain.com`, block 28363000; foundry 1.10.1, solc 0.8.24, EVM cancun.
- Independent trace evidence: `waves/wave_8/work/sparkswap/evidence/decompile/sdai_minters/0x99af6805ae3faca9aec1987b4ba75868291d0dcf/c-decompiled.yul`; `cast call --trace` from arbitrary `0xBEEF` to `0x99af...` selector `0xe1423962` at block 28363000 shows `sDAI.mint(0x99af..., 1000e18)`, `sDAI.burn(0x9095..., 723091429452209598195)`, `pair.sync()`, `router.swapExactTokensForTokens(...)`, and WPLS transfer to `0x3CD924...`.

## 6. Risks, scope notes and suggested fix

- **Scope:** the exploit target `0x99af...` is a SparkSwap-controlled SDAI minter/burner (creatorB = SparkSwap deployer/factory feeToSetter/owner, block 25156493) using SparkSwap routers and SparkSwap pairs; it is part of the SDAI/SPARK farm/AMM ecosystem in the target’s lineage, even though it is not one of the DefiLlama adapter’s 8 hard-coded addresses.
- **Other public triggers:** `0x13ef2625` (sDAI/DAI pair burn/sync/swap to USDC) and `0x4615cbbd` (1e33 bSpark mint and bSpark/WPLS drain) share the same missing access control and minOut=0 pattern; they were traced but not chosen for the PoC because the sDAI/SPARK path has a clean liquid SPARK capital route.
- **False positive checks:** `0x99af...` has no `owner()`, no caller check, no role storage; the trigger is idempotent for state but succeeds at pin; the router permission check is satisfied by EOA calls (`msg.sender == tx.origin`); all fees and price impact are included in the Foundry fork; the attacker requires capital, not an admin/keeper role.
- **Fix:** restrict `0x99af...` public functions to an explicit keeper/owner, and never burn LP-held token balances or call `sync()` on live AMM reserves. If permissionless harvest is intended, enforce a nonzero `amountOutMin`/TWAP slippage bound, pause/deprecate the old `0x99af...` contract, and remove its SDAI/bSpark minter/burner roles. Re-seed/recover the sDAI/SPARK pair and review sibling SDAI minters (`0xbb3941` paused, `0x17d131` paused, `0xdb131a` external owner) for the same pattern.
