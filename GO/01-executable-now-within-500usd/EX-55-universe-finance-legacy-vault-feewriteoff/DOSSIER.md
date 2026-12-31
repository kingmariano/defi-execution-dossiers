# Universe Finance — legacy v1 vault share-price collapse via omitted `tokensOwed` (EXTRACTABLE)

- **Protocol:** Universe Finance (DefiLlama `universe-finance`, queue rank 579, Liquidity Manager, `farm-leverage` track)
- **Chain:** Ethereum mainnet (pinned fork block **26,680,490**; see also Polygon 99,447,770)
- **Severity:** HIGH (direct unprivileged extraction of user/protocol fees; ~$362–$676 net profit per old vault at pinned block)
- **Affected deployments (NOT in the DefiLlama adapter manifest / official resolver; discovered by mandatory lineage sweep):**
  - `0xDba8d7Fd59a1406A5F101680230802B131c56aED` — legacy single-share `UNIVERSE-LP` vault (USDC/WETH 0.3%), deployer `0x101a1b9df497811b699576cd97b33c06b29a3165`, creation block 13,529,759, tx `0x090882c1e94c2dbed241ee5f38abddbccf58dd0af154495481ca63af611edbe7` (unverified source; runtime 23,643 bytes).
  - `0x49bA6F7E2C6eeEB6b8aFeBFa9333d23223592Af8` — legacy single-share `UNIVERSE-LP` vault (WBTC/WETH 0.3%), same deployer, creation block 13,541,728, tx `0x9b1f7f7167312d01a96f7f6314fbf882681558434054b8d152d960e6016de2a4`.
  - Uniswap V3 positions: pool `0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8` ticks [192060, 193980] (vault #1); pool `0xCBCdF9626bC03E24f779434178A73a0B4bad62eD` ticks [255540, 257460] (vault #2).
- **Related but separate:** the other Universe Finance legacy/current vaults, resolver (`0x746642...`), adapter, staking (0.531 WETH +100 USDC user accounts), migrate, LendVault, etc. were mapped (`addresses/universe-finance.json`, 150 deployer creations/54 runtime code-hash clusters). The exploit below is in the two omitted legacy vaults.

## Bug

The legacy vault's `getTotalAmounts()` returns the UniV3 position amount plus pending fees calculated from fee-growth, but **omits `tokensOwed0/tokensOwed1` from `pool.positions(positionKey)`**. Whenever the position is touched (the first deposit or a zero-liquidity `burn(0)` updates the position and crystallizes pending fee growth into `tokensOwed`), the pending fees disappear from `getTotalAmounts()` until someone collects them.

The same vault mints shares using the reported total amounts (`getTotalAmounts` / `getBalancedAmount`). After the position touch the reported `total0` drops to zero (or a few wei), so the next depositor can mint **~1× the existing share supply for 1 wei of token0 plus a small amount of the other token**. The withdrawal path collects the hidden `tokensOwed` and distributes them pro-rata, paying the attacker a share of the fees belonging to existing LPs.

At block 26,680,490 vault #1 held **554,021,262 USDC** (pending fees) and **724,073,378,267,198,020 WETH** reported; after `burn(0)` the hidden `tokensOwed` were:
- `tokensOwed0 = 554,021,262` USDC wei (554.021262 USDC)
- `tokensOwed1 = 136,792,100,105,267,154` WETH wei (0.1367921001 WETH)
- reported `getTotalAmounts()` fell to `(0, 587,281,278,161,930,866)` — **~$756.41 of hidden value** at the pool price ($1,479.54/ETH).
Vault #2: hidden `tokensOwed0 = 246,087` WBTC sat and `tokensOwed1 = 34,604,453,160,301,553` WETH wei (~$161.79); reported totals fell from `(246281, 248532522179481313)` to `(200, 213928069019179760)`.

## Exploit path (vault #1)

All steps are ordinary unprivileged EOA calls (`deposit` requires `tx.origin == msg.sender`):

1. **Trigger:** `deposit(1e6, 0, 0)` — deposit 1 USDC single-sided. This touches/mints the UniV3 position, moving pending fees into `tokensOwed`. Reported totals become `(0, 587,957,014,290,151,457)`.
2. **Donate 1 wei USDC** directly to the vault (`USDC.transfer(vault, 1)`) so reported `total0 == 1`.
3. **Inflate shares:** call `deposit(1, 600000000000000000, 0)` (1 wei USDC desired, 0.6 WETH). `getBalancedAmount(1, 0.6e18)` previews `(share 284,320,897,577,418,424, amount0 1, amount1 599,963,871,029,067,947)`. The vault pulls ~0.6 WETH +1 wei USDC and mints 284,320,897,577,418,424 shares (plus the trigger deposit's 170,812,906,673,316 shares). Total attacker shares `284,491,710,484,091,740`; supply becomes `562,951,785,389,354,128`.
4. **Withdraw all shares:** `withdraw(attackerShares)`. `withdraw` collects all `tokensOwed` into the vault and pays the attacker pro-rata on the inflated share balance.

### Before / after state (pinned block 26,680,490)

| Item | Before attack | After trigger + donation | After big deposit | After full withdraw |
|---|---:|---:|---:|---:|
| Vault #1 reported `total0` (USDC wei) | 554,021,262 | 1 | — | — |
| Vault #1 reported `total1` (WETH wei) | 724,073,378,267,198,020 | 587,957,014,290,151,457 | — | — |
| Vault #1 hidden `tokensOwed` | 0 (uncollected fee growth) | 554,021,262 USDC + 136,792,100,105,267,154 WETH | same | collected/distributed |
| Vault #1 `totalSupply` | 278,460,074,905,262,388 | ~278,630,887,811,935,704 | 562,951,785,389,354,128 | remaining incumbent holders |
| Attacker shares | 0 | 170,812,906,673,316 | 284,491,710,484,091,740 | 0 |
| Attacker USDC delta | — | -1 USDC | -1 wei | **+264.979674 USDC** |
| Attacker WETH delta | — | 0 | -0.599963871029067947 WETH | **+0.066014995445261132 WETH** |

### Vault #2 (same root cause)

At block 26,680,490: `deposit(1000, 0, 0)` (1000 WBTC sat trigger) makes reported totals `(0, 214,291,333,753,142,780)` (hidden `tokensOwed0=246,087` sat, `tokensOwed1=34,604,453,160,301,553` wei). Then `deposit(0, 10 ether, 0)` mints `9,742,681,878,190,283,657` shares; withdrawing all yields **+227,882 WBTC sat (0.00227882 WBTC) +0.032385703865552286 WETH** (~$150.33 at the WBTC/WETH pool price, $44,940.54/WBTC).

## Economics

- Vault #1 PoC capital: 10 USDC + 10 WETH funded (only 1 USDC trigger +1 wei donation + ~0.599964 WETH actually consumed; capital ~$889 at pinned price).
- Gross profit at block 26,680,490 pool price ($1,479.5368/ETH): `264.979674 + 0.066014995445261132 * 1479.5368 = $362.6513`.
- Execution gas in PoC: ~1,736,260 gas for the full sequence (conservative); Ethereum gas price at pinned block ~0.169 gwei, so gas cost <$0.50. **Net >$360.**
- With 10 WETH deposit capital the PoC yielded `+496.033064 USDC +0.121510518962523437 WETH = $675.81` gross; larger capital approaches the full hidden fee value (~$756). No flashloan/oracle/timing gate; only EOA + ~0.6 WETH capital for 3 transactions (a contract cannot be `msg.sender` for `deposit` because of the vault's EOA check).
- Vault #2 profit at pinned price: `0.00227882*$44,940.54 + 0.032385703865552286*$1,479.5368 = $150.33` gross (>$149 net).

## PoC / reproduction

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_12/work/universe-finance/fuzz/test/PoC_UniverseFinance.t.sol`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_12/work/universe-finance/fuzz/evidence/poc_universe_finance.log`
- State evidence: `research/campaigns/remaining-defi-categories/waves/wave_12/work/universe-finance/evidence_state.json`
- Run:
```
cd research/campaigns/remaining-defi-categories/waves/wave_12/work/universe-finance/fuzz
forge test --match-contract PoCUniverseFinanceTest \
  --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26680490 -vv
```
(uses `BLOCKPI_RPC_URL` from the workspace `.env`; all calls are read-only fork simulations, no broadcasts).

## Risks / limits

- Legacy vaults are unverified on Etherscan; behavior was validated directly on the deployed bytecode on a pinned fork (no source/model assumption).
- `deposit`/`withdraw` are EOA-only (`tx.origin == msg.sender`); exploit requires an EOA and two/three sequential transactions; no flashloan same-tx contract path.
- Profit is bounded by hidden pending fees and incumbents' share; no further extraction after fees are distributed. Balanced/rebalanced pools or vaults with already-collected fees are not affected.
- The two legacy vaults are omitted by the DefiLlama adapter's `vaultAddress.json` and are not registered in `UniverseResolver`; this finding is exactly the missing-deployment-family case the lineage sweep is intended to catch.

## Falsifier

A replay at block 26,680,490 of the exact call sequence whose attacker USDC+WETH balance (valued at the pinned Uniswap pool price) is ≤ starting balance after gas, or an on-chain read showing `getTotalAmounts()` includes `tokensOwed0/tokensOwed1` for these vaults after a position touch. Conversely, any transaction on mainnet at/after block 26,680,490 showing `deposit` after a position-touching call minting shares priced on `total0`/`total1` that exclude `tokensOwed` confirms it.
