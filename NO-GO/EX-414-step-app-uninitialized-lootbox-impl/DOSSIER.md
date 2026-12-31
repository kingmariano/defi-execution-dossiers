# Step App — uninitialized Lootbox implementation `0x3760…` lets anyone seize `DEFAULT_ADMIN_ROLE` and withdraw 11,505.673 FITFI

**Detection:** verified on an Avalanche C-Chain mainnet fork at block **104,399,056** (`https://api.avax.network/ext/bc/C/rpc`, chain id 43114; snapshot 2026-12-29)
**Protocol:** Step App (DefiLlama `Services`, `services-tools` track; queue/audit rank 3153; Twitter `stepapp_`; FITFI move-to-earn token)
**Chains:** Avalanche C-Chain (live), BNB Smart Chain (ChainPort bridged AnyswapV6ERC20 FITFI only); Step Network (Avalanche subnet chain id 1234) is dead/unreadable and excluded.

## Primary contracts (Avalanche C-Chain, chain id 43114)

- **Value-bearing vulnerable implementation:** `0x3760aDa83600ee9D3A59F92F0362EBD9116e3236` — Step App Lootbox implementation deployed by Step App owner/deployer `0xEF9407e0c2D14a2Af019925C6A92949a40e65923` at block **92,795,168** (tx `0xb07281cb307a6d32abb0988742d4d418fa1ecd2547b8a23694034cabfe5b2f56`), bytecode **9,206 B**, runtime codehash `0x2dafb932c56901e861c01078e122672041786f743993e6a3ed2788fa00017954`.
  - `initialize(address)` is `initializer`-guarded; implementation storage is untouched: storage slot `0x00` = `0x00` (not initialized), slot `0xfb` (`lootbox()`) = `0x0`, `hasRole(DEFAULT_ADMIN_ROLE, attacker)` = false, `hasRole(DEFAULT_ADMIN_ROLE, 0xEF94…)` = false.
  - Holds **11,505,673,000,000,000,000,000 FITFI wei = 11,505.673 FITFI** at block 104,399,056 (23 incoming FITFI transfers Dec 2022, tokentx; balance unchanged at snapshot).
  - The new implementation adds `withdraw(address token, uint256 amount)` (selector `0xf3fef3a3`) which requires `hasRole(DEFAULT_ADMIN_ROLE, msg.sender)` and calls `IERC20(token).transfer(msg.sender, amount)` (return value ignored).
- **Lootbox proxy:** `0x2df7ac4F161c948960A1eECCC6aB51562200b2bf` — `TransparentUpgradeableProxy`, admin `0x68b2dFC494362AAE300F2C401019205d8960226b` (`ProxyAdmin` owned by `0xEF94…`), implementation upgraded from old `0xfbd1128389a49fED21d49d8c21D2C8C25E8044bD` to `0x3760…` at block **92,795,174** (tx `0xe3298b167c3df340d1659dd0c3bbb5fe6b8c079000a97bc938dcde3885fe9d38`). Proxy was initialized at deployment with `initialize(address(0))` (`lootbox() == 0`, slot 0 = 1, roles granted to `0xEF94…` only). Proxy holds **495,300 FITFI**, owner withdrew 40,286,423.197448 FITFI on 2026-08-14 (block 92,795,438) to `0xd0af…`; only `DEFAULT_ADMIN_ROLE` can call `withdraw`, so proxy residual is **not** unprivileged-extractable.
- **FITFI token:** `0x714f020C54cc9D104B6F4f6998C63ce2a31D1888` — `StepAppToken` (solc 0.8.7, OZ ERC20Burnable + ERC20VotesComp + Permit), supply 4.6B, no owner/mint path; SlowMist audited (FITFI/Staking/StepEx PDFs in `step-app-fi/step-audits`).
- **Step App staking proxy:** `0x66f163d0b18b7A1A6a710eeB80738b389b2D26d5` (`Staked STEP.APP` / stFITFI), proxy admin `0x221fb058c1162435A7A3d4618799c5b78dA138cb` (owner `0x379c…`), upgraded to implementation `0x881c206fe0C238F76C64EDaD2b3385Af4BD47016` at block 79,164,901 and then owner withdrew 157,205,614.999 FITFI from it on 2026-02-27 (block 79,165,195), leaving 0 FITFI backing 157,205,614.999 stFITFI supply (privileged insolvency/rug, not unprivileged; see notes). It holds 53.311879 USDC; owner-only `withdraw`.
- **Other value holders mapped and excluded:** `0x68b2…` ProxyAdmin holds 6,077.738 FITFI (no sweep function; stuck); 10 StepApp MerkleDistributors (`0xce3688…` 20,153.21; `0x3990…` 307.45; `0xffab…` 14.19; `0x250a…` 260.31; `0x52af…` 174.66; `0x43ae…` 44.86; `0xbf0d…` 9.41; `0xb287…` 143.11; `0xb0ff…` 768.28; `0x0be6…` 1,034.13 FITFI) — FITFI accidentally sent to old ERC-1155 lootbox distributors (`withdrawTokens` only supports ERC-1155 or is owner-only; `0x0be6…` paused FITFI distributor `withdrawTokens(address,uint256)` onlyOwner); no unprivileged sweep/claim proof exists.
- **Lineage:** 35 Avalanche contract creations from 3 EOAs (`0x011D…` 1 token, `0x379c…` 30 staking/lootbox/distributor/implementation contracts, `0xEF94…` 4 ProxyAdmin/Lootbox contracts) + BSC ChainPort wrapper `0x7588DF009C3d82378Be6ab81F2108fa963c10fc8` (third-party). Step Network chain 1234 dead (`rpc.step.network` NXDOMAIN, `stepscan.io` → `1234.snowtrace.io` Cloudflare 403, StepExFactory/Router have no code on Avalanche/BSC, DefiLlama TVL $0).

## Bug

`0x3760aDa8…` is an **uninitialized implementation contract** that holds real FITFI and exposes its own `initialize(address)` plus the newly added `withdraw(address,uint256)`.

The implementation's `initialize` is only guarded by OpenZeppelin's `initializer` modifier, which reads the **implementation's own storage slot 0** (zero). It sets `lootbox = arg`, then grants `DEFAULT_ADMIN_ROLE` (`0x00`) and operator role (`0x97240bb2…`) to `msg.sender`. Because the Step App owner deployed it as the new implementation for proxy `0x2df7…` and then called `ProxyAdmin.upgrade(proxy, impl)` without ever initializing the implementation contract itself, any external actor can call `initialize(address(0))` directly on `0x3760…` and become its `DEFAULT_ADMIN_ROLE`. They can then call `withdraw(FITFI, balance)` on `0x3760…`, which sends the implementation's entire FITFI balance to `msg.sender` via `IERC20(FITFI).transfer`.

This is the classic "uninitialized implementation" authority takeover (U-01 / U-12 / SVC-09): the proxy `0x2df7…` has its own initialized storage and cannot be re-initialized, but the implementation address is a live contract with independent storage, holds 11,505.673 FITFI, and the new implementation adds a direct `DEFAULT_ADMIN_ROLE`-gated ERC-20 sweep.

## Attack path (unprivileged, no capital beyond gas)

1. EOA attacker `A` calls `0x3760aDa8….initialize(address(0))` (or any address). The initializer sees slot 0 = 0, sets `lootbox = arg`, grants `DEFAULT_ADMIN_ROLE` and operator role to `A`, and marks initialized.
2. `A` calls `0x3760aDa8….withdraw(0x714f020C54cc9D104B6F4f6998C63ce2a31D1888, 11505673000000000000000)`.
3. The implementation checks `hasRole(0x00, A)` (true) and executes `FITFI.transfer(A, 11,505.673 FITFI)`. (A can execute both calls atomically via a helper contract/two txs; no signature/role/ownership/allowlist gate.)
4. `A` receives all 11,505.673 FITFI held by the implementation; the implementation balance becomes 0.

## Before / after state (pinned Avalanche block 104,399,056)

| Contract / account | Before | After attack | Attacker delta |
|---|---:|---:|---:|
| Lootbox impl `0x3760…` FITFI | `11,505,673,000,000,000,000,000` wei (11,505.673 FITFI) | `0` | — |
| Lootbox impl slot `0x00` | `0x00` (uninitialized) | `0x01` (initialized) | — |
| Lootbox impl slot `0xfb` (`lootbox()`) | `0x0` | `0x0` (arg) | — |
| Attacker FITFI | `0` | `11,505,673,000,000,000,000,000` wei (11,505.673 FITFI) | **+11,505.673 FITFI** |
| `hasRole(DEFAULT_ADMIN_ROLE, attacker)` on impl | `false` | `true` | — |

Evidence: `research/campaigns/remaining-defi-categories/waves/wave_64/work/step-app/evidence/{pinned_state.json,inventory_lineage.json}`.

## Economics

- **Gross value:** 11,505.673 FITFI.
  - CoinGecko spot price at snapshot: **$0.000632/FITFI** → gross **$7.2716**.
  - DefiLlama mcap $2,907,211 ÷ ~2.36B circulating FITFI ≈ **$0.00123/FITFI** → gross ≈ **$14.15**.
  - Caveat: the only Avalanche DEX pool returned by DexScreener is a thin Pangolin FITFI/WAVAX pool (~$113 liquidity; last price $8.66e-7/FITFI), so immediate Avalanche-DEX liquidation at CoinGecko/DefiLlama marks may not realize full value; FITFI is also bridged to BSC (`0x7588…`), and the asset is an ERC-20 token. At the CoinGecko price even a several-hundred-× slippage/illiquidity haircut is not reached; the main path is sell on BSC/DEX or bridge/OTC.
- **Gas:** Avalanche C-Chain `eth_gasPrice` at snapshot = `20,000,000,150` wei (20 gwei-equivalent units). Forge PoC used `218,016` gas (two calls, conservative; a single helper tx is cheaper) → `0.00436 AVAX` = **$0.0240** at AVAX $5.51. A real two-tx attack is ~0.002–0.005 AVAX; a helper contract is ~0.0002 AVAX.
- **Net:** **+$7.2476** at CoinGecko price after gas (or ~$14.13 at DefiLlama mcap; even at the thin-pool price gross is ~$0.01, at/around gas — liquidity is the only economic caveat). No flash loan, capital lockup, oracle, whitelist, or privileged role required. The uninitialized implementation is a one-shot; first caller takes the balance.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_64/work/step-app/fuzz/test/StepAppUninitializedImpl.t.sol`
- Config: `.../work/step-app/fuzz/foundry.toml` (solc 0.8.26; forge-std vendored)
- Run: `cd research/campaigns/remaining-defi-categories/waves/wave_64/work/step-app/fuzz && AVAX_RPC=https://api.avax.network/ext/bc/C/rpc forge test --match-test "test_uninitialized_impl_drain|testFuzz_withdraw_up_to_balance" -vv`
- Result at pinned block 104,399,056: **2/2 PASS** (0.83 s):
  - `test_uninitialized_impl_drain` — PASS; logs `attacker_fitfi_gain: 11505673000000000000000`; asserts impl balance = 0, attacker balance = 11,505.673 FITFI, initializer starts with slot 0 = 0 and no roles.
  - `testFuzz_withdraw_up_to_balance(uint256)` — PASS, **1,000 fuzz runs**: any amount in `[1, implBalance]` can be withdrawn after initialization, with impl decrease == attacker gain.
- Log: `.../work/step-app/evidence/forge-poc.log`. Pinned RPC state snapshot: `.../work/step-app/evidence/pinned_state.json`.
- Read-only; no mainnet broadcast, no private key.

## Risks, limitations and side notes

- **Value only at implementation address:** the Lootbox proxy `0x2df7…` itself holds 495,300 FITFI but is already initialized and its admin is the Step App owner EOA `0xEF94…`; `withdraw` there is not unprivileged. The 20,153+ FITFI on MerkleDistributor `0xce3688…` and sisters is stuck/owner-only (`withdrawTokens` only supports ERC-1155 on old impl, and newer `0x0be6…` is paused + onlyOwner). We could not find an unprivileged path on those balances; they are not part of this finding.
- **Staking insolvency (privileged):** Avalanche StepAppStaking `0x66f163…` holds **0 FITFI** against **157,205,614.999 stFITFI** supply after owner `0x379c…` upgraded to implementation `0x881c206f…` (block 79,164,901) and withdrew 157,205,614.999 FITFI (block 79,165,195). This is an owner-key rug/insolvency and unbacked stFITFI, not an unprivileged extraction (the contract also holds 53.31 USDC, owner-only `withdraw`). `stFITFI` holders cannot redeem; do not treat stFITFI as backed.
- **Step Network dead:** chain id 1234 (rpc.step.network/stepscan.io/bridge.step.network) is NXDOMAIN/Cloudflare 403; DefiLlama lists Step App only under Avalanche with TVL 0. StepExFactory/Router addresses in the SlowMist StepEx audit exist only on the dead Step Network and have no runtime code on Avalanche/BSC; they are excluded as dead-chain, not claimed safe.
- **Falsifier:** The EXTRACTABLE verdict is overturned if at Avalanche block 104,399,056 (or live chain state) implementation `0x3760…` has nonzero storage slot `0x00` / initialized role for any party other than itself, or `FITFI.balanceOf(0x3760…) == 0`, or `initialize(address(0))` followed by `withdraw(FITFI, balance)` reverts or does not increase the caller's FITFI balance by the implementation's full balance, or the runtime codehash at `0x3760…` differs from `0x2dafb932c56901e861c01078e122672041786f743993e6a3ed2788fa00017954`.
