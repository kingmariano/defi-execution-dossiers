# EXTRACTABLE (confidence MEDIUM) — Polkamarkets `PredictionMarketV3.createMarket` reentrancy drains all market collateral

- **Protocol:** Polkamarkets (V3 PredictionMarketV3, social/land prediction markets; also deployed under the Myriad name)
- **Chains with vulnerable legacy V3 code:** Gnosis (100), Celo (42220), Arbitrum (42161)
- **Status:** EXTRACTABLE, confidence **MEDIUM** — the unprivileged drain is proven on a Gnosis fork, but the drained assets are currently non-transferable social/points tokens with no DEX/cash exit (see Economics/gate). The same bug gives an attacker complete control of all collateral tokens held by the vulnerable PredictionMarketV3 instances and freezes all legitimate user claims.
- **Auditor / wave:** wave 14, agent 9

## Vulnerable deployments and drained collateral

| Chain | Contract | Version / implementation | Collateral held at audit block | Exploit status |
|---|---|---|---|---|
| Gnosis (100), block 49,910,356 | `0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04` | `PredictionMarketV3` (no `nonReentrant` on `createMarket`; no `allowedManagers`) | 10,659,413.59 VOZ; 283,922.90 EPI; 56,513.26 ALPHA; 14,728.39 BEAR; 3,160 TEST; 253,786.36 PCL (paused) | **Proven PoC drains all 5 unpaused tokens (11,017,738.14 tokens)** |
| Gnosis (100) | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | `PredictionMarketV3` | 20,299 VOZTEST | same construction; unverified top-level proof by code-family inspection |
| Celo (42220) | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | `PredictionMarketV3` (2,123 markets, all resolved) | 183,644,386.03 BEED; 434,413,419.04 PCL (`0xc6a603...`, unpaused); 285,657,532.16 PCL (`0x32ec636...`, paused) | same construction; drains unpaused BEED/PCL |
| Arbitrum (42161) | `0x21DFb0a12D77f4e0D2cF9008d0C2643d1e36DA41` | `PredictionMarketV3` (326 markets) | 14,289,642.185064 PTS | same construction; PMV3 has `TRANSFER_ROLE` on PTS so tokens are transferred out of PMV3 |

Non-vulnerable/shared-family contracts checked:

- Celo V3_4 proxy `0x39E66eE6b2ddaf4DEfDEd3038E0162180dbeF340` → implementation `0x537dc41fbb4f9faa4b9d6f8e6c2eb9071274f72b` (`PredictionMarketV3_4`) holds 46.290460 USDT and 185,420,971.39 PTS. It has `nonReentrant` on `createMarket`/`mintAndCreateMarket`/trading/claims and owner-gated `allowedManagers`; the reentrancy is blocked.
- Linea old proxy `0x756cc76895B4b87aE6CFd3cB66F51b97D13131b5` → `0x83d3f4769a19f1b43337888b0290f5473cf508b2` (`PredictionMarketV3_4` old source) holds 1,408.161489 USDC; Linea new proxy `0x39E66e...` → `0x537dc...` holds 9,178.385609 USDC. Both V3_4 versions have `nonReentrant` on `createMarket` and `allowedManagers`; all markets are resolved.
- V2 contracts (Polygon `0x60d795...`, Moonbeam `0xaaC006...`, Moonriver `0x641373...`) use a fixed trusted Realitio address and transfer caller tokens only after `_createMarket` completes; no attacker-controlled Realitio/manager callback. V1 Ethereum `0xc24a...` has a separate double-claim access bug for existing winners (`claimVoidedOutcomeShares` lacks `isMarketVoided`) but no open market with a future close date and no way to acquire outcome shares; not a current extraction path.
- Myriad BSC/Linea/Abstract V3_4 deployments were already audited in wave 9 (`myriad-markets`) and use the same fixed V3_4 implementation; no reentrancy path there.

## Bug

Legacy `PredictionMarketV3._createMarket` sets `marketId = marketIndex`, writes the market metadata, calls the caller-supplied `desc.realitio.askQuestionERC20(...)`, then calls `_addLiquidity(...)`, and only increments `marketIndex` at the end:

```solidity
function _createMarket(CreateMarketDescription memory desc) private returns (uint256) {
    uint256 marketId = marketIndex;
    marketIds.push(marketId);
    Market storage market = markets[marketId];
    ...
    market.token = desc.token;
    ...
    market.resolution.questionId = desc.realitio.askQuestionERC20(...);
    market.resolution.realitio = desc.realitio;
    ...
    market.manager = desc.manager;

    _addLiquidity(marketId, desc.value, desc.distribution);
    emit MarketCreated(...);
    marketIndex = marketIndex + 1;
}
```

`createMarket` has no `nonReentrant`, and neither `desc.realitio` nor `desc.manager` is restricted to an allowlist in legacy V3 (`allowedManagers` was added later in V3_4). During the external call to `desc.realitio.askQuestionERC20`, the attacker reenters `createMarket` with a second description using the **same `marketIndex` / marketId**. The inner call completes with the target token and 1 wei of seed liquidity. When control returns, the outer call writes the remaining resolution fields, calls `_addLiquidity` again on the already-initialized market, and then pulls `desc.value` of the **outer** token (a no-op attacker token) while the market's `token` is still the **inner** target token:

- Inner `createMarket`: target token, value `1 wei`; `market.token = target`, `liquidity = 1`, `liquidityShares[attacker] = 1`, `outcomes[*].available = 1`, `market.balance = 1`, `marketIndex = N + 1`.
- Outer `createMarket` resumes with the attacker's malicious `realitio` returning `bytes32(1)`, writes `resolution.questionId/realitio/manager`, and calls `_addLiquidity(N, targetContractBalance, empty)`. Because `market.liquidity = 1` and both outcome shares are `1`, `poolWeight = 1`, so `liquidityAmount = value * 1 / 1 = value`; `market.balance` becomes `1 + targetBalance`, `liquidityShares[attacker]` becomes `1 + targetBalance`, and the outer `desc.token` (attacker no-op token) is transferred from the attacker with no real value.
- `marketIndex` ends at `N + 2` (one skipped id), and the attacker (who is both `manager` and `realitio` in the outer description) calls `adminResolveMarketOutcome(N, 0)` (manager callback returns true) and `claimLiquidity(N)`. `liquidityPrice = outcome0.available * 1e18 / market.liquidity = 1e18`; claim value is `1 + targetBalance`, equal to the contract's actual target-token balance after the 1 wei seed deposit. The token transfer sends the entire balance to the attacker.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_14/work/polkamarkets/poc/test/PolkamarketsV3Reentrancy.t.sol`
- Config: `research/campaigns/remaining-defi-categories/waves/wave_14/work/polkamarkets/poc/foundry.toml`
- Run:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_14/work/polkamarkets/poc
forge test --fork-url https://rpc.gnosischain.com --fork-block-number 49910356 -vv
```

Result (1 test passed, 12.17s): for each of VOZ/PCL/ALPHA/EPI/BEAR/TEST on `0x503c9f...`, the attacker claims its 1,000 free `claimTokens()` seed (except paused PCL), deposits 1 wei of target token in the inner call, resolves, and claims liquidity. Observed logs:

```
marketId 354 (VOZ):   pm_balance_before 10659413592566277940616458 -> attacker_balance_after 10660413592566277940616458
marketId 356 (EPI):   283922900683034571657852 -> 284922900683034571657852
marketId 358 (ALPHA): 56513262765535487191337 -> 57513262765535487191337
marketId 360 (BEAR):  14728388812055614754652 -> 15728388812055614754652
marketId 362 (TEST):  3160000000000000000000 -> 4160000000000000000000
grand_total_tokens_drained: 11022738144826903614220299 (attacker final balance)
```

The contract `0x503c9f...` holds 0 of those five tokens after each attack. The attacker's gain over its starting balance equals the original contract balance of each token; sum of contract balances drained: `11,017,738.144826903614220299` tokens (11.02M). PCL `0x1997...` is paused on Gnosis (disabled land; `paused()==true`) and remains in the contract.

## Economics / gate

- **Cost:** gas only (on Gnosis); the inner seed is 1 wei of each land token, obtainable permissionlessly from `FantasyERC20.claimTokens()` (every address can claim once; `tokenAmountToClaim = 1000e18`), plus a no-op attacker token for the outer `safeTransferFrom`.
- **Assets taken:** control of all collateral held by vulnerable `PredictionMarketV3` contracts:
  - Gnosis `0x503c9f`: 11,017,738.1448 land tokens (VOZ/EPI/ALPHA/BEAR/TEST) — 5 tokens drained in PoC.
  - Gnosis `0xDcBe79`: 20,299 VOZTEST.
  - Celo `0xDcBe79`: 183,644,386 BEED + 434,413,419 PCL (unpaused).
  - Arbitrum `0x21DFb0`: 14,289,642.185 PTS.
- **Gate — non-transferability/liquidity:**
  - `FantasyERC20` overrides `_transfer` with `require(from == tokenManager || to == tokenManager)`, where `tokenManager` is the PredictionMarketV3 contract. Drained land tokens can only be sent back to PMV3; they cannot be transferred to another EOA, DEX or arbitrary recipient.
  - PTS (Celo `0xd231b41a...`, Arbitrum `0x00343b...` on Arbitrum) is a thirdweb `TokenERC20` restricted by `TRANSFER_ROLE`: `hasRole(TRANSFER_ROLE, address(0)) == false`; role holders are the PredictionMarketV3 plus EOAs `0x222e160f...`/`0xae7bfff7...` (Celo) and `0xd625fc55...`/`0xae7bfff7...` (Arbitrum). A recipient without the role cannot transfer PTS onward. PTS is a season points token; docs state points markets pay nothing in cash.
  - DexScreener returned 0 pairs for all drained tokens and Uniswap V2/V3 factory checks found no pairs for VOZ/PCL/ALPHA/EPI/BEAR/TEST/PTS; there is no on-chain DEX exit at audit time.
  - Therefore immediate realized USD = **$0**; the attacker nevertheless obtains ownership of all collateral tokens and can render all existing users' `claimWinnings`/`claimLiquidity`/`removeLiquidity` token transfers fail (permanent freeze/DoS) until new collateral is supplied. Any future transferability, redemption, listing, or off-chain utility of these land/points tokens makes the drain directly monetizable. Because the exploit is completely unprivileged and removes all user collateral, confidence in the vulnerability is high; confidence in current cash extractability is MEDIUM/LOW. No admin/owner role is required; changing `desc.realitio`/`desc.manager` to attacker contracts is permissionless on legacy V3.

## Risks / residual observations

- Myriad/V3_4 contracts (`0x537dc...`, Linea old `0x83d3...`, BSC, Abstract) have `nonReentrant` and `allowedManagers`; they are not affected. Celo V3_4 holds 46.29 USDT and 185.42M PTS; Linea V3_4 proxies hold 1,408.16 and 9,178.39 USDC; these were checked and are not drainable via this path.
- Manager/factory contracts: legacy Managers `0x537dc...` (Gnosis) and `0x1f021...` (Celo) hold 300,000 POLK and 200,000 POLK respectively (plus factory 0). Their `createLand` has an external `realitioFactory.createInstance(tokenToAnswer)` callback before `token.transferFrom`; reentrancy can call `disableLand` for the newly created land, but the final `token.transferFrom(msg.sender, manager, lockAmount)` pulls the same amount back (POLK `transferFrom` reverts on insufficient balance/allowance), so no net POLK extraction was found. `unlockOffsetFromLand`/`enableLand` are admin-gated and bounded by lockAmount.
- V1 `claimVoidedOutcomeShares` on Ethereum `0xc24a...` lacks the `isMarketVoided` guard (winning holders can claim winnings twice) but there is no open V1 market with a future close date on Ethereum/Moonbeam/Moonriver, and outcome shares are non-transferable internal balances, so an external attacker cannot acquire shares now; residual access-bug only.
- All contracts in scope are explicitly listed in `addresses/polkamarkets.json` and `work/polkamarkets/lineage.json`, including Moonbeam/Moonriver V1/V2 and factory/manager created land tokens.
