# SHPRD — LUSD oracle premium on Arbitrum index vault 963D allows overvalued-LUSD deposit → basket redeem profit (EXTRACTABLE, HIGH)

- **Protocol:** SHPRD (decentralized asset-management / index vaults), `Indexes` category, `farm-leverage` track
- **Slug / queue:** `shprd` · wave 7 agent 8 · queue_rank 315 · primary chain Arbitrum One (42161)
- **Verdict:** **EXTRACTABLE** · **Confidence HIGH** (deterministic fork PoC against deployed vault/share/router bytecode at Arbitrum block **535340873**; positive net even after 50 bp exit fee, AMM fees/slippage and Arbitrum gas)
- **Dossier path:** `extractables/shprd-lusd-oracle-premium-arbitrum.md` (no EX number assigned)
- **Harness:** `research/campaigns/remaining-defi-categories/waves/wave_7/work/shprd/fuzz/test/LusdArb.t.sol` (`test_poc150`) at `--fork-url https://arbitrum-one-rpc.publicnode.com --fork-block-number 535340873`; log in `work/shprd/evidence/poc_run.log`.

## Live address / pinned state

| Role | Address | Pinned state (Arbitrum block 535340873) |
|---|---|---|
| Vulnerable permissionless index vault `SVT-ADPI` ("DeFi Purists Index") | `0x963DB1F54b9C2a72B9441d188BdB9A6A20764117` | Base token `tokens(0)` = LUSD; 5 listed components: LUSD, WETH, UNI, AAVE, CRV |
| Share token | `0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D` | `totalSupply = 407,398,851,365`; share price `51,875,614`; NAV `211,340,657,541` (8-dec USD = **$2,113.40657541**) |
| LUSD token (base) | `0x93b346b6BC2548dA6A1E7d98E9a421B42541425b` | Vault holds `910.367638155353774643` LUSD |
| LUSD/USD Chainlink feed used by vault | `0x0411D28c94d85A36bC72Cb0f875dfA8371D8fFfF` | `getLatestPrice = 102,983,260` (8-dec → **$1.02983260/LUSD**) |
| WETH | `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` | Vault holds `0.286611344190445207` |
| UNI | `0xFa7F8980b0f1E64A2062791cc3b0871572f1F7f0` | Vault holds `110.038304539821501746` |
| CRV | `0x11cDb42B0EB46D95f990BeDD4695A6e3fA034978` | Vault holds `2,056.283581285978181742` |
| AAVE | `0xba5DdD1f9d7F570dc94a51479a000E3BCE967196` | Vault holds `0` |
| Vault factory / beacon / shareLogic / swapAdapter (Arbitrum) | `0xF0EE0b31aAE29f0bEa8Ff806c101377Fc92e4FFA` / `0xb7fCCEd2Aae943F478ccf570c3C10872f4EB9f6d` / `0x939818eFE9C0DDC6F9e4faDCeA46fe0670A04C3a` / `0x3d255Ff4accf858945EBd402aC17f6618f1e6b80` | Vault proxy 849 bytes (code hash `0x78db4f684b5afc7a…`); impl `0x89241E8f00B431E7C6201240BcCB147F80242F03` |
| Camelot v3 LUSD/USDC pool + router | pool `0x3d7412e255c04239285cad57f82220d07d6874b0`; router `0x1F721E2E82F6676FCE4eA07A5958cF098D339e18` | Pool price `1.000536` USDC/LUSD; pool LUSD balance ~158.8 (thin — caps extractable size) |
| Uniswap v3 LUSD/USDC 0.05% pool / router | pool `0x3d18c836be1674e8ecc6906224c3e871a1b3a13f`; router `0xE592427A0AEce92De3Edee1F18E0157C05861564` | Pool LUSD ~54.7; used for UNI/WETH/CRV exits |

**Note on live TVL:** large holder redemptions just before this audit (Ethereum vault `0xE28E…` at block 26678008; Arbitrum KYC vaults at blocks 535320034/535322798) reduced live TVL from the DefiLlama snapshot (~$318k as of the queue) to ~$23k at audit time; the 963D vault's own NAV at the pin is **$2,113.41**. The queue TVL is therefore stale relative to the pinned state.

## Bug

The vault mints shares and values all components using **Chainlink `latestRoundData()` answers as a static USD price**, without a DEX/TWAP cross-check or deviation bound. For vault `0x963D…` the base token is LUSD. At the pinned block the vault's LUSD feed returns **$1.02983260**, while Arbitrum DEX LUSD is trading around **$1.000–1.002** (Camelot v3 pool price `1.000536`, and the PoC buys 149.736673 LUSD for 150 USDC → `$1.001759/LUSD` including pool fee/impact, ~2.73% below the oracle). Other components (WETH/UNI/CRV) trade close to their oracle prices. Because the base token is the overvalued component:

1. Buy LUSD cheaply on Arbitrum DEXs.
2. Call permissionless `deposit(_baseTokenAmountIn, new bytes[](0))`; shares are minted at the inflated oracle value (`$1.02983` per LUSD), so depositor receives more share value than the market cost of the LUSD.
3. Wait the vault lock (`minSecurityTime`/reentrancy lock; PoC warps 1,000 s — `TimeLock`/minimum lock only, no admin role).
4. Call permissionless `redeemEach(shares)`; receive pro-rata LUSD/WETH/UNI/CRV (exit fee 50 bps deducted in shares/assets).
5. Sell the received tokens on Arbitrum DEXs (Camelot v3 LUSD→USDC; Uniswap v3 WETH/UNI→USDC and CRV→WETH→USDC). Cash proceeds exceed the USDC spent on buying LUSD despite 50 bp exit fee and AMM fees.

The bug is an **oracle/NAV pricing mismatch (`FARM-10`/`FARM-14`, `U-06`)**, not a share-arithmetic or reentrancy bug: share minting, burning and pro-rata accounting are internally consistent; the share price is simply based on a stale/off-market LUSD oracle. Other public vaults were checked at their oracle/DEX prices; `0x963D…` is the affected vault because it is the only public vault with LUSD as base token and a material oracle premium.

## Fork-executed path (deployed code, Arbitrum block 535340873)

Run: `cd research/campaigns/remaining-defi-categories/waves/wave_7/work/shprd/fuzz && forge test --match-path test/LusdArb.t.sol --match-test test_poc150 --fork-url https://arbitrum-one-rpc.publicnode.com --fork-block-number 535340873 -vv`.

`test_poc150` deals the attacker 150 USDC (fork-only starting capital; no privileged state changes), then executes real external calls against mainnet-fork contracts at the pinned block. Actual logs (`work/shprd/evidence/poc_run.log`):

- Pre-state: `NAV = 211,340,657,541` (8d), share price `51,875,614`, share supply `407,398,851,365`, Chainlink LUSD/USD `102,983,260` ($1.0298326), vault holdings LUSD `910.367638155353774643`, WETH `0.286611344190445207`, UNI `110.038304539821501746`, CRV `2056.283581285978181742`.
- Step 1: `CamelotRouter.exactInputSingle(USDC→LUSD, 150e6)` → **149.736673314772934453 LUSD**.
- Step 2: `LUSD.approve(vault, max)`; `vault.deposit(149736673314772934453, [])` → **29,725,663,809 shares** minted; attacker LUSD balance 0.
- Step 3: warp 1,000 s; `SHARE.approve(vault, max)`; `vault.redeemEach(29725663809)` → received:
  - `71.729545598524269730 LUSD`
  - `0.019392904320569027 WETH`
  - `7.445491446146097389 UNI`
  - `139.133748737239940613 CRV`
- Step 4 proceeds: LUSD→USDC via Camelot `71.810823`; WETH→USDC fee 500 `28.821810`; UNI→USDC fee 3000 `32.367603`; CRV→WETH fee 3000 then WETH→USDC fee 500 `17.871665` USDC.
- **Final attacker USDC = 150.871901 USDC vs 150.000000 start → profit 0.871901 USDC (58.1 bps on capital) after all DEX fees, pool price impact, and the vault's 50 bp exit fee.** Test PASS (gas measured inside path `2,594,276`; forge test gas `3,149,320`).

A 6-size boundary sweep (`test_sizes`) at an earlier block near the pin showed positive profit at every size tested (10/50/100/150/200/300 USDC spend; best ~1.0 USDC on ~150–200 USDC; sizes >~157 USDC are capped by Camelot's available LUSD and the router refunds unused input). The 50 bp exit fee limits optimal size: larger deposits increase fee leakage faster than oracle spread gain.

## Economics and gate

- **Gross profit at pin:** `0.871901 USDC` on a 150 USDC cycle (0.581%).
- **Gas:** Arbitrum gas price at the pin ~`20,000,000 wei` (0.020 gwei); measured exploit path `2,594,276` gas → `0.00005188552 ETH`; at ETH `$1,491.50` (DefiLlama/CoinGecko at timestamp) ≈ **$0.0774**. Arbitrum L1-data component estimated via NodeInterface `gasEstimateL1Component` is <$0.01 for KB-scale calldata. Intrinsic tx/calldata overhead (one bundled attacker contract or a few approvals) adds only ~$0.01–0.05.
- **Net:** approximately **+$0.78–0.80 per 150 USDC cycle** at pin gas; positive with a >10× gas margin. No flash loan is required (own 150 USDC); capital lockup is the 1,000 s PoC lock (16.7 min; actual vault `minSecurityTime = 0`/minimum lock configurable, PoC warps 1,000 s).
- **Trigger/gate:** anyone can call `deposit` and `redeemEach` on permissionless vault 963D (`paused == false`); no whitelist/KYC role required for 963D. Profit is **capped by thin Arbitrum LUSD liquidity**: Camelot v3 holds ~158 LUSD and Uniswap v3 ~55 LUSD (Camelot v2 ~79 LUSD; other Arbitrum pools hold dust), so the extractable value is a few USDC per liquidity sweep rather than a large TVL fraction. The vault's `maxAmountDeposit`/`maxAUM` are not the binding limit at these sizes.
- **Repeatability:** each cycle converts cheap LUSD into the vault's WETH/UNI/CRV and removes LUSD from DEX pools; profit declines as LUSD pool price converges to the oracle. At the pinned state it is real and executable.
- **Other vaults:** 963D is the only public vault with LUSD base token and a material oracle/DEX premium. Public ETH `0xE28E…` and Arb `0xAA25/0x1F76/0x906C` base tokens (USDT/USDC) trade at/above their oracle values relative to their baskets, so the same direction loses; KYC/whitelist vaults (Arb `0x8736/0x389D/0x555D`, all BSC vaults) revert unprivileged deposits; ETH `0xe092` is dead (0 supply).

## Risks / caveats

- Profit is small in absolute terms and bounded by Arbitrum LUSD DEX depth; LUSD price could converge before execution or a large gas spike could reduce/erase net margin. PoC uses actual DEX routes and block-pinned state; no assumption of a manipulated feed.
- The Chainlink LUSD/USD answer is fresh enough to pass the vault's staleness check (updatedAt within heartbeat; at the pin `102,983,260`), so the feed is not stale in the protocol's own check — it is simply a premium to Arbitrum DEX price (LUSD trades below its global/mainnet price on Arbitrum's thin pools).
- If the vault's strategist rebalances or the feed updates to the DEX price, the spread closes; finding is state/time-dependent but reproducible at the pinned block.
- No admin/privileged role is used. Attacker path uses only public `deposit`, `redeemEach`, standard ERC20 approvals and public DEX routers.

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_7/work/shprd/fuzz/` (`foundry.toml`, `test/LusdArb.t.sol`; forge-std in `lib/`).
- Command: `cd research/campaigns/remaining-defi-categories/waves/wave_7/work/shprd/fuzz && forge test --match-path test/LusdArb.t.sol --match-test test_poc150 --fork-url https://arbitrum-one-rpc.publicnode.com --fork-block-number 535340873 -vv` → PASS, profit `871901` raw USDC.
- Evidence log: `work/shprd/evidence/poc_run.log`.
- Address inventory / lineage: `addresses/shprd.json`; full factory/beacon/manager/helper lineage in the result JSON `address_discovery.lineage`.
