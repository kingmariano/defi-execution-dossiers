# MOKEE — V3/V4 `claimInheritance` never debits `plan.nativeBalance`; repeated plan reset drains aggregate vault balance

- **Target:** `mokee` (MOKEE / MokeeProtocol; DefiLlama category `Token Locker`, track `prediction-launchpad`)
- **Verdict:** EXTRACTABLE — confidence HIGH (deterministic deployed-code fork PoC; local economic profit positive on Base, BSC and Ethereum)
- **Primary chain / pin:** Base block **74320000**; deployed V3 vault `0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089`
- **Other affected live V3/V4 vaults:** BSC `0xcffFe014D093d6131A1F1D321C8A1fDcdd92de73` (V3), Ethereum `0x2b343fE5D93B92939Ebf26EDBe7f248f5E029695` (V3), BSC V4 `0x7312478D09e4a8a824408eCa24710615aA2f865B` (same missing-decrement bug, currently zero balance/latent). V11 on all six chains fixes the bug (`plan.nativeBalance -= share` at V11 line 416).

## Root cause

Verified source (same logic on Base/Ethereum/BSC V3; see `waves/wave_24/work/mokee/evidence/base_v3_cea2.sol`, `eth_v3_2b343f.sol`, `bsc_v3_cfffe0.sol`):

1. `claimInheritance()` (V3 lines 300–321) pays an heir:
   ```solidity
   uint256 share = (plan.nativeBalance * plan.heirs[i].sharePercent) / 10000;
   plan.heirs[i].hasClaimed = true;
   _safeTransferNative(msg.sender, share);
   ```
   It **never subtracts `share` from `plan.nativeBalance`**. The plan's recorded liability stays at its full value after the ETH/BNB is paid from the contract's aggregate native balance.
2. `registerInheritance()` on an existing plan (V3 lines 115–169) has no `!triggered` / challenge-window guard. It preserves `savedNative = plan.nativeBalance`, clears the old heirs, sets `plan.triggered = false; plan.triggeredAt = 0;`, resets the heir array (`hasClaimed = false`) and keeps `lastCheckIn` unchanged. Thus the same plan can be re-triggered immediately and claimed again.
3. `triggerInheritance()` in V3 is permissionless once the owner has missed the inactivity threshold; `claimInheritance()` only checks the challenge period (120 seconds on the value-bearing deployments). The attacker controls both the plan owner and the heir address, so both gates are self-served.
4. All plans share one native balance. Repeated claims of a single over-stated plan liability therefore pay from other plans' deposits and protocol fees until the contract is drained.

V4 (`bsc_v4_7312.sol` lines 333–346) has the same missing `plan.nativeBalance -= share`; V11 fixed it with a trigger-time snapshot (`triggeredNativeBalance`) and a debit at line 416.

## Trigger path (Base, block 74320000)

Deployed state at the pin: `getStats() = (7 plans, 12210000000000 wei fees, 594300000000000 wei balance)`; `protocolFeeBps = 100` (1%), `minThreshold = 60 s`, `challengePeriod = 120 s`, `paused = false`. Plan `nativeBalance` values already sum above the actual balance because of earlier missing debits, confirming the accounting break.

1. Attacker calls `registerInheritance([attackerHeir], [10000], 1 minute, 0)` (`lastCheckIn = t0`, `nativeBalance = 0`).
2. Attacker calls `deposit{value: 600000000000000 wei}()`. 1% fee = `6000000000000`; credited `plan.nativeBalance = 594000000000000`. Contract balance = `594300000000000 + 600000000000000 = 1194300000000000`.
3. Warp +61 s; call `triggerInheritance(attacker)`; triggeredAt = t0+61.
4. Warp to t0+182 (>= challenge end t0+181); attackerHeir calls `claimInheritance(attacker)` → receives `594000000000000` wei.
   - `plan.nativeBalance` remains `594000000000000` (verified with `getPlan` in the PoC).
5. Attacker calls `registerInheritance` again on the same plan: `triggered` reset, `triggeredAt=0`, fresh heir has `hasClaimed=false`, `nativeBalance` still `594000000000000`, `lastCheckIn` still t0.
6. Immediately call `triggerInheritance(attacker)` again (threshold still satisfied); warp to t0+303 (>= challenge end t0+302); attackerHeir calls `claimInheritance(attacker)` again → receives another `594000000000000` wei.
7. Final contract balance: `6300000000000 wei`; attacker received `1188000000000000` wei against a `600000000000000` deposit → **profit before gas `588000000000000 wei`**. The stolen value is pre-existing custody belonging to the other six plans and fees.

## Economics (current prices: ETH $1516.03, BNB $453.00; prices from `coins.llama.fi/prices/current` at audit time)

| Chain | V3 vault | Pre-existing custody (B0) | Attacker deposit D | Net credited / per claim | Two claims received | Profit before gas | Gas (729,055 gas) | Gas cost | Net profit |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Base | `0xCeA2…0089` | 0.0005943 ETH ($0.9008) | 0.0006 ETH | 0.000594 ETH | 0.001188 ETH | 0.000588 ETH ($0.8914) | 0.006002 gwei | 0.00000438 ETH (~$0.0066) | **~$0.885** |
| BSC | `0xcffFe0…de73` | 0.0066062 BNB ($2.9926) | 0.0067 BNB | 0.006633 BNB | 0.013266 BNB | 0.006566 BNB ($2.9744) | 0.05 gwei | 0.00003645 BNB (~$0.0165) | **~$2.958** |
| Ethereum | `0x2b34…9695` | 0.0008 ETH ($1.2128) | 0.0008 ETH | 0.000792 ETH | 0.001584 ETH | 0.000784 ETH ($1.1886) | 0.128056 gwei | 0.00009335 ETH (~$0.1415) | **~$1.047** |

All three are positive after gas; combined net is about **$4.89**. The attacker's deposit is returned in the first claim (plus pre-existing ETH), so the only lockup is roughly four minutes of a small deposit (~$1–$3 across chains), not a permanent capital gate. No oracle, flash loan, admin key or permissioned role is required. On BSC and Base, gas is negligible relative to the payout. The attack can be repeated on all three chains and also against any future V4 deployment that receives value.

## Proof of code execution

- Harness: `waves/wave_24/work/mokee/fuzz/test/MokeeExploit.t.sol`
- Run at Base block `74320000` against the **deployed** address (no model, no `vm.etch`): `forge test --fork-url https://base.publicnode.com --fork-block-number 74320000 -vv`
- Result: `[PASS] test_exploit_repeatedClaimDrainsAggregateContract() (gas: 729055)`
  - initial contract balance `594300000000000`
  - deposit `600000000000000`; net credited `594000000000000`
  - first payout `594000000000000`; second payout `594000000000000`
  - attacker profit before gas `588000000000000`; final contract balance `6300000000000`
- Log: `waves/wave_24/work/mokee/evidence/exploit_test.log`
- Pinned state reads and source evidence: `waves/wave_24/work/mokee/evidence/` and `addresses/mokee.json`.

## Risks / notes

- Insiders (heirs) are not needed for the main exploit: the attacker creates their own plan and uses a self-controlled heir, so the path is fully permissionless.
- V3 `claimToken` also lacks a per-heir per-token claim flag (V4 too; fixed in V11 via `_heirTokenClaimed`). Current vaults hold no ERC20 deposits (Blockscout/plan token scans empty), so the native path is the material one; if any ERC20 were deposited, a designated heir could repeatedly claim token shares.
- Old V3 vaults are not in DefiLlama's current TVL feed (which only points to current V11 addresses), so the lineage sweep found additional live custody not represented by the $26.3 TVL number.
- Fix for V3/V4: mirror V11 — snapshot at trigger, decrement `plan.nativeBalance` on native claim (and track token claims per plan version/heir/token), and reject `registerInheritance` updates while triggered / after the challenge window.
