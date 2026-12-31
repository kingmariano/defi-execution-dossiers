# EX-110 — AquaBera — Berachain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:55:32Z / block 30563708 (chain id 80094)
**Dossier:** `extractables/conditional/EX-110-aquabera-kodiak-wasabee-first-depositor-donation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Kodiak/Wasabee ICHI-style vault code really does accept a zero-share deposit and uses
`MIN_SHARES=1000`: on a freshly created empty vault, attacker deposits 1 wei → 1,000 shares, donates
`D≈999×V`, a separate victim deposits `V` → 0 shares, attacker withdraws `D+V+1` and keeps `+V`
(fork-reproduced again at fresh pin **30563708**, tests PASS). But **all 24 live Kodiak and 8 live
Wasabee vaults have nonzero `totalSupply()`**; the only zero-supply vault is a Honeypot different
template whose 0.014282916176078467 WBERA uncollected fees cannot be withdrawn (fork-proven). The
trigger is an **external victim deposit**, not manufacturable permissionlessly. Expected net now is
**$0**; minimum capital for a $5 victim is ~**$5,020** (donation $4,994–$5,005 + acquisition + gas),
far above the $500 budget (within $500, max victim profit ≈ $0.50). Flashloans cannot help: the
donation must stay locked across the victim transaction (atomic repayment impossible), and live
Berachain provider liquidity/fees fail the exact math. **NO-GO / `no_go`**; complete guarded package
in `broadcast/`.

## 1. Dossier re-derivation against live state

- **Chain / protocol:** Berachain mainnet (chain id 80094). AquaBera runs three vault families:
  - Kodiak factory `0x8cCd02E769e6A668a447Bd15e134C31bEccd8182` (4,972 B), **24** vaults;
  - Honeypot factory `0x1bf5e51eCacdfEA65ae9276fd228bB8719ffcA7E` (4,219 B), **7** vaults;
  - Wasabee factory `0x7d125D0766C968353454b7A67bB2D61a97E5665d` (4,219 B), **8** vaults;
  - Kodiak Aux `0x7f659c9010e5566a2628d1eaf0cebf149be3dc06` (4,972 B), **0** vaults.
- **Pins:** dossier pin **30,505,400** (block hash `0xb4b62d8ac08803a9d610005715b276cc05e04326f95139c5f0ed065cf9d8886d`, 2026-12-23 11:31:56Z). Public RPC has pruned state at that block (`state at block #30519497 is pruned`); fresh live state was read at **30,563,708** (`0x86ac8fe3de64bdd0d576106769dfb6de5d918f402421af4f1b0a18dce2e9be94`, timestamp `0x...` = 2026-12-24T19:55:32Z, baseFee 1,000,000,000 wei). Dossier archived state was compared against fresh state in `evidence/dossier_comparison.json`.
- **Deployed code unchanged (SHA-256 matches dossier archive):**
  - Kodiak factory `c7801504a0ddf8b81b706d6439b25d5bcdfa574c343091f4ab6f4a9aa5c98f02`, Wasabee `25b64d8959fb56e04639e078cbe81415bf633a490911e71c9cc50dd43a5d1634`, Honeypot `d635ddfddacb2fd3f92ff1f31698de27bdc783ef1dd6219f3258c0c14d8bc8b2`, Kodiak Aux `cb1109d3033fdb0005423d19bc6013ab9b612a5104975b8d1d1a28547fb96b7e`.
  - All **39/39** vault runtimes have unchanged SHA-256 (24 distinct Kodiak hashes, 8 Wasabee, 7 Honeypot; full keccak/sha256/size in `evidence/live_state.json`); no upgrades/proxies or new vaults. Total priced TVL ≈ **$1,484** (Kodiak $1,050, Honeypot $184, Wasabee $251; 19 token occurrences unpriced in DefiLlama; `evidence/calculations.json`).
- **Exact bug path (deployed code + fresh-pin fork):** `deposit(deposit0,deposit1,to)` sets `shares = amounts * MIN_SHARES` when `totalSupply()==0` (`MIN_SHARES=1000`; PoC first deposit 1 wei token1 → exactly 1,000 shares); when supply >0, `shares = amounts * totalSupply / poolValue`; there is **no `require(shares>0)`**. Attacker donates `D` directly to the vault, victim deposit `V` mints `floor(V*1000/(1+D+V)) = 0` shares without reverting, attacker `withdraw(1000)` receives `D+V+1`; net attacker PnL = `V`.
- **Fresh-pin fork proof (`evidence/fork_fresh_pin.log`, block 30563708):**
  - Kodiak `createICHIVault(WBERA,false,HENLO,true,10000)` → fresh vault; attacker `deposit(0,1)` = **1,000 shares**; `V=1e27 wei HENLO` (1e9 HENLO), `D=1001V=1.001e30 wei`; victim `deposit(0,V)` = **0 shares**; attacker withdraw = `D+V+1`; PnL `1e27 wei HENLO` = `V` — **PASS**.
  - Wasabee `createICHIVault(WETH,false,WBERA,true)` → fresh vault; attacker first shares **1,000**; `V=100,000e18 WBERA`, `D=1001V`; victim shares **0**; attacker PnL `1e23 wei WBERA` = `V` — **PASS**.
  - No-victim control: deposit 1 wei + donate `1001000000000000000` wei → withdraw 1,000 shares returns `1001000000000000001` = donation+1, attacker net **0** before gas — **PASS** (recoverable only if still sole holder).
  - Live empty Honeypot `0x6fD17545d7787FDF7E8Ce6911D2D206a46d764A4` (`totalSupply=0`, `getTotalAmounts=14,282,916,176,078,467 WBERA wei` = **0.014282916176078467 WBERA ≈ $0.000975**): deposit 1e15 WBERA / withdraw returns exactly deposited `1e15`; vault `getTotalAmounts` unchanged; leftover fees **not capturable** — **PASS**.
  - Low-supply Kodiak `0xa4eF88d79072CBb070Be4Ad9D90A5dEd4D8FA8e0` (`totalSupply=196,498,244,874,311,501`): deposit 0.1 WETH → withdraw 0.0999891 WETH, no gain; cannot capture existing assets — **PASS**.
- **Difference table (dossier vs live):**

| Item | Dossier claim @ pin 30,505,400 | Live observation @ fresh pin 30,563,708 | Difference / impact |
|---|---|---|---|
| Vault counts/code | 24 Kodiak + 7 Honeypot + 8 Wasabee; templates `MIN_SHARES=1000`, no zero guard | Same 24/7/8; 39/39 vault SHA-256 + 4 factories identical; fresh fork reproduces victim=0 shares | Bug real and unchanged |
| Vault supplies | All 39 have supply ≥1.3e16 except Honeypot `0x6fD...` supply 0 | Same; only `0x04fD...` supply changed from `1217661336706287276716780827515` → `1217660400270303727743338744297` (normal vault activity) | No newly emptied target |
| Empty Honeypot leftover | `14,282,916,176,078,467` WBERA "leftover uncollected fees" | Same raw value = **0.014282916176078467 WBERA ≈ $0.000975**; withdraw returns only deposit; collect/withdraw cannot touch it | Valuation clarified: <$0.001, non-extractable |
| Prices / PoC USD | HENLO $9.72e-8 → V=$97.2, D≈$97,300; WBERA $0.0641 → V=$6,410, D≈$6.42M | HENLO $1.02665e-7 → V=$102.66, D≈$102,768; WBERA $0.0682486 → V=$6,824.86, D≈$6.83M | Price drift only; mechanics unaffected |
| Flashloan economics | "At 0.05% flash fee net=+0.5V; at 0-fee Balancer net=+V" | **Wrong premise:** victim deposit is a separate external tx, so donation cannot be repaid within the flashloan tx; no atomic path. Live providers: BEX flash fee 100% (disabled) with WBERA $57,163/HENLO $20.74; Bend Morpho 0 fee but HENLO 0, WBERA $17.81; Kodiak pool 1% with HENLO $300/WBERA $707 | Dossier overstated financing; exact proof in §4 |
| Minimum capital vs $500 | Donation ≈1000V; no budget comparison | For $5 profit, D_min=999×$5−1=$4,994 (PoC 1001V=$5,005) + acquisition/gas/bridge ≈$5,020 vs $500 budget; within $500 max profit ≈$0.50 | Capital-gated even if a victim existed; live profit $0 |
| Live target | "Existing empty/Honeypot and dust vaults are not directly exploitable" | Confirmed: zero-supply Honeypot fees not withdrawable; low-supply Kodiak deposit/withdraw loses value; no withdrawable empty vault | Dossier conclusion confirmed with fresh fork evidence |

- **Is path reachable?** `createICHIVault` on both factories is permissionless (proved by creating fresh vaults at fresh pin). But the attack still requires **an external victim deposit after the attacker's seed/donation**. No live vault is empty (no direct first-depositor capture) and no victim orderflow is observable/manufacturable. This is the decisive blocker.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Berachain (gas BERA and attack tokens):**
  - Route A (recommended fast): **Relay intents** — Berachain RelayReceiver `0x7f4babd2c7d35221e72ab67ea72cba99573a0089`, ERC20Router `0x0729e2a4716d9f7dd17858d5d504426d228697f7` (Relay docs); bridge ETH → BERA/WETH, intent settled in seconds; fee is solver quote (typically ~0.05–0.2%, exact live quote **UNVERIFIED** this pass). Minimum depends on solver (small; UNVERIFIED).
  - Route B: **LayerZero V2 / Stargate OFT** — Ethereum → Berachain (endpoint ID 40291); LZ Scan observed ETH→Bera route ~3 min p50, 5 required DVNs; fee ~$0.06–0.10% + gas (live quote **UNVERIFIED**). Fallback: **Across / Symbiosis** or **CEX (Binance/Bybit support BERA)** deposit/withdraw (KYC).
  - Gas token acquisition: bridge native ETH or swap ETH/WETH → BERA/WBERA on BEX; BERA itself is the Berachain gas token (baseFee at pin 1 gwei).
- **Berachain → ETH (repatriation of profit):**
  - Profit asset for the PoC is HENLO or WBERA. Swap proceeds to WBERA/BERA or WETH on BEX/Kodiak (Kodiak WBERA/HENLO pool `0xB8c0bA2D17C4cc1f3d9a25eaBD123AD24a009EbE`, fee 1%, HENLO depth only ~$300, WBERA depth ~$707 at pin — large slippage for $5k+ HENLO); then bridge BERA/WETH → ETH via Relay (`0x0729...` router / `0x7f4bab...` receiver) or LayerZero/Stargate; fallback CEX or hold. Relay seconds; LZ ~3 min; exact live quote **UNVERIFIED**.
- **Net repatriated value now:** **$0** — no live target/victim, no token proceeds. For a hypothetical $5 victim, round-trip bridge/swap fixed costs and price impact can consume a material share of $5; but the path is already dead at the victim and capital gates.

## 3. Private mempool / front-running

- **EVM private mempool check:** Flashbots Protect is Ethereum-mainnet only; bloXroute Protect documents Ethereum(1) and BSC(56) only; no Merkle/Titan Berachain endpoint verified. Berachain uses geth execution mempool (public, FCFS per Berachain MEV notes; Berachain `mev-geth` is archived). **No production private relay/mempool verified on Berachain.** Mitigation if it were ever attempted: submit from your own validator/private geth peering or a verified private relay, use high priority fee, and keep seed/donation→sweep window minimal; do not submit publicly.
- **Copycat/front-run analysis:** seed vault creation + 1 wei deposit is public; a searcher can front-run the donation or become first depositor, or a victim observing inflated share price aborts. The exploit is non-atomic (donation must persist until a later victim deposit), so a private mempool hides the seed but cannot create a victim or make the donation repayable atomically. Worst case: attacker's `D` is lost to a front-runner/existing shareholders plus gas.

## 4. Flashloan feasibility (mandatory hypotheses tested)

All provider reads at fresh pin 30563708 are in `evidence/flashloan_state.json`; fork test is in `evidence/fork_fresh_pin.log`.

1. **Atomic flashloan of required asset (HENLO or WBERA):**
   - **BEX Vault (Balancer V2 fork)** `0x4Be03f781C497A489E3cB0287833452cA9B9E80B`: `flashLoan(address,address[],uint256[],bytes)` selector present in 24,512 B runtime; ProtocolFeesCollector `0xB8Cf46Cf1b1476E707619913a70B2085d26f1707` `getFlashLoanFeePercentage()` = **1e18 = 100% fee** (flash loans disabled per Berachain BEX docs; fork-tested value). Live balances: **WBERA 837,571.7838 (~$57,163)**, **HENLO 202,047,932.73 (~$20.74)**, WETH 5.7969, HONEY 462,190.87. Exact math for $5 victim: `D≈$4,994`, fee 100% = `$4,994`; proceeds `D+V=$4,999`; **net = 5 − 4,994 = −$4,989** before gas (and swap). For HENLO, liquidity $20.74 is far below $4,994 needed.
   - **Bend Morpho (Morpho Blue)** `0x24147243f9c08d835C218Cda1e135f8dFD0517D0`: `flashLoan(address,uint256,bytes)` selector present; Morpho Blue charges **0 fee** (repay exact assets). Live balances: **HENLO 0**, **WBERA 260.99498 (~$17.81)**, WETH 658.38, HONEY 425,654.45. Fork test borrowed **100 WBERA** and repaid exact (**PASS**); borrowing **1,000 WBERA reverts** (above 260.995 balance). For $5 victim, WBERA needed `D_min=999×$5= $4,995` worth ≈73,188 WBERA; Bend has only 260.995 WBERA → **shortfall $4,977** (and HENLO zero → shortfall full $4,994).
   - **Kodiak WBERA/HENLO pool** `0xB8c0bA2D17C4cc1f3d9a25eaBD123AD24a009EbE`: Uniswap V3-style `flash` (fee tier `fee()=10000` = **1%** on borrowed amount). Live balances: **WBERA 10,362.63 (~$707.23)**, **HENLO 2,922,717,864.70 (~$300.06)**; liquidity ~`0x06d6c...`. Even ignoring atomic impossibility, max borrow cannot cover $4,994 HENLO/WBERA; at full $707 WBERA borrow, fee $7.07 vs max victim profit `V≈D/999=$0.708` → **net −$6.36**; full $300 HENLO borrow fee $3.00 vs victim $0.30 → negative.
   - **Other lenders:** no Aave V3 Pool at canonical/known address on Berachain verified; Balancer canonical address is not the Berachain BEX vault; Bend and BEX above are the verified on-chain lenders. **Atomicity blocker:** the victim deposit is a separate external transaction after donation; a flashloan must be repaid in the same transaction, so it cannot finance a donation that must remain locked until a later victim tx. Even with infinite 0-fee liquidity, atomic flashloan impossible.
2. **Acquisition-only flashloan:** fails for the same temporal reason — borrow tokens to buy/donate, must repay same tx, but donation stays in vault until victim tx; if attacker withdraws own shares same tx there is no victim and net 0 minus fee/gas. On live state provider liquidity shortfalls equal those above (HENLO $320.80 total across BEX+Kodiak vs $4,994 needed; WBERA available but BEX 100% fee / Bend+pool insufficient).
3. **LP/receipt/PT token flashloan:** not applicable — vault shares are ERC20 shares of this vault, not listed on any verified flashloan/lending market, no PT/receipt token involved; even borrowed vault shares cannot manufacture a victim or bypass the donation lock.
4. **Flashloan + collateralized loop:** no verified borrow market for AquaBera vault shares or donation tokens at this size/chain; a collateralized loop is non-atomic, requires overcollateralization/interest, and cannot create victim orderflow; net negative even at 0-fee due to need to hold `D≈999V` for `+V` (0.1% return).
5. **Cross-chain / non-atomic substitute:** no cross-chain substitute; the victim deposit is external orderflow on Berachain. Best non-atomic funding is own spot-bought WBERA/HENLO (or already-held tokens) held until victim arrives; all-in ~$5,020 for $5 profit; if no victim, attacker as sole holder can withdraw `D+1` (fork-tested) recovering principal minus gas.
6. **Final determination:** **impossible** (atomic flashloan cannot span external victim transaction; live providers also insufficient/100% fee). `flashloan_feasible=false`, `flashloan_provider="none feasible"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Condition:** with first-deposit shares `S=1000` and donation `D`, victim shares `floor(V*1000/(1+D+V))=0` iff `D > 999V − 1`. Practical `D=1001V` (PoC) or `D=999V+1`.
- **All-in minimum for $5 profit (victim `V=$5`):** `D_min ≈ $4,994` (PoC `1001V=$5,005`); token acquisition via DEX ~0.3% ≈$15 (if buying WBERA; HENLO route has only ~$300 depth so $5k HENLO buy causes huge impact/unusable); Berachain gas ~3M gas × 1 gwei = 0.003 BERA ≈**$0.0002**; ETH→Berachain→ETH bridge fixed/variable fees ≈$0.5–$2+ (Relay/LZ quote UNVERIFIED). **All-in ≈ $5,020**, or ~$5,005 if tokens already held on Berachain — **> $500 budget by ~10×**.
- **Within $500 budget:** max donation `D≈$500` ⇒ max victim profit `V≈$500/999 = $0.5005` before gas/acquisition (< $5 GO threshold). So even with a hypothetical victim, the strategy cannot meet both budget and $5 net.
- **Live state:** expected profit now **$0** (no empty Kodiak/Wasabee vault, no victim).
- **Loopability:** **not loopable** (`loopable=false, loops=0`). Each run consumes a fresh empty vault and a separate victim deposit; no repeat extraction from an active vault; stop condition: no victim arrives (sole-holder recovers D+1 minus gas) or supply is no longer empty (donation accrues to existing holders; reject). Binding constraint: victim orderflow + ~$999V capital.

## 6. Maximum profit and siblings

- **Optimized max now:** **$0** — no zero-supply Kodiak/Wasabee vault and no victim orderflow; 39-vault TVL ≈$1,484 is locked behind nonzero share supply, and the only zero-supply vault's $0.000975 fees are non-withdrawable. Theoretical victim-gated max is unbounded in `V` but requires external victim depositing `V` (and attacker capital `999V`); no current state.
- **Sibling table (all 39 live vaults scanned at pin 30563708; `evidence/live_state.json`, `evidence/calculations.json`):**

| Target / family | Chain | Address | Supply / TVL at pin | Estimated extractable now | Status / evidence |
|---|---|---|---:|---:|---|
| Kodiak largest WBERA/HENLO | Berachain | `0x04fD6a7B02E2e48caedaD7135420604de5f834f8` | supply `1.21766e30`; ~$991 | $0 | non-empty, no victim; active supply changed slightly |
| Kodiak other 23 vaults | Berachain | factory `0x8cCd--` | 24 total, ~$1,050 | $0 | all supply ≥1.06e17 except dust ~1.3e16; low-supply `0xa4eF...` fork-tested no capture |
| Wasabee 8 vaults | Berachain | factory `0x7d12--` | ~$251 | $0 | all nonzero supply; fresh vault exploit works only with victim |
| Honeypot 7 vaults (incl empty `0x6fD...`) | Berachain | factory `0x1bf5--` | ~$184 ($0.000975 in empty) | $0 | different AccessControl template; empty leftover fees non-withdrawable (fork test) |
| Kodiak Aux factory | Berachain | `0x7f65...` | 0 vaults | $0 | unused |
| Other chains | — | — | — | $0 | DefiLlama/adapter and address discovery list AquaBera deployments only on Berachain; no cross-chain factory/vault found; cross-chain scan not exhaustive (UNVERIFIED for forks/clones elsewhere) |

- **Caps:** external victim (uncontrollable) caps instantly at $0; capital `$999V`; token exit liquidity (HENLO pool ~$300, WBERA pools/BEX deeper); bridge/round-trip costs.
- **Overlap/sibling check:** grep of all 223 `pocs/INDEX.csv` entries, `extractables/`, and prior execution reports found only EX-110 for AquaBera/Kodiak/Wasabee; nearest same bug class is EX-12 ICHI legacy first-depositor (different protocol/factory/chain, already NO-GO with same victim gate); EX-07/EX-29/EX-52/EX-74 are other first-depositor protocols, no duplicate.

## 7. Timing, locks and maturity

- **Gate:** (1) attacker first depositor of an empty Kodiak/Wasabee vault — permissionlessly manufactureable via `createICHIVault` on either factory (fork-proven); (2) **external victim deposit after donation and before sweep** — not permissionless, no on-chain callable trigger, cannot be embedded/called by attacker. No live vault is empty and no victim orderflow observed.
- **Next gate:** none scheduled; monitor `Deposit` events / new vaults while holding donation, but no way to force a victim.
- **Locks >24 h:** no protocol lock/maturity. Donation `D` sits in vault until withdrawal; if attacker is sole shareholder it can be withdrawn immediately (+1 wei recovered, minus gas; fork-tested); if another depositor arrives the attacker may capture `V` only if share math floors victim to 0. No maturity date (`maturity_days=0`, `maturity_date=""`). Donation can be recovered same-block if no victim, so no >24h lock, but no profit either.
- **Dated calendar:** **T0 (live)** no empty target, no victim → no transaction; if hypothetically creating a fresh vault: T0 create vault, approve, deposit 1 wei + donate `D` (funded non-atomically with own ~$5,020 for $5 target); **T1 unknown** external victim deposits `V`; **T1 + next block** private/priority `withdraw(1000)` sweeps `D+V+1`; **T1 + minutes** swap HENLO/WBERA→WETH/ETH and bridge; **no dated event can be relied on**.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: deployed Kodiak/Wasabee templates have `MIN_SHARES=1000` and no `shares>0` check (bug real) but no live empty target | H (bug exists) / L (live exploit) | M | Fresh fork tests at pin; preflight scans all 39 vaults and aborts if none empty; code unchanged | No live target |
| Smart contract: Honeypot AccessControl differs; token behavior (fee-on-transfer/rebasing? not tested for arbitrary tokens) | L | M | Only Kodiak/Wasabee claimed vulnerable; Honeypot empty withdrawal fork-proven non-extractable; fresh vault uses known tokens WBERA/HENLO/WETH | Honeypot "RNA" post-first deposit not re-tested (UNVERIFIED, not used) |
| Market: token price / HENLO exit depth ~$300; WBERA price drop; slippage on $5k acquisition | H (if sizing >$300 HENLO) | M | Use WBERA deeper route; cap size; live prices/balances saved; no live profit | Slippage can wipe $5 victim profit |
| Execution: gas/RPC/revert, nonce, failed deploy/deposit, wrong token side | M | M | Dry-run default, guarded run.sh, `--dry-run`, abort checks, chain-id 80094, env-only key | Gas loss (~$0.0002) |
| MEV/front-running: public mempool on Berachain; copycat front-runs seed/donation or victim sees inflated share price and aborts | H | H (relative to profit; can lose `D`) | No verified private relay on Berachain; own validator/private peering; keep window tight; do not submit publicly | High; cannot hide victim from inflated price; donation can be captured by front-runner |
| Bridge: ETH↔Berachain Relay/LayerZero/Stargate failure/delay; wrapped asset mismatch; CEX KYC | L | M | Test small; use canonical/audited relay; fallback CEX/other bridge; no bridge needed at live $0 | Live quote UNVERIFIED; bridge fees erode small profit |
| Regulatory/legal: HENLO memecoin / WBERA market, sanctions, jurisdiction | L | M | Public DEX, no KYC in package; user confirms jurisdiction; not legal advice | Token issuer/venue restrictions possible |
| Counterparty/admin: factory/vault owner Safe `0x9Fbba...` (2/7) can pause?/upgrade? factories no proxy verified; victim behavior external | M | H (victim never acts) | No admin role needed for attack; factory create permissionless; preflight checks state; owner cannot force victim | Victim is decisive blocker; owner could alter/pause vaults in future |
| Token behavior: HENLO/WBERA ERC20 standard observed (PoC transfers/approvals succeed); potential blacklist/transfer semantics | L | L | Verified transfers in fork; use WBERA if token concerns | Untested nonstandard tokens on other pools |

- **Worst-case loss:** live preflight aborts: $0 (read-only). Hypothetical seed on fresh vault: if attacker is sole holder, recovers `D+1` capital minus gas (~$0.0002) and acquisition/round-trip costs; if front-run or other depositors exist, donation `D` (~$4,994 for $5 target) can be lost/accrue to others, plus gas/bridge fees (~$0.5–$2). No leverage/locked maturity beyond holding D.

## 9. Execution package

- **Files (all in `broadcast/`, listed in `verdict.json`):** `README.md` (commands/addresses/abort/private mempool/rollback), `run.sh` (dry-run default; scans Kodiak/Wasabee factories for zero-supply vaults, aborts live; `--fork-sim`; `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX110` + `PRIVATE_KEY` env), `submit.sh` (explicit gate wrapper), `foundry.toml`, `script/Ex110AquaBera.s.sol` (guarded `vm.startBroadcast` seed/sweep), `test/Ex110Fork.t.sol` (7 fork tests at pin), `unsigned_tx.json` (unsigned template, no signature), vendored `lib/forge-std/` (unlisted).
- **Exact commands (copy-paste; env names only):**
  - `cd broadcast && export RPC_URL=https://berachain-rpc.publicnode.com && ./run.sh --dry-run` → prints Kodiak 24/Wasabee 8, `empty = 0`, exits 1 with abort `no empty Kodiak/Wasabee vault exists ... live verdict is NO-GO`.
  - `FORK_BLOCK=30563708 ./run.sh --fork-sim` → 7 PASS tests (see log path below).
  - Broadcast only if a genuine empty vault exists: `export CONFIRM_BROADCAST=YES_BROADCAST_EX110; export PRIVATE_KEY=...; EX110_VAULT=0x<zero-supply> EX110_STAGE=seed EX110_DONATION=<raw> ./run.sh --broadcast`; after external victim deposit `EX110_STAGE=sweep ./run.sh --broadcast`.
- **Preflight checks/abort conditions:** chain-id 80094; RPC reachable; `EX110_VAULT` set and `totalSupply()==0`; selected token side allowed; deposit>0 and donation>0; sender token balance ≥ deposit+donation; zero-shares check; sweep sender shares>0; broadcast requires env confirmation and key; no secrets in files.
- **Expected output:** dry-run preflight lines + abort (exit 1); fork-sim all tests PASS with logged victim shares 0 and PnL V; no transaction leaves the machine.
- **Simulation/fork evidence:** `evidence/broadcast_dryrun_preflight.log`, `evidence/fork_fresh_pin.log`.
- **Private-mempool submission:** no verified Berachain private relay; if ever used, submit via your own node/private geth peering or verified private relay, not public RPC; RPC_URL env only.
- **Rollback/exit plan:** if seed lands without victim, announce no further tx and `EX110_STAGE=sweep` withdraws 1,000 shares returning `D+1` (fork-tested; recover principal minus gas). If front-run/other deposits occur before seed, abort before donating (preflight `totalSupply==0`); if donation already sent to non-empty vault, cannot recover except pro-rata via any acquired shares—prevented by preflight.

## 10. Verdict and reasoning

- **NO-GO · category `no_go` · confidence HIGH.**
- **Decisive numbers/facts:** fresh pin 30563708 shows all 24 Kodiak + 8 Wasabee vaults nonzero supply (only zero-supply Honeypot has 0.014282916176078467 WBERA uncollectable fees); victim deposit required and cannot be manufactured; fresh fork confirms bug exists (`victim shares=0`, attacker PnL=V) but only with a fabricated victim; expected profit now **$0**; $5 profit requires donation ≈$4,994–$5,005 + acquisition/gas ~$5,020 > $500 budget (within $500 max profit ≈$0.50); flashloan impossible due temporal lock and live providers: BEX fee 100% (net −$4,989 for $5 target), Bend Morpho 0-fee but only 260.995 WBERA/$17.81 and 0 HENLO (shortfall ~$4,977+), Kodiak pool 1% with ~$707 WBERA/~$300 HENLO; no loopability.
- **Single blocking fact:** the exploit needs an unprivileged first-depositor seed on an empty vault **plus a subsequent external victim deposit**; no empty Kodiak/Wasabee vault exists and no victim will act on demand.
- **What would change the verdict:** a live Kodiak/Wasabee vault with `totalSupply()==0` **and** withdrawable existing assets (would allow direct first-deposit capture without victim — would need re-fork proof and might be `executable_within_budget`), or observed victim deposit orderflow in the same block/private bundle where attacker can win the seed race and capture `V` (still victim-dependent/conditional); with live victim `V` ≥$5 and attacker capital ~$5k it would be **capital_gated** (>$500), not within budget. Also if a zero-fee atomic way to embed victim deposit existed (none).
- **Residual caveats for parent:** exact live bridge quotes not fetched (UNVERIFIED); no verified Berachain private relay; Honeypot "RNA" behavior not re-tested (different template, not relied on); 19 token occurrences unpriced in TVL approximation; no cross-chain exhaustive scan beyond DefiLlama/address lineage (AquaBera claimed Berachain-only).

## 11. Evidence index

- `evidence/live_state.json` — raw fresh-pin reads for 4 factories, 39 vaults (tokens, supply, amounts, base/limit positions, allowances, owner/affiliate, code size/keccak/sha256, token balances) + block headers at dossier/fresh pins.
- `evidence/dossier_comparison.json` — 39/39 vault code SHA-256 unchanged, 4 factories unchanged, supply diffs, family counts.
- `evidence/calculations.json` — donation condition, exact prices, $500/$5 math, flashloan hypotheticals, live provider shortfalls, TVL, gas.
- `evidence/flashloan_state.json` — BEX Vault (100% flash fee, balances), Bend Morpho (0 fee, balances, fork test summary), Kodiak pool (fee 1%, balances/liquidity), selectors/code sizes.
- `evidence/prices_llama.json`, `evidence/prices_all_llama.json`, `evidence/prices_extra.json` — live DefiLlama price snapshots (WBERA/HENLO/WETH/HONEY/ETH, token prices).
- `evidence/fork_fresh_pin.log` — 7/7 PASS fork tests at block 30563708 (Kodiak/Wasabee donation PoCs, no-victim recovery, Honeypot negative control, low-supply negative control, Bend Morpho 100 WBERA flashloan / 1,000 revert, BEX 100% fee read).
- `evidence/broadcast_dryrun_preflight.log` — live preflight abort output (24/8 scanned, 0 empty).
- `evidence/` only; no secrets or key-bearing URLs. **UNVERIFIED:** live Relay/LayerZero/Stargate bridge quotes and exact fees; private mempool provider on Berachain (none verified); Honeypot post-first `RNA` revert detail; exhaustive cross-chain clone scan.
