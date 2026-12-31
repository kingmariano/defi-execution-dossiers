# NEOPIN Staking — `emergencyWithdraw(0)` returns NPT without burning vNPT (unbacked vNPT / governance-vote token mint)

- **Protocol:** NEOPIN Staking (DefiLlama slug `neopin-staking`, Staking Pool; parent NEOPIN)
- **Chain:** Kaia (legacy Klaytn, chain id 8217)
- **Pinned block:** `235872800` (timestamp `1798023433`, 2026-12-23 10:57:13 UTC)
- **Primary contract:** `0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c` (StStakeChef-like NPT/IPV staking contract; 10,857 bytes; runtime sha256 `6de5f0c4bfa60d877cd27fe12650ac4339419674d5767f1d009343e370589d4e`)
- **vNPT / reward-bar contract:** `0xA3935a0A6546719502AA28BC32C623AB69bbE7b6` ("Vote NPT Token", symbol `vNPT`; 10,056 bytes; runtime sha256 `9cd18c4cf6a00d00eaa026023a2d3f67bea5cd26e66c4a25f120c199d15dbbdd`)
- **NPT token:** `0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815` (18 decimals; 1,000,000,000 supply; Klaytn/KIP-7)
- **IPV pool stake token (pid 1):** `0x02E973155b1f5f60A1Ff1c4E8E7f371C89526cbC` (IPVERSE)
- **Owner / deployer EOA:** `0x24bfC8f64733e169C2c2e8B527c16AFaa080Dde9` (nonce 288; created 38 contracts; admin role on vNPT)

## Bug

`0x306ee...` is a MasterChef-style staking contract with two pools (`poolLength() == 2`):

- `pid 0`: stake `NPT`, reward `NPT`; entry/exit paths `enterStaking(uint256)` (`0x41441d3b`) and `leaveStaking(uint256)` (`0x1058d281`).
- `pid 1`: stake `IPV`, reward `IPV`; normal `deposit(uint256,uint256)` / `withdraw(uint256,uint256)` (`0xe2bbb158` / `0x441a3e70`).

Staking NPT through `enterStaking` transfers NPT from the user to `0x306ee...` and mints a 1:1 `vNPT` receipt/voting token to the user (`vNPT` has `MINTER_BURNER_ROLE` on `0x306ee...`). Normal exit `leaveStaking` burns the user's `vNPT` and returns the NPT principal. However, the separate emergency path `emergencyWithdraw(uint256)` (`0x5312ea8e`) zeroes the user's stake accounting and returns `user.amount` of NPT **without burning the user's `vNPT`**.

Coupled-state gap (state-inconsistency lens):

- Coupled pair: `userInfo[0][user].amount` / `NPT.balanceOf(0x306ee)` ↔ `vNPT.totalSupply` / `vNPT.balanceOf(user)`.
- Normal parallel path `leaveStaking` burns `vNPT` before/while returning NPT.
- `emergencyWithdraw(0)` mutates `user.amount` to 0 and transfers the NPT principal but leaves `vNPT.balanceOf(user)` intact.
- There is no later burn/reconciliation. The user now holds back the NPT principal **and** the 1:1 vNPT receipt/voting token that is supposed to be backed by that NPT.

`emergencyWithdraw(0)` still enforces the lockup (`require(block.number > user.unlockBlockNumber, "withdraw locked")`, 172,800 blocks from the last deposit). The attack is therefore time-gated per cycle, not flash-loanable, but the NPT capital is returned in full each cycle and the cycle can be repeated indefinitely (or parallelized from multiple accounts/capital tranches).

## Path (minimal trigger)

1. Acquire `X` NPT and call `NPT.increaseAllowance(0x306ee..., X)` (note: NPT's `approve` reverts unless the existing allowance is already >= the new value; `increaseAllowance` is the working path).
2. Call `enterStaking(X)` → `0x306ee...` pulls `X` NPT and mints `X` vNPT to `msg.sender`.
3. Wait `unlockBlockNumber` (`block.number > depositBlock + 172,800`).
4. Call `emergencyWithdraw(0)` → receives `X` NPT back; `userInfo(0,msg.sender).amount` becomes 0; **`vNPT.balanceOf(msg.sender)` remains `X`**.
5. Repeat steps 2–4 with the same `X` NPT: each cycle mints another `X` unbacked vNPT while the attacker's NPT balance never decreases.

## Before / after state (pinned block 235872800; PoC output)

Observed state at pin:

- `NPT.balanceOf(0x306ee)` = `900175796338417513683006` (900,175.796338 NPT staked in pid 0)
- `IPV.balanceOf(0x306ee)` = `19976665007000000000000` (19,976.665007 IPV staked in pid 1)
- `vNPT.totalSupply()` = `900033474843812749089415` (900,033.474844 vNPT)
- `NPT.balanceOf(0xA3935a...)` = `14594.715612296677` (reward budget held by vNPT/reward-bar contract)
- `IPV.balanceOf(0xA3935a...)` = `1970.3336572387366` (reward budget held by vNPT/reward-bar contract)
- `poolInfo(0)`: stakeToken `0xe065...`, rewardToken `0xe065...`, lastRewardBlock `208510357`, accRewardPerShare `217446925815`, lockupDuration `172800`
- `poolInfo(1)`: stakeToken `0x02e973...`, rewardToken `0x02e973...`, lastRewardBlock `126213387`, accRewardPerShare `2581745932732`, lockupDuration `172800`
- `vNPT` roles: `0x306ee...` has `MINTER_BURNER_ROLE` (`0xcfd53186...`) and `REWARDER_ROLE` (`0xbeec1376...`); owner EOA has `DEFAULT_ADMIN_ROLE`; attacker has none.

Exploit PoC (2 cycles, 100 NPT each; test `testPoC_emergencyWithdraw_keeps_vNPT_two_cycles`):

- Initial attacker: `0` vNPT, `100e18` NPT
- After cycle 1 `enterStaking(100e18)`: attacker NPT `900e18`, attacker vNPT `100e18`
- Immediate `emergencyWithdraw(0)` before lock: reverts (`withdraw locked`)
- After `vm.roll(block.number + 172801)` + `emergencyWithdraw(0)`: attacker NPT `1000e18` (restored), attacker vNPT `100e18` (retained)
- After cycle 2 (same 100 NPT reused): attacker NPT `1000e18` (restored), attacker vNPT `200e18`
- `0x306ee` NPT balance ends at `900175796338417513683006`, identical to its initial value
- `vNPT.totalSupply()` delta = `+200e18` while NPT backing is unchanged
- Normal `leaveStaking(100e18)` in the same pinned state burns `100e18` vNPT and restores `100e18` NPT (parallel path comparison)

## Economics / realization gate

- **Cost:** gas only, plus temporary lockup of `X` NPT for 172,800 blocks (≈2 days at ~1 s/block). NPT principal is returned in full each cycle; there is no principal loss or fee. The attack is repeatable and scales linearly with lockup cycles; NPT is not consumed.
- **Minted value:** 1 unbacked `vNPT` per 1 NPT staked per cycle. Current vNPT supply is 900,033 vs NPT backing 900,175; a single 900,000-NPT cycle (~$1,818 at NPT = $0.00202 from `coins.llama.fi` at block pin) would more than double vNPT supply while leaving NPT principal fully returned.
- **Realization gate:** `vNPT` is a transferable ERC-20 with on-chain vote checkpoints (`delegate`, `delegateBySig`, `getPriorVotes`). NEOPIN's published governance materials describe staking-based voting power (daily 00:00 UTC snapshot) used for off-chain governance proposals (e.g., AutoRM NIP-1) with NEOPIN nodes executing the result. No direct on-chain redemption of `vNPT` exists outside an active staking position (`leaveStaking` requires `user.amount >= amount`), and no `vNPT` market was found in the checked on-chain venues:
  - NEOPIN DEX factory `0x1a1F14ec33BF8c2e66731f46D0A706e8025b43e9`: 31 pairs scanned, 0 involve vNPT; `getPair(vNPT,NPT/WKLAY/IPV)` = 0.
  - Klayswap V3 factory `0xA15Be7e90df29A4aeaD0C7Fc86f7a9fBe6502Ac9`: `getPool(vNPT,WKLAY,{100,500,3000,10000})` = 0.
  - DexScreener/GeckoTerminal token lookups returned no pairs for `0xa393...`.
- Therefore the direct USD realization gate is **a vNPT buyer/market, a lending/collateral venue accepting vNPT, or governance acceptance of inflated vNPT voting power**. Once any such venue exists (or via OTC sale of voting power / governance capture), the attacker mints arbitrarily much unbacked vNPT at gas cost after a 2-day lockup. This is a state-inconsistency / receipt-token accounting break with ambiguous immediate on-chain liquidity, hence confidence **MEDIUM** (bug and PoC are deterministic; economic realization is conditional).

## Risks / notes

- The user-facing `NPT.approve(spender, value)` on `0xe065...` reverts with `ERC20: transfer amount exceeds allowance` when the current allowance is below `value`; users must use `increaseAllowance`. This is a quirk (not an extraction path) and is documented for completeness; it means integrations that call `approve` from zero will fail.
- The owner EOA `0x24bfC8...` is also the deployer of 0x306ee and vNPT and retains `DEFAULT_ADMIN_ROLE` / owner functions (`emergencyRedeemReward`, `updateRewardBar`, `updateBonusChef`, `updateNextRewardPerBlock`, `renounceOwnership`, `transferOwnership`, `initialize` once). This is an admin trust boundary, not an unprivileged path; `initialize` is already initialized (`initialized() == true`), and all `onlyOwner` calls revert for an attacker.
- Sibling NEOPIN contracts deployed by the same EOA (38 contracts total; see `addresses/neopin-staking.json` and `work/neopin-staking/evidence/lineage.json`) were clustered during the lineage sweep. Value-holding sibling clusters not in the adapter set include `0xf936...` (reward vault, 265,104 NPT, only REWARDER_ROLE `0x6f051c...` can move), `0x6f051c...` (30-pool LP farm; `easyRouter` role assigned to `0x19cb...`), `0xe950...` (upgradeable proxy, 3,465,059 NPT), `0x57d1...` (WKLAY, 120,630 KAIA), `0x74c14...` (FNSA->KAIA migrator, 133,442 KAIA). These are NEOPIN sibling products/utilities outside the `neopin-staking` adapter family; no unprivileged path was found in 0x306ee/vNPT by our probes, and the sibling probe remains read-only classification (not claimed as target extraction).

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/fuzz
export KAIA_RPC=https://archive-en.node.kaia.io KAIA_PIN=235872800
forge test --match-contract NeopinExploitPoC -vv
# PoC:
# - testPoC_emergencyWithdraw_keeps_vNPT_two_cycles
# - testFuzz_emergency_always_retains_vnpt (1,000 runs)
# - testPoC_points_at_unbacked_supply
forge test --match-contract NeopinProbe -vv      # state + normal leaveStaking burn baseline
forge test --match-contract NeopinEmergencyProbe -vv
forge test --match-contract NeopinMarketProbe -vv # 31 NEOPIN DEX pairs scanned, 0 vNPT
```

Evidence files:

- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/fuzz/test/NeopinExploitPoC.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/fuzz/test/NeopinProbe.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/fuzz/test/NeopinEmergencyProbe.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/fuzz/test/NeopinMarketProbe.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/evidence/lineage.json`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/evidence/probe.log`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/neopin-staking/evidence/exploit_fuzz.log`

Read-only: all tests are Foundry fork simulations (`eth_call`/`eth_getCode`/archive state). No broadcasts, private keys, or mainnet transactions.
