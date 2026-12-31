# Reppo — 1-wei external seeding captures 50% of epoch access fees (and primary-token earnings)

- **Slug:** `reppo`
- **Campaign / wave / agent:** remaining-defi-categories / wave 50 / agent 15 (queue rank 2477)
- **Track:** `prediction-launchpad` (Prediction Market)
- **Primary chain / pinned block:** Base, block **76,529,727** (epoch 201; `epochEnd(201) = 1,798,637,161`)
- **Verdict:** **EXTRACTABLE — HIGH**
- **Affected contracts (Base, verified source on Sourcify v2):**
  - `SubnetManager` proxy `0x2629A8083065938B533b117704935D727270eE7A` → implementation `0xeAd1A577B02829b7F634aD7eE30Fbbc2CDF7e478`
  - `PodManagerV2` proxy `0x5C563f853eb4db33005A5C1aD9290e8560254A80` → implementation `0x474d4f03dac62C9444610ba0a2325bFb4cA57D9A`
  - `VeReppo` proxy `0x0EFBE19Cb7B07D934D01990a8989E9CaA98b9009` → implementation `0x0Ace0E652aDD81C8907E4AE8Fd07aDbDec1bF988`
  - `REPPO` token `0xFf8104251E7761163faC3211eF5583FB3F8583d6` (EIP-1167 clone of `AgentTokenV2` `0x7BaB5D2e3EbdE7293888B3f4c022aAAAD88Ae2db`)
- **Secondary chain noted:** Robinhood Chain (chain id 4663) has equivalent `SubnetManagerRBV1` / `PodManagerRBV1` / `VeReppoRBV1` proxies with the same claim/seeding code shape; its only live subnet at the snapshot had `getSeedingEnabled(1) == false`, so the Base exploit below is the proven instance.

## 1. Bug

`PodManagerV2.seedREPPOEmissionsExternal(subnetId, amount)` is permissionless for any non-owner and accepts **any amount, including 1 wei**, with no minimum, no lockup/duration, and no per-epoch cap. It credits the contribution to the **current epoch's** `totalExternalReppoSeedings` and to the caller's `externalReppoSeeders`.

`SubnetManager.claimReppoEarnings(subnetId, epoch)` and `claimPrimaryTokenEarnings(subnetId, epoch)` calculate:

```solidity
uint8 seederFeeShare = $.meta[subnetId].seederFeeShare;       // default 50
uint256 seedersShare = (epochEarnings * seederFeeShare) / 100; // 50% of epoch earnings
uint256 ownerShare = epochEarnings - seedersShare;

uint256 totalSeedings = $.podManager.getTotalSubnetExternalREPPOContributions(epoch, subnetId);
uint256 callerSeedings = $.podManager.getSubnetExternalREPPOContributionOfContributor(epoch, subnetId, msg.sender);

// owner branch: if totalSeedings == 0 owner also gets seedersShare; otherwise only ownerShare
// non-owner branch: if callerSeedings > 0, pays seedersShare * callerSeedings / totalSeedings
```

When no genuine external seeder has contributed, the subnet owner receives **100%** of epoch earnings (`ownerShare + seedersShare` fallback). An attacker can seed **1 wei REPPO** in the current epoch before it closes, become the sole `callerSeedings`, and after rollover claim **the entire 50% seeder share** of the epoch's REPPO earnings. The same `totalSeedings` / `callerSeedings` values also drive `claimPrimaryTokenEarnings`, so the 1-wei REPPO seed captures 50% of the subnet's primary-token epoch earnings too. No flash loan or privileged role is needed; the cost is 1 wei REPPO per subnet (plus gas), and the attack repeats every epoch because `epochs[currentEpoch].subnets[subnetId]` starts at zero each epoch.

## 2. Pinned state (Base block 76,529,727, epoch 201)

Exact state read by `work/reppo/state_reppo_pin.py` and saved in `work/reppo/evidence/state_pin_exploit.json`:

| Subnet | Primary token | seeding enabled | external REPPO seedings (epoch 201) | epoch 201 REPPO earnings | epoch 201 primary-token earnings |
|---|---|---|---:|---:|---:|
| 13 | REPPO | true | 0 | 78 REPPO | 0 |
| 17 | REPPO | true | 0 | 78 REPPO | 0 |
| 18 | REPPO | true | 0 | 195 REPPO | 0 |
| 21 | EXY (`0xA35Cd1e7e0411986FDfb1E4E0f76741DaF66b075`) | true | 0 | 0 | 1,560 EXY |
| 22 | LBM (`0x15B15FA54b629C634958E8BD639b2fc8af654974`) | true | 0 | 0 | 3,900 LBM |
| 23 | `0xE884...` | true | 0 | 0 | 0 |

All affected subnets had `seederFeeShare == 50`; `SubnetManager` held 71,693.066784116186623871 REPPO, 780 EXY + 1,950 LBM to be paid on claims. `PodManagerV2` held 39,305.628 REPPO and `VeReppo` held 149,900,876.177924 REPPO.

## 3. Attack path (single-epoch sequence, repeated each epoch)

1. Attacker acquires a negligible amount of REPPO (5 wei total in the PoC) and approves `PodManagerV2`.
2. During epoch 201 (before `epochEnd(201)`), call `seedREPPOEmissionsExternal(subnetId, 1)` for each subnet with pending earnings and `seedingEnabled == true` (13, 17, 18, 21, 22). The attacker is now the only external seeder for each.
3. After `epochEnd(201)` rolls the epoch to 202, call `claimReppoEarnings(13, 201)`, `claimReppoEarnings(17, 201)`, `claimReppoEarnings(18, 201)` and `claimPrimaryTokenEarnings(21, 201)`, `claimPrimaryTokenEarnings(22, 201)`.
4. Attacker receives 50% of each subnet's epoch-201 earnings:
   - 175.5 REPPO (`78 + 78 + 195 = 351` × 50%)
   - 780 EXY (`1,560` × 50%)
   - 1,950 LBM (`3,900` × 50%)
5. Net cost: 5 wei REPPO + Base gas. The subnets' owners lose the half they would have received under the `totalSeedings == 0` fallback. The same sequence applies to subnet 23 in later epochs once it accrues earnings; the counter resets each epoch, so it can be repeated for any epoch where no legitimate external seeder has already participated.

## 4. Before / after state (PoC at pinned block)

`work/reppo/test/ReppoExploit.t.sol` `test_exploit_seedOneWeiStealsSeederShare` (Base fork block 76,529,727):

- Before: epoch 201; attacker REPPO spend = 5 wei; SubnetManager REPPO = 71,693.066784... ; epoch-201 `totalExternalReppoSeedings[subnet] == 0` for subnets 13/17/18/21/22; earnings as table above.
- After attack claims: attacker gained **175.5e18 REPPO**, **780e18 EXY**, **1,950e18 LBM**; SubnetManager paid exactly those seeder shares; attacker net REPPO gain = `175.5e18 - 5 wei`.
- Control `test_ownerFullEntitlementWithoutSeeder`: with no external seeder, subnet 22 owner claims the full **3,900e18 LBM**; with the 1-wei attacker seed the owner is reduced to 1,950 LBM and the attacker receives the other 1,950.

## 5. Economics

- Seeder extraction at pinned epoch: 175.5 REPPO. Using DefiLlama's Base REPPO spot price at snapshot (~$0.01691) that leg is **$2.97**. The EXY/LBM legs (780 EXY, 1,950 LBM) are additional positive value (Dexscreener/DefiLlama does not return a reliable current mark for the small EXY/LBM tokens; they were left out of the USD floor).
- Cost: 5 wei REPPO (~$0) + Base L2 gas (well under $0.01). Net positive after gas. Because the state is per-epoch, the attacker can repeat for future epochs' earnings, and can target any of the enabled subnets whose earnings accrue.
- The exploit does not drain existing seedings or principal: it redirects the protocol's OWN `seedersShare` of newly accrued access fees/earnings away from the subnet owner (who would otherwise receive 100% when no genuine external seeder exists). It is unprivileged external value extraction from the SubnetManager balance.

## 6. Reproduction

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_50/work/reppo/test/ReppoExploit.t.sol`
- State evidence: `.../work/reppo/evidence/state_pin_exploit.json`; state script `.../work/reppo/state_reppo_pin.py`
- CI: GitHub Actions run **52400261918** (`bash ci/ci_heavy.sh --wave 50 --slug reppo --job poc2 --timeout 20 --command '... forge test --fork-url "https://base-rpc.publicnode.com" --fork-block-number 76529727 --match-test "test_exploit|test_ownerFull" -vvv ...'`), success.
  - Log: `waves/wave_50/work/reppo/ci-artifacts/run-52400261918/audit-ci-w50-reppo-poc2/ci-output/poc.log`
  - Result: `[PASS] test_exploit_seedOneWeiStealsSeederShare() (gas: 1854534)`; `[PASS] test_ownerFullEntitlementWithoutSeeder() (gas: 226641)`.
- Test setup note (model change): the PoC uses `vm.prank(VE)` to transfer 1e12 wei REPPO to the attacker so the test contract has gas-like token dust; the exploit itself spends only **5 wei** of it. In production an attacker can acquire a few wei of REPPO from any holder/DEX; no privileged role is used in the exploit path.

## 7. Falsifier

The verdict would be overturned if, at a Base block in epoch 201 before the attacker's transaction, subnets 13/17/18/21/22 had nonzero `totalExternalReppoSeedings` (or `seedingEnabled == false`), or if `claimReppoEarnings`/`claimPrimaryTokenEarnings` rejected a sole 1-wei external seeder and paid the owner 100%. Neither is observed: the pinned block state has zero external seedings on all five subnets and the fork test pays the attacker the exact 50% shares above.
