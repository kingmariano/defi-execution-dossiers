# RobinIndex (RBDX) — unbacked rebateReserve + redeem `maxRebateUsd` enables draining all vault NAV

- **Campaign:** remaining-defi-categories, Wave 27, Agent 13
- **Target:** RobinIndex (slug `robinindex`, category `Indexes`, track `farm-leverage`, queue rank 1326)
- **Chain:** Robinhood Chain (chain ID 4663)
- **Pinned block:** 145312334 (timestamp 1798077765)
- **Verdict:** EXTRACTABLE — confidence HIGH (deterministic; verified against deployed bytecode on fork)
- **No EX number assigned** (parent assigns from EX-01).

## Protocol / addresses

| Role | Address | Evidence |
|---|---|---|
| RBDXVault (core) | `0xc3ce9C84E9E012A32dFf7B7B0E2d44A30A96477e` | 8,219 B runtime, Keccak `0x76e8fb0b0b8e4cb87b8c60eb480fb597f426c577cb3a334978c376112ae63cb7`; Sourcify exact_match; deployer CREATE nonce 3, creation tx `0x452a654c...` |
| AssetRegistry | `0x6b61Aa9576Eb6Cbb19ac6aB350519Ac37f9CCE79` | 3,508 B, hash `0x82b7ecf1...`; Sourcify exact_match; CREATE nonce 2 |
| RBDXToken | `0x1914C83bc4E8bB36EB8eaA36f866969Fd2252030` | 2,469 B, hash `0xf606b836...`; Sourcify exact_match; CREATE nonce 1 |
| Admin Safe (2-of-3) | `0x904B8B54b3734C2Bb0E26b06ab41E1d22a459eF8` | SafeL2 proxy (`0x29fcB43b...`), threshold 2, owners 3, modules none |
| Deployer EOA | `0xe7Ed117fd5a77030AA17Eeec749e9f9b0669e9e5` | CREATE nonce 1/2/3 only 3 contracts; all roles renounced |
| Currently held asset | MSFT Stock Token `0xe93237C50D904957Cf27E7B1133b510C669c2e74` | Robinhood Chain Stock Token proxy (283 B), Chainlink feed `0x45C3C877C15E6BA2EBB19eA114Ea508d14C1Af2E` |
| Dust second asset used by PoC | NVDA Stock Token `0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC` | feed `0x379EC4f7C378F34a1B47E4F3cbeBCbAC3E8E9F15` |

## Root cause (state inconsistency)

`RBDXVault` maintains a USD-1e18 bookkeeping ledger `rebateReserve` that caps weight-deviation rebates. The intended invariant in `docs/DESIGN.md §4` is that `Σ rebates paid <= Σ penalties collected + reserve-funding dev-fee` and that rebates are only paid from that reserve. The code, however:

1. Leaves penalty value inside NAV (it reduces shares minted / token payout, so penalty USD remains backing all shares).
2. **Never decreases `rebateReserve` when shareholders redeem/withdraw the NAV that supposedly backs it.** Redemptions burn their pro-rata share of NAV including prior penalties, while the ledger stays credited.
3. On `redeem()`, computes `maxRebateUsd = ((balancePre - notionalTokenOut) * price) / 1e18` — the USD value of the remaining token balance in the vault — and allows a negative `weightFeeBps` rebate up to `min(wanted, rebateReserve, maxRebateUsd)` to be paid out by transferring that token balance to the redeemer.
4. `_weightFeeBps` magnitude is based on post-trade deviation and capped at `maxWeightFeeBps = 100` (1%). For a ≈100%-MSFT vault with MSFT target weight 1.853%, reducing MSFT weight by even a tiny amount improves deviation and awards the full -100 bps (1%) rebate.

At the pinned block the vault state proves the unbacked ledger:
- `nav()` = `128,588,102,570,266,685` USD-wei (**$0.128588**)
- `rebateReserve()` = `1,048,537,236,056,616,289` USD-wei (**$1.048537**) → **8.15× NAV**
- `totalSupply(RBDX)` = `106,279,904,209,487,811` wei (0.10628 RBDX), `indexPrice` = `1,209,900,437,215,367,553`
- Vault holds only MSFT: `balanceOf(vault)` = `278,051,190,384,815` wei (0.000278 MSFT = $0.128588); MSFT price = `462,461,974,690,000,000,000`; MSFT target weight = `18,530,148,941,697,343` (1.853%)
- `maxWeightFeeBps = 100`, `devFeeBps = 10` (0.1%), `rebateFundingBps = 0`, `mintRedeemCooldown = 900` s

## Exploit path (permissionless, unprivileged)

Attacker needs ~$12.9 of MSFT and a dust amount (~$0.0001) of any other listed Stock Token (e.g., NVDA). No admin role, no oracle manipulation, no signature.

1. **Mint MSFT (main deposit):** approve and call `vault.mint(MSFT, A, 0)` with `A = 27,894,185,264,955,453` raw MSFT (`0.027894` MSFT, $12.90). Because vault is 100% MSFT and remains 100% MSFT, `currentWeight == nextWeight == 1e18` exactly (integer floor), `_weightFeeBps` returns 0 (tie → neutral). Only the 0.1% dev fee (`27,894,185,264,955` raw MSFT to devTreasury) is charged; net `netM = 27,866,291,079,690,498`, `usdIn U = 12,887,099,999,999,999,859` USD-wei.
2. **Mint NVDA dust (creates second held asset):** approve and call `vault.mint(NVDA, B, 0)` with `B = 712,554,178,062` raw NVDA ($0.0001). Vault now holds MSFT and NVDA; NVDA mint earns a small rebate (`feeBps = -99`, rebate `r1 ≈ 99e9` USD-wei) from `rebateReserve`. Vault `heldTokens = [MSFT, NVDA]`.
3. **Bypass cooldown:** transfer all minted RBDX (`10,651,372,297,757,125,176 + 83,386,208,399,267` wei) to a fresh wallet/contract with `lastMintTimestamp == 0`. `RBDXToken.transfer` is ungated; `RBDXVault.redeem` only checks the caller's own `lastMintTimestamp` (`mintCooldownEnds`).
4. **Redeem all RBDX into MSFT:** from the fresh address call `vault.redeem(MSFT, rbdxBalance, 0)`.
   - `usdAmount = 12,887,199,909,770,818,934` USD-wei.
   - `balancePre(MSFT) = 28,144,342,270,075,313` raw = $13.015788; `notionalTokenOut = 27,866,507,118,578,638` raw; remaining MSFT after notional ≈ `$0.128488` (`maxRebateUsd = 128,488,192,799,447,629` USD-wei).
   - Weights: current MSFT weight ≈ 99.99%, target 1.853%; after paying notional, MSFT weight ≈ 99.92% while NAV after ≈ old holders' claim 0.128588 → `devAfter < devBefore`, `weightFeeBps = -100` (1% rebate). Wanted rebate = 1% × `usdAmount` = `128,871,999,097,708,189` USD-wei; clamped by `maxRebateUsd = 128,488,192,799,447,629` (and reserve 1.048e18) → **actual rebate = 128,488,192,799,447,629 USD-wei ($0.128488)**.
   - `rawTokenOut = 28,144,342,270,075,313` = **entire MSFT balance of the vault**. `_splitDevFee` takes 0.1% (`28,144,342,700,075` raw) to devTreasury; `amountOut = 28,116,197,927,805,238` raw MSFT.
   - Vault is left holding only the $0.0001 NVDA dust; existing RBDX holders' NAV drops from $0.128588 to $0.0001. The attacker takes the entire old MSFT backing (minus the 0.1% redeem dev fee).

## Before/after state (pinned block 145312334)

| Quantity | Before | After exploit |
|---|---:|---:|
| Vault MSFT balance | 278,051,190,384,815 wei | 0 (dust removed; `rawTokenOut == balancePre`) |
| Vault NVDA balance | 0 | 712,482,922,656 wei (≈$0.0000999) |
| Vault `nav()` | 128,588,102,570,266,685 ($0.128588) | ≈100,000,000,000,000 ($0.0001) |
| Vault `rebateReserve()` | 1,048,537,236,056,616,289 | 920,048,054,247,168,660 (decreased by NVDA $0.000099 and MSFT $0.128488 rebates) |
| RBDX totalSupply | 106,279,904,209,487,811 | 106,279,904,209,487,811 (attacker shares minted then burned; net ≈ old supply) |
| Attacker MSFT spent | 27,894,185,264,955,453 wei ($12.900000) + 712,554,178,062 wei NVDA ($0.000100) | — |
| Attacker MSFT received | — | 28,116,197,927,805,238 wei ($13.002672) |
| **Attacker net USD profit** | — | **+102,572,414,467,696,778 USD-wei = +$0.102572** |
| Old holders' NAV | $0.128588 | $0.0001 (loss $0.128488, captured as rebate) |
| Dev fees paid to devTreasury | — | 0.001×deposit + 0.001×raw redeem = ~$0.0258 |

Exact integer model matches `RBDXVault.sol`/deployed bytecode formulas (verified against fork in `work/robinindex/fuzz`; see PoC path below).

## Economics

- **Gross extraction:** $0.102572 per exploit at current vault state (bounded by current NAV $0.128588 minus ~20% round-trip dev fee to reach the 1% rebate threshold of ~$12.9 capital).
- **Capital:** ~$12.9 MSFT + $0.0001 NVDA. No lockup: RBDX is transferred to a fresh address to bypass the 900 s cooldown; all steps can be in one block/atomic helper.
- **Gas:** Robinhood Chain gas price at pin = `20,002,000` wei (0.020002 gwei); ETH ~$1531.8. 6–7 transactions or an atomic helper ≈0.6–0.9M gas → **$0.018–$0.028** gas cost.
- **Sourcing/exit:** MSFT liquidity is deep: Uniswap v4 MSFT/USDG 0.3% pools with $135.6k and $51.5k reserves; MSFT/SPY 0.03% pool with $193.2k reserves; SPY/USDG 0.01% pool $344.5k. Route USDG→SPY→MSFT (fees ~0.04%) round-trip cost on $13 ≈ **$0.010**; selling the ~$0.10 profit is negligible. Direct MSFT/USDG 0.3% round-trip would cost ~$0.078 (marginal); use the 0.03%/0.01% route or a Uniswap v4 flash/unlock of MSFT (0.05% pool fee ≈ $0.0065; `MSFT/USDG 0.05%` pool exists with $931 reserve, or 0.3% deep pool $0.039).
- **Net after gas + swap/flash fee + slippage:** **≈ +$0.05 to +$0.08** (conservative base case $0.1026 − $0.0276 gas at 900k − $0.0104 round-trip route − small slippage ≈ **+$0.064**). Positive with or without flash loan; holding MSFT capital removes sourcing/exiting fees entirely.
- **Trigger/gate:** none on-chain beyond possessing/buying ~$12.9 MSFT and any nonzero dust of a second listed Stock Token; all assets liquid and vault unpaused at pin. No timing/oracle gate. Profit scales linearly with vault NAV: max extractable is ~0.8×(1−dust fraction)×NAV because dev fees are 0.1% on both deposit and redeem and the 1% rebate requires ~100× NAV of MSFT volume.

## Why this is unintended (not the accepted 1% rebalancing design)

- The protocol's documented invariant is violated on-chain: `rebateReserve` ($1.0485) exceeds total vault NAV ($0.1286); the ledger is an unfunded liability, not a segregated pool.
- The rebate is paid out of existing holders' MSFT balance via `maxRebateUsd`, not out of a funded reserve; the attacker extracts the whole old NAV with a same-asset deposit + dust second asset + redeem, leaving old holders with dust.
- The `_splitDevFee` cap and `_weightFeeBps` tie behavior do not protect NAV: the 0.1% dev fee is only 20% of the 1% rebate and is paid from the attacker's deposit, leaving ~80% of old NAV profitable.
- Root fix: either make `rebateReserve` a backed/segregated reserve and decrement it on any NAV outflow/share burn, or compute rebates only from a funded penalty balance and cap redeem rebate to realized reserve funding that survives redemptions (never cap by `balancePre - notionalTokenOut` of remaining user/holder assets).

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_27/work/robinindex/fuzz/` (`test/RobinIndexFork.t.sol`, Foundry 1.10.1, solc 0.8.26, viaIR).
- Test: `test_PoC_rebateDrain_Exploit()` on Robinhood Chain fork at block 145312334:
  - `forge test --fork-url https://robinhood.drpc.org --fork-block-number 145312334 --match-test test_PoC_rebateDrain_Exploit -vv`
  - Deploys no mocks; calls deployed vault/token/registry addresses; uses `deal(..., false)` only to fund the attacker with MSFT/NVDA capital (totalSupply unchanged).
  - Asserts `profitUsd > $0.09`, attacker receives >99.9% of old MSFT balance, vault NAV falls, and logs exact amounts.
- Evidence file: `work/robinindex/evidence/state_pinned.json`, `work/robinindex/evidence/poc.log`; addresses file `addresses/robinindex.json`.
- Result JSON: `waves/wave_27/results/robinindex.json`.

## Risks / caveats

- **Liquidity/slippage:** profit is small ($0.10 gross at current TVL) and depends on sourcing ~$13 MSFT at ≤~0.5% total cost; verified pools provide deep MSFT/SPY and SPY/USDG routes. If MSFT liquidity were unavailable, an attacker already holding MSFT (e.g., any Robinhood Chain stock holder) still profits directly.
- **Dev-fee rounding/parameters:** devFeeBps=10, maxWeightFeeBps=100 on-chain at pin; if governance raises devFee above ~1% (hard cap 1% only for devFeeBps=100 normally but setDevFeeBps allows up to 100 bps), profit shrinks; currently fixed.
- **Stale-oracle nuance:** `_nav()` skips reverting/stale assets; on-chain `maxOracleStaleness` is 259200s (3 days), not the 432000s in repo config (Safe batch not executed). Not needed for this exploit; if MSFT/NVDA feeds go stale, mint/redeem freezes (DoS) rather than helps. The exploit runs while both feeds are fresh (pinned block: MSFT feed updatedAt 1798067382, NVDA updatedAt 1798076249, block ts 1798077765, both fresh).
- **TVL:** DefiLlama TVL for RobinIndex is $0.12825 (matching vault NAV). Absolute profit is cents–$0.10 at current AUM; bug is structural and scales with AUM, and remains net-positive after gas/fees at current state per above.

## Falsifier (what would invalidate this finding)

A state observation showing `rebateReserve() <= nav()` with no ability to redeem more than fair share value, or a call trace showing that after the sequence above the attacker's USD gain is ≤0 (e.g., `weightFeeBps` is not negative on redeeming MSFT, or `maxRebateUsd` clamps to 0 while reserve is funded). Specifically, if the vault had no second held asset / `weightFeeBps == 0` on redeem, or if `rebateReserve` were decremented on share burn so `R <= old NAV`, the $0.1026 extraction would not exist. A live on-chain transaction at block 145312334 reverting `test_PoC_rebateDrain_Exploit` (or showing old MSFT balance remains) would overturn this dossier.
