# Chamber Vaults — first deposit into a zero-supply vault ignores pre-existing NAV and captures stranded assets (EXTRACTABLE, LOW/MEDIUM economic value)

- **Protocol:** Chamber Vaults (formerly dHEDGE V2), `PoolFactory`/`PoolLogic` deployed vaults; `Indexes` category, `farm-leverage` track
- **Slug / queue:** `chamber-vaults` · wave 3 agent 21 · queue_rank 141
- **Verdict:** **EXTRACTABLE** · **Confidence MEDIUM** (bug and path fork-proven on deployed Optimism bytecode at pinned block; profit is dust: ~$0.00443 gross / ~$0.003 net after gas; only 4 public affected vaults exist, total public stranded value ≈ $0.0235 gross; most are gas-negative, only Optimism DNY5 is net positive)
- **Chains:** Optimism mainnet chain id 10 (finding); same zero-supply family exists on Ethereum/Polygon/Arbitrum but their public instances are gas-negative; 5 private zero-supply vaults (incl. Arbitrum `0xb0db...` with $26.73) are not reachable unprivileged (no NFT membership, private=true, manager EOA not attacker)
- **Dossier path:** `extractables/chamber-vaults-zero-supply-first-deposit.md` (no EX number assigned)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_3/work/chamber-vaults/fuzz/test/ChamberPoC.t.sol` (Foundry, fork Optimism block **161112903**)

## Live addresses and pinned state

| Role | Address | Pinned value (Optimism block 161112903, ts 1797824583) |
|---|---|---|
| Vault proxy (DNY5) | `0xa5d8b370578f9e9eeb9cf7b7fad6cd5ab7d99a64` | `totalSupply = 0`; `poolManagerLogic = 0x1107d9c38f053bd3d4246b06a33afca012216231`; `totalFundValue = 4,431,161,024,667,075` wei ($0.004431161024667075); `manager = 0x51150f973c2b0537642f5ae8911a49567598808f`; `privatePool = false`; entry/exit/performance/management fees = 0 |
| Vault implementation / factory | PoolLogic `0x692e5fb516d24724884ca1719bcc379bb5c51b66`; factory `0x5e61a079A178f0E5784107a4963baAe0c5a680c6` | PoolLogic size 22,926 bytes; code hash `0xb226af6e...` (Ethereum/Arbitrum/Optimism same source, 7-chain scan clusters); VMC `0xfc8d50aadcc21e9042c1fcd346e8f90e00a64c85` |
| Vault holdings | Aave v3 aWstETH `0xc45a479877e1e9dfe9fcd4056c699575a1045daa` balance of vault = `2,345,314,714,706` (matches wstETH underlying at rate $1889.36734) | wstETH `0x1f32b1c2345538c0c6f582fcb022739c4a194ebb`; value = 2.345314714706e-6 × 1889.36734 = **$0.004431161024667075** |
| Vault supported assets | Aave v3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (type 8, guard `AaveLendingPoolAssetGuard`), wstETH, USDC `0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85` (deposit asset) | 3 rows required in `ComplexAsset[]`; `minDepositUSD = 0`; exit cooldown 86,400 s |
| Other public zero-supply vaults | Ethereum `0x556339582c78279e4285583c3792e93fa34f1e5e` ($0.00454, Ondo AMD/INTC dust, gas > profit); Polygon `0x130092237aee93b409521f78ed70c63b63793447` ($0.01327, perf 10%, gas 275 gwei → negative); Polygon `0x2a42d16256c0393e1fa0892a7b56325357376830` ($0.001256, WPOL dust, gas negative) | 4 public instances total gross $0.0235; only Optimism DNY5 positive net |
| Private zero-supply vaults | Optimism `0x9f70...` $0.00183; Ethereum `0x5763...` $0.00717, `0x9f64...` $0.00314; Arbitrum `0xb0db2aa2e4f4f5f3efdaf42f144efbade52ea9be` $26.7278, `0xbc23...` $0.000082 | all `privatePool=true`; `isMemberAllowed(attacker)=0`; `nftMembershipCollectionAddress=0` on `0xb0db...`; manager EOA; no unprivileged deposit path |

## Bug

`PoolLogicLib._buildLiquidityMintTo` (deployed PoolLogic implementation, lines ~130-180) computes first-deposit shares as:

```solidity
liquidityMintTo.recipient = _totalSupply > 0
    ? _depositValue.mul(_totalSupply).div(_totalValue)
    : _depositValue;
```

When `_totalSupply == 0` the code assumes `_totalValue == 0` and mints `recipient = depositValue` (18-decimal USD value) without checking or capitalising the vault's pre-existing `_totalValue`. `_mintManagerFee` also short-circuits to `(0,0)` when `_tokenSupply == 0`, so pre-existing NAV is not fee-diluted at deposit. The depositor therefore becomes the sole shareholder (100% of `totalSupply`) for a dust deposit and, after the 24h exit cooldown, can withdraw the entire pre-existing NAV (plus their deposit principal) via the normal `withdraw` path. The path is an ordinary unprivileged deposit/withdraw; the `ValueManipulationCheck` value check is skipped for vaults with `fundValue <= 1e18` (this vault is ~$0.00443), and its operation-type check only blocks mixing deposit/withdraw in one transaction — waiting 24h satisfies cooldown (`lastExitCooldown = 86400`, `lastDeposit < block.timestamp`) and crosses transactions.

Affected live family: our full 7-chain V2 scan found **9 vaults with `totalSupply == 0` and `totalFundValue > 0`**; 4 are public (`privatePool=false`) and 5 private. The public dust is the extractable set under current gas. (The separate legacy V1 family has no deposit function and cannot be attacked this way; V1 pools are withdraw-only.)

## Fork-executed path (deployed code, Optimism block 161112903)

Test `test_zeroSupplyCapture` in `work/chamber-vaults/fuzz/test/ChamberPoC.t.sol` forks Optimism at **161112903** and calls the real deployed DNY5 proxy (deployed PoolLogic bytecode via factory `getLogic(2)`):

1. **Before:** `vault.totalSupply() == 0`; `PML.totalFundValue() == 4,431,161,024,667,075` wei ($0.004431161024667075); vault holds `0` wstETH directly and `2,345,314,714,706` aWstETH in Aave; attacker has 0 USDC.
2. **Funding (fork only):** `vm.prank` the aUSDC reserve contract (holds 1,688,125.686096 USDC) transfers **1 micro-USDC** (`1` unit) to attacker; this is test capital sourcing only (no privileged state change).
3. **Deposit:** attacker approves vault and calls `vault.deposit(USDC, 1)`. `_totalSupply==0` → `computeLiquidityMintTo` returns `recipient = depositValue` without adding pre-existing NAV. The USDC aggregator answer at the pin is `99,988,522` (8d, $0.99988522), so `depositValue = 999,885,220,000` 18-dec USD and **`999,885,220,000` shares** are minted (>=100,000 minimum); `vault.totalSupply() == 999,885,220,000`; attacker USDC balance 0. `lastDeposit = block.timestamp`, `lastExitCooldown = 86400`.
4. **Cooldown:** `vm.warp(block.timestamp + 86401)`; `getExitRemainingCooldown(attacker) == 0`, `lastDeposit < block.timestamp`. Because the fork is pinned, `_refreshFeeds()` simulates normal oracle heartbeats during the 24h wait: it `vm.mockCall`s each supported asset's price aggregator (`0x16a9...` USDC, `0x698B...` wstETH, `0xfeDA...` Aave pool) to return its last on-chain answer with `updatedAt = block.timestamp` (no price change). Without this, the pinned USDC feed (7.7h old at the pin) exceeds AssetHandler's 90,000s `chainlinkTimeout` after the warp and reverts "Chainlink price expired"; on a live chain the feed updates within its heartbeat.
5. **Withdraw:** attacker calls `vault.withdraw(999,885,220,000)` (PoolLogic builds the asset list itself). `_mintManagerFee` is 0 (perf/manager fees 0); `toBurn = 999,885,220,000`, supply 0. Aave guard's no-debt branch `_withdrawAndTransfer` executes `AavePool.withdraw(wstETH, 2,345,314,714,706, vault)` then `wstETH.transfer(attacker, 2,345,314,714,706)`; ERC20 guard returns the 1 micro-USDC deposit to attacker. `vault.totalSupply() == 0` after.
6. **Measured result (actual run):** `test_zeroSupplyCapture` **PASS** (gas 2,254,957); log: `preexisting totalFundValue = 4,431,161,024,667,075`, `shares minted = 999,885,220,000`, `wstETH gained = 2,345,314,714,706`, `vault totalSupply after = 0`. Attacker spends 1 micro-USDC, gets 1 micro-USDC back **plus 2,345,314,714,706 wei wstETH = $0.004431161024667075** (pre-existing TVL); vault emptied. `testFuzz_zeroSupplyCaptureBounded(uint256 depUnits)` **PASS (runs: 1,000, μ 2,180,623 gas)** over 1..1,000,000 micro-USDC on the same fork, asserting principal is returned exactly, wstETH captured >0 and bounded by pre-existing value, supply ends 0.

Exact logs: `work/chamber-vaults/fuzz/poc_run.log` (PASS) and `work/chamber-vaults/fuzz/fuzz_run.log` (PASS, 1000 runs).

## Economics and gate

- **Gross extraction:** `$0.00443116` per public vault, once per vault until supply is non-zero (deposit permanently sets supply; capturing vault requires being first supply). Public gross across all chains = `$0.02353`; only DNY5 (Optimism) is net-positive.
- **Capital:** 1 micro-USDC deposit (returned), locked 86,400 s; no flash loan; no bridging (Optimism native); no slippage (Aave withdraw exact collateral, no swap; empty complex data); no fee (entry/exit/performance/manager all 0 on DNY5; other public vaults with performance fee lose 5–10% of uplift to manager/DAO).
- **Gas:** Optimism at pinned block gasPrice `1,038,606` wei (0.00104 gwei); the PoC/fuzz path consumes ~2.18–2.26M gas including test/mocking overhead → ~2.3e12 wei ≈ **$0.0000034** at ETH ~$1,505; sampled `GasPriceOracle.getL1Fee` for calldata is ~8.1e8 wei (negligible). Even with a large conservative margin for L1 data fee and two txs, total gas is **<< $0.001**; net ≈ **+$0.003–0.004 positive**.
- **Trigger/gate:** anyone can deposit 1 micro-USDC into a public zero-supply vault with pre-existing value; must wait 24h exit cooldown; vault must be public (`privatePool=false`) and have `totalSupply==0` with non-zero `totalFundValue`. No admin/manager role, no permission, no victim action.
- **Other instances:** Ethereum gas 53.7 gwei × ~400k gas ≈ $24 >> $0.0045; Polygon gas 275 gwei × ~350k gas ≈ 0.096 POL > $0.012; Arbitrum $26.73 private vault inaccessible (private + no NFT membership); private Optimism/Ethereum/Arbitrum dust inaccessible. Thus this is a dust-value, proof-of-bug extraction rather than an economically material drain; confidence MEDIUM (fork path proven; net positive solely because Optimism gas is negligible).

## Risks / caveats

- Profit is dust ($0.003–0.004 net) and cannot be amplified: vault supply becomes non-zero after first deposit; no repeat on same vault. Only 4 public zero-supply vaults exist in full 3,443-vault 7-chain inventory; total public gross ~$0.0235.
- ETH/POL price or Optimism L1 base fee spike can make even DNY5 break-even; pinned-block math shows positive net at current gas.
- DNY5's pre-existing asset is an Aave v3 aWstETH position (no debt); if Aave withdraw reverts or reserve is frozen, path reverts (currently active at pinned block; PoC executes). The 24h cooldown and token-rate drift alter USD value slightly.
- Private zero-supply vault `0xb0db...` ($26.73) is not reachable without membership/manager role; if a manager whitelists attacker or a membership NFT is created/price drops, the same bug applies with larger value.
- This finding does not affect the other 3,434 V2 vaults with `totalSupply > 0`; round-trip deposit/withdraw on non-zero vaults preserves share price under normal accounting (see classes/matrix notes and 19-row audit).

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_3/work/chamber-vaults/fuzz/` (`foundry.toml`, `test/ChamberPoC.t.sol`; forge-std in `lib/`).
- Command: `cd research/campaigns/remaining-defi-categories/waves/wave_3/work/chamber-vaults/fuzz && forge test --match-test test_zeroSupplyCapture -vv --jobs 1` (RPC `https://mainnet.optimism.io`, fork block 161112903).
- Also run `forge test --match-test testFuzz_zeroSupplyCaptureBounded --fuzz-runs 1000 -vv --jobs 1` (PASS, 1000 runs).
- Address set/lineage: `research/campaigns/remaining-defi-categories/addresses/chamber-vaults.json`; full vault inventory: `work/chamber-vaults/recon/inv_*.json`, `v1_funds_inventory.json`.
