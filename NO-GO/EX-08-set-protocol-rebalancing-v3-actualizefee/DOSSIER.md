# Set Protocol — `RebalancingSetTokenV3.actualizeFee()` permissionless fee reset + zero-fee ceil rounding extracts baseSet from INTBTC (EXTRACTABLE, HIGH)

- **Protocol:** Set Protocol V1 (Ethereum) — `RebalancingSetTokenV3` (INTBTC), `Core`, `Vault`, `IncentiveFee` / `PerformanceFeeCalculator`
- **Slug / queue:** `set-protocol` · audit_rank/queue_rank 143 · wave 3 agent 22 · track `farm-leverage` (`Indexes`)
- **Verdict:** **EXTRACTABLE** · **Confidence HIGH** (mechanism and positive-net path fork-proven on deployed bytecode at pinned block; capital gate and small absolute profit stated below)
- **Chains:** Ethereum mainnet chain id 1 only (DefiLlama adapter claims no other chain) · **Pinned block 26675900** (timestamp 1797821675)
- **Dossier path:** `extractables/set-protocol-rebalancing-v3-actualizefee.md` (no EX number assigned)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_3/work/set-protocol/fuzz/test/SetProtocolIntBtcExploit.t.sol`
- **Evidence:** `work/set-protocol/fuzz/evidence/poc_run.log`, `poc_summary.json`; full address/lineage file `addresses/set-protocol.json`

## Live addresses and pinned state (Ethereum block 26675900)

| Role | Address | Pinned value / evidence |
|---|---|---|
| V1 Core | `0xf55186CC537E7067EA616F2aaE007b4427a120C8` | `setTokens()` 1,580 current sets; owner `0xF8523c551763FE4261A28313015267F163de7541`; factories 6; vault `0x5b678...` |
| V1 Vault | `0x5B67871C3a857dE81A1ca0f9F7945e5670D986Dc` | owner `0xF852...`; `timeLockPeriod=604800`; 7-day timelock for upgrades/authorization; holds cUSDC/WETH/WBTC/LINK/SAI/DAI/USDC/cDAI |
| TransferProxy | `0x882d80D3a191859d64477eb78Cca46599307ec1C` | Core's ERC-20 transfer proxy used by `issue`/`redeem` |
| INTBTC RebalancingSetTokenV3 | `0xb32c960c46f28059C2B5F1C3eCC2b9DD77aB0aA0` | "Intelligent BTC Set"; runtime codehash `0xd18acd8832e87c8db17449e7e8da7d0c3687826b9141f1b43f92ba8de31c2699` (same bytecode cluster as exploited Oct-2026 ETHMACOAPY/ETHEMAAPY); `totalSupply=121039980428806178590`; `unitShares=193658`; `naturalUnit=100000000` (1e8); `entryFee=0`; `rebalanceFee=61395278158034831` (~6.1395% at 1e18 scale); `rebalanceState=0` (Default); `currentSet` = baseSet |
| INTBTC base SetToken | `0x8eC8CC152af1E680D5ee6D475AA6fcC866191984` | single component cUSDC; `getUnits()=[221572072]`; `naturalUnit=1000000000000` (1e12); Vault `getOwnerBalance(baseSet,INTBTC)=234402735008971360` wei before first fee call |
| Base component cUSDC | `0x39AA39c021dfbaE8faC545936693aC917d5E7563` | Compound cUSDC; 8 decimals; DeFiLlama price `$0.025316461042613474` at pin; `mint` is guardian-paused (`Comptroller.mintGuardianPaused(cUSDC)=true`; `cUSDC.mint` reverts `"mint is paused"`) |
| Unprivileged cUSDC capital holder (EOA) | `0xAa2CF7b20e7f166b5C345e1C701394513949bd10` | at block 26675900: `balanceOf=1,240,066,945,219,794` raw = 12,400,669.452 cUSDC; `eth_getCode=0x` (empty runtime code); holds enough for the PoC's 12,400,000 cUSDC capital transfer |
| Top cUSDC holder (context only; contract) | `0xcd91538b91b4ba7797d39a2f66e63810b50a33d0` | 30,403,185.35 cUSDC but has runtime code (ArcProxy), so **not** used as the unprivileged attacker funding source |
| Fee calculator used by INTBTC | `0x5b9E7b611272E75220DE588c097A9C1BF4c4af82` (verified source in `work/set-protocol/evidence/FeeCalc_5b9E7b.sol`) | `PerformanceFeeCalculator` with streaming + profit fee; `updateAndGetFee()` updates fee timestamps and returns streaming+profit fee |

Full discovery/lineage is in `addresses/set-protocol.json` (6 V1 factories with 1,620 internal CREATE traces → 1,581 unique addresses; 4 V2 factories with 780 internal CREATE traces → 775 unique addresses; 4 EOA deployers with codehash clusters; 44 verified deployment rows; no other chain claimed). The relevant V1 Vault reconciliation, removed V2 sets, legacy old Vault/Core, leverage extensions and ExchangeIssuance helpers were also audited; they are role/module-gated or dust (see `negative_controls` in the result JSON and `addresses/set-protocol.json`).

## Bug

`RebalancingSetTokenV3.actualizeFee()` (verified source `work/set-protocol/evidence/RebalancingSetTokenV3_B647a1.sol`, lines ~4332–4357) is permissionless and callable in `Default` state:

```solidity
function actualizeFee() public {
    IncentiveFee.validateFeeActualization();                       // only State.Default
    (uint256 feePercent, uint256 feeQuantity) = IncentiveFee.handleFees();
    uint256 newUnitShares = IncentiveFee.calculateNewUnitShares(); // divCeil(currentSetAmount*N, totalSupply)
    validateUnitShares(newUnitShares);                            // only > 0
    unitShares = newUnitShares;
    emit IncentiveFeePaid(feeRecipient, feeQuantity, feePercent, newUnitShares);
}
```

`handleFees()` calls `rebalanceFeeCalculator.updateAndGetFee()` and mints fee shares to `feeRecipient` when `feeQuantity > 0`. After the first permissionless call, the fee calculator's streaming timestamp is updated (and profit/high-watermark timestamp updated when fee is collected), so a **second `actualizeFee()` in the same transaction/block returns `feePercent = 0` and mints zero fee shares**. However, `calculateNewUnitShares()` still executes and rounds **up**:

```solidity
function calculateNewUnitShares() internal view returns (uint256) {
    uint256 currentSetAmount = vault.getOwnerBalance(address(currentSet), address(this));
    return currentSetAmount.mul(naturalUnit).divCeil(totalSupply());
}
```

The fee reset alone would only re-derive unitShares. The defect is that the **rounding direction plus permissionless second call lets an attacker who issues rSet after the first call force the ceiling to bump by one** by donating baseSet to the rSet's Vault balance, then redeem at the higher `unitShares`:

Let:
- `B` = baseSet wei held by rSet in Vault before first call (unchanged by fee calls),
- `S` = rSet totalSupply after the first fee actualize,
- `N` = rSet naturalUnit (1e8),
- `u1` = `unitShares` after first actualize = `ceil(B*N/S)` (stored, not recomputed),
- `r = u1*S - B*N` (rounding residual, `0 <= r < S`).

After the first `actualizeFee()` the attacker:
1. Issues `Q = k*N` rSet at stored `u1`, paying `k*u1` baseSet into the rSet Vault backing and receiving `Q` rSet.
2. Transfers/deposits donation `D = floor(r/N) + 1` baseSet wei to the rSet Vault backing (via `Core.deposit` + `Core.internalTransfer`).
3. Calls `actualizeFee()` a second time in the same block. Supply is now `S + k*N`, rSet baseSet balance is `B + k*u1 + D`; the fee is zero, but:
   `ceil((B + k*u1 + D)*N / (S + k*N)) = u1 + ceil((D*N - r)/(S + k*N)) = u1 + 1`
   because `0 < D*N - r <= N` and `S + k*N > N`.
4. Redeems `Q` rSet at the new `u2 = u1+1`, receiving `k*u2 = k*u1 + k` baseSet wei, i.e. `k` baseSet wei more than it paid in step 1.
5. Repeats with baseSet -> cUSDC -> withdraw; net baseSet profit = `k - D` (the donation `D` stays in the Vault, and the existing rSet holders' `B` funds the payout). The vault must remain able to pay: `k - D <= B` (equivalently `k <= B + D`), which the PoC enforces.

Because `entryFee=0` on INTBTC and the first fee-reset call is made **before** the attacker holds any rSet, the attacker does not bear the accrued fee; the second call is fee-free. The exploit is a share/NAV accounting violation (INV-FARM-02/INV-FARM-11/M-05) caused by combining a permissionless fee-timestamp reset with an upward `divCeil` on a donation-influenced ratio.

## Fork-executed path (deployed code, block 26675900)

Test `test_exploit_INTBTC_actualizeFee_rounding` in `work/set-protocol/fuzz/test/SetProtocolIntBtcExploit.t.sol` runs against the real deployed V1 Core/Vault/INTBTC/baseSet/cUSDC bytecode at block 26675900:

1. **Capital sourcing (test setup only, no privileged state/role changed):** the unprivileged EOA cUSDC holder `0xAa2CF7b20e7f166b5C345e1C701394513949bd10` (12,400,669.452 cUSDC, empty runtime code) transfers `12,400,000e8 = 1,240,000,000,000,000` raw cUSDC to the attack contract via `vm.prank`. No `deal`, no role/key store change, no mint.
2. **Fee reset:** attack contract calls `INTBTC.actualizeFee()`. `uBeforeFirst=193658` → `uAfterFirst=181768` (existing holders pay accrued fee; attacker holds no rSet yet). `baseHeldBefore=234402735008971360` wei stays in the Vault.
3. **BaseSet issuance:** attack contract issues `baseSet` with `5,596,373,000,000,000,000` wei (`baseSetMinted`), consuming ~12.4M cUSDC capital (`Core.issue` pull from attacker).
4. **rSet issuance + donation:** using `u1=181768`, attacker issues `issuedQ=3,078,854,657,383,700,000,000` rSet (`k=issuedQ/N=30,788,546,573,837`), then deposits `donationD=466,366,438,176` baseSet wei and `internalTransfer`s it to INTBTC's Vault backing (`D = floor(r/N)+1`).
5. **Zero-fee ceil bump:** second `INTBTC.actualizeFee()` in same block: `uBeforeSecond=181768` → `uAfterSecond=181769`; fee is zero (no fee shares). The contract asserts `uAfterSecond == uBeforeSecond + 1` and `issuedQ`/donation bounds.
6. **Exit:** attacker redeems `issuedQ` INTBTC, withdraws its baseSet Vault balance, redeems baseSet in naturalUnit (1e12 wei) multiples, and withdraws cUSDC from Vault. `profitBaseWei = totalBase - baseSetMinted = 30,322,180,135,661` baseSet wei (`k - D`). Since baseSet redemption floors to 30 complete natural units, attacker receives `30 * 221,572,072 = 6,647,162,160` raw cUSDC = **66.4716216 cUSDC**; 322,180,135,661 baseSet wei dust remains in the attacker contract and is not counted in cUSDC profit.
7. **Measured result (actual forge run):**
   - `uBeforeFirst: 193658`, `uAfterFirst: 181768`, `uBeforeSecond: 181768`, `uAfterSecond: 181769`
   - `issuedQ: 3078854657383700000000`, `donationD: 466366438176`, `baseSetMinted: 5596373000000000000`
   - `profitBaseWei: 30322180135661`
   - `startCusdc: 1240000000000000`, `endCusdc: 1240006647162160`, `profitCusdcRaw: 6647162160`
   - test gas: **2,432,198** (`PASS`)
8. **Same-harness negative control:** `test_control_INTBTC_noDonation_noProfit` uses the same deployed Core/Vault/INTBTC/baseSet/cUSDC and the same EOA capital transfer, resets the fee, issues baseSet and INTBTC, and immediately redeems without donation / second `actualizeFee()`: `controlStart=1240000000000000`, `controlEnd=1240000000000000` → **zero profit** (`PASS`). This shows the positive result requires the donation + second actualize sequence, not a test artifact.

Exact logs: `work/set-protocol/fuzz/evidence/poc_run.log`; machine summary: `work/set-protocol/fuzz/evidence/poc_summary.json`.

## Before/after state summary (pinned block 26675900)

| State | Before attack | After first `actualizeFee` | After exploit exits |
|---|---:|---:|---:|
| INTBTC `unitShares` | 193,658 | 181,768 | 181,769 |
| INTBTC `totalSupply` (rSet raw) | 121,039,980,428,806,178,590 | fee shares minted to feeRecipient (attacker not yet holding rSet) | back to post-fee supply (no attacker rSet retained) |
| Vault `getOwnerBalance(baseSet, INTBTC)` (baseSet wei) | 234,402,735,008,971,360 | unchanged by fee call | 234,372,412,828,835,699 (`B - profitBaseWei`; includes 466,366,438,176 donation) |
| `entryFee` | 0 | 0 | 0 |
| `rebalanceFee()` (view at pin) | 61,395,278,158,034,831 (~6.1395%) | fee timestamp reset; second same-block fee=0 | reset |
| Attacker cUSDC (raw) | 1,240,000,000,000,000 (after holder transfer) | 1,240,000,000,000,000 | 1,240,006,647,162,160 |
| Attacker cUSDC delta | — | — | **+6,647,162,160 raw = +66.4716216 cUSDC** |

The Vault baseSet balance after exit is computed from `B - profitBaseWei`; the full V1 Vault token solvency reconciliation is recorded in `waves/wave_3/results/set-protocol.json` row 2/classes U-02.

## Economics and gate

- **Gross extraction:** +66.4716216 cUSDC. At DeFiLlama cUSDC price `$0.025316461042613474` (timestamp 1797822307, ~10 min after pinned block timestamp 1797821675): **$1.682826**.
- **Gas:** Foundry reports 2,432,198 gas for the exploit test. At RPC `eth_gasPrice = 56,739,919 wei = 0.056739919 gwei` (pinned block base fee `53,070,108 wei = 0.053070108 gwei`): gas cost = `2,432,198 * 56,739,919 wei = 0.000138002717511962 ETH`; at ETH `$1,504.379349064585`: **$0.207608**. Net after gas at pinned state: **+$1.475218**. (Using base fee only: gas $0.194181, net +$1.488645.)
- **Capital:** attacker uses 12,400,000 cUSDC = **$313,924.12** at pin; profit rate = `6,647,162,160 / 1,240,000,000,000,000 = 5.3606 ppm` per cycle. No fees/slippage/flash fee in the PoC because the EOA already holds cUSDC and only calls Core/Vault; no capital lockup beyond the atomic transaction.
- **Capital gate / trigger (explicit):**
  - The attacker must control cUSDC ERC-20 capital at the start of the atomic call. cUSDC mint is guardian-paused at the pin, so new cUSDC cannot be minted; DEX/Curve entry+exit swaps cost far more than the 5.36 ppm profit rate; zero-fee flash cUSDC sources at pin are small (Balancer ~39,358.75 cUSDC ≈ $996; Uniswap v4 PoolManager ~218 cUSDC), yielding profit < gas. Existing cUSDC holders can execute without swap/slippage. Specifically, unprivileged EOA `0xAa2C...` holds 12,400,669.452 cUSDC at pin (verified empty code), enough for the demonstrated 12.4M capital; top holder `0xcd9153...` (30.4M cUSDC) is a contract and was not relied on.
  - Trigger: live `RebalancingSetTokenV3` (codehash `d18a...`) in `Default` state with `entryFee=0` (or low enough) and existing baseSet backing `B`; first permissionless `actualizeFee()` resets the fee, then second same-tx `actualizeFee()` has zero fee and the ceil bump extracts from existing rSet holders. INTBTC at block 26675900 satisfies this.
  - Bound: profit per cycle is `k - D` baseSet wei with `k <= B + D`, so maximum profit <= `B` baseSet wei (~234,402.7 baseSet natural units, ~$13,150 at pin), but reaching it requires attacker capital `k*u1` ≈ 94.4 billion cUSDC tokens; with 12.4M cUSDC capital the PoC captures $1.68 gross. Other 90 d18a-codehash V3 sets are entryFee>0 (fee burden > rounding gain), dust/insufficient B, or lack liquid zero-fee capital (see `work/set-protocol/evidence/v3_d18a_usd_rows.json` and `v3_fees.json`).
- **Repeatability:** the PoC consumes/resets the current fee accrual and updates `unitShares` to 181,769; a subsequent same-state round would require a new fee accrual or a larger donation to bump again. The single-shot pinned-block result is positive net.

## Risks / caveats

- **Capital gate / absolute size:** net is +$1.475 on $313,924 of pre-held cUSDC. It is not a flash-loan-only path given the pinned cUSDC mint pause/DEX fee/liquidity state; if cUSDC mint unpauses or a large zero-fee flash source appears, the capital gate weakens. If the EOA holder does not control a private key (EOA assumption is code-empty + balance), another cUSDC holder or OTC capital holder can substitute.
- **Pinned state:** the result depends on block 26675900 state (fee accrued; `u1`/residual; `B`; cUSDC/ETH prices; gas price). Calling `actualizeFee()` on mainnet before the attack or a change in fee accrual changes `u1`/`B`; the general condition still applies whenever `k > D`, `k <= B+D`, and `u1` rounding residual permits a +1 bump with a donation. Gas/ETH price spikes can erode the $1.475 net.
- **Existing-holder loss/fee:** the first permissionless `actualizeFee()` charges existing holders accrued `rebalanceFee` (fee shares to feeRecipient) and resets the fee timer; the rounding extraction also reduces existing holders' baseSet backing by `k - D` (bounded by B). This is a positive-net secondary finding according to the campaign rule; it is not a privileged admin path.
- **Other V3 sets:** 91 V3 sets share bytecode hash `d18a...`; only INTBTC (and possibly a small number of others with entryFee=0 and non-dust backing) is economically positive at pinned gas/state; the rest are constrained by entryFee, baseToken liquidity, or `B` dust as documented in the result.
- **PoC funding setup:** uses Foundry `vm.prank` from an actual unprivileged cUSDC EOA holder to transfer cUSDC to the attack contract; no privileges or roles are granted. The negative control confirms zero profit without the donation/second call.

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_3/work/set-protocol/fuzz/` (`foundry.toml`, `test/SetProtocolIntBtcExploit.t.sol`, `lib/forge-std`).
- Command (with local archive proxy or any Ethereum archive RPC):
  `cd research/campaigns/remaining-defi-categories/waves/wave_3/work/set-protocol/fuzz`
  `forge test --fork-url http://127.0.0.1:18555 --fork-block-number 26675900 --match-contract SetProtocolIntBtcExploitTest -vv`
  (The local retrying/caching proxy used during the audit exposed Blastapi/Tenderly/DRPC/BlockPi/PublicNode; pinned block 26675900.)
- Evidence log: `work/set-protocol/fuzz/evidence/poc_run.log` (2 tests PASS: exploit gas 2,432,198; no-donation control gas 1,558,370, controlStart=controlEnd=1,240,000,000,000,000 raw cUSDC).
- Summary: `work/set-protocol/fuzz/evidence/poc_summary.json`.
- Addresses/lineage: `research/campaigns/remaining-defi-categories/addresses/set-protocol.json`.
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_3/results/set-protocol.json`.
