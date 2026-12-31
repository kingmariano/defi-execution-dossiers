# EX-114 — Astro (ASTROLP / CrashGame) — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (live state + fork proof) · **State checked at:** block 145,880,000 (2026-12-24T19:48:15Z; chain ts 1798141695)
**Dossier:** `extractables/conditional/EX-114-astro-deposit-fee-jit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Astro's BankrollVault charges a 2% deposit dilution fee that stays in `poolAssets` and accrues to existing shareholders; a subsequent depositor's fee can be captured by an attacker who holds shares, and a share transfer to a fresh address bypasses the one-block withdrawal lock. The deployed code and state are unchanged and dormant: vault TVL is **442.899658 USDG**, game round 4497 has been `COMMITTED` with 0 players since 2026-10-22, and there are **0 vault/game logs** from the dossier pin through the fresh pin.

**Expected net now: $0.00** — no victim deposit exists and none can be manufactured; a self-deposit round-trip loses **−4.702003 USDG** (fresh fork control). Under the $500 budget (max A≈$498 after bridge fees), even the best possible victim deposit (B=1,000,000 USDG) yields only **+$5.318380 gross** and **≈+$2.96 net** after Relay bridge round-trip (~$2.35) and gas, below the $5 floor. All-in upfront capital for the tested A=490 plan is **$490.98**, but the conditional strategy is not economically viable and has no trigger. **NO-GO.**

## 1. Dossier re-derivation against live state

- Chain: Robinhood Chain, chain id **4663** (Arbitrum Nitro). Fresh pin: block **145,880,000**, hash `0x10cab1f4aac13efda3f6336ef1751b999d3ed4d8764a67068ee40be8ff98f236`, timestamp **1798141695**, base fee **20,024,000 wei**. Dossier pin 144,923,656 → fresh delta 956,344 blocks / 107,056 s (~1.24 days).
- Contracts (code sizes/keccak at fresh pin match dossier current set in `evidence/code_hashes.json`):
  - `BankrollVault` **0x58D2f2D46af20C357885d540A9c02fDD791Ee1CF** — 15,780 B / `0x62b19ef5...1087e9369`
  - `CrashGame` **0xcC679b67eE1AbC40C06CFE20ce4479EFFaD9A407** — 21,499 B / `0x65d381f5...e6f93ca6`
  - `ProvablyFair` **0x9e07AdC6EEa2eE5c781417f277634104210bA43f** — 1,343 B / `0xc53d11f6...7317c5e0`
  - `AccessController` **0x77b12cAA89F78be0702e4bC9613FAeaac66e70FB** — 2,485 B / `0xde56a53b...fb393a442`
  - USDG asset (live `vault.asset()`): **0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168** (6 decimals, symbol `USDG`), code 170 B / `0x864cc9ad...4f36a6`.
- Live vault state (`evidence/fresh_state_raw.json`): `totalAssets=442,899,658` (442.899658 USDG), `totalSupply=948,112,279,097,824`, `getSharePrice=467,138,000,000`, `highWaterMark=1,010,542,000,000`, `feeConfig=(dilutionFeeBP=200, withdrawalFeeBP=0, operatorFeeBP=5000, paused=false)`, `fundsInPlay=0`, `reservedExposure=23,842,236`, `totalPlayerBalances=16,532,200`, `maxDepositAmount=1,000,000,000,000` raw (1,000,000 USDG), USDG balance of vault **459,431,858** = 442,899,658 + 16,532,200 + 0 (solvent). `owner()=0x514157DB23c173D6693168c0505728AdB34a774F`; **`operator()=0xcb7a672a12a476ea72736bbdbee07d9d321783c9`** (not AC operator); AC `isOwner(owner)=true`, `isOperator(0x36D75c31...)=true`, attacker is neither.
- Live game state: `currentRoundId=4497`, round `state=1` (`COMMITTED`), `createdAt=1792680923`, `bettingDeadline=0`, `playerCount=0`, `totalBetsAmount=0`, `bankrollAtCommit=953,689,463`, `paused=false`. Dormant age at fresh pin **63.24 days**.
- Bug path present in deployed bytecode: `previewDeposit(490e6)=1,027,960,865,743,125` shares (2% fee reduces minted shares while full assets enter `poolAssets`), `previewRedeem(same shares)=480,199,999` raw at pre-deposit price (fork proof at fresh pin reproduces deposit/transfer/redeem behavior). Public functions are ERC-4626 `deposit/mint/withdraw/redeem/transfer/approve`; privileged functions (`setFees`, `setOperator`, `creditUsersAndSettle`, `reserveRoundExposure`, etc.) are owner/operator-gated. Share `transfer` does not propagate `lastDepositBlock`, so a fresh recipient has `lastDepositBlock=0` and can redeem same block.
- Dossier difference table (`evidence/reconciliation.json`): (1) dossier USDG string is a 39-hex typo; live asset is the 40-hex address above; (2) dossier only names AC operator 0x36D7…, but live `vault.operator()` is the distinct non-AC address 0xcb7a…; (3) dormancy is now 63.24 days with 0 logs since dossier pin; (4) Morpho **does** offer 0-fee USDG flashloans (dossier doubted lender availability) but atomic use is still impossible for this exploit; (5) dossier profits (+$90 at A=10k, +$1,811 at A=1M) require 20×–2,000× the $500 budget; budget-capped A=490 gives +$4.34 at B=10k and max gross +$5.19 at B=1M.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** Relay quote/v2 (live at collection): `0.33 ETH` ($508.872626 quoted) → `0.329788310716386357 ETH` on chain 4663 in ~1 s, fee ~$0.008; same source route into USDG: `0.33 ETH` → **507.883693 USDG** ($507.872012), total cost $1.00 (0.197%). Native gas token is ETH (same asset); no separate gas-token acquisition. Source gas $0.008 included. Fallback: LI.FI supported chain 4663 (quote endpoint returned HTTP 429 at collection time, label UNVERIFIED quote); Across supports chain 4663; Uniswap v3 WETH/USDG pool `0x52e65B17fB6E5BA00Ed806f37Afcd2DaA50271Ca` has **940,720.73 USDG + 4,792.67 WETH** reserves (~$8.3M) at pin, fee 100 (0.01%) (`evidence/morpho_and_pool_raw.json`), so direct WETH→USDG swap is deep. Fallback CEX: move USDG/USDG withdrawals are not verified on Robinhood Chain; bridge fallback is primary.
- **Target → ETH:** Relay quote: `500 USDG` → **0.323357992481439221 ETH** ($498.630396) in ~4 s; fee $1.358104 (0.272%). Fallback: swap USDG→WETH on the same Uniswap v3 pool (0.01% fee, negligible impact at <$500) then bridge WETH/ETH via Relay/LI.FI/Across. No lock at bridge; capital can be repatriated after a victim redemption.
- **Net repatriated:** with A=490/B=1M conditional gross +$5.19, bridge round-trip ≈$2.31 + gas ≈$0.01 leaves **≈$2.87** (A=498 max gives ≈$2.96). Without a victim, no profit; funding $490 USDG costs ≈$490.98 and returning it loses another ~$1.35.

## 3. Private mempool / front-running

- Robinhood Chain is Arbitrum Nitro with a sequencer; **no Flashbots Protect / MEV Blocker / private builder relay is verified for chain 4663**. There is no verified private mempool route. Mitigation if a victim deposit is pending: submit directly to the sequencer/RPC with pre-signed txs; use the same-block share-transfer bypass to minimize exposure; if ordering is available, bundle deposit→victim→fresh redeem in one block. Copycats: the vault deposit is public; any searcher seeing a victim deposit can self-deposit first (if a block is available) or copy the same-block sequence. No private ordering guarantee; treat as race/UNVERIFIED.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDG):** **feasible on-chain but cannot fund this exploit.** Morpho Blue on Robinhood Chain is at **0x9D53d5E3bd5E8d4Cbfa6DB1ca238AEA02E651010** (code 31,164 B, `flashLoan(address,uint256,bytes)` selector `0xe0232b42` present), fee **0 bps**, live idle USDG **63,714,271.422577 USDG** at pin. Fork-test at block 145,880,000 (`evidence/AstroFresh.t.sol`, `evidence/fork_fresh_astro.log`): borrower received and repaid **1,000 USDG** (gas 158,397) and **60,000,000 USDG** exact; Morpho USDG balance remained `63,714,271.422577` before/after. Canonical Aave V3 pool has no code on this chain; Uniswap v3 USDG/WETH pool also supports 0.01% flash swaps (~940,720 USDG side) as a smaller alternate.
2. **Acquisition-only flashloan:** not repayable from the victim-dependent exit in the same tx; standalone redeem returns less than loan (control: A=490 loses **4.702003 USDG**), so any atomic deposit→redeem flashloan reverts/loses.
3. **LP/receipt/PT token flashloan:** ASTROLP vault shares are ERC-20 but have no verified lending/DEX market or share flash source; acquiring shares requires the same USDG deposit. Not applicable.
4. **Flashloan + collateralized loop:** no USDG-collateral Morpho market identified; even a leveraged USDG position requires owned collateral and adds liquidation risk, and **cannot manufacture a victim deposit**. Not viable.
5. **Cross-chain/non-atomic substitute:** owned capital is required; bridge ~$490–498 USDG via Relay (section 2) fits the $500 budget but suffers sub-threshold conditional profit and no current trigger.
6. **Determination:** atomic USDG flashloan is **feasible (Morpho, 0 fee, 63.7M USDG cap, fork-proven)** but **impossible to use for the exploit because the attacker must hold shares across a separate future victim deposit transaction**; exploit requires owned non-atomic capital (tested A=490; min upfront $490.98).

## 5. Minimum capital and loopability

- All-in upfront for tested budget plan A=490 USDG: principal ≈$490 + Relay funding fee 0.197% (~$0.96) + Robinhood gas (~$0.011 for deposit/transfer/redeem ~350k gas at 0.020024 gwei, ETH $1534.23) = **~$490.98**. Max A under $500 budget ≈**498 USDG** (funding fee + gas). Fits $500, but there is no profitable action now.
- Break-even/profit (fork, fresh pin): A=490, B=1,000 → **+0.371949 USDG**; B=10,000 → **+4.341182**; B=100,000 → **+5.108647**; B=1,000,000 (vault max per deposit) → **+5.192619**. Same-block transfer bypass at A=490/B=10k → **+4.738682** (FRESH redeems 494.341182 USDG). A=498/B=1M → **+5.318380 gross**; after bridge round-trip + gas **≈+2.96 net**. Controls: A=490 alone **−4.702003**; A=498 alone **−4.738525**.
- **Loopability:** false. No atomic loop; profit requires one victim deposit; once victim deposits attacker redeems and exits. No repeated fee stream. Worst-case loss without victim = deposit fee leakage ~$4.70 + bridge round-trip ~$2.31 + gas ~$0.01 = **≈$7.02**; catastrophic loss (vault/upgrade/insolvency/USDG freeze) = full ~$498 principal.

## 6. Maximum profit and siblings

- Optimized under $500 budget: max A≈498, max victim single deposit 1,000,000 USDG → gross **+5.318380 USDG**, net after bridge/gas **≈+$2.96**; with tested A=490 net **≈+$2.87**. Any realistic smaller victim (e.g., B=10k) gives gross **+$4.34–$4.45** and net **≈+$2.0**, below the $5 floor even if a victim appears. **Expected net now = $0.00.** Dossier's +$90.07/$172.40/$1,811.71 require A=$10k/$100k/$1M (20×/200×/2,000× budget) and omit bridge costs.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Est. extractable now | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Current BankrollVault | Robinhood Chain 4663 | 0x58D2f2D46af20C357885d540A9c02fDD791Ee1CF | 442.90 USDG | $0 (conditional net max $2.96 under budget) | live, dormant 63.24 d, no victim; 0 logs since dossier pin | `evidence/fresh_state_raw.json`, `evidence/calculations.json` |
| Legacy vault 0x74D2… | Robinhood Chain 4663 | 0x74D2F9332d6C2a39B13A719e942EAbAD947fA555 | 0 assets / 0 supply; 2.7266 USDG = player balances | $0 | no surplus; exact liability match | `fresh_state_raw.json` legacy_vault_calls |
| Legacy vaults 0xC0B9…, 0x3625…, 0x651a… | Robinhood Chain 4663 | see `fresh_state_raw.json` | 0 / 0 / 0 | $0 | no assets | `fresh_state_raw.json` |
| Astros (Sui, addresses/astros.json) | Sui | different packages | — | $0 | unrelated protocol/name; no code overlap | `addresses/astros.json` |

- Duplicate/overlap: `pocs/INDEX.csv` has only EX-114 Astro; prior EX-01–EX-83 reports and other campaign repos contain no Astro overlap. `addresses/astro.json` lists 20 contracts across 5 generations, all on Robinhood Chain; current vault is the only one with NAV.

## 7. Timing, locks and maturity

- No fixed epoch/oracle/report gate. The only gate is an **external victim deposit** of USDG into the vault (or mint); cannot be manufactured by unprivileged code. Self-deposit loses fee to existing LPs; game is dormant with no players. No permissionless winner/refund path creates new `poolAssets`.
- Withdrawal lock is one block (`lastDepositBlock`) but share transfer to a fresh address bypasses it; no >24 h lock/maturity. If a victim deposit arrives, attack can execute same block (pre-deposit or bundle) or next block; maturity days = 0.
- Dated calendar: T0 (now) no victim → wait indefinitely; T_victim unknown external deposit; T_victim (or same block via FRESH) redeem; T_exit USDG→ETH Relay ~4 s. Because wait is unbounded and expected net now is $0, waiting is uneconomic; cannot force T_victim.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault/game bytecode unverified; hidden guard/upgrade/pause before execution | L | H | Recheck codehash/code size at pin; fork PoC at fresh pin; owner differs; abort on code/asset change | Unverified source; admin can upgrade/pause |
| Market: NAV/game P&L or USDG depeg while holding shares | M | H | Same-block bypass avoids cross-block NAV move; monitor; small holding window | Victim timing unknown; USDG stablecoin/freeze risk |
| Execution: RPC/sequencer failure, nonce/ordering, preflight balance/approval | M | M | Dry-run script; chain id 4663 check; direct sequencer; preflight code/owner/amount | Copycat/failed tx gas |
| MEV/front-running: copycat sees victim deposit or attacker deposit and front-runs fee capture | H | M | Same-block bundle/direct RPC; pre-signed; no private mempool verified | No ordering guarantee; race loss |
| Bridge: Relay/LI.FI failure/delay/lost funds on ETH→USDG or USDG→ETH | L | H | Use quote fallback (LI.FI/Across/DEX); small amounts; verify receipt; split | Bridge counterparty/slippage/fee ~$2.35 roundtrip |
| Regulatory/legal: USDG/Paxos freeze, KYC, sanctions, token blacklist | L | H | Use compliant self-custody; check token status; limit exposure | Stablecoin issuer control |
| Counterparty/admin: owner/operator roles or AccessController can settle/upgrade/config fees | L | H | Verify attacker not privileged; no admin path used; monitor | Centralized operator key risk |
| Token behavior: USDG 6 decimals, ERC-20 proxy, possible freeze/fee | L | M | Verify decimals/asset() live; preflight balance; use exact raw amounts | Proxy/token control |
| Trigger/timing: no victim enters for weeks/months; dormant game | H | H | Cannot manufacture victim; NO-GO; only re-evaluate if fresh large deposit appears | No realizable profit now |

**Worst-case loss:** no-victim deposit round-trip loses **$4.702003** fee leakage + ~$2.31 bridge round-trip + ~$0.01 gas = **≈$7.02**; if vault insolvency/USDG freeze/exploit while holding, full principal **≈$498** at risk. Never risk more than the $500 budget; currently do not execute.

## 9. Execution package

- Files: `broadcast/AstroConditional.s.sol` (self-contained Foundry script; reads `PRIVATE_KEY` via `vm.envUint`, `STAGE`, `DEPOSIT_USDG`, `FRESH_ADDRESS` only from env; `vm.startBroadcast` only in deposit/transfer/redeem stages; preview default is read-only), `broadcast/run.sh` (dry-run default, `--broadcast` refused unless via submit), `broadcast/submit.sh` (requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`), `broadcast/foundry.toml`, `broadcast/unsigned_txs.json` (unsigned approve/deposit/transfer/redeem templates; no signatures), `broadcast/README.md`.
- Commands (run from `execution-campaign/reports/EX-114-astro-deposit-fee-jit/broadcast`):
  ```bash
  export RPC_URL=https://rpc.mainnet.chain.robinhood.com   # env var; no key in files
  export PRIVATE_KEY=<dummy test key for preview or real key only in your shell>
  ./run.sh --dry-run          # default STAGE=preview; sends nothing
  # conditional deposit simulation/broadcast (only if NO-GO conditions change):
  STAGE=deposit DEPOSIT_USDG=490000000 ./run.sh --dry-run
  CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<private/direct RPC> STAGE=deposit ./submit.sh --broadcast
  ```
- Preflight checks: chain id must be 4663; sender must not be owner/operator; vault totalAssets>0; code present; previewDeposit/previewRedeem logged. Abort on wrong chain, code/asset change, insufficient balance, or unexpected role. Evidence dry-run log: `evidence/broadcast_dryrun.log` (chain 4663, `STAGE=preview`, totalAssets 442,899,658, previewDeposit(490e6)=1,027,960,865,743,125 shares; no transaction sent).
- No private mempool exists on Robinhood Chain; use direct sequencer/private RPC if available; never submit publicly without considering copycats. Rollback/exit: if deposit lands but no victim appears, redeem after one block (loses ~$4.70 + bridge); if transfer to FRESH lands, FRESH must redeem with its own key/env; keep `FRESH_ALLOWED`/`FRESH_ADDRESS` only in env. **Do not broadcast while NO-GO.**

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers: (1) no victim depositor exists at fresh pin and none can be manufactured — self-deposit loses 4.702003 USDG, vault/game logs since dossier pin are 0, game dormant 63.24 days; (2) even in the best-case within the $500 budget (A=498, victim B=1,000,000), gross profit is only $5.318380 and net after bridge/gas is **≈$2.96**, below the $5 floor; tested A=490/B=10k is only +$4.34 gross/~$2 net. What would flip: a confirmed victim deposit of >~$500–$10k+ while keeping budget; even then under-budget net remains <$5 unless a much larger victim/higher budget is available; with >$500 capital (A=10k+, B=10k) gross >$90 but still 20× budget and requires live victim. Residual caveats: unverified bytecode source, no private ordering route on Robinhood Chain, bridge quote point-in-time, USDG freeze risk.

## 11. Evidence index

- `evidence/fresh_state_raw.json` — fresh pin block 145,880,000, all vault/game/AC/USDG raw calls, legacy vault calls.
- `evidence/code_raw.json` + `evidence/code_hashes.json` — fresh bytecode and keccak/size; `evidence/logs_since_dossier_pin.json` — 0 vault/game logs from 144,923,656 to 145,880,000.
- `evidence/morpho_and_pool_raw.json` — Morpho code/hash/balance/selector check + Uniswap v3 WETH/USDG pool reserves/slot0/fee.
- `evidence/fork_fresh_astro.log` + `evidence/AstroFresh.t.sol` — 7/7 fresh-pin fork tests (budget A/B matrix, same-block bypass, controls, Morpho 0-fee flashloan 1k/60M).
- `evidence/bridge_quotes.json` — Relay quote/v2 ETH→Robinhood ETH/USDG and USDG→ETH; `evidence/prices.json`, `evidence/calculations.json`, `evidence/reconciliation.json`, `evidence/unverified.md`.
- `evidence/broadcast_dryrun.log` — guarded preview dry-run; no broadcast. UNVERIFIED: private mempool/ordering on Robinhood Chain, future victim timing, unverified source, full USDG-collateral market enumeration.
