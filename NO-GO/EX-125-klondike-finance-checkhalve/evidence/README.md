# EX-125 evidence index and reproduction

- **Fresh pin used for all reads:** Ethereum mainnet block **26702431**, timestamp **1798141871**
  (`2026-12-24T19:51:11Z`), hash
  `0x66cce4ba5cbae99c69d26641884079dbf2507948f769c31082ce5b052510675c`, base fee 110,753,897 wei.
  Dossier pin: block 26694212, timestamp 1798042499.
- `raw_core.json` — raw JSON-RPC batch at pinned block: block header, pool bytecode, codehash,
  getters (`totalSupply`, `periodFinish`, `lastUpdateTime`, `rewardRate`, `initreward`, `decayRate`,
  `DURATION`, owner, operator, KLON balance), LP pair reserves/totalSupply, KLON/WBTC pair reserves.
- `liquidity_raw.json` — all lender balances at pin: WBTC at Aave V3 aWBTC (36,492.7985 WBTC),
  Balancer Vault, Morpho, Uni V2 WBTC/WETH; KBTC/KLON/LP balances at Aave V3/V2, Balancer, Morpho,
  Uni V2/V3 (all zero for KBTC/LP); Aave V3 `getReserveData(WBTC/KBTC)`; KLON pair discovery across
  Uniswap V2/V3, Sushi, ShibaSwap (found KLON/WBTC `0x734e…` and dust KLON/WETH `0x36D849…`).
- `siblings_raw.json` — old Klondike pools live getters and codehashes at pin; old REN/WBTC pools
  different code/no checkhalve; KXUSD pool codehash 0x3859… no checkhalve.
- `fork_tests.log` — forge 1.10.1 fork tests at block 26702431. Command:
  `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26702431 --match-contract 'FreshCheck|FlashAttack|KlondikeOther' -vv`
  (RPC endpoint supplied via env only, not stored). Results: 3/3 FreshCheck+FlashAttack pass,
  7/7 KlondikeOther pass. Key logs: `klonGain: 626811332105869778633`, `wbtcOut_sats: 3796`,
  `gas_stake_reward_withdraw: 353034`; Aave V3 flashloan `net_loss_sats: 40427`, `gas: 817642`.
- `fork_tests/FreshCheck.t.sol`, `FlashTest.t.sol`, `KlondikeOther.t.sol` — exact harness sources.
  `FreshCheck` uses `vm.prank(WHALE)` only in the local fork test to transfer LP from an existing
  holder to the simulated attacker; broadcast script does NOT do this and requires real LP.
- `pool_src.txt` — verified Etherscan V2 source for pool `0xDE8f…8148` (source only; no API key).
- `prices.json` — CoinGecko ETH/BTC/SUI at check time (ETH $1541.85, BTC $48399, SUI $0.572571).
- `calculations.json` — all exact arithmetic: accrual, swap output, acquisition cost,
  flashloan repayment, budget-500 max, pool-exhaustion wait.

No private keys or key-bearing URLs are present. No transaction was signed or broadcast.
