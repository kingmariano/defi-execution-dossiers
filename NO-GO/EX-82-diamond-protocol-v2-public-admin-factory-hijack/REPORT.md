# EX-82 — Diamond Protocol V2 (UniBot V2) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:28:21Z / Arbitrum One L2 block **535525500**
**Dossier:** `extractables/executable_now/EX-82-diamond-protocol-v2-public-admin-factory-hijack.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live.** Factory `TransparentUpgradeableProxy` `0x247B33BADbB44633522C00772384038816675B3c` has EIP-1967 admin slot = `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`, the publicly documented Hardhat account #0 address (key published in Hardhat docs; literal intentionally not stored in this package). Current implementation is the already-installed malicious `0x188a662557EA07A528efa483658D74e59103D4B6`. Because `BalanceVaultV3` `0x8610D60f…` has `whiteFactories[factory][ARB] = true` and victim `0xA2D35E418814A8b6367c66a5ac2FEc8ea16332b2` has `userApproveFactories[victim][factory] = true`, anyone can sign `upgradeToAndCall` as that admin, install a drain implementation, call `transferBalanceFromVault(victim, ARB, amount)` in factory context, and forward the ARB.
- **Live state at pinned L2 block 535525500 (timestamp 1797902901 = 2026-12-22T01:28:21Z) is unchanged from dossier pin 535481638:** admin/impl slots same; victim vault ARB = `719,485,966,638,750,346 wei` = **0.719485966638750346 ARB**; approval `true`; `whiteFactories(factory, ARB)=true`; factory ARB `0`; factory MIRTH `2,098,470,739,000,000,000,000,000,000 wei`; pool `0x65fe…` cash `0`, totalBorrows `333,440,886`, totalSupply `104,280,173`; code hashes match dossier (`0xa32bea46…` proxy, `0xa82d8747…` malicious impl).
- **Fork proof (5/5 tests + broadcast impl test pass):** deploying `DiamondDrainImpl` and calling `upgradeToAndCall` as admin drains **719,485,966,638,750,346 wei ARB** to the recipient. Gas measured: impl deploy `280,739` + upgrade/drain `157,139` = **437,878 gas** (~$0.01295 at 20.016M wei gas price and ETH $1478.01). Negative controls: non-admin upgrade reverts; USDC.e `0xB3E2…` 519.729143 USDC.e drain reverts `Invalid factory` (factory not white for USDC.e); existing `harvest()` reverts (pool cash 0); overdrain reverts `Balance not enough`.
- **Economics:** victim ARB at live $0.10258577 = **$0.073809**; factory MIRTH ≈ **$0.000997** (GeckoTerminal ~$4.75e-13/token; on-chain pool only 28.94 USDT), gross ≈ **$0.074806**. Less gas $0.01295 and ETH→ARB funding fee $0.02231 → **net on Arbitrum ≈ $0.03954**. **Profit < $5** decisively. Exit/repatriation is worse: Uniswap V3 Quoter fee-500 quotes only **74,015 micro-USDC ($0.074015)** for 0.719486 ARB; Across USDC Arbitrum→Ethereum minDeposit is **0.500120 USDC**, far above the dust; canonical 7-day withdrawal gas exceeds value; **net to ETH treasury is negative/uneconomic**.
- **NO-GO:** bug authentic and permissionless, capital fits ($500 easily; min all-in ~$0.52 via Across min deposit + gas, or ~$2.96 via Relay practical funding), but extraction is **$0.0395 net on Arbitrum / <$5 and not economically repatriable**, so campaign rule "profit < $5" is decisive. What flips to GO `executable_within_budget`: an approved account depositing ≥~49 ARB in the vault (or victim balance rising to ≥~$5) while admin/white-factory state persists; or a larger white-listed token/approved balance appearing (e.g., USDC.e white-listing + approved 0xB3E2 balance 519.73 USDC.e would be worth ~$520).
- **Siblings:** 14 Arbitrum factories + 4 BSC factories checked at pin; only `0x247b…` has public Hardhat admin; all others admin `0x24bd…` EOA or `0x30e0…` TimelockController, all `totalPositions()=0`. No other public-admin proxy in the Diamond V2 family. No duplicate EX dossier/report overlaps.

## 1. Dossier re-derivation against live state

**Pinned block:** Arbitrum One L2 **535525500** (`0x1feb787c`), hash `0x479cdd400750b4a54f35b2d69675fa08f4b05290aecf7954d6452923f7700e1f`, parent `0x89a75d36b48a41de9fc9bac7acfcc0afcaedbe2e0aba94a61f2b7af52e375920`, timestamp `1797902901` (**2026-12-22 01:28:21 UTC**). Raw reads: `evidence/arb_live_rpc_reads.json` (91 records at explicit L2 block `0x1feb787c` via keyed archive RPC; endpoint URL omitted, env `INFURA_API_KEY`), header `evidence/arb_pinned_block_header.json`, code hashes `evidence/arb_code_hashes.json`. Historical exploit tx/receipt and block 499,499,432 header saved raw (`evidence/historical_exploit_*.json`).

| Role | Address | Live at L2 block 535525500 |
|---|---|---|
| Factory proxy (target) | `0x247B33BADbB44633522C00772384038816675B3c` | runtime 2,081 B, keccak `0xa32bea46e254d082983035287532df90b2495a445ae0368fcca18e861260a83f`; EIP-1967 admin `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`; impl `0x188a662557EA07A528efa483658D74e59103D4B6` |
| Current malicious impl | `0x188a662557EA07A528efa483658D74e59103D4B6` | runtime 1,058 B, keccak `0xa82d8747d53ae8afb85c95f3a569895b9043bd7b273d942f4ba6ecc39c913356` (matches dossier); bytecode constants `0x65fe5785…`, `0xff970a61…`, `0xc8c569b4…` (analysis `evidence/malicious_impl_onchain_analysis.md`) |
| `BalanceVaultV3` proxy / impl | `0x8610D60f5329B0560c8F0CEb80175F342fe943F3` / `0xb864982af462db5e4f68f8abc3a4ed46b927b856` | proxy hash `0xa32bea46…`, impl hash `0x99e1388f…`; admin `0x24bd918b03db3f16557942a15c92b6859510c4dc`; `owner()`/governance not changed; `isEmergency()=false` |
| Victim | `0xA2D35E418814A8b6367c66a5ac2FEc8ea16332b2` | vault ARB balance `719,485,966,638,750,346`; `userApproveFactories(victim, factory)=true`; vault USDC.e balance `0` |
| ARB token | `0x912CE59144191C1204E64559FE8253a0e49E6548` | `whiteFactories(factory, ARB)=true`; factory ARB balance `0` |
| MIRTH token | `0xce12bB556677709Afb58347A9Ad38C8503c8288A` | 18dp, totalSupply `1e33` wei (`1e15` tokens); factory holds `2,098,470,739,000,000,000,000,000,000` wei (`2,098,470,739` tokens) |
| USDC.e / existing zombie pool | `0xff970a61…` / `0x65fe5785De94c1a87903C1739b1173C10d9b8F33` | `whiteFactories(factory, USDC.e)=false`, `whiteFactories(factory, USDC native)=false`, WETH/GMX/LDO false; pool `whitelist(factory)=true`, `getCash()=0`, `totalBorrows()=333,440,886`, `totalSupply()=104,280,173`, `accumulatedFee()=222,907,236` |
| Other official pools | WETH `0xEdD1efA7…`, ARB `0x4d5043d9…`, USDC legacy `0xFEaDE428…`, WETH legacy `0x328c147b…` | cash `0.426119789356154335 WETH`, `1,267.825208777122183902 ARB`, `0`, `0.007115178667409974 WETH`; `whitelist(factory)` = **false** on all four |
| BSC factories / vault | 4 factories (`0x61De30d8…`, `0x72973B75…`, `0x5B8c33f7…`, `0x3C3FCa70…`), vault `0xD576bE0D…` | admins `0x30e0b0a0…` Timelock or `0x24bd…`, impl `0xa7fa571e…`; holds 1,160.243731 USDT / 0.245813 WBNB / 4.347707 CAKE; all `totalPositions()=0`; no public admin |

**Exact bug path in deployed code:**
- `TransparentUpgradeableProxy` (runtime hash `0xa32bea46…`) admin slot `0xb5312768…` = `0xf39Fd6e5…` (publicly documented Hardhat account #0 address). `upgradeToAndCall(newImplementation, data)` has `ifAdmin` modifier; caller must be admin. The private key is public documentation, so any signer can send `upgradeToAndCall`.
- Current factory implementation `0x188a66…` is already malicious; historical tx `0xd74bc757…` at block 499,499,432 confirms `upgradeToAndCall(0x188a6625…, 0x4641257d)` from `0xf39F…`; receipt logs show `Borrow` id `145` (`0x91`) for `333,440,886` USDC.e (`0x13dfe776`) from pool `0x65fe…` to factory and then factory→`0xc8c569b4…` (two USDC.e `Transfer` logs). Pool `0x65fe…` now has 0 cash, 333.440886 totalBorrows, 104.280173 shares unbacked.
- `BalanceVaultV3.transferBalanceFromVault(_account, _token, _amount)` requires (lines 214–233 of `evidence/source_BalanceVaultV3.sol`): `notEmergency`, `userApproveFactories[_account][msg.sender] == true`, `supportTokens[_token]`, `whiteFactories[msg.sender][_token] == true`, `balances[_token][_account] >= _amount`. It subtracts the victim balance and transfers `_amount` of token to `msg.sender` (the factory proxy).
- A malicious implementation upgraded into `0x247b…` delegatecalls `drain(vault, ARB, victim, amount, recipient)`: `address(this)` is the factory proxy, so `transferBalanceFromVault(victim, ARB, amount)` succeeds (victim approved; factory is white for ARB); it then transfers the factory's ARB balance to `recipient`. No role other than the publicly-known admin key, no whitelist/timing/victim action (approval already persisted).

**Independent account/value scan:** All 1,425 `Deposit`, 3,191 `TransferBalanceToVault`, 1,423 `Withdraw` events from vault deployment block 49,134,370 to pin yield **620 unique accounts**; at pin exactly **19** have `userApproveFactories(account, factory)=true`; only one approved account has nonzero ARB: victim `0xA2D3…` (`719,485,966,638,750,346 wei`). Seven other account addresses have ARB balances (totalling ~3,593.6 ARB) but none are approved for factory `0x247b`; they are not extractable via this factory (`evidence/arb_vault_event_accounts_scan.json`). Vault logs from dossier pin 535,481,638 to pin 535,525,500 count **0**, so no new deposits/withdrawals/transfers occurred.

**Difference table**

| Dossier claim | Live observation at L2 block 535525500 | Difference / assessment |
|---|---|---|
| Pin 535481638; admin `0xf39F…`, impl `0x188a66…`, victim ARB 719,485,966,638,750,346, approvals | Exact same admin/impl slots, victim ARB, approval true, whiteFactories(ARB) true, factory ARB 0, MIRTH 2.098e27 wei, pool cash 0/borrows 333440886/supply 104280173 | State unchanged across 43,862 L2 blocks; bug still live. |
| 19 approved accounts; all others zero ARB; 620 event accounts | Independently scanned 1,425 Deposit / 3,191 TransferBalanceToVault / 1,423 Withdraw logs → 620 accounts; 19 approved; only victim nonzero approved ARB | Exact match; strengthens confidence no hidden victim balance. |
| B3E2 has 519.729143 USDC.e but factory not white for USDC.e | Live `vault.balances(USDC.e, B3E2)=519,729,143`; `whiteFactories(factory, USDC.e)=false`; fork drain attempt reverts `Invalid factory` | Confirmed inaccessible; 7 non-approved ARB accounts also inaccessible. |
| Historical exploit 2026-08-29 block 499499432 tx `0xd74bc757…` borrowed 333.440886 USDC from pool 0x65fe | Raw receipt: block 499499432, gasUsed 213,039, effectiveGasPrice 20,102,000 wei, `Upgraded(0x188a66…)`, `Borrow` id 0x91 (145), Transfer 333,440,886 USDC.e pool→factory→`0xc8c569…`; pool now cash 0, totalBorrows 333,440,886, totalSupply 104,280,173, accumulatedFee 222,907,236 | Exact historical drain confirmed; current repeat via existing impl reverts (cash 0). |
| Immediate extraction 0.719486 ARB ≈ $0.07408 + MIRTH $0.00088 = $0.0750; gas ~300k = $0.009; net ≈ $0.06 | Fork: ARB 719,485,966,638,750,346 = $0.073809 + MIRTH $0.000997 = **$0.074806 gross**; measured gas **437,878** = $0.01295; ETH→ARB funding fee $0.0223; **net on Arbitrum $0.03954**. Exit via Uniswap V3 = 0.074015 USDC; Across minDeposit 0.500132 USDC → repatriation uneconomic/negative | Dossier underestimated gas by ~1.46x and ignored funding/exit bridge; net is ~$0.04, not $0.06, and < $5 decisively. |
| "Only gas and ability to send tx as public Hardhat key; no capital/timing gate" | Admin address `0xf39F…` balance = **0**, nonce = 16,004; needs ETH funding from user's own Arbitrum wallet first; capital all-in ~$0.52 (Across min deposit + gas) or ~$2.96 practical Relay; fits $500 | Capital gate small/fits, but profit <$5. Admin key is public so copycats can race; value dust. |
| Other factories/proxies | 14 Arb factories (13 admin `0x24bd…`, 1 target admin `0xf39F…`); 4 BSC factories (admin `0x30e0…`/`0x24bd…`); all 13 other Arb + 4 BSC factories `totalPositions()=0`; target `totalPositions()` reverts under malicious impl (66 zero-liquidity NFTs); all vault/pool proxies admin `0x24bd…` (except BSC Timelock) | No other public-admin sibling; no overlapping EX/report. |

**Is the bug still present/reachable?** Yes. Admin slot remains public Hardhat key; implementation malicious; victim approved; factory white for ARB; victim balance nonzero; `upgradeToAndCall` from admin works in fork (5/5 tests pass plus broadcast impl contract test). No upgrade/admin change, no emergency, no white-factory removal at pin.

## 2. Cross-chain funding and repatriation (ETH treasury)

Live prices: **ETH $1478.01**, **ARB $0.10258577** (DefiLlama, `evidence/prices_liquidity.json` at 2026-12-22 ~01:37Z). Live quotes in `evidence/bridge_quotes.json`.

**ETH → Arbitrum (gas funding):**
- **Primary — Relay intent bridge native ETH→native ETH on Arbitrum.** Live quote: `0.002 ETH ($2.9564) → 0.001984906969351099 ETH ($2.9341)`, fee `$0.022311` (~0.75%), estimated **1 s**, minimum output `0.001929925 ETH`; route deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum. Practical min ~$0.002 ETH bundle; the quote accepted 0.002 ETH. Failure modes: solver unfilled/quote expiry/refund, source-chain gas spike. Fallback: canonical Arbitrum One bridge deposit (`0x8315177a…` / Inbox) ~10 min L1 confirmation, gas + L2 fee, or Across ETH→Arbitrum (~2 s, minDeposit ~0.000338 ETH = ~$0.50) / Binance CEX ETH→Arbitrum withdrawal.
- **Gas-token acquisition:** Arbitrum gas token is ETH; the Relay output is native ETH. Send to `0xf39F…` admin address from your own Arbitrum wallet for the two exploit txs (or keep a little in your own EOA to fund the transfer). Estimated exploit gas: 437,878 gas × 20,016,000 wei = `0.00000877 ETH` (~$0.013) + L1 data fee (<$0.005 est.) + funding tx 21k gas (<$0.001) → ~$0.015–$0.02. Minimum all-in capital ~**$0.52** using Across min deposit 0.000338 ETH ($0.50) + gas; Relay 0.002 ETH practical funding = ~$2.98 including fee. Note any ETH left in `0xf39F…` is at risk because the key is public; fund only enough for gas.

**Arbitrum → ETH (repatriation of 0.719486 ARB):**
- **Route:** swap 0.719486 ARB → USDC on Arbitrum (Uniswap V3 ARB/USDC fee 500 live Quoter: **74,015 micro-USDC = $0.074015**; fee 3000 quote 74,024; fee 100 quote 74,382 — raw `evidence/arb_exit_and_mirth_onchain.json`), then bridge USDC Arbitrum→Ethereum via **Across** (live quote 1 USDC → 0.986842 USDC, fee 13,158 micro-USDC = 1.3158 bp, estimated 7 s, minDeposit **500,120 micro-USDC = 0.500132 USDC**). Across does **not** enable ARB token route from Arbitrum (`ROUTE_NOT_ENABLED` when quoted), and direct native ETH Across quote requires larger amounts.
- **Blocker:** the profit (~$0.074) is **below Across's 0.500132 USDC minimum deposit**; it cannot be bridged economically directly. Fallbacks: accumulate dust/hold USDC on Arbitrum; Binance/CEX ARB deposit (KYC + minimums likely > dust; not worth); canonical Arbitrum L2→L1 withdrawal (7-day challenge window, L1 gas/proof cost >$0.50 > profit) — **net to ETH treasury negative/uneconomic**. Therefore even before the $5 rule, this finding has no economic repatriation path.
- **Net repatriated value after all bridge/swap/gas costs:** on-chain Arbitrum net **$0.03954**; after any exit/repatriation **≤ $0 / negative** (costs $0.074 swap value vs $0.50+ bridge minimum).

## 3. Private mempool / front-running

- **Arbitrum One has no public mempool in the Ethereum sense:** transactions are submitted to the centralized sequencer (FIFO ordering; first-come-first-served; mempool hidden until sequenced) — no general Flashbots Protect/MEV Blocker on Arbitrum. Submit through the **Arbitrum sequencer endpoint** `https://arb1-sequencer.arbitrum.io/rpc` (documented write path) or the read/write `RPC_URL`; optional **bloXroute Protect** if subscribed. Command: `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://arb1-sequencer.arbitrum.io/rpc ./run.sh --broadcast` (env names only). Do not use a public Ethereum mempool; no Arbitrum public mempool equivalent for sandwich front-running, though sequencer/operator visibility and FCFS races remain.
- **Copycat/front-running analysis:** because the admin key is publicly known, **anyone** can compute and send `upgradeToAndCall` to drain the same victim; the first valid tx from the admin nonce wins. Two competing txs from the same admin address share nonce 16,004, so only one lands (replacement/gas race). On Arbitrum sequencer FIFO, a faster observer can land first if they see intent or if they monitor the same victim; no public mempool reduces generalized front-running but does not eliminate copycats/sequencer ordering. Since value is dust (~$0.04), rational copycats unlikely, but it is a real race. The upgrade tx is atomic (download impl predeployed; `upgradeToAndCall` executes `drain` in same tx), so no intermediate state can be stolen; the deploy tx is harmless and can be done first/from any account.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee | Result |
|---|---|---|
| Atomic flashloan of ARB/capital | Not needed: extraction has no principal requirement (only gas ~$0.013); no capital asset locked | **Flashloan unnecessary** — profit is not capital-gated; only gas funding needed. |
| Acquisition-only flashloan of USDC/ARB | N/A; no need to acquire victim ARB because `transferBalanceFromVault` debits victim's internal vault balance | **Unnecessary**; victim ARB is not market-bought. |
| LP/receipt/PT-token flashloan | None relevant; factory holds 66 UniV3 NFTs all zero liquidity/owed; no LP collateral | **Not applicable / no value**. |
| Flashloan + collateralized loop | No need; cannot loop because victim balance becomes 0 and pool cash 0; future deposits are counterparty/timing-gated | **Impossible for immediate repeat**; one-shot dust. |
| Non-atomic/future variant | Future deposits to pool 0x65fe can be harvested by anyone calling existing `harvest()` (transfers to hardcoded `0xc8c569…`, not attacker); factory remains public admin and white ARB, any later approved ARB deposits can be drained by a new upgrade | Not current profit; no flashloan; **timing/counterparty-gated** (deposit-dependent). |
| **Verdict** | — | **Flashloan unnecessary (gas-only dust); no flashloan fee; not capital-gated.** |

## 5. Minimum capital and loopability

- **All-in minimum capital:** no principal is locked; only Arbitrum gas + admin address funding. Measured exploit gas 437,878 @ 20,016,000 wei = `0.00000877 ETH` (~$0.01295) + L1 data (<$0.005) + simple ETH funding tx (~$0.001) + bridge: Across ETH→Arbitrum min deposit `0.000338148 ETH` (~$0.50 at $1478.01) or Relay 0.002 ETH quote ($2.956 input, $0.022 fee output $2.934). **All-in min ≈ $0.52** (Across min + gas) or **≈ $2.98** (Relay practical), both **fit $500 easily**.
- **Does $500 budget suffice?** Yes, trivially; capital is not the blocker. The blocker is profit <$5 and broken exit.
- **Loopability:** **false; loops = 0.** After one successful drain, victim vault ARB = 0 (`balances(ARB,victim)=0`), factory ARB = 0, pool 0x65fe cash = 0; no second drainable balance in any approved account (scan of 620 accounts shows only victim nonzero). Decay/stop: one gas-limited execution; future deposits would create a new one-off event, not a loop. Binding constraint is counterparty deposit / victim balance, not capital.
- **Under-$500 variant:** the entire exploit fits in $500; even if you fund admin with 0.002 ETH and leave residual in public admin address, worst-case loss is ~$3. No size optimization needed; max current extraction is fixed by victim balance.

## 6. Maximum profit and siblings

- **Maximum current extraction:** ARB `719,485,966,638,750,346 wei` = `0.719485966638750346 ARB` × $0.10258577 = **$0.073809**; plus factory MIRTH `2,098,470,739` tokens × $4.7488e-13 = **$0.000997** (on-chain MIRTH/USDT pool holds 28.94 USDT and ~1.1146e14 MIRTH; 2.098e9 MIRTH sale proceeds would be <$0.001; factory NFT positions all zero liquidity/owed). **Gross ≈ $0.074806**; gas $0.01295 + funding fee $0.02231 = **net on Arbitrum $0.039540**. After swap/bridge exit: Uniswap quote 0.074015 USDC, below Across min 0.500132 USDC → **no positive repatriation**; max net to ETH treasury ≤ $0. If including only ARB and not MIRTH, gross $0.073809, net $0.038543. The verdict uses $0.04 net on-chain Arbitrum, < $5.
- **Caps:** victim approved balance = 0.719 ARB caps ARB extraction; factory admin/white-factory state persists but no other approved account has ARB; pool 0x65fe cash = 0 caps repeat drain; MIRTH exit depth tiny; exit bridge minimum caps repatriation.
- **Sibling / duplicate table:**

| Target | Chain | Address | Admin / guards | TVL / balances at pin | Estimated extractable | Status / evidence |
|---|---|---|---|---|---:|---|
| **Diamond factory (target)** | Arbitrum | `0x247B33BADbB44633522C00772384038816675B3c` | admin slot `0xf39F…` (public Hardhat #0); impl `0x188a66…` | 66 zero-liq NFTs, 2.098e9 MIRTH; victim 0.7195 ARB approved | **$0.0395 net on Arbitrum; exit <$0** | live; NO-GO (profit <$5, exit negative); `arb_live_rpc_reads.json`, `calculations.json` |
| Other 13 Arbitrum factories | Arbitrum | `0x1a431f93…`, `0xe791a24c…`, `0xdfaa8642…`, `0xcad7daf7…`, `0xbb0af456…`, `0x495d7c77…`, `0xcbd73fb7…`, `0x177b7d39…`, `0xd54079ef…`, `0xfd0b26da…`, `0xf9d526b8…`, `0x65366b22…`, `0x881aec38…` | admin `0x24bd918b…` (EOA) for all; impls `0x2bbd…`/`0x707b…`; `totalPositions()=0` | no factory token balances; vault TVL concentrated at `0x8610…` | 0 via public admin | admin not public; no public upgrade path; `siblings_factories.json` |
| BSC factories (4) | BSC | `0x61De30d8…`, `0x72973B75…`, `0x5B8c33f7…`, `0x3C3FCa70…` | admin `0x30e0b0a0…` Timelock (minDelay 86400) or `0x24bd…`; impl `0xa7fa571e…`; `totalPositions()=0` | BSC vault `0xD576…`: 1,160.243731 USDT + 0.245813 WBNB + 4.347707 CAKE | 0 via public admin | safe admin; not extractable; `siblings_factories.json` |
| Vault `0x8610…` balances | Arbitrum | `0x8610D60f…` | admin `0x24bd…`; owner Safe; `isEmergency=false` | 4,507.755967 USDC.e, 0.311258 WETH, 0.732369 GMX, 3,594.345028 ARB | Only approved/white factory path; factory 0x247b only white ARB; victim ARB 0.719 | USDC.e 4,507 not white for 0x247b; B3E2 USDC.e 519.729 not white (tested revert); `arb_live_rpc_reads.json` |
| Pool `0x65fe…` | Arbitrum | `0x65fe5785…` | admin `0x24bd…`; impl `0x191fd9…`; whitelist(0x247b)=true | cash 0, totalBorrows 333.440886 USDC.e, totalSupply 104.280173 shares | 0 current (bad debt) | existing malicious impl harvest reverts; future deposits at risk to `0xc8c569…`; fork negative control |
| Official lending pools `0xEdD1…` WETH / `0x4d50…` ARB / `0xFEaDE…` / `0x328c…` | Arbitrum | listed | `whitelist(0x247b)=false`; admins `0x24bd…`/legacy | cash 0.426 WETH / 1,267.825 ARB / 0 / 0.007115 WETH | 0 via factory | not whitelisted; tested `whitelist=false` |
| Legacy vaults/merkle (`0xd576…`, `0x2bb5…`, `0x7cc0…`) | Arbitrum | listed | owner Safe; no public admin | 4.05 USDC, 1.98 USDC, 20.498844 unclaimed USDC | 0 identified | dossier lineage; no unprivileged drain found; not current |
| V1 Diamond Protocol contracts | Arbitrum/others | `0xcd8d2e…`, `0x4c51ff…` | V1 family | prior campaign (Yield), out of scope | 0 in scope | excluded per dossier/README |

- **Duplicate/overlap check:** grep of `extractables/`, `pocs/INDEX.csv`, and other `execution-campaign/reports/` found only EX-82 for Diamond Protocol V2 / `0x247b33…`; no duplicate EX-83 etc. Diamond V1 is separately out of scope.

## 7. Timing, locks and maturity

- **Gate:** none beyond gas and ability to sign as the public Hardhat admin key; no whitelist/timing/oracle/keeper. `userApproveFactories` and `whiteFactories` are already true; victim balance present. No lockup; the entire drain completes in one atomic `upgradeToAndCall` tx after implementation deployment. `maturity_days=0`, `maturity_date=""`; no >24h lock to shorten.
- **Dated calendar (T0 = 2026-12-22 01:28 UTC pin):**
  - T0: preflight state (admin slot, impl slot, victim balance, approval, whiteFactories, admin ETH balance); fund `0xf39F…` with ~0.00002–0.002 ETH from own Arbitrum wallet (or bridge ETH via Relay ~1 s / Across ~2 s if no Arbitrum ETH).
  - T0 + minutes: deploy `DiamondDrainImpl` and send `upgradeToAndCall` via direct sequencer RPC (`PRIVATE_RPC_URL`), drain ARB to `RECIPIENT` atomically. If value were worth it, swap ARB→USDC and bridge via Across (needs ≥0.50 USDC min; currently not met).
  - Exit: hold dust on Arbitrum or accumulate; no economic maturity.
- **Can gate be manufactured?** No need—it is already open; if victim balance moved to zero by another actor, no gate can recreate it; only a new deposit by an approved account could.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy admin changed/white-factory removed/vault emergency/impl state change before execution | L | H | Preflight reads admin slot, impl slot, victim balance, approvals, whiteFactories, isEmergency; fork code hashes verified; script requires exact state | Protocol Safe/admin (`0x24bd…`) could remove factory/white token or upgrade vault; bug fixed; no loss beyond gas |
| Market: ARB/MIRTH price or exit slippage; ARB price $0.10 makes dust | H (low value) | L | Evaluated live prices and Uniswap V3 quote; count only victim ARB + negligible MIRTH; no principal at risk | Profit already <$5 and no bridge route; price cannot rescue |
| Execution: gas spikes, wrong chain, nonce conflict on public admin key, RPC failure, key handling | M | L | Chain id 42161 check; gas estimate/preflight; `CONFIRM_BROADCAST` env gate; dry-run default; no keys in files; private/sequencer endpoint | Gas loss ~$0.02–$3; public admin key already nonce 16,004 and publicly usable |
| MEV/front-running/copycat: any observer can use public Hardhat key; competing upgrade tx from same nonce; sequencer FIFO ordering | M | L | Direct sequencer submission, predeploy impl, atomic `upgradeToAndCall`; low value reduces incentive | Copycat can front-run/replace; residual loss = gas + opportunity; no secret protection possible |
| Bridge: Relay solver failure, quote expiry; Across minDeposit 0.500132 USDC exceeds profit; canonical 7-day withdrawal cost | H (for exit) | M | Keep dust on Arbitrum; do not attempt uneconomic bridge; fallback CEX only if accumulating | **Exit/repatriation negative**; value stuck as dust; bridge fees exceed profit |
| Regulatory/legal: using publicly known test key / exploiting misconfigured admin; sanctions/KYC/AML; security disclosure norms | L/M | M | Authorized security research only; do not broadcast from public infrastructure; report to protocol; comply with jurisdiction/laws | Legal/ethical risk of exploiting test-key misconfig; coordinate disclosure; no KYC on Arbitrum |
| Counterparty/admin: Diamond team/Safe or `0x24bd` EOA may notice and remove white factory / drain victim first; public admin could be re-secured | M | H | Monitor and execute atomically if proceeding; preflight each run; do not rely on future state | If admin changed/fixed, victim ARB may remain but bug closed; current state not fixed |
| Token behavior: MIRTH nonstandard/illiquid; ARB standard; USDC.e transfer no fee (tested) | L | L | Only count ARB; MIRTH omitted from required path; fork exact deltas | MIRTH transfer not tested; negligible value; future token behavior unknown |

- **Worst-case loss (all costs, not only upside):** if user funds admin `0xf39F…` with the Relay 0.002 ETH bundle (~$2.96) and the tx fails/is front-run, the residual ETH sits at a publicly-known-key address and can be swept by anyone; worst-case loss ≈ **$2.96 + gas/fees** (or ~$0.52 if using minimum Across funding); profit at most **$0.0395 on Arbitrum** and **≤$0 after exit**. Thus risk/reward is negative even before considering legal/operational effort. No principal is locked by the exploit itself.

## 9. Execution package

Files under `broadcast/`:
- `README.md` — env vars (names only), exact commands, addresses, expected output, abort conditions, explorer links, bridge/private-mempool routes, NO-GO warning.
- `run.sh` (executable) — guarded launcher: default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; checks chain id 42161 on both RPCs; derives signer and requires the public Hardhat admin address `0xf39F…`; checks admin EIP-1967 slot, victim balance >0, victim approval, whiteFactories ARB true; warns/aborts on admin gas balance; invokes Forge script.
- `submit.sh` — wrapper to `run.sh`.
- `foundry.toml`, `src/DiamondDrainImpl.sol` — malicious implementation that calls `transferBalanceFromVault(victim, ARB, amount)` and forwards balance to recipient.
- `script/Execute.s.sol` — `vm.startBroadcast(pk)` script reading `PRIVATE_KEY` (must derive Hardhat admin) and `RECIPIENT`; verifies chain id/slots/approval/balance; deploys impl and calls `upgradeToAndCall` atomically.
- `unsigned_txs.json` — unsigned templates for funding admin, deploying impl, and `upgradeToAndCall` with drain calldata; placeholders for dynamic addresses/nonces; no keys.

Exact commands (env names only; no key values):
```sh
cd execution-campaign/reports/EX-82-diamond-protocol-v2-public-admin-factory-hijack/broadcast
export RPC_URL=<Arbitrum read RPC with archive/latest>   # chain id 42161 checked
export PRIVATE_KEY=<publicly documented Hardhat account #0 key via env; never put in a file>
export RECIPIENT=<your own Arbitrum address>
./run.sh                                                 # dry-run simulation only (expected to abort if admin unfunded or state changed)
# live (NO-GO; intentionally only if testing):
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=https://arb1-sequencer.arbitrum.io/rpc   # or bloXroute Protect if subscribed
./run.sh --broadcast
```
- **Expected output:** preflight prints `chain=42161 admin=0xf39F... adminETH=... victimVaultARB=719485966638750346 approved=true whiteARB=true recipient=...`; successful live tx emits `Upgraded(impl)` and ERC20 Transfer factory→recipient of `719485966638750346` wei ARB; recipient ARB balance increases by that amount, victim vault ARB 0, factory ARB 0. In fork test logs: `attacker_arb: 719485966638750346`, `impl_deploy_gas: 280739`, `upgrade_and_drain_gas: 157139`.
- **Abort conditions:** wrong chain id; signer != `0xf39F…`; EIP-1967 admin slot changed; victim balance 0; approval false; whiteFactories false; `RECIPIENT` zero; admin ETH < threshold in broadcast mode; Forge simulation revert (`Invalid factory`, `Balance not enough`, `TRANSFER_FAILED`); private RPC chain id ≠42161.
- **Simulation/fork evidence:** `evidence/fork_test_output.log` (5/5 tests at L2 block 535525500), `evidence/broadcast_contract_fork.log` (broadcast impl drains exact amount), `evidence/broadcast_build.log`, `evidence/run_sh_guard_abort.log`.
- **Private-mempool submission command:** `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://arb1-sequencer.arbitrum.io/rpc ./run.sh --broadcast` (Arbitrum direct sequencer; no public mempool; optional bloXroute Protect). No public mempool submission.
- **Rollback/exit plan:** deployment and upgrade are separate txs; if impl deploy lands but upgrade fails, deployed impl is harmless and admin ETH remains (can sweep back only if using same public key and no one races); no tokens moved. If upgrade tx lands, `drain` is in same tx and reverts atomically on any failure, so no partial transfer; ARB forwarded to `RECIPIENT`. After success, victim ARB moved; there is no exit liquidity/bridge at dust size — hold ARB on Arbitrum or accumulate. If recipient wrong, drain sends to wrong address; preflight requires nonzero.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The bug is authentic and executable now, but the campaign brief sets **profit < $5 = NO-GO** and the asset cannot be economically repatriated:
1. **Profit < $5 (decisive):** gross `$0.074806` (0.719486 ARB `$0.073809` + MIRTH `$0.000997`); measured gas `$0.01295`; funding fee `$0.02231`; **net on Arbitrum $0.039540**. Even before exit, **$0.04 << $5**. No loop (victim balance 0 after one drain; no other approved nonzero accounts; pool cash 0).
2. **Exit/repatriation uneconomic:** Uniswap V3 quotes 0.719486 ARB → `74,015 micro-USDC` ($0.074015); Across USDC minDeposit `0.500132 USDC`; no direct ARB Across route; canonical 7-day bridge costs exceed value; CEX dust withdrawal not viable. Net to ETH treasury ≤ $0 / negative.
3. **Capital fits $500:** gas-only; min all-in ~$0.52 (Across min deposit + gas) to ~$2.98 (Relay practical), but profitability fails. Max extraction is capped by victim ARB balance, not liquidity; no larger sibling at pin.
4. **What flips the verdict:** (a) victim/approved account ARB (or other white-listed token approved balance) rising to ≥ **~$5 equivalent** — e.g., ≥`48.74 ARB` at $0.1026 (or an approved account depositing ≥~49 ARB into the vault while approval/white status persists) — then **GO `executable_within_budget`**, gas-only, expected net ≈ balance minus ~$0.02 gas; (b) protocol white-lists USDC.e for factory `0x247b…` (would expose approved `0xB3E2…` 519.729143 USDC.e ≈ $520, big GO, currently false and tested revert); (c) a direct low-cost Arbitrum→Ethereum exit below ~$0.01 appears for dust (unlikely; not economic now); (d) protocol fixes/removes factory/white status or victim moves balance → bug fixed/state changed.
5. **Residual caveats for parent:** dossier's net ~$0.06 was optimistic (measured gas 437,878 vs ~300k estimate; omitted funding/exit costs); exact max on-chain net is ~$0.0395; package complete and guarded even though NO-GO; public Hardhat key literal intentionally omitted; no keys/RPC secrets in any file; historical 333.44 USDC drain confirmed via raw receipt, pool 0x65fe has bad debt and remains whitelisted for any future USDC deposits to hardcoded `0xc8c569…`.

## 11. Evidence index

| File | Content |
|---|---|
| `evidence/arb_pinned_block_header.json` | Raw Arbitrum L2 block 535525500 header (hash `0x479cdd40…`, timestamp 1797902901). |
| `evidence/arb_live_rpc_reads.json` | 91 raw RPC reads at L2 block `0x1feb787c`: chain id, code, EIP-1967 slots (factory/vault/pools), victim/account balances, approvals, whiteFactories, pool cash/borrows/supply, admin balance/nonce, historical tx/receipt, logs query (0 logs since pin). |
| `evidence/arb_code_hashes.json` | Runtime sizes/keccak for proxy, malicious impl, vault, tokens, pools. |
| `evidence/source_BalanceVaultV3.sol`, `evidence/source_LendingPoolV3.sol` | Sourcify exact-match sources for vault and pool; `transferBalanceFromVault` checks; borrow/whitelist. |
| `evidence/malicious_impl_onchain_analysis.md` | Analysis of deployed 0x188a66 bytecode/constants/behavior; historical exploit context. |
| `evidence/historical_exploit_tx.json`, `evidence/historical_exploit_receipt.json`, `evidence/historical_exploit_block_header.json`, `evidence/historical_exploit_decoded.json` | Raw historical exploit tx/receipt at block 499499432, Borrow id 145, 333,440,886 USDC.e transfers pool→factory→`0xc8c569…`. |
| `evidence/arb_approved_accounts_balances.json` | All 19 approved accounts' ARB vault balances at pin: only victim 719,485,966,638,750,346 wei. |
| `evidence/arb_vault_event_accounts_scan.json` | Independent scan of 1,425 Deposit + 3,191 TransferBalanceToVault + 1,423 Withdraw logs: 620 accounts, 19 approved, 8 nonzero ARB accounts, only victim approved. |
| `evidence/siblings_factories.json` | All 14 Arbitrum + 4 BSC factories admins/impls/wantToken/positions; BSC vault balances; no other public admin. |
| `evidence/arb_exit_and_mirth_onchain.json` | Uniswap V3 Quoter ARB→USDC quotes (fee 500/3000/100), MIRTH pool balances/slot0/liquidity/totalSupply. |
| `evidence/mirth_markets_geckoterminal.json` | MIRTH market snapshot observed 01:34Z before API 429; MIRTH price/reserve; negligible value. |
| `evidence/prices_liquidity.json` | DefiLlama prices ARB $0.10258577, ETH $1478.01 at 2026-12-22 ~01:37Z. |
| `evidence/bridge_quotes.json` | Relay ETH→Arbitrum 0.002 ETH quote; Across USDC Arbitrum→Ethereum quote/minDeposit; Across note. |
| `evidence/calculations.json` | Exact economics: gross/net, gas, capital, exit, accounts scan, historical exploit. |
| `evidence/DiamondLive.t.sol`, `evidence/fork_test_output.log` | Authored fork suite + output at L2 block 535525500 (5/5 pass; exploit + negative controls + gas). |
| `evidence/BroadcastContractFork.t.sol`, `evidence/broadcast_contract_fork.log` | Broadcast implementation contract fork proof (1/1 pass; exact drain). |
| `evidence/fork_commands.md` | Exact read-only fork commands and note re Arbitrum L1-view block.number. |
| `evidence/broadcast_build.log`, `evidence/run_sh_guard_abort.log` | Forge build log and guarded launcher abort checks. |
| `evidence/unverified_blockers.md` | UNVERIFIED items: exit/repatriation, L1 data fee, MIRTH sale, sequencer submission, future deposits. |
| `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/DiamondDrainImpl.sol`, `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json` | Complete guarded (NO-GO) broadcast package; no keys. |
| `verdict.json` | Exact 27-key machine-readable verdict. |
