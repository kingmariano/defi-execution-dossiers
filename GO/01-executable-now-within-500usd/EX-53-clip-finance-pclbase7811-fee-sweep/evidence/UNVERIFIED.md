# EX-53 UNVERIFIED items and exact blockers

1. **PCL implementation source code UNVERIFIED.** Etherscan V2/Lineascan
   `getsourcecode` for implementation `0xc65b03f5bb2cf07f3ceabe6094cc6971cf6fe407`
   returned `Contract source code not verified` (empty source) on 2026-12-22.
   The bug path is proven against deployed bytecode on a pinned Foundry fork, and
   proxy/implementation code hashes + EIP-1967 slots are verified, but the Solidity
   source lines quoted in the dossier (e.g. `_burnAndSingleWithdraw`) could not be
   matched to verified source. Blocker: no verified source on public explorer and no
   local verified source artifact; behavior is the ground truth.
2. **Linea `eth_sendBundle` private beta UNVERIFIED / not used.** Linea docs state
   `eth_sendBundle` is permissioned via Infura and currently only Infura nodes can
   forward to the sequencer. We did not have Infura bundle access to test it. The
   package instead submits via `BROADCAST_RPC_URL` (own/private node) relying on the
   sequencer's private FCFS mempool and the helper's atomicity.
3. **Linea gas-price acceptance / timing UNVERIFIED for our broadcast default.**
   `eth_gasPrice` fluctuated from 0.149 gwei to 0.72 gwei during checks; recent
   block transactions used 0.036–1.0 gwei (13 txs in 10 blocks: min 0.0363 gwei,
   p25 0.048 gwei, median 0.484 gwei). The package defaults broadcast to legacy
   0.1 gwei (above observed accepted minimum) and aborts above 0.8 gwei effective;
   actual inclusion at 0.1 gwei was not broadcast-tested because the brief forbids
   broadcasting. If the sequencer minimum rises, tx may stall/evict; resubmit same
   nonce at higher fee (FCFS). Net sensitivity is fully quantified in calculations.
4. **Bridge/DEX quotes are time-sensitive snapshots.** Across, Uniswap QuoterV2 and
   Relay quotes captured 2026-12-22 ~01:14–01:40 UTC; fees/slippage can move between
   funding and execution. Minimum amounts and failure modes are documented; user
   must re-quote at execution.
5. **State drift after pin.** All reads/forks pinned at Linea block 32957423
   (latest observed 32957546–32957584 target state identical). `run.sh` enforces
   exact-state guards and aborts on any changed target value; no prior sweep/fee
   change was observed. If another actor sweeps first, preflight aborts (profit
   source finite ~$15.49 max).
6. **Base/BSC sibling current states** checked at Base 73559000 and BSC 140743100
   (not the same block as dossier pins 73447200/140693500). Base deposit reverts with
   custom selector `0x66db931a`; we label it PriceManipulation per dossier but did not
   decode a verified ABI (source not verified). BSC deposit accepted but minted 0 shares
   in our probe (no profit); exact BSC internal reason not decoded.
7. **Dossier token label.** Dossier calls `0x1762…` "USDCe"; live symbol/name is
   `USDC`/`USDC` (native Circle USDC after in-place upgrade). Same address/liquidity,
   no economic difference; noted as a dossier labeling error.
8. **Helper deployment nonce/address** in `tx.json` uses placeholder sender/helper
   (`0x…bEEF`); actual helper address is emitted by `run.sh` broadcast logs.
   `tx.json` is an unsigned example, not a signed raw transaction.
9. **Dossier source-root attribution**: exact storage getters such as `pBal0`,
   `swapThreshold1` reverted or were absent in our raw calls; not needed for the
   fork-proven result. `checkPriceManipulation` call on PCL reverted for tested
   thresholds (function may be on hypervisor); fork execution confirms the live
   deposit path passes at the pinned state.

10. **Aave flashloan path live-broadcast not tested** (only fork-simulated at pin
    32957423 via Aave Pool `0xc47b…a8Ac`). Fork `EX53Flash` test passes with premium 5 bps
    (premium $1.255 on 2,510 borrowed) and Aave liquidity 298.7k USDC / 85.3k USDT at pin.
    Aave governance can change premium/upgrade proxy; `run.sh` checks codehash, impl, premium
    ==5 and aToken liquidity ≥ borrow before broadcast. If flashloan path fails, set
    `B0_USDC=0 B1_USDT=0` and `MIN_PROFIT_UNITS=9000000` to use no-flashloan helper
    (fork-proven +10,482,550).
