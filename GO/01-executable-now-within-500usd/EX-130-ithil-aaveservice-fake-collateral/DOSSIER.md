# Ithil — fake aToken collateral drains AaveService-held aTokens and leaves bad debt

**Slug:** `ithil` · **Chain:** Arbitrum One (42161) · **Category:** Leveraged Farming (`farm-leverage`)
**Verdict:** EXTRACTABLE · **Confidence:** HIGH (fork PoC against live deployed code)
**Pinned block:** 536038119 (also reproduced at 536025000) · **No EX number assigned** (parent assigns)

## 1. Protocol and in-scope addresses

Ithil is a leveraged farming / credit protocol on Arbitrum. Users open leveraged positions through a
`Service` (ERC-721 position NFT). The service borrows from a per-token ERC-4626 `Vault`, supplies
collateral to an external protocol, and closes positions by withdrawing and repaying the vault.

Core addresses (all verified on Arbiscan; complete inventory in `research/campaigns/remaining-defi-categories/addresses/ithil.json`):

| Role | Address | Notes |
|---|---|---|
| AaveService V2 (permissionless) | `0x85fAAf0Dfc4E2Fb09B242249bcb3E7944f007211` | created by `0x0d08...` at block 171730983; no whitelist |
| AaveService V1 | `0xb18865C919ADd78862D412AD253536d4C1C178Db` | `enabled() == false` at pinned block → whitelist inactive |
| Manager V2 | `0xBf12312aaE7495245A8Daa7E59cA750cEf826A86` | CREATE2 vault factory; 6 vaults |
| Manager V1 | `0x9136D8C2d303D47e927e269134eC3fB39576dB3E` | CREATE2 vault factory; 5 vaults |
| Vault V1 USDT | `0x8b002cf7380403329627149aa3d730e633bf1d33` | freeLiquidity 6,462,284 units (6.462284 USDT) at pin |
| Vault V2 WETH | `0x695f4c97d3fa483654340effe257bfe9855efe34` | freeLiquidity 200,496,644,434,139 wei (0.0002005 WETH) |
| Vault V2 WBTC | `0x597f2b7604e2b1cf001f2bcd882f75d53b1ea586` | freeLiquidity 1,000 sat |
| Vault V2 USDT | `0xc8d237311e9d7178b9dcadce2f154053536b25c1` | freeLiquidity 1,199 units |
| Other vaults | see address set | USDC/DAI/FRAX Aave reserves are frozen at pin, so their vaults cannot be supplied via Aave |

Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`; DataProvider `0x243Aa95cAC2a25651eda86e80bEe66114413c43b` confirmed at pinned block:
USDT/WETH/WBTC active (`isFrozen=false`); USDC/DAI/FRAX frozen (`isFrozen=true`).

## 2. Bug

`AaveService._open` trusts the caller-supplied collateral token as an Aave aToken and derives collateral
value from an attacker-controlled `balanceOf`:

```solidity
// services/debit/AaveService.sol (V1 and V2; V2 identical except no whitelist)
function _open(Agreement memory agreement, bytes memory) internal override {
    IAToken aToken = IAToken(agreement.collaterals[0].token);
    if (aToken.UNDERLYING_ASSET_ADDRESS() != agreement.loans[0].token) revert IncorrectObtainedToken();
    if (agreement.collaterals[0].amount == 0) revert ZeroCollateral();
    uint256 initialBalance = aToken.balanceOf(address(this));
    IERC20(loan.token).approve(address(aave), amount + margin);
    aave.supply(loan.token, amount + margin, address(this), 0);
    uint256 computedCollateral = aToken.balanceOf(address(this)) - initialBalance;
    if (computedCollateral < agreement.collaterals[0].amount) revert InsufficientAmountOut();
    agreement.collaterals[0].amount = computedCollateral;
    totalAllowance[collateralToken] += computedCollateral;
}

function _close(uint256, Agreement memory agreement, bytes memory data) internal override {
    uint256 minimumAmountOut = abi.decode(data, (uint256));
    uint256 toRedeem = (IAToken(agreement.collaterals[0].token).balanceOf(address(this)) *
        agreement.collaterals[0].amount) / totalAllowance[agreement.collaterals[0].token];
    totalAllowance[agreement.collaterals[0].token] = ... subtract agreement.collaterals[0].amount ...;
    uint256 amountIn = aave.withdraw(agreement.loans[0].token, toRedeem, address(this));
    if (amountIn < minimumAmountOut) revert InsufficientAmountOut();
}
```

Missing checks:
1. There is **no validation that `agreement.collaterals[0].token` is a registered/real Aave aToken** — only the
   public `UNDERLYING_ASSET_ADDRESS()` getter must return the loan token.
2. The collateral amount is computed from `aToken.balanceOf(address(this))` on that untrusted address rather
   than from the actual aToken minted by `aave.supply` (or a protocol whitelist).
3. On close, `toRedeem` multiplies the untrusted token's `balanceOf` by the position's share of
   `totalAllowance[fakeToken]`. With a fresh fake token used by one position, the ratio is 1, so
   `toRedeem = fakeToken.balanceOf(service)`. The contract then calls the real Aave Pool to withdraw that
   amount of the **real** aToken held by the service (the real aToken balance is the true cap).
4. `DebitService.close` repays only the closing position's loan and sends all excess withdrawn underlying
   to the position owner (`agreementOwner`). Thus the attacker opens a second, tiny position with a fake
   token whose `balanceOf` mirrors the service's whole real aToken balance, closes it, and receives almost
   all real aTokens (including the collateral backing a first position that is left open with debt).

V1 adds `onlyWhitelisted` to `_open`, but `enabled()` is false at block 536038119/536025000, so V1 is also
permissionless. V2 removed the whitelist entirely.

## 3. Exploit path

Attacker deploys two look-alike tokens (fake aTokens) and funds only the two minimum margins:

1. `FakeAToken` implements `UNDERLYING_ASSET_ADDRESS()` returning the vault asset (e.g. USDT) and a crafted
   `balanceOf(account)`:
   - `FakeA.balanceOf(service) = capA - IERC20(asset).balanceOf(service)` (mirrors supplied collateral)
   - `FakeB.balanceOf(service) = capB - IERC20(asset).balanceOf(service)`, with
     `capB = totalSupplied - totalSupplied/1000` (99.9% of total supplied; can be tightened further).
2. Open position A: one loan of `loanA = min(absoluteCap - exposure, pctCap*(freeLiquidity+netLoans)/1e18 - 1)`
   with `marginA = minMargin[asset]`, collateral token `FakeA`, amount=1. `AaveService._open` supplies
   `loanA + marginA` to Aave; the service receives real aTokens. `computedCollateral` becomes `loanA + marginA`
   (or cap), recorded as A's collateral. A's NFT belongs to the attacker.
3. Open position B: loan `loanB = 1`, `marginB = minMargin`, collateral token `FakeB`, amount=1. During `_open`,
   `initialBalance = capB - (loanB + marginB)`, after supply `FakeB.balanceOf = capB`, so
   `computedCollateral = loanB + marginB` and `totalAllowance[FakeB] = loanB + marginB`.
4. Close position B (attacker is owner): `_close` computes
   `toRedeem = FakeB.balanceOf(service) * amountB / totalAllowance[FakeB] = capB = 99.9% of total supplied`.
   The real Aave Pool burns/withdraws `capB` worth of the service's real aTokens and sends the underlying to
   the service. `DebitService.close` repays B's tiny loan + accrued fees (`obtained >= loanB`) and transfers
   the entire excess to the attacker. Attacker recovers both margins plus `loanA` minus the 0.1% buffer.
5. Position A remains open, owned by the attacker, with debt `loanA` recorded in the vault (`netLoans`), while
   the service holds only the ~0.1% leftover real aTokens as collateral. The vault has made an unsecured loan
   that the attacker never repays (position can be abandoned). No admin/keeper/whitelist role is needed.

`interestAndSpread = (1e18 << 128) | 1e18` passes `AuctionRateModel._checkRiskiness` (requested IR/spread
above the model's newBase/spread); the position is closed by its owner in the same block, so `dueFees ≈ 0`.

## 4. Before / after state and economics (pinned block 536038119)

Observed fork results (`forge test` log, `evidence/forge_exploit_fresh_block.log`):

| Vault | Before vault freeLiquidity | Before netLoans | Asset price (Aave oracle) | Observed attacker profit | USD |
|---|---:|---:|---:|---:|---:|
| V1 USDT (`0x8b00...`) | 6,462,284 units (6.462284 USDT) | 0 | $0.998795 | **5,144,657 units = 5.144657 USDT** | $5.1385 |
| V2 WETH (`0x695f...`) | 200,496,644,434,139 wei (0.0002005 WETH) | 0 | $1,505.18 | **152,236,918,231,763 wei = 0.000152237 WETH** | $0.2291 |
| V2 WBTC (`0x597f...`) | 1,000 sat | 0 | $46,832.62 | **759 sat = 0.00000759 WBTC** | $0.3555 |
| **Total observed** | | | | | **≈ $5.723** |

Theoretical maximum per vault = `loanA` (capped by 80% of free+net liquidity and absoluteCap) minus the fake-B
buffer; total cap across active vaults ≈ **$5.780**:
V1 USDT 5.169826 USDT ($5.164), V2 WETH 0.000160397 WETH ($0.241), V2 WBTC 799 sat ($0.374), V2 USDT 958
units ($0.001), V1 WETH 1 wei. USDC/DAI/FRAX vaults ($118.82 + $53.00 + $12.19 TVL at pin) cannot be drained
while their Aave reserves are frozen because `aave.supply` reverts and rolls back `open`.

After the attack: vault `netLoans()` increases by `loanA` (test asserts `netLoans() >= loanA`), vault
`freeLiquidity` decreases by `loanA` (transferred to the service/Aave and never repaid), the service's real
aToken balance drops to the buffer, and the attacker's token balance increases by profit. The open position A
is an unsecured receivable; total vault bad debt = loanA. If other users had open positions, `FakeB` could
also withdraw their real aTokens (up to the service's entire real aToken balance); at the pinned block the
service's real aToken balance was 0 for all listed tokens, so only vault liquidity is extractable.

Gas: Arbtirum gas price at pin ≈ 0.020024 gwei; each exploit test uses ≈2.4M gas (≈$0.0003 at 20 gwei / ETH
$1505), plus L1 data fee, so net is positive even for the small TVL. The same construction scales linearly
with vault TVL and cap; it is not dust-only.

## 5. Secondary finding (low, not the EX basis)

`Vault.withdraw` (`Vault.sol`) computes `shares = assets.mulDiv(supply, totalAssets)` and calls `_withdraw`
without rejecting `shares == 0`. `testFork_zeroShareWithdraw_confirmed` shows `withdraw(1, nobody, nobody)` on
V2 DAI (totalAssets > totalSupply) burns 0 shares and transfers 1 wei. Only dust is extractable
(one wei per call, gas far exceeds it); report as LOW accounting edge.

## 6. Proof of concept and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_21/work/ithil/fuzz/test/IthilExploit.t.sol`
- Evidence:
  - `.../work/ithil/evidence/forge_exploit_fresh_block.log` — 5/5 tests pass at block 536038119 on live Arbiscan bytecode via public RPC (`testFork_v1_USDT_drain`, `testFork_v2_WETH_drain`, `testFork_v2_WBTC_drain`, `testFork_zeroShareWithdraw_confirmed`, reserve-status check).
  - `.../work/ithil/evidence/forge_exploit.log` — original pass at block 536025000.
  - `.../work/ithil/evidence/state_pinned_536038119.json` — vault/cap/oracle state.
- Reproduce:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_21/work/ithil/fuzz
  PINNED_BLOCK=536038119 FORK_URL=https://arb1.arbitrum.io/rpc \
    forge test --offline --match-path test/IthilExploit.t.sol -vv
  ```
  (for an archive RPC later, use `FORK_URL=https://arbitrum-one.public.blastapi.io` at 536025000 or 536038119.)
- Source: verified on Arbiscan; `AaveService` V1/V2, `Service`, `DebitService`, `Manager`, `Vault` bytecode checked against deployed addresses. No proxy/implementation indirection on AaveService or Manager (plain contracts).

## 7. Risks / caveats

- USDC/DAI/FRAX Aave reserves were frozen at the pinned block; if governance unfreezes them, up to ~80% of
  those vaults' liquidity becomes drainable with the same code (and the V2 DAI/USDC vaults hold ~$66).
- The 0.1% fake-token buffer is only a PoC safety margin; it can be reduced to a few wei (subject to Aave
  aToken rounding) to approach the full `loanA` cap.
- If all Aave reserves were paused/frozen, or caps/whitelist were enabled for both AaveService versions, the
  path would be blocked. V1 currently `enabled=false`; V2 immutable no whitelist.
- Other Ithil services (Gmx/Fraxlend/FixedYield/CallOption) were inventoried for lineage; this finding is in
  the shared `AaveService` code deployed twice (V1/V2). Owners remain EOAs; no admin path is required for this exploit.
- No funds were moved on-chain; all work was read-only fork simulation.
