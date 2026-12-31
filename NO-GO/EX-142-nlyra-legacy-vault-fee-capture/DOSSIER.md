# NLYRA — LYRA Liquidity Vault v1 hidden LP-fee capture via understated `nav()` (Robinhood Chain 4663)

- **Campaign target:** NLYRA (`nlyra`, Trading App, services-tools, queue rank 1078)
- **Chain:** Robinhood Chain, chainId 4663
- **Pinned block:** 145,108,000 (archive RPC `lb.drpc.org` `robinhood`)
- **Primary vulnerable contract:** LYRA Liquidity Vault v1 (retired but live and holding user funds/LP positions): `0x277Db43abE111744b1Fb7C2683c9244268ed24a6`
- **Related same-root-cause contract (not net-positive at pin):** LYRA Liquidity Vault v2: `0xAa633E2Ed66A90d39a58cF183df01B7EC3d6756A`
- **Uniswap V3 NPM:** `0x73991a25C818Bf1f1128dEAaB1492D45638DE0D3`
- **NLYRA/WETH 1% pool:** `0x483C24D1E36Df01B650F1E9BeEb2a1C31C005c39`
- **WETH:** `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`
- **NLYRA:** `0xB9d3824149aD8ac984153CeEc91D5a2405d1FB95`
- **PoC source:** `waves/wave_22/work/nlyra/fuzz/test/NlyraFork.t.sol` → `test_vault_v1_poc_net_profit_after_gas`
- **Verdict:** **EXTRACTABLE / HIGH** (unprivileged deposit→withdraw fee-capture; net-positive after gas at pinned block; no private key/admin role needed)

## 1. Bug

`LyraVault.sol` (V1, exact verified source in `deployed/staking/LYRA-Liquidity-Vault-v1-0x277Db4/src/LyraVault.sol`, code hash `0xc59370cb...` at pin) prices vault shares with:

```solidity
function deposit() external payable lock {
    require(msg.value >= 0.0001 ether, "min 0.0001");
    uint256 navBefore = nav() - msg.value;
    require(navBefore + msg.value <= seasonCap, "season cap reached");
    uint256 out = totalShares == 0 ? msg.value : (msg.value * totalShares) / (navBefore == 0 ? 1 : navBefore);
    ...
}
function nav() public view returns (uint256 v) {
    v = address(this).balance + IWETH9(weth).balanceOf(address(this));
    for (uint256 i = 0; i < positions.length; i++) v += _positionValue(positions[i]);
}
```

`_positionValue` computes the two position token amounts from `positions(tokenId)` plus `owed0/owed1` (NPM `tokensOwed0/1`) and Uniswap `slot0()`. For a normal Uniswap V3 position, **uncollected pool fees are not in `positions().tokensOwed`**: they are tracked in the pool's `feeGrowthInside` and only moved into `tokensOwed` on `collect`/`decreaseLiquidity` (or accounted in the amount returned by `collect`). Therefore `nav()` **omits fees already earned by the vault's LP positions**.

`withdraw(shareAmt, minEthOut)` first sweeps those hidden fees into the vault and then values a withdrawing holder pro-rata on `gross`:

```solidity
// step 0: sweep pending fees into the common pot
for (...) try INPM(positions[i].npm).collect(CollectParams(positions[i].id, address(this), max, max)) {} catch {}
// step 1: realize share of positions
for (...) realized += _unwindFraction(i, shareAmt, ts);
// step 2: share of idle funds (collected fees, un-deployed ETH)
uint256 wIdle = IWETH9(weth).balanceOf(address(this));
if (wIdle > 0) IWETH9(weth).withdraw(wIdle);
uint256 idleSlice = ((address(this).balance - realized) * shareAmt) / ts;
uint256 gross = realized + idleSlice;
// exit fee 50 bps + 20% perf fee over cost-basis slice
```

Because `deposit()` mints shares at the understated `nav()`, a fresh depositor obtains a larger share fraction than the true assets would justify. Their immediate `withdraw()` collects the pre-existing hidden fees and pays them `shareAmt/ts` of those fees. This is a direct value transfer from existing V1 LPs' earned fees to the attacker. The same accounting error exists in V2, but V2 has 11 positions and a much higher withdrawal gas cost (3.27M vs ~0.72M for V1); at the pinned block V2's best gross profit is smaller than its gas cost (see §5).

## 2. Unprivileged attack path

No role, signature, or admin action is needed. Attacker is a fresh EOA with ETH.

1. At block 145,108,000 call `V1.deposit{value: 0.002 ether}()` (min deposit 0.0001 ETH, season cap 5 ETH) → receive `shares[attacker]`.
2. Immediately call `V1.withdraw(shares[attacker], 0)`.
   - Step 0 `collect` sweeps both existing positions' accrued NLYRA/WETH fees into the vault.
   - Step 1 decreases 85.19% of each position's liquidity and converts the token side to ETH.
   - Step 2 pays attacker `shareAmt/ts` of all idle ETH including the just-collected fees, minus 0.5% exit fee and 20% performance fee on profit.
3. Keep the positive ETH delta; repeat whenever fees accrue again.

## 3. Before/after state and measured PoC (pinned block 145,108,000)

`test_vault_v1_poc_net_profit_after_gas` output (Foundry fork, exact deployed bytecode at PIN):

| Quantity | Before | After attacker tx pair |
|---|---:|---:|
| Attacker native balance | 1,000 ETH (test deal) | +57,505,803,256,478 wei (`0.000057505803256478 ETH`) |
| V1 `totalShares()` | 300,000,000,000,000 | 300,000,000,000,000 |
| V1 `nav()` | 347,668,762,875,348 wei | 362,547,902,470,607 wei |
| V1 native ETH balance | 25,622,569,173,397 wei | 314,855,957,421,492 wei |
| V1 NLYRA balance | 33,220.153848557767 NLYRA | 35,978.417065877570 NLYRA |
| V1 positions | 2 | 2 (85.19% liquidity unwound) |
| Attacker V1 shares | 0 | 0 after withdraw |

Deposit: 2,000,000,000,000,000 wei; shares minted at understated NAV: 1,725,780,582,177,645 (85.19% of post-deposit supply). Withdraw burns all of them and returns 2,057,505,803,256,478 wei gross before gas.

Measured gas at pin:

- deposit gas: 179,749
- withdraw gas: 720,749
- two separate EOA transactions: +42,000 intrinsic gas
- total: 942,498 gas
- pinned `block.basefee`: 20,038,000 wei (0.020038 gwei)
- **gas cost = 942,498 × 20,038,000 = 18,885,774,924,000 wei**
- **net profit = 57,505,803,256,478 − 18,885,774,924,000 = 38,620,028,332,478 wei = 0.000038620028332478 ETH**
- ROI on 0.002 ETH capital: **1.93% net after gas** (one shot); ~$0.0585 at the Blockscout ETH reference $1,515.50 on 2026-12-23.
- Break-even gas at pinned basefee = 57,505,803,256,478 / 20,038,000 = **2,869,837 gas**; measured 942,498 is ~3.05× below the break-even (assertion in test requires profit > 2× gasCost and passes). No priority fee is assumed; adding a small priority fee does not erase the margin.

The profit is a one-time capture of currently accrued fees; after the sweep, subsequent profit requires new fees to accrue in the two V1 positions (the vault is retired but still holds 33,220 NLYRA + 1.138575 USDG + 2 live LP positions and remains callable).

## 4. Economic / accounting proof

V1 actual backing at the pin = reported `nav` + uncollected LP fees. Let `F` be hidden accrued fees. A depositor of `D` receives share fraction `s = D / (NAV + D)` of the **post-collection** pool because shares were minted on `NAV` ignoring `F`. Their withdrawal gross includes `s·F` of pre-existing LPs' fees while the pre-deposit LPs retain `(1−s)·F` plus their principal. After 0.5% exit fee (`0.005·D` approx) and 20% profit fee, net = `s·F − exit/perf fees − gas`. At pin, `F` is large enough relative to `NAV` (the two positions have accrued ~2,758 NLYRA + WETH fees, ~0.0001 ETH equivalent) that for `D = 0.002 ETH`, `s·F` exceeds fees + gas. Measured optimum from the amount scan (`test_vault_v1_inspect`) is at `D ≈ 0.002 ETH` (gross before gas 57,505,803,256,478 wei); amounts 0.0001–0.01 ETH are also gross-positive except very large D where exit fee dominates.

## 5. Same bug in V2 — not net-positive at pin

V2 `0xAa633E2Ed66A90d39a58cF183df01B7EC3d6756A` has the identical `nav()`/`withdraw()` design with 11 positions. Amount scan at pin (`test_vault_v2_inspect`):

- deposit 0.004 ETH: max gross before gas = 36,609,035,008,604 wei
- gas used = 3,271,498 gas; at basefee 20,038,000 wei → gas cost = 65,554,276,924,000 wei
- net = **−28,945,241,915,396 wei** (loss before any priority fee)

So the V2 path is the same accounting flaw but is non-realizable after gas at pin; the extractable path is V1. (V2 gross-before-gas is positive for small deposits, which is consistent with the bug, but exit/perf fees plus 3.27M gas dominate.)

## 6. Risks / limits

- Values are in wei and 18-decimal NLYRA; USD figure is an estimate using the pinned-day ETH reference.
- Gas estimate uses Foundry fork gas plus 2×21,000 intrinsic; actual cold-slot differences are well below the 3.05× break-even margin. At higher basefee, profitability shrinks; at the pinned 20,038,000 wei basefee it is positive with 2.05× margin over measured gas.
- The vault is `retired` per docs but not paused/drained: live source has no pause and accepts deposits. This is an existing-fund extraction from accrued LP fees, not theft of principal.
- No admin keys, signatures, or other privileged roles are involved.

## 7. Reproduction

From the campaign root:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_22/work/nlyra/fuzz
set -a; source [local-workspace]/.env; set +a
export FORK_RPC="https://lb.drpc.org/ogrpc?network=robinhood&dkey=$DRPC_API_KEY"
forge test -vv --match-test test_vault_v1_poc_net_profit_after_gas
```

The harness pins `vm.createSelectFork(vm.envOr("FORK_RPC", ...), 145108000)` and calls the deployed V1/V2 bytecode; `via_ir=true` in `foundry.toml` is required for the Foundry build. The same file also contains the authorized-path negative tests, the deployed-code fuzz tests, and the known-positive mock double-claim control.
