# Reti Pooling — empty-pool residual reward capture (unprivileged EXTRACTABLE)

- **Protocol:** Reti Open Pooling (`reti-pooling`, Staking Pool, Algorand)
- **Slug / queue:** `reti-pooling` · audit_rank/queue_rank 63 · wave 2 agent 7
- **Verdict:** **EXTRACTABLE** (confidence HIGH; economic severity low, ~$4–$9 per accessible top pool)
- **Chain:** Algorand mainnet (program version 11); pinned snapshot round **68074484** (block timestamp 1797811667)
- **Dossier path:** `extractables/reti-pooling-residual-reward.md` (no EX number assigned)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_2/work/reti-pooling/evidence/reti_local_poc.py` + log `poc_out.txt`

## Deployments / addresses

All Reti value is in one immutable `ValidatorRegistry` and its 289 `StakingPool` instances:
- Active registry app **2714516089** (`5Y2WY2NT3XWORLDCN7XXS4IOKXWZHZ2EUWU7DUA65DYCRMLR5NK4KADA6Y`), approval 6331 bytes sha256 `e8f578bc97e9ba5a4bfdce0a2f446dc438c5a134defb49b94db81cd50773333c`
- Abandoned duplicate registry app **2714515461** (`Q3K2DKH5K7XDDNCOV5S6HD2SS22RGU4RFVEGKFTFEXYSES7SBD2NVW6WXQ`), identical code, `init=false`, 0 boxes, 0 value
- 289 `StakingPool` instances created by 2714516089 (1 code hash `a1a45e1c67c03ee4bcf3c6fe614b4020d70e40516002fb7378d71e4271000f37`, 4577 bytes; all listed in `addresses/reti-pooling.json`)

Primary exploitable pool targets at round 68074484 (active, `sunsettingOn=0`, `entryGatingType=0`, `numStakers=0`, `staked=0`):

| Validator | Pool app | Pool address | Surplus (microAlgo / ALGO) | minEntryStake | Epoch rounds (≈days) | Commission | Net reward |
|---:|---:|---|---:|---:|---:|---:|---:|
| 151 | 3103283379 | `TLRYOZHMT4MKYYSQWLG7NNDOTHQLTLSXTKRJJEUHFLGXOZF2MZFEJSGWBE` | 46,913,135 / **46.913135** | 1000 ALGO | 209,353 (6.78 d) | 5% | **44.567 ALGO** |
| 130 | 3070282511 | `E7SRMQHCEIGCSYFSPACDJZAGRN3AAYTMP4GUBHJJJC5BHSALWOSX3MDTOE` | 37,458,664 / **37.458664** | 500 ALGO | 209,353 (6.78 d) | 1% | **37.084 ALGO** |
| 17 | 2715280153 | `NN765CHHDURWYGPXUN2EEQS5HJVCO7DQG2ZHIVLHKJP5NOLCGRIQVAC3KA` | 9,834,480 / 9.83448 | 1000 ALGO | 7,777 (0.25 d) | 7% | 9.146 ALGO |
| 10 | 2714944186 | `KWZQQANX5BKPJ5VIZTBVTNEESZNNWNOQL4CQXBSX5VVDK6NZ5AR452XPFU` | 9,425,304 / 9.425304 | 33,333 ALGO | 33,333 (1.08 d) | 3.33% | 9.111 ALGO |
| 189 | 3359579899 | `BMZ4A4KIYU4LRCPIJWMQGOZ2M7S7Y5ILD272WXF2EEPMQG5FNTYGRWJCUM` | 8,714,015 / 8.714015 | 1000 ALGO | 89,723 (2.91 d) | 4% | 8.365 ALGO |

30 active empty pool-1 pools carry positive surplus; 5 have material (>1 ALGO) surplus (above). Pool 3070282511 `stakers` box is initialized 12,800 bytes (0 active accounts), `lastPayout=68041523`, `roundsPerDay=30857`, reward token id 0.

## Bug

`StakingPool.epochBalanceUpdate()` (permissionless) computes `algoRewardAvail = app.balance - totalAlgoStaked - app.minBalance` and distributes it pro-rata to current stakers. When a pool becomes empty (`staked=0`, `numStakers=0`), unallocated rewards/donations remain in the pool account and there is **no sweep/return path**. Any permissionless actor can call `ValidatorRegistry.addStake()` to become the sole staker in an active empty pool (the validator is selected by the pool index/state), wait until an epoch boundary strictly after `entryRound = stakeRound + 320`, call `epochBalanceUpdate()`, and receive the remaining surplus as staker reward (minus validator commission). `removeStake(attacker, 0)` then withdraws principal + captured reward.

Root cause: reward distribution is over the current staker set with no epoch-funded budget or empty-pool residual handling; `addStake`/`epochBalanceUpdate` are permissionless and pool selection picks the first pool with room. The surplus is *not* reserved to prior stakers and is not swept when `totalStaked` reaches 0.

## Path

1. Pick an active empty pool with surplus (e.g. validator 130 pool 3070282511; minEntry 500 ALGO; `numStakers=0`, `staked=0`, pool balance 42,683,964 microAlgo - min 5,225,300 = 37,458,664 microAlgo surplus).
2. Call `ValidatorRegistry.addStake(pay(500000000 + addStakerMbr), 130, 0)` from attacker account. Registry finds pool 1 (only pool), pool's `addStake` registers attacker; registry updates state.
3. Wait until an epoch boundary after `entryRound = stakeRound + 320` (up to 1 epoch = 209,353 rounds ≈ 6.79 days; reward is proportional to `timeInPool/epochRoundLength`; calling at the next boundary after staking early in an epoch gives ≈99.85% of full reward; staking near the end gives smaller pro-rata but almost no wait — all positive net).
4. Call `StakingPool.epochBalanceUpdate()` (any sender). Commission = 1% (validator 130) or 5% (validator 151) paid; remaining `algoRewardAvail` is credited to the sole staker's `balance` and `totalAlgoStaked`, propagated to ValidatorRegistry via `stakeUpdatedViaRewards`.
5. Call `StakingPool.removeStake(attacker, 0)`. The pool sends principal + credited reward to attacker.

## Before / after state (mainnet target 3070282511, validator 130)

- Before (round 68074484): pool balance 42,683,964; minBalance 5,225,300; `staked=0`; `numStakers=0`; `lastPayout=68041523`; `epochNumber=3`; surplus **37,458,664 microAlgo = 37.458664 ALGO**.
- After a full-epoch capture (projected): attacker stake 500,000,000 microAlgo; commission 1% = 374,586 microAlgo paid to owner/commission address; staker reward **37,084,077 microAlgo = 37.084077 ALGO** credited; `staked` = 537,084,077; `removeStake` returns 537,084,077 microAlgo to attacker; pool surplus left ≈ dust.
- Net attacker delta ≈ +37,084,077 microAlgo − minEntry MBR (addStakerMbr 74,100 microAlgo left in registry) − ~3,000 microAlgo tx fees = **≈37.0 ALGO**. At 4% APY opportunity cost for 500 ALGO over 6.79 days ≈ 0.372 ALGO, so **net > +36.6 ALGO (~$4.0 at $0.1078/ALGO)**. Validator 151: stake 1000 ALGO, 5% commission, net reward **44.567 ALGO**, opportunity cost ≈0.744 ALGO, net ≈+43.8 ALGO (~$4.7). Combined top two ≈+80.4 ALGO (~$8.7) with 1500 ALGO recoverable capital.

## Exact-bytecode PoC (local AVM devnet)

`work/reti-pooling/evidence/reti_local_poc.py`:
- Deploys registry bytes sha256 `e8f578bc…` and loads pool template sha256 `a1a45e1c…` (both fetched from mainnet; compile of repo HEAD 588e534 artifacts with `nfdRegistryAppId=760937186` matches byte-for-byte).
- Creates validator (epochRoundLength 20, percentToValidator 1%, minEntryStake 1 ALGO, gating 0, sunset 0), one pool initialized, original staker stakes 10 ALGO, is paid epoch update, then exits fully. 5 ALGO is paid into the emptied pool (modeling the exact residual-surplus balance condition: staked=0, numStakers=0, balance-minBalance=5,000,000).
- Attacker stakes 1 ALGO via registry, waits 320+ rounds to epoch boundary, calls `epochBalanceUpdate()`: 50,000 microAlgo commission paid, **4,950,000 microAlgo credited to attacker**; attacker `removeStake` withdraws 5,950,000 microAlgo.
- **Measured attacker balance delta: +4,568,900 microAlgo** (net of 74,100 microAlgo MBR and all fees). Log: `work/reti-pooling/evidence/poc_out.txt` (round 1522).

## Economics / gate

- No privileged role required: `addStake`, `epochBalanceUpdate` ("ANYONE can call this") and self `removeStake` are unprivileged.
- Gate is capital/timing only: minEntryStake 500–1000 ALGO (recoverable) and up to one epoch (209,353 rounds ~6.79 days; entry delay 320 rounds). No flash loan required. Profit > opportunity cost + fees + MBR for the five targets above.
- Macro context: aggregate staked 597,747,606.476778 ALGO (TVL $64.4M → ≈$0.1078/ALGO); total unallocated pool surplus 60,942.085543 ALGO across 289 pools at pinned round.

## Risks / limits

- Low absolute USD value (~$4–$9), high confidence in mechanism because PoC executed the exact deployed bytecode and mainnet targets satisfy all preconditions.
- Validator owner can remove/zero the target by enabling gating/holding owners? On-chain `sunsettingOn=0`, gating 0, state immutable until owner acts (owner EOA can set sunsetting/gating; no evidence of pending change). Competition: any actor can race to enter first; once first staker is in, surplus is distributed pro-rata to stakers (still positive for first mover).
- Secondary stat-only bug (not value): `ValidatorRegistry.removeFromStakerPoolSet` returns `inAnyPoolCount === 0` although `inAnyPoolCount` includes the removed slot, so global `numStakers` is never decremented (9,734 vs sum validator state 3,111); cycling a staker inflates it. No value path.

## Reproduction

See `work/reti-pooling/evidence/reproduction.md` and `reti_local_poc.py`; mainnet state extraction in `reti_pinned_summary.json`.
