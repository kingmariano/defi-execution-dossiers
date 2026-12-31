# Chainchat — earlier live ChannelShares deployment has path-dependent bonding-curve pricing and is drainable (extractable, no EX number assigned)

## Protocol / scope
- **Campaign target:** `chainchat` (Chainchat by Zapper; category SoFi; track `payments-fintech`; queue rank 651, wave 14 agent 1).
- **Chain:** Base mainnet (chain id 8453).
- **Primary contract address (EXTRACTABLE):** `0x7b4bc828F63E7CA723c1365aF824d002049E5e74`
  - Earlier live deployment created by the same deployer as the main `ChannelSharesV1` contract; unverified source, but the full 29-function ABI/selectors match `ChannelSharesV1`, and on-chain `getPrice` was measured exhaustively at pinned block.
  - Code size 5,411 B; runtime codehash `0xac0bb743e9260f74daf7621069554f8a29709a1b72ad2dbef40b372c662c1a95`; ETH balance at pinned block **6,142,083,333,333,333 wei** (0.006142083333333333 ETH).
- **Main / DefiLlama adapter contract (not extractable):** `0xbC98176DC471CB67Dc19fA4558104f034D8965Fa` (`ChannelSharesV1`, verified, 5,385 B, balance 6.337278925434605565 ETH at block 73463097; path-independent pricing; fuzzed 1,000 runs).
- **Earliest earlier deployment (not extractable at current balance):** `0x3B30976ce84D755d3CE689d63B6715612b33452f` (4,702 B, balance 85,104,166,666,665 wei = 0.000085104166666665 ETH; same path-dependent price formula but its ETH balance is below the smallest possible gross payout 0.00025 ETH, so sells revert).
- **Deployer:** EOA `0x6b1553376f2d55CB9513197fAF4805EAc92B5D2d` — complete tx history 13 txs, 3 creations: `0x3B30…` block 4745166, `0x7b4b…` block 5427996, `0xbC98…` block 5640812; ownership of main transferred to Safe `0xAF3A8B053B263e7608571cc931CC56385e522397` (2-of-4) at block 5692916.
- **Pinned state block:** Base block `73463097` (verified identically on `base-rpc.publicnode.com` and `base.drpc.org`).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/chainchat/fuzz/test/Chainchat.t.sol`
  - Run: `BASE_RPC_URL=https://base-rpc.publicnode.com forge test --match-contract ChainchatTest --fuzz-runs 1000` from `waves/wave_14/work/chainchat/fuzz/`.

## Bug: path-dependent `getPrice` in the earlier deployment
The earlier deployment's `getPrice(supply, amount)` is not the integral of its one-share price: for live calls it matches

```
getPrice(s, a) = (Σ_{i=s}^{s+a-1} i²) * 1e18 / (4000 * bit_length(s))
```

whereas the main `ChannelSharesV1` uses the standard path-independent sum `(Σ_{i=s}^{s+a-1} i²) * 1e18 / 32000` (verified equal to `getPrice(s,1)+getPrice(s+1,1)` for 1,000 fuzz runs).
In the old deployment `bit_length(s)` jumps at every power of two (1, 2–3, 4–7, 8–15, 16–31, …), producing sharp discontinuities:

| call | old `0x7b4b…` value | interpretation |
|---|---:|---|
| `getPrice(1,1)` | 0.00025 ETH | buy 1 at supply 1 |
| `getPrice(2,1)` | 0.00050 ETH | buy 1 at supply 2 |
| `getPrice(1,2)` | 0.00125 ETH | buy/sell 2 in one trade at supply 1 |
| `getPrice(1,1)+getPrice(2,1)` | 0.00075 ETH | buy 2 as two singles |

Thus a trader can **buy two shares one at a time** (cost 0.00075 gross, 0.000825 ETH including 5% protocol + 5% channel fees) from supply 1→3, then **sell both in one call** at supply 3: `sellShares(1,2)` calls `getPrice(1,2) = 0.00125 ETH` gross, pays 0.001125 ETH after 10% fees. Net **+0.0003 ETH per cycle**, with the contract losing 0.0004 ETH per cycle (the remaining 0.0001 ETH is the protocol fee forwarded to the fee Safe). The cycle returns supply to 1 and leaves the attacker with zero shares, so it is repeatable.

The larger spread at higher power-of-two boundaries is even greater, but this minimal cycle already drains the parked balance.

## Exact exploit path (PoC)
`test_singleCycleAccounting` (fork block 73463097, attacker `0x000…BEEF`):

1. `0x7b4b…::buyShares(1, 1)` with `msg.value = getBuyPriceAfterFee(1,1) = 0.000275 ETH` (supply 1→2).
2. `0x7b4b…::buyShares(1, 1)` with `msg.value = getBuyPriceAfterFee(1,1 at supply 2) = 0.00055 ETH` (supply 2→3).
   Total paid = `0.000825 ETH`.
3. `0x7b4b…::sellShares(1, 2)` (supply 3→1): `getSellPrice(3,2) = getPrice(1,2) = 0.00125 ETH`; protocolFee=channelFee=0.0000625 ETH each; payout = `0.001125 ETH` to attacker.
   Net attacker profit = `0.001125 - 0.000825 = 0.0003 ETH`; contract balance loss = `0.0004 ETH`.

`test_exploit_oldDeploymentDrainsContract` repeats 15 cycles until the contract balance drops below the next cycle's payout requirement:

| state | before | after 15 cycles |
|---|---:|---:|
| old `0x7b4b…` ETH balance | 6,142,083,333,333,333 wei (0.006142083 ETH) | 142,083,333,333,333 wei (0.000142083 ETH) |
| attacker ETH (from 10 ETH seed) | 10.000000000000000000 ETH | 10.004500000000000000 ETH |
| attacker profit | — | **0.004500 ETH** |
| contract ETH loss | — | **0.006000 ETH** (incl. 0.0015 ETH protocol fees to fee Safe) |
| shares | attacker 0, channel1 supply 1 (creator share) | same after every cycle |

Additional PoC assertions:
- `test_exploit_oldDeploymentDrainsContract`: 15 cycles, profit 4,500,000,000,000,000 wei, contract loss 6,000,000,000,000,000 wei, residual contract balance 0.000142 ETH.
- `test_singleCycleAccounting`: paid 0.000825 ETH, net received 0.0003 ETH, contract loss 0.0004 ETH.
- `test_knownPositiveControl`: the harness flags a deliberately path-dependent mock curve (`getPrice(1,2) != getPrice(1,1)+getPrice(2,1)`), while the main `ChannelSharesV1` passes 1,000 fuzz runs of `buyShares→sellShares` with `received <= cost`.
- `test_old3InsolventNoExtraction`: `0x3B30…` has the same formula but balance 0.000085104 ETH < minimum gross sell 0.00025 ETH, so `sellShares` reverts; no positive-net extraction there.

## Economics
- Capital per cycle: ~0.000825 ETH; unlocked/recovered each cycle (no lockup).
- Profit per cycle: **0.0003 ETH net** after protocol + channel fees, before gas.
- 15 cycles: **0.0045 ETH profit**; at the DefiLlama/Blockscout ETH rate at snapshot ($1,478.18/ETH) ≈ **$6.65**. Contract loses 0.006 ETH (≈$8.87), of which 0.0015 ETH goes to the protocol fee Safe.
- Base L2 gas for 45 low-cost calls is negligible (well below $0.05 at the 20:00 UTC snapshot); net is strongly positive.
- Gate: none beyond Base access and the small upfront capital; the target channel (id 1) already has supply 1. If another buyer races the same channel, the attacker can use another supply-1 channel or create a channel (creation fee 0.00025 ETH) / pick any miner-visible block; mempool contention is the only race, not a protocol gate. In the PoC the state is deterministic at block 73463097.

## Reproduction
```sh
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_14/work/chainchat/fuzz
BASE_RPC_URL=https://base-rpc.publicnode.com forge test --match-contract ChainchatTest --fuzz-runs 1000 -vv
```
Expected: all 5 tests pass, including `test_exploit_oldDeploymentDrainsContract` (cycles=15, attacker profit wei=4500000000000000, contract loss wei=6000000000000000).

## Mitigation
The earlier deployment `0x7b4b…` is ownerless in practice for this fix (owner is the deployer EOA, which still owns it; `owner()` returns `0x6b155…`), and anyone can drain it. The owner should pause/kill movement or sweep the parked ETH before an attacker does; the main `ChannelSharesV1` does not use the path-dependent formula and is unaffected.

## Risks / limitations
- `0x7b4b…` has no verified source; its ABI/selectors and price formula were measured by direct `eth_call` at block 73463097 and by heimdall decompilation. The PoC executes directly against the live deployed bytecode on a fork, so no source equivalence assumption is needed.
- The 15-cycle drain assumes no competing buyer moves channel 1's supply between cycles; an attacker can instead use any supply-1 channel or execute private/bundled transactions. Even a single cycle is profitable (0.0003 ETH); a competing buyer would only shift the marginal price, not remove the spread.
- Only Base is claimed/covered; no other chains were found for Chainchat.

## Verdict
**EXTRACTABLE**, confidence **HIGH**, wave 14 agent 1; no EX number assigned (parent assigns from EX-01).
