# MidasDAO — clone staking reward mint via unguarded permissionless Distributor (EXTRACTABLE)

## Protocol / chain / target

- Protocol: **MidasDAO** (DefiLlama id 991, Reserve Currency, inactive/zero-TVL)
- Chain: **Avalanche C-Chain (chain id 43114)**
- Primary target contracts:
  - CROWN V2 token: `0x39912d83acb4a373321387300f4fbe88aa5d6f14` (`TimeERC20Token`, 9 decimals)
  - TimeTreasury V2: `0x6d9cfb705c7b7a5ca1c4565a47fa1b26fc1be3d0`
  - Clone MEMOries E2 (sCROWN clone): `0xeef736fefc77b9a49c6e6200fcf74bfc074a5080`
  - Clone staking E3: `0xe752ed6e6e7aab8df272804c6edc242056dfb5e1` (unverified; selectors match `TimeStaking`; `Time()=CROWN V2`, `Memories()=E2`, `warmupContract()=0xbed4cdd0…`, `distributor()=DC`, `manager()=0x3e3f2264…`)
  - Clone Distributor DC: `0xe4631790249be4db1ae8905b4144c85d80ba56e2` (`policy()=0x3e3f2264…`, `OHM()=CROWN V2`, `treasury()=T2`, `epochLength()=28800`, `nextEpochTime()` stale)
  - CROWN V2/MIM pair: `0x089a9bf16453b519fab02e40d143c0dcf9083778` (Trader Joe)
  - AutoLiquify: `0x6bf123c53ceb052e6f2b4dea1e44afd1b4b39668` (CREATEd by CROWN V2 constructor; 30% sell fee sink)
- Deployer / owner / manager of the target family: EOA `0x3e3f226455119d58574d7c4b9f0fdaa25209dd46` (nonce 4132; 60 derived contracts)
- Pinned state: Avalanche block **104,478,875** (current audit pin), exploit transaction block **104,382,153** (2026-12-29; already executed on mainnet)

## Bug

MidasDAO deployed two duplicate clone staking systems (`E1/S2B` and `E2/E3`) in addition to the main system. The E3 clone is a `TimeStaking`-selector contract with `Memories = E2` (`MEMOries`, a duplicate rebasing sCROWN token) whose `initialize()` has assigned essentially **100% of E2 supply to E3**:

- Before the exploit (block 104,382,152): `E2.totalSupply() = 5,000,000,000,000,000` raw (5,000,000 sCROWN, 9 dp), `E2.balanceOf(E3) = 5,000,000,000,000,000`, so `E2.circulatingSupply() = 0`; `E3` CROWN balance = **0**; `E3.epoch.distribute = 0`; `E3.epoch.endTime = 1641931200` (Jan 2022, long past); `E3.epoch.number = 0`; `E3.warmupPeriod = 0`.
- `DC` is registered as a **rewardManager** in `TimeTreasury T2` (`T2.rewardManagers = [0x309c…, 0xe4f5…, 0xfbe24…, 0xe463…]`). Its `info[0]` is `(rate, recipient) = (5000, E3)` at the exploit block (current rate 6000 after the built-in adjustment), with `nextEpochTime = 1641931200` (Jan 2022, far in the past). `DC.distribute()` is **permissionless** (`external returns (bool)`).
- `TimeTreasury.excessReserves()` = `totalReserves - (CROWN.totalSupply() - totalDebt)`. `T2` treats its **1,008,781,461.242823407 CROWN V1** (`0xed46443c…`, valued 1:1 at 9 decimals by `valueOf`) as reserves: at the audit pin `totalReserves = 1,008,767,813,418,067,123` raw (9 dp; 1,008,767,813.418067123 CROWN), `totalDebt = 0`, `excessReserves = 1,006,291,530,644,453,171` raw (1,006,291,530.644453171 CROWN). Therefore `T2.mintRewards(recipient, amount)` allows DC to mint up to ~1.006 billion CROWN V2 against this reserve entry.
- `DC.distribute()` advances `nextEpochTime` by only 28,800 s per call. Because the stored value is from January 2022 and the chain time is December 2026 (~156.6 million seconds ahead), `distribute()` can be called repeatedly (even in a loop) while `nextEpochTime <= block.timestamp`, each call minting `CROWN.totalSupply() * rate / 1,000,000` to `E3` and then applying `adjust()`.
- `E3.stake(amount, recipient)` calls `rebase()` first. On the first call, `E3` had 0 CROWN and `E2.circulatingSupply()=0`, so the first `rebase()` calls `E2.rebase(0,0)` (no-op) and `DC.distribute()` mints the first reward to E3 and sets `E3.epoch.distribute` to that reward. Then `stake` transfers the attacker's tiny CROWN to E3 and mints/transfers the same amount of E2 sCROWN to the attacker through the warmup contract (`warmupPeriod=0`). At that moment the attacker owns **100% of E2 circulating supply** (circulating was 0 before).
- Each subsequent `E3.rebase()` call calls `E2.rebase(epoch.distribute, epoch)` (distributing the prior reward pro-rata to the attacker's sCROWN) and `DC.distribute()` (minting another reward to E3), then queues `E3.contractBalance() - E2.circulatingSupply()` as the next `epoch.distribute`. After 4 additional `rebase()` calls the attacker's sCROWN grew from **138.943281503** to **55,948.293891304** sCROWN (index 1.0 → 402.670019637).
- The attacker then called `E3.unstake(55,948,293,891,304, false)`: E3 transferred the full **55,948.293891304 CROWN** to the attacker (no early-unstake burn observed; E3 `stake_enter[attacker]` was 0 at that point / the E3 variant did not apply the 7-day penalty; the source `TimeStaking` sets `stake_enter` on stake, but decompiled E3 `stake` shows no write to `stake_enter`, and `stake_enter[attacker]=1798556480` after the tx matches the `unstake` timestamp write).
- The attacker sold the 55,948.293891304 CROWN into the Trader Joe CROWN/MIM pair. CROWN V2 has a **30% sell fee** (`sellFeePercentage=300000`): 16,784.488167391 CROWN went to AutoLiquify, 39,163.805723913 CROWN reached the pair, paying **53.388634598126930288 MIM**. The MIM was swapped to **0.145734047362788136 WAVAX**; starting input was 0.005 WAVAX.

In total 70,578.432758592 CROWN V2 was minted to E3 by five `DC.distribute()` calls in the attack transaction (0.5%, then 0.6% x4 compounding); 55,948.293891304 CROWN was extracted by the attacker and 14,769.082148791 CROWN remains in E3 (queued in `epoch.distribute` for the next rebase; E2 `circulatingSupply` currently reads 1 wei due to rounding dust).

## Path (observed exploit transaction)

- Transaction: `0xd602574dfc8dec841fa68f97b341d38a1a0ed7f90abd265083422878bd865c8f`
- Block: **104,382,153** (timestamp `1798556480`, 2026-12-29)
- From: `0x7f2dd8073cacaeec59b42ec62141ba6cb5541db2`; contract created in the transaction: `0xda136a1c06ebf8579d43ae1cd8f00dd2c8492454` (attack constructor performed all calls in one transaction)
- Status: `0x1` (success), gas used `1,636,221`, effective gas price `0x4b4038a00` (20.2 gwei), gas cost **0.0330516642 AVAX**

Sequence from receipt logs (47 logs decoded in `work/midasdao/evidence/exploit_tx_0xd602574d.json`):

1. Wrap 0.005 AVAX → WAVAX; swap WAVAX→MIM on Trader Joe WAVAX/MIM pair → `1.820689593527592078` MIM.
2. Swap `1.820689593527592078` MIM → `138.943281503` CROWN via pair `0x089a…`.
3. Approve CROWN to `E3`; call `E3.stake(138943281503, attack)` and claim:
   - `E2` LogSupply/LogRebase epoch 0: totalSupply stays `5,000,000,000,000,000`, index `1,000,000,000`; `E3` reward #1 = `12,028.521704276` CROWN minted from `T2` (`RewardsMinted` log 13); E3 queues `epoch.distribute = 12,028.521704276`.
   - CROWN transfer attacker→E3 `138,943,281,503`; E2 sCROWN transfer E3→warmup→attacker `138,943,281,503`.
4. Four `E3.rebase()` calls:
   - epoch 1: distribute `12,028.521704276`; index → `87,571,452,567`; E3 reward #2 = `14,506.397175357` CROWN minted (totalSupply 437,857,262,839,883,540 raw; log 17–19).
   - epoch 2: distribute `14,506.397175357`; index → `191,976,624,364`; E3 reward #3 = `14,593.435558409` CROWN minted (log 21–23).
   - epoch 3: distribute `14,593.435558409`; index → `297,008,227,192`; E3 reward #4 = `14,680.996171760` CROWN minted (log 25–27).
   - epoch 4: distribute `14,680.996171760`; index → `402,670,019,637`; E3 reward #5 = `14,769.082148790` CROWN minted (log 29–31).
5. Attacker sCROWN balance = `55,948,293,891,304` (55,948.293891304 sCROWN). Call `E3.unstake(55,948,293,891,304, false)`:
   - E2 sCROWN attacker→E3 `55,948,293,891,304`;
   - E3 CROWN → attacker `55,948,293,891,304` (log 36).
6. Sell all CROWN into CROWN/MIM pair:
   - sell fee 30% = `16,784,488,167,391` raw to AutoLiquify `0x6bf1…` (log 37);
   - `39,163,805,723,913` raw CROWN to pair (log 38);
   - `53,388,634,598,126,930,288` raw MIM to attacker (log 39).
7. Swap MIM→WAVAX via WAVAX/MIM pair → `145,734,047,362,788,136` WAVAX; unwrap to AVAX (log 43/46).

## Before / after state

| State | Before (block 104,382,152) | After (block 104,382,153 / current pin 104,478,875) |
|---|---|---|
| CROWN V2 `totalSupply` | 2,405,704.340855360 (2,405,704,340,855,360 raw) | 2,476,282.773613952 (2,476,282,773,613,952 raw) — +70,578.432758592 minted |
| E2 sCROWN `totalSupply` | 5,000,000,000,000,000 raw | 2,013,350,098,187,258,871 raw (rebased, index 402,670,019,637 raw) |
| E2 `circulatingSupply` | 0 | 1 raw (dust) |
| E2 balance of E3 | 5,000,000,000,000,000 raw | 2,013,350,098,187,258,870 raw |
| E3 CROWN balance | 0 | 14,769,082,148,791 raw (14,769.082148791 CROWN left queued) |
| E3 `epoch.number` / `epoch.distribute` | 0 / 0 | 5 / 14,769,082,148,790 raw |
| E3 `epoch.endTime` | 1,641,931,200 | 1,642,075,200 |
| DC `nextEpochTime` | 1,641,931,200 | 1,642,075,200 (5 × 28,800 advanced) |
| T2 `excessReserves` | 1,006,291,530,644,453,171 raw = 1,006,291,530.644453171 CROWN (9dp) | unchanged; still ~1.006B CROWN of mintable excess against 1.008B CROWN V1 reserve accounting |
| CROWN/MIM pair reserves | 6.635415356927275205 MIM / 39,593.953772795 CROWN at current pin | pair CROWN side absorbed 39,163.805723913 CROWN; attacker extracted 53.3886 MIM then swapped to 0.145734 WAVAX |
| AutoLiquify CROWN | 352,337.335987496 CROWN (pre-tx; 369,121.824154887 post-tx = +16,784.488167391 sell fees) | 369,121.824154887 CROWN (14.9% supply) |

## Economics (net positive after gas)

From the actual exploit receipt:

- Input: `5,000,000,000,000,000` wei WAVAX = **0.005 AVAX**
- Output after CROWN sale + MIM→WAVAX swap: `145,734,047,362,788,136` wei WAVAX = **0.145734047362788136 AVAX**
- Gross gain: `0.140734047362788136 AVAX`
- Gas: `1,636,221 × 20,200,000,000` wei = `33,051,664,200,000,000` wei = **0.0330516642 AVAX**
- **Net gain after gas = 0.107682383162788136 AVAX**; at the WAVAX/USDC pin price (`29,786.597624969513736371 WAVAX` / `163,807.682097 USDC` → **$5.4994/AVAX**): gross **$0.774**, gas **$0.182**, **net ≈ $0.592**.

Capital lockup: none (single tx; staking and unstaking in the same transaction, no penalty observed). Flash loan: none needed. Slippage: the swap was executed directly, and the 30% token sell fee is already included in the reported MIM output. Even with a 2% safety margin the trade is positive after gas. The economic ceiling is the CROWN DEX liquidity: the CROWN/MIM pair held only 6.6354 MIM (~$0.10 at MIM ~ $0.015) at the pin, so this is a small-dollar exploit, but it is unprivileged, permissionless, and net-positive, and it also permanently mints unbacked CROWN (up to ~1.006 billion CROWN if repeated) diluting holders / creating massive insolvency.

Note: the exploit itself left **14,769.082148791 CROWN** in E3 and `E2.circulatingSupply()` of 1 wei after the attacker's stake/unstake rounding; the residual E3 CROWN remains queued for the next rebase and the clone system's `DB`/`E1/S2B` sibling (rate 5000, recipient `0xbc06…`) is still active with 25,774.27 CROWN in its staking contract. The observed attacker only stopped one rebase early; repeated calls can mint up to the treasury's `excessReserves` cap (~1.006B CROWN) to the attacker-controlled clone staking share.

## PoC path / reproduction

- Evidence JSON (transaction + full receipt/logs): `research/campaigns/remaining-defi-categories/waves/wave_67/work/midasdao/evidence/exploit_tx_0xd602574d.json`
- Decoded amounts: `research/campaigns/remaining-defi-categories/waves/wave_67/work/midasdao/evidence/exploit_decoded.json`
- The exploit is already **executed on mainnet** at block **104,382,153**; tx hash above is the canonical proof. A read-only reproduction can be done by replaying the same sequence on an Avalanche C-Chain fork at block 104,382,152:
  1. use Trader Joe router `0x60aE616a2155Ee3d9A68541Ba4544862310933d4` to swap 0.005 WAVAX → MIM → CROWN (`0x39912d…`);
  2. `CROWN.approve(E3, max)`; `E3.stake(crownAmount, attacker)`; `E3.claim(attacker)`;
  3. call `DC.distribute()` / `E3.rebase()` repeatedly (4×; each calls `DC.distribute()` for another reward);
  4. `E3.unstake(attackerScrownBalance, false)`;
  5. swap CROWN → MIM → WAVAX and unwrap.
- Master-chain state snapshot used for sums: `work/midasdao/recon/state_scan_latest.json` + `addresses/midasdao.json`; on-chain exploit evidence does not depend on any modified test state.

## Risks / limitations

- CROWN V2/MIM liquidity is only ~6.635 MIM (~$0.10) at the pin, plus ~0.002046 WAVAX (~$0.011) in the CROWN/WAVAX pair; the total-USD profit is capped by DEX depth (~$0.6 after gas in the observed tx). The value loss is primarily unbounded CROWN dilution (up to ~1.006B unbacked CROWN mintable against the 1.008B CROWN V1 treasury reserve accounting) rather than direct treasury asset drain.
- The TimeERC20Token sell fee is 30% and `swapEnabled=false`; AutoLiquify holds 369,121.824 CROWN plus 1 wei LP/MIM; its `refreshApprove(address)` is unauthenticated but only 1 wei MIM/LP allowances are currently exploitable, so it is non-extractable by itself (recorded as a secondary latent bug).
- The E1/S2B sibling clone (`0xbc06…`/`0xfbe24…`/`0x0a352…`) has 13,790.659 sCROWN circulating and 25,774.27 CROWN in staking; its DB distributor has rate 5000 and `nextEpochTime=1642017600` (also stale), so the same class of permissionless reward mint is live there too; an attacker must stake enough CROWN to out-share existing E1 holders, but it is another active unbacked mint vector.
- No admin/governance keys are assumed; all calls are from fresh unprivileged addresses.
