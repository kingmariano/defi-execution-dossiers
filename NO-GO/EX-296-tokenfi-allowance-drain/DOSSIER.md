# TokenFi — arbitrary-user `processPayment` drains standing ERC-20 allowances

**Protocol:** TokenFi (`tokenfi`) · **Wave 39 / Agent 25** · **Track:** `farm-leverage` (Farm)
**Chains:** BNB Smart Chain (primary exploit chain, chain id 56); Ethereum (same deployment family, no PaymentModuleFacet in the active ETH diamond)
**Pinned block used for PoC:** BSC **141930200**
**Verdict:** `EXTRACTABLE` · confidence `HIGH` (conditional on victim balance/allowance; see Economics)

## 1. Addresses

| Contract | Chain | Address |
|---|---|---|
| TokenFi App Diamond | BSC (and ETH/Base/Arb/opBNB/Linea) | `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` |
| `PaymentModuleFacet` (active facet) | BSC (diamond facet) | `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` |
| `PlatformModuleFacet` | BSC | `0xe03e3357DFc3487f5D1A54cF4aEdc9a8320E61FB` |
| `TokenLauncherFactoryFacet` | BSC | `0x66FdF960785Ee07A4Fb60b970B6fa43Dd5AbFAaB` |
| TOKEN (T1, 9 decimals) | BSC / ETH | `0x4507cEf57C46789eF8d1a19EA45f4216bae2B528` |
| USDT (Binance-Peg BSC-USD, 18 dec) | BSC | `0x55d398326f99059fF775485246999027B3197955` |
| Core TokenLauncher platform id | BSC | `0xca16e7727e34eddfd016efc2c74be18308b7e9d9c361f0e67d4167ec00bcb635` |
| Core LaunchPad platform id | BSC | `0xcbbe52ad06f54cbd8646ee87690412c5248c34ad7630dd59a32a0d6469233793` |

Evidence: `addresses/tokenfi.json`, diamond `facets()` loupe at block 141930200, Etherscan V2 verified sources, `work/tokenfi/evidence/tokenfi_state.json`, `tokenfi_allowances.json`, `tokenfi_payments.json`.

## 2. Bug

`PaymentModuleFacet.processPayment(ProcessPaymentInput input)` (source lines 128-194, verified facet `0xeAcD...`) trusts a caller-supplied `input.user` as the ERC-20 payer and a caller-supplied `input.referrer` as the referral recipient:

```solidity
// PaymentModuleFacet.sol
IPaymentModule.AcceptedToken memory acceptedToken = ds.acceptedTokenByAddress[input.tokenAddress];
IPlatformModule.Platform memory platform = IPlatformModule(address(this)).getPlatformById(input.platformId);
...
if (acceptedToken.tokenType == IPaymentModule.PaymentMethod.USD) {
    IERC20(ds.usdToken).safeTransferFrom(input.user, address(this), usdPrice);   // arbitrary input.user
} else if (acceptedToken.tokenType == IPaymentModule.PaymentMethod.ALTCOIN) {
    paymentAmount = _processTokenPayment(acceptedToken, input.user, usdPrice);  // arbitrary input.user
}
...
(treasuryShare, referrerShare) = _processShare(platform, input.referrer, usdPrice); // arbitrary referrer
```

and `_processShare` pays `input.referrer`:

```solidity
if (referrer != address(0) && platform.referrerBasisPoints > 0) {
    referrerShare = (paymentAmount * platform.referrerBasisPoints) / LibCommonConsts.BASIS_POINTS;
    IERC20(ds.usdToken).safeTransfer(referrer, referrerShare);
}
```

There is **no check that `msg.sender == input.user`**, no signature/permit binding the payer, and no nonce/permit for using the payer's existing `approve` allowance to the diamond. `processPayment` is publicly callable through the diamond.

The platform's `referrerBasisPoints` and `treasury` are also attacker-controlled at platform creation: `TokenLauncherFactoryFacet.createErc721()` builds an `IPlatformModule.Platform` from `input.publicMintPaymentInfo.referrerBasisPoints`, `burnBasisPoints`, `treasury`, and registers a service priced at `input.publicMintPaymentInfo.usdPrice` with **no bounds check** (`PlatformModuleFacet.addPlatform` only requires `treasury != 0`). In addition, `PlatformModuleFacet.updatePlatform` (callable by the platform `owner`) overwrites `referrerBasisPoints`/`treasury`/`burnBasisPoints` without bounds. An attacker can therefore create a platform with `referrerBasisPoints = 10000`, `burnBasisPoints = 0`, `treasury = attacker`, and `usdPrice = victimBalance` (or any chosen amount), then call `processPayment` with `input.user = victim`, `input.referrer = attacker`, `input.platformId = attackerPlatform`, `services = [0]`, `serviceAmounts = [1]`, `tokenAddress = USDT`.

The diamond's `createErc721` currently requires `input.tokenInfo.owner == address(diamond)` for `setTokenInfo` to succeed (the child-diamond init grants `DEFAULT_ADMIN_ROLE` to `input.tokenInfo.owner`; the factory diamond then calls `setTokenInfo` as itself). The PoC passes `owner = 0xb8d870...`; the platform's treasury/referrer/service values are fixed in the creation input, so the attacker does not need platform ownership afterwards. Even without creating a platform, the existing core `TokenLauncher`/`LaunchPad`/`Locker` platforms have `referrerBasisPoints = 2500` (25%) and `LaunchPad Project` platform `...38c58` has 2000 (20%), letting an attacker route 20–25% of a victim's approved payment to themselves with no setup.

## 3. Path (BSC, block 141930200)

1. Victim has a live ERC-20 approval to the TokenFi diamond (`0xb8d870...`), created by normal TokenFi flows (token launcher fee, launchpad creation/contribution, locker fee). Attacker reads/guesses approved users or front-runs a pending approval: 27 of 126 historical payer addresses still carry live USDT/TOKEN allowances at block 141930200.
2. Attacker pays the $50 ERC-721 platform-creation fee in BNB to `createErc721` with:
   - `tokenInfo.owner = 0xb8d870...` (so the child token diamond grants admin to the factory diamond and creation succeeds),
   - `publicMintPaymentInfo = {usdPrice: victimAmount, treasury: attacker, burnBasisPoints: 0, referrerBasisPoints: 10000}`.
   The factory registers a platform whose service `0` costs `victimAmount` and whose 100% referrer share pays the `referrer` argument.
3. Attacker calls `processPayment` from any EOA/contract with:
   ```solidity
   ProcessPaymentInput({
     platformId: bytes32(uint256(uint160(newTokenAddress))),
     services: [uint32(0)],
     serviceAmounts: [uint32(1)],
     referrer: attacker,
     user: victim,
     tokenAddress: USDT  // PaymentMethod.USD
   })
   ```
4. `processPayment` calls `USDT.safeTransferFrom(victim, diamond, victimAmount)` using the victim's untouched standing allowance, then `_processShare` sends `referrerShare = victimAmount` to attacker (100% with `referrerBasisPoints = 10000`; with an existing platform the attacker receives 20–25%). The victim's balance and allowance are reduced; the attacker receives the USDT and `paymentId` increments.

## 4. Before/after state and PoC results

PoC: `research/campaigns/remaining-defi-categories/waves/wave_39/work/tokenfi/fuzz/test/TokenFiPaymentExploit.t.sol`
Log: `.../work/tokenfi/evidence/tokenfi_poc_local.log` (local fork run; CI billing blockage documented below)

- `test_exploit_drains_victim_allowance` (actual on-chain victim `0x6c7B74f1A4433f37b4605Ef43Fd0765F8b91a0f4` at block 141930200):
  - allowance before: `4,999,986,000,000,000,000,000` (4,999.986 USDT)
  - victim USDT before: `322,622,444,928,701` wei (0.000322622444928701 USDT)
  - after: victim balance `0`, allowance reduced by `322,622,444,928,701`, attacker USDT gain `322,622,444,928,701`, `paymentId = 441` → **PASS**
- `test_conditional_whale_victim_drain` (modeled realistic victim: Binance 8 `0xF977...` funds the existing approved victim with 4,999.98 USDT on the fork while the 4,999.986 USDT allowance remains):
  - victim USDT before: `4,999,980,322,622,444,928,701` wei
  - after: victim balance `0`; attacker USDT gain `4,999,980,322,622,444,928,701`; net of the $50 platform creation fee ≈ **+4,949.98 USDT** → **PASS**

## 5. Economics / gate

- **Current realizable on-chain value:** from 126 historical payment users, 27 have positive allowances to the diamond; total USDT allowance `10,927.988331821945 USDT` (including two ~5,000 USDT allowances) and total USDT balance among those users `8,482.975175335749 USDT` but min(balance, allowance) sums to only `0.03003418934882839 USDT`; min(balance, allowance) for TOKEN sums to `6.387463398 TOKEN`. So direct extraction now is small; the material exposure is the **live standing allowances** that become fully drainable whenever the approved wallets hold USDT/TOKEN again or when a new user approves the diamond.
- **No-setup variant:** call `processPayment` against existing platform `0x000...38c58` (service price `0.001 USDT`, 20% referrer) or core TokenLauncher platform (`50 USDT`, 25% referrer) with `input.user = victim`, `input.referrer = attacker`. Victim loses 100% of `usdPrice`; attacker receives 20–25% as USDT. For a victim with `X` USDT balance and allowance, attacker profit ≈ `0.20*X` (or `0.25*X`) minus BSC gas (~100k gas, ≈ $0.01); profitable for X > ~$0.05; single call with `serviceAmounts` up to `uint32` can cover up to ~$4.29M at $0.001/unit.
- **Setup variant (PoC):** attacker pays $50 platform creation fee to obtain 100% referrer share and arbitrary fractional pricing; net profit = victim amount − $50 − gas. Profitable for any approved victim holding > $50.
- **Gate:** victim must have (a) an outstanding ERC-20 allowance to the diamond and (b) a non-zero balance of the approved token (USDT `PaymentMethod.USD` or TOKEN `PaymentMethod.ALTCOIN`). The allowance persists until spent/revoked; attacker can also front-run/back-run a victim's approval or payment transaction. No admin/privileged role is needed.

## 6. Other TokenFi contracts checked

- **T1 TOKEN (ETH/BSC):** fixed 5e9*1e9 supply, no mint; `taxHandler=0x12e39...` owner renounced (`0x0`), `taxBasisPoints=0`, so transfers are untaxed; `treasuryHandler=0x35e6...` holds 0 TOKEN/ETH; onlyOwner can change handlers.
- **FlokiStakingPool `0x1E7866...` (TOKEN/TOKEN)** and **`0xb8D247...` (FLOKI/TOKEN)** on ETH/BSC: verified source; stake/unstake/claim reward accounting relies on per-entry `rewardPerTokenPaid`/rewards with nonReentrant; multiplier thresholds `[90d,360d,720d,1440d]` vs penalties `[5%,10%,15%,20%]` align (no out-of-bounds); pool staking-token balances cover totalStaked and remaining rewards. No unprivileged drain found in static review.
- **Locker / Launchpad facets:** `LockerPaymentModuleFacet.processPaymentForLocker` is `msg.sender == address(this)`; Vault `unlock/vest` gated by beneficiary/keyHolder and `unlockTimestamp`. `LaunchPadProjectFacet` buy/refund/claim gated by sale state/signatures; core `split`/`buyTokens` paths nonReentrant.
- **Unrelated `FlokiRewardToken` test artifacts** (`0xf775...`, `0x15bf...`, Mock Floki Token) and unused `ZeroTreasuryHandler`/`StaticTaxHandlerWithMaximum`/extra `PenaltyFee` are recorded in `addresses/tokenfi.json`; not value-bearing protocol paths.

## 7. CI / evidence note

Two GitHub Actions CI attempts (`run_id=52235996498`, `52237466649`, TokenFi `poc`/`poc2`) did not start: GitHub annotation “The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings”. Local fork fallback was then executed directly (2/2 tests passed at block 141930200, log `work/tokenfi/evidence/tokenfi_poc_local.log`). No mainnet broadcasts or private keys were used.

## 8. Fix direction

- Require `input.user == msg.sender` in `processPayment` (or bind payer via EIP-2612/permit signature/nonce and verify against `input.user`).
- Bound `referrerBasisPoints + burnBasisPoints <= 10000` in `PlatformModuleFacet.addPlatform/updatePlatform` and validate `treasury != 0`; restrict platform creation/update fields.
- Use explicit `recipient`/allowance parameter or per-payment permit; never pull arbitrary `user` allowance based only on caller-supplied calldata.
- Consider account-level nonces for `processPayment` and emit/validate payer binding.
