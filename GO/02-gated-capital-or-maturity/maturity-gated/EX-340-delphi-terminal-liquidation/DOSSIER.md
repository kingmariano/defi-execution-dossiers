# Delphi — terminal-price liquidation of FAILED/EXPIRED markets

**Verdict:** EXTRACTABLE (confidence HIGH) · **Slug:** `delphi` · **Queue rank:** 2307 · **Wave/agent:** 47/5
**Chain:** Gensyn Mainnet (chain ID 685689) · **Pinned block:** 19878811 (2026-12-28 16:03:01 UTC)
**Category / track:** Prediction Market / `prediction-launchpad`
**Audit reference:** Trail of Bits, *Gensyn Delphi LMSR with Automated Settlement* (September 2026 review), finding **TOB-GEN-LMSR-1** — “Failed and expired markets can liquidate shares above their purchase cost” (High; **Partially Resolved**). Gensyn accepted the remaining terminal-price risk; the LMSR source comment calls it the “Terminal-price liquidation risk”.

## 1. Protocol and value-bearing addresses

Delphi is a permissionless prediction-market protocol on Gensyn where markets trade a single collateral token, USDC.e (`0x5b32c997211621d55a89Cc5abAF1cC21F3A6ddF5`, 6 decimals), and settle via a Truebit-style oracle relayer or (for legacy markets) the market creator. Outcome positions are ERC-6909 balances (`shares`, 18 decimals); gateway functions are the only entry points for trading, settlement, redemption, and liquidation.

| Family | Factory | Gateway | Market implementation | Oracle relayer | Markets at pin | Settlement |
|---|---|---|---|---:|---:|---|
| Legacy DPM v1.0 | `0x4596d847eA56DCf9A37944c13793Af802Fc5D1eC` | `0x4e4e85c52E0F414cc67eE88d0C649Ec81698d700` | `0x2fc709DF2fb31D362355D1be3F81EEAB8d238C5f` | none (owner/creator `submitWinner`) | 346 | manual creator |
| DPM auto-settlement | `0x9C73417f79a1361c6aF9Bd828343badEE1b84936` | `0x982a67aE92D8de361957249fB2BB4a62BCc6A8d5` | `0x28Eff177D2d36B98C2Ae75305230fbB76387bC4A` | proxy `0x6bBA6FC6550dFCD9D38a85C80C07f972652e0616` / impl `0x776e2c6e26cb80dd028e9cff257816c153ab8556` | 479 | automated oracle |
| LMSR auto-settlement (post-audit) | `0x1819a2aeEb96DA9BA1C5262A5c82B6F9c347f99c` | `0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747` | `0x7EA7B3E9598c5b61b582F64531cfd5ce8499bD3B` | proxy `0x2c21571036426aB6e333a1f4abD4aa986e855ac2` / impl `0x7b1d415169b00c0b4951a2ba052dad9b485feb7f` | 856 | automated oracle |
| LMSR v1 (superseded) | `0x04F69113bC76f9458913568a412385e5E77AE160` | `0xcCaFeD662531272cb65E1CdD6bCD09bDbC2B3D18` | `0x2aAC72BfDf7ebFc47B5e5CEe8647083a9Dd34081` | proxy `0x4feea9e91Fa5115fd25687E92BaDF3FaB02e92CC` / impl `0x6311341645e379028dD480a66473d2cB1BF0e28b` | 4 | automated oracle |

- **Lineage (all deployers are EOAs; no factory is uninitialized/adminable by an outsider):**
  - `0xce95cac11a67d0ea8173e1eae295a703944260e7` (24 nonces; 12 code-bearing creations): legacy gateway/impl/factory (nonces 6/7/8), old LMSR gateway/impl/factory (13/14/15), old relayer impl/proxy (17/18), old 7-day timelock `0x2E91e50E03bbC74577c429a07D0C3B188ce74Ff0` (nonce 3), and three sibling OmniBox contracts `0xa1E6F6306c6ecFCdBA4ab62D836c17198701DCdC`, `0x6680F72b80854953bec89f7aEFe794E1924D0756`, `0x1129ea6E97fC46aF570dB11E2E89C9f1D5eF25F2` (nonces 21–23; no USDC/native value at pin).
  - `0x0cec47ce0c4c6b146bebca115e12f77752157c05` (11 nonces; 7 creations): TimelockControllers `0xe7d8b0baa8537301fdf1885C2A03DdFc111B5E3a` (gateway owner, `getMinDelay=259200`) and `0x9F0Ee7A40803D45eD82A722231D41266fBf1FC8b` (relayer owner, 259200) at nonces 0/1; DPM-auto gateway/impl/factory at 2/3/4; relayer impl/proxy at 6/7.
  - `0x09424b2e23208fefb7b0c3505d31dd241615cbcc` (10 nonces; 5 creations): LMSR gateway/impl/factory at nonces 0/1/2; relayer impl/proxy at 4/5.
  - `0xbd6011ebc2c71d445d7a8b824ef4c81756c89dde` (9 nonces; 2 creations): `0x06b048f852Dc21BB2575b616941Fc1Ea2233C761` (nonce 1, fee-recipient proxy implementation) and fee-recipient proxy `0x2CBEE00F91A2BC50a7D5C53DFfa6BAB79d7E0243` (nonce 2; 130-byte proxy). The fee recipient is owned by another 7-day TimelockController `0x6292B830DC9AaB0988bBf7BFcd31A75Cdc106187` (same runtime hash as `0x2E91...`).
  - Four factories spawned 1,685 market proxies (346 + 479 + 856 + 4), all 45-byte clones; runtime clusters by implementation: legacy `0xa6b7…`, DPM-auto `0x256e…`, LMSR `0x007e…`, LMSR-v1 `0x716c…`.
- **Other authority values:** gateway owner and relayer owner are 3-day timelocks; factory/owner administration is not callable by an unprivileged actor. Relayer `WATCHTOWER=0x91313C352BdB8f6527Eda20110a0EB5C77459c4A`, `oracleFeeRecipient=0x78bBaFbd52061413ac26C9626597bf84eaE2ae3A`, `EXECUTION_TIMEOUT=90000`, `ASYNC=false`.
- **Deployed —> source equivalence:** deployed gateways/factories/markets were diffed against `delphi-smart-contracts` tags `lmsr-post` (`da49822`), `dpm-post` (`1dac5d2`), and `v1.0-post` (`5232371`); core runtime matches after masking immutables/metadata (LMSR impl/factory/gateway include the post-audit patch plus OZ `ERC6909TokenSupply.supportsInterface` addition; no new business logic).

## 2. Bug

`LmsrMarket.liquidate()` (and the equivalent DPM/DPM-auto liquidation paths) pays an expiring/failed market’s shares at the **frozen final marginal price**:

```solidity
// LmsrMath.sol
function liquidatorTotalReward(uint256 numeratorSum36, uint256 currentExpSum, uint256 tokenDecimalScaler)
    internal pure returns (uint256)
{
    return numeratorSum36 / (currentExpSum * tokenDecimalScaler);
}
```

- A buy charges the integral of the LMSR cost function (`b * ln(newExpSum/currentExpSum)`), so every share except the last costs less than the final marginal price. Liquidation then values **every** share at the final marginal price.
- `liquidate()` only requires status `EXPIRED` or `FAILED`. It pulls shares into the market instead of burning them, freezing prices and making liquidation order-independent; the payout comes out of the market pool (creator subsidy + other holders’ collateral).
- A trader can buy an outcome before `tradingDeadline`, push its marginal price up, and then exit via `liquidate()` if the market ends `FAILED` (oracle returns an invalid/indeterminate answer, or `failMarket()` is called by the relayer) or `EXPIRED` (no settlement before `settlementDeadline`).
- Resolution is **permissionless**: `LmsrGateway.resolveMarket(marketProxy)` can be called by anyone at/after `earliestResolveTime`; the keeper fee is `0` on LMSR/DPM-auto. The permissionless resolution request is then evaluated by the off-chain oracle; if the evidence is unavailable or the oracle fails, the relayer calls `failMarket()`, entering exactly the vulnerable terminal state.
- The post-audit LMSR fix only added the creator-chosen `earliestResolveTime` delay between trading close and resolution eligibility. It did **not** change liquidation pricing; the Trail of Bits fix review explicitly says the pricing issue is unchanged and “markets that genuinely fail, naturally expire, or carry a resolve delay shorter than evidence finality remain exploitable.”

## 3. Live exploit path and before/after state

The strongest live instance at the pinned block is LMSR market

`0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac` — **“Will the Kansas City Chiefs win Super Bowl LXI?”**

- Market status at block 19878811: **OPEN**; USDC balance **37.143645 USDC** (`37143645` micro), `pool=36.316891`, `tradingFees=540754`, `b=14.167265301529621e18`, `tradingFee=2%`.
- `tradingDeadline=1802592000` (2027-02-14 08:00 UTC); `earliestResolveTime=1802620800` (2027-02-14 16:00 UTC); `settlementDeadline=1803225600` (2027-02-21 16:00 UTC).
- On-chain metadata (pinned by `VerifiableUri` hash `0xd1ec7d7e…`) says Super Bowl LXI is scheduled for **2027-02-14** and the resolution window runs through **2027-02-16T08:00:00Z**. At `earliestResolveTime` (16:00 UTC on 2027-02-14) the game has not kicked off and the winner does not exist; the oracle cannot return a valid outcome at that time.
- The observed live keeper `0x46148554865bcb4c2fd8f535221db63db0ef7c64` calls `resolveMarket` promptly at earliest-resolution boundaries (e.g. tx `0xafabf65f…` for another LMSR market at block 19536732, 19 s after its earliest time), and the relayer `0xddeccd13be18ce86e7985ba011da575ba16bb332` calls the WatchTower to fail markets seconds later (e.g. block 19536736). This is not hypothetical: the same pattern produced 59 failed markets at pin.

**Deterministic Foundry execution (deployed code via Gensyn mainnet fork at block 19878811):**

| Step | Attacker `0xA11CE` | Market state |
|---|---|---|
| Buy 75 outcome-0 (“Yes”) shares via `LmsrGateway.buyExactOut` before deadline | pays **40.317204 USDC** (2% fee included); holds `75e18` shares; final marginal price **0.943248 USDC/share** (`outcomeNewExp=199117269516844766168`, `newExpSum=211097620709326291134`) | pool grows from `36.316891` to ~`75.83` USDC; status OPEN |
| Warp to `earliestResolveTime+1`; call permissionless `resolveMarket(market)` | pays gas only (`KEEPER_FEE=0`) | status `AWAITING_SETTLEMENT`; `settlementLocked=true` |
| Relayer returns indeterminate outcome / `failMarket(market)` | — | status **FAILED** |
| Attacker calls `liquidate(market,[0])` | receives **70.743550 USDC** for the 75 shares | pool pays 70.743550; remaining pool/fees accrue to creator/losing payout sweep |

**Net attacker profit before gas:** `70.743550 − 40.317204 = 30.426346 USDC` (≈75.5% return over ~7 months of lockup; with a market near deadline, lockup is only days/hours). The creator (`0x81468Bdf9E5fD119e05390Dc88d7768fDcf76154` for this market) and existing holders fund the difference. The PoC uses `vm.mockCall` on the relayer’s `resolveMarket(address)` and `vm.prank` of the real relayer address for `failMarket` only to simulate the oracle failure boundary in a live open market; a second test performs a **no-mock historical replay** on a real failed market.

**Historical no-mock replay (`0xb0e4b81341aae56f63ce086cca53731e74dbee76`, “Will Roni have at least 15 touches in Avs vs FC Porto B on Dec 27, 2026”):**

- Keeper `0x4614…` called `resolveMarket`; relayer failed the market at block **19847670** (timestamp 1798411499) after `earliestResolveTime`.
- Buyer `0x80e466cbc5b29292e2b741cefaa7d5fb9e7adef1` bought `20.051038e18` outcome-0 shares for **9.547521 USDC** (5 buys: 9.547521 + 0.896734 + 0.543706; 2 sells: 1.383395) and at block 19859455 liquidated the outcome-0 position for **19.140472 USDC**. Single-position gain **+9.592951 USDC**; full market trading + liquidation PnL **+9.535906 USDC**.
- Our fork at block 19847669 (before the real fail transaction) reproduces the exact liquidation output **19,140,472 micro USDC** with no mocked market behavior.

Additional realized examples on the same code:
- `0x1bcdc38f344e6ff2292d56d880fd8932a8978628` (BTC > $46,450 at 10:00 UTC on Dec 20): 20 buys/2 sells, last buys 55–75 s before deadline; market failed 31 s after `earliestResolveTime` (block 19536736); liquidator `0x665fad5f…` received 28.311279 USDC across its shares; market PnL for that actor +10.602407 USDC.
- `0x57a4f4b54ab2b1d3c35cf9c361bf99ffe5cb03f8` (DPM-auto, Silver Futures 4-outcome market): 88 buys, 166 sells, 8 buyers; failed 30,029 s after deadline; external positive PnL includes +32.19 USDC (`0x14977bd…`), +33.36 USDC (`0xc085da…`).
- Across all **59 failed markets** (38 DPM-auto + 21 LMSR) at pin, 26 had buys; external trading+liquidation net PnL is **+114.73 USDC** in aggregate (positive external payouts 320.85 USDC vs negative 206.12 USDC), with top external addresses `0x0871…` +100.98, `0x181c…` +41.85, `0xc085…` +33.36, `0x14977…` +32.19, `0x665f…` +26.38 USDC.
- The exploit is not unique to LMSR: legacy and DPM-auto markets use the same final-marginal-price liquidation (`DynamicParimutuelMath.liquidatorTotalReward`); 59 failed + 80 expired (legacy 73, DPM-auto 4, LMSR 3) markets exist. Legacy markets are additionally exposed to creator withholding (`submitWinner` only marketCreator) until `settlementDeadline`.

## 4. Pinned-block exposure (block 19878811)

| Family | Markets | USDC held at pin | OPEN | AWAITING | SETTLED | EXPIRED | FAILED |
|---|---:|---:|---:|---:|---:|---:|---:|
| Legacy DPM v1.0 | 346 | 7,412.93 | 16 ($5,806.04) | — | 257 ($1,417.88) | 73 ($189.02) | — |
| DPM auto | 479 | 2,529.68 | 5 ($234.49) | — | 432 ($41.64) | 4 ($293.85) | 38 ($1,959.70) |
| LMSR | 856 | 5,761.25 | 85 ($4,449.57) | 8 ($601.94) | 739 ($688.56) | 3 ($9.48) | 21 ($11.70) |
| **Total** | **1,681** | **15,703.86** | **106 ($10,490.09)** | **8 ($601.94)** | 1,428 | 80 | 59 |

The 106 OPEN + 8 AWAITING markets hold **11,092.03 USDC** of capital that is potentially reachable by the terminal-liquidation path if the oracle fails/expires after the attacker’s position is opened. Not all of it is profit; the live Super Bowl market alone offers **30.43 USDC** deterministic profit in the simulation above, and 59 failed markets demonstrate realized external extraction. The remaining 4,611.83 USDC in settled/expired/failed markets is not freely withdrawable by an outsider (creator sweeps/refunds or existing holder claims).

## 5. Economics and preconditions

- **Cost:** only USDC position capital + gas; no flash loan needed (position must exist before `tradingDeadline`). Approval is only to the market proxy for the exact buy; no persistent privilege.
- **Return:** for LMSR, the last-buyer payout gain is approximately `shares × (final marginal price − average cost)` minus 2% trading fee; our 75-share buy earns 30.43 USDC on 40.32 USDC. Concentrated purchases near expiry maximize `finalPrice − averageCost`; the fuzz test confirms positive terminal payout for every purchase size 1–100 shares on the live market.
- **Gate:** market must reach `FAILED` or `EXPIRED` after the position is taken. On the live Super Bowl market the criteria window is explicitly misaligned with `earliestResolveTime` (game scheduled after resolution starts; window ends 2027-02-16, resolution starts 2027-02-14 16:00 UTC), and the on-chain keeper/relayer pattern historically fails markets promptly when evidence is unavailable (59 failed markets; LMSR failures 31–967 s after earliest). If the oracle instead settles correctly, the attacker takes normal outcome risk and cannot liquidate.
- **Capital lockup:** from buy to resolution/expiry; can be minimized by entering near deadline or selecting markets already near `earliestResolveTime`.
- **Counterparty:** creator liquidity subsidy and other holders in the pool; the pool remains solvent (`tokensOut <= pool`), so this is a value reallocation/payout-design bug, not insolvency.

## 6. Reproduction

Harness (source retained in workdir):

- `research/campaigns/remaining-defi-categories/waves/wave_47/work/delphi/fuzz/test/DelphiTerminalLiquidation.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_47/work/delphi/fuzz/foundry.toml`

Commands (GitHub Actions CI, isolated fresh Ubuntu VM via `ci/ci_heavy.sh`):

- `forge test --match-contract DelphiTerminalLiquidationTest -vvv` — run `52337764491` (3/3 PASS; 256 fuzz runs) and `52343893505` (3/3 PASS; **1,000 fuzz runs**).
- Logs: `work/delphi/ci-artifacts/run-52343893505/audit-ci-w47-delphi-fuzz/ci-run-fuzz.log`.
- Key output:
  - `test_live_superbowl_terminal_liquidation`: tokensIn `40317204`, outcomeNewExp `199117269516844766168`, newExpSum `211097620709326291134`, liquidation payout `70743550`, net profit `30426346` micro USDC.
  - `test_historical_failed_market_replay`: payout `19140472`, single-position profit vs 9.547521 USDC buy `9592951` micro USDC.
  - `testFuzz_quote_terminal_payout_exceeds_cost(uint96)`: runs 1000, PASS.

## 7. Risks, limits and caveats

- **Oracle gate:** the live test cannot force the real off-chain oracle to fail inside a fork; it simulates the relayer response with `vm.mockCall`/`vm.prank` (documented model change). The historical replay uses real failed-market state and the real relayer role with no oracle mock. The 59 failed markets and keeper/relayer transaction pattern show the gate is routinely met on this deployment.
- **Independent risk of loss:** if settlement succeeds, the outcome position can lose its full purchase cost; the attack is a conditional exploit/strategy, not a risk-free arbitrage on every market.
- **Admin changes:** gateway/relayer implementations are timelocked (3-day delays); a future upgrade or relayer change could alter resolution failure behavior, but no privileged action is required now and the current deployed code is frozen at the pinned block.
- **Materiality:** live market profit is small in absolute dollars (30 USDC on the Super Bowl market; historical realized trader profits ~+9.5 to +32 USDC per market, +114.73 USDC external net across 59 failed markets). The bug class scales with market liquidity and is repeatable permissionlessly across the 106 open + 8 awaiting markets (11,092 USDC principal), and it enables a trader to take one-sided positions backed by the creator’s subsidy with a known exit price upon oracle failure.
- **No privileged role required:** attacker only needs a funded address, USDC approval, and normal public gateway calls. The same result is achieved by any external actor and has occurred in production.

## 8. Source/evidence index

- Pinned market scan: `/tmp/opencode/delphi_market_state_pin.json` (copying small summary `work/delphi/evidence/delphi_pin_summary.json`), block 19878811; 1,681 market proxies.
- Lineage: `work/delphi/evidence/delphi_lineage.json` (4 deployers, 26 code-bearing creations, 1,685 factory children, code-hash clusters).
- Failed-market flow/PnL data: `work/delphi/evidence/delphi_failed_pnl.json` / `delphi_failed_pnl.txt` (59 markets, subgraph + on-chain balance scan), examples `0xb0e4...`, `0x1bcd...`, `0x57a4...`.
- Trail of Bits report: `2026-09-gensyn-delphi-lmsr-markets-automated-settlement-securityreview.pdf` (TOB-GEN-LMSR-1, fix review).
- CI runs: `52337764491` (`poc2`), `52343893505` (`fuzz`); CI artifacts under `work/delphi/ci-artifacts/`.
