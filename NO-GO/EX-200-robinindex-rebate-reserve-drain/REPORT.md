# EX-200 — RobinIndex — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:08:51Z (block 145890649, hash `0x3ac8d5b637d70f553e249e48132dcf96b399d1bb7d6290c84aa166b4dcbc4f4c`)
**Dossier:** `extractables/executable_now/EX-200-robinindex-rebate-reserve-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The RobinIndex unbacked-`rebateReserve` / `maxRebateUsd` drain is real and live at the fresh pin (vault `0xc3ce9C84E9E012A32dFf7B7B0E2d44A30A96477e`, Robinhood Chain 4663): `rebateReserve` = `1,048,537,236,056,618,289` USD-wei (8.09× NAV `129,600,574,415,459,732` USD-wei), and a one-shot MSFT-deposit + NVDA-dust-mint + fresh-redeemer drain extracts **all** vault MSFT (`278,051,190,384,815` raw = $0.12960 NAV). Fork-proven at block `145890649`: gross profit **$0.103438** (before gas), atomic zero-fee Uniswap v4 MSFT flashloan proven (PoolManager `0x8366a3...` MSFT balance `917,825,053,273,604,435,094` before/after, borrow `27,832,886,614,366,085` raw MSFT repaid same unlock). **But live gas is ~4–5× higher than the dossier's estimate**: `AssetRegistry.targetWeightOf` loops all 27 listed assets; atomic helper uses **3,310,823 gas = $0.10192**, leaving **+$0.0010 best-case prepared net**, **-$0.0068 fresh all-in net** (buy dust + sell MSFT), and the EOA own-capital path nets **-$0.078**. Gross is ~48× below the $5 threshold; bridge repatriation minimum (~$0.50) exceeds the entire profit. **NO-GO**; no broadcast/sign/transfer performed.

## 1. Dossier re-derivation against live state

Fresh pin: **block 145890649** (`0x8b21d59`), timestamp `1798142931` = **2026-12-24T20:08:51Z**, hash `0x3ac8d5b637d70f553e249e48132dcf96b399d1bb7d6290c84aa166b4dcbc4f4c`, chain id **4663**, gasPrice `20,020,000 wei`, baseFee `20,024,000 wei`, L1 block `0x19772b6`. Raw reads in `evidence/live_state_pinned.json` (`collect_live.py`); fork proof logs in `evidence/fork_*.log`.

Code / state verified at pin:
- Runtime codehashes match dossier exactly: `RBDXVault` `0x76e8fb0b0b8e4cb87b8c60eb480fb597f426c577cb3a334978c376112ae63cb7`, `AssetRegistry` `0x82b7ecf14675cde8f0efa3feb4b1f15cb5b87b6dc2494a113397af51b6695f23`, `RBDXToken` `0xf606b8363a0b21d9cd998d8f4023f29e61fee1d8d2db51353efd5662d73f3d99`.
- Vault live values: `nav()=129,600,574,415,459,732` USD-wei ($0.1296005744), `rebateReserve()=1,048,537,236,056,618,289` ($1.048537), `rebateReserve/nav = 8.0905×`, `indexPrice=1,219,426,902,756,749,380`, `RBDX.totalSupply=106,279,904,209,487,811`, `devFeeBps=10`, `rebateFundingBps=0`, `maxWeightFeeBps=100`, `mintRedeemCooldown=900`, `paused()=0`, `heldTokensList=[MSFT 0xe93237...]`, vault MSFT `278,051,190,384,815` raw, vault NVDA `0`, vault ETH/other tokens none.
- Registry: MSFT price `466,103,289,240,000,000,000`, NVDA price `141,014,881,800,000,000,000`, MSFT target `18,670,502,221,621,293`, NVDA target `213,692,651,397,754,342`, both listed true, 27 assets in `getAssetList()`. Chainlink feeds fresh: MSFT answer `46,610,328,924` (8 dec) updatedAt `1798139133` (2026-12-24T19:05:33Z); NVDA answer `14,101,488,180` updatedAt `1798136328` (18:18:48Z); both within live `maxOracleStaleness` 259,200 s (3 days).
- Roles/Safe: `DEFAULT_ADMIN_ROLE` and `PARAM_ADMIN_ROLE` both held by Safe `0x904B8B54b3734C2Bb0E26b06ab41E1d22a459eF8` (threshold 2, 3 owners, modules none, nonce 0); deployer `0xe7Ed...` has 0 admin role; deployer live nonce 50, code size 0 (dossier records initial CREATE nonces 1/2/3 for the three core contracts; live nonce has since advanced to 50).
- Path relevance: exact integer model and fork tests at fresh pin:
  - Dossier PoC re-run at fresh pin (`test_dossier_poc_fresh`, fork 145890649): PASS; `oldNav 129,600,574,415,459,732`, `A=27,832,886,614,366,085` raw MSFT, `B=709,145,011,672` raw NVDA, `outMsft=28,055,021,813,218,398`, `spentUsd=12,973,099,999,999,996,442` USD-wei, `gotUsd=13,076,537,946,841,044,018`, **profitUsdSigned=103,437,946,841,044,576 = $0.103438**, `vaultMsftAfter=0`, `vaultNavAfter=99,900,000,000,081` ($0.0001).
  - Atomic helper `broadcast/src/ExploitHelper.sol` fork proof (`test_exploit_helper_atomic`): PASS; PoolManager MSFT `917,825,053,273,604,435,094` before and after (zero-fee flash borrow repaid), vault MSFT `278,051,190,384,815 → 0`, caller profit `222,135,198,852,313` raw MSFT = $0.103538 at oracle / $0.103023 at live DEX bid.
  - Negative control `test_control_no_dust_no_drain`: single-asset MSFT deposit (no NVDA dust) leaves vault MSFT `278,051,190,384,815 → 556,101,727,662,333` (old NAV not drained; attacker loses ~0.2% dev fees); confirms the dust second asset + 1% rebate cap are essential.

Difference table (dossier vs live):

| Item | Dossier (block 145312334) | Live (block 145890649) | Difference / note |
|---|---|---|---|
| Vault / registry / token codehash | exact hashes above | identical | unchanged |
| `nav` USD-wei | 128,588,102,570,266,685 ($0.128588) | **129,600,574,415,459,732** ($0.1296006) | +$0.001012 due MSFT price +0.788% (462.462 → 466.103); same vault MSFT balance 278,051,190,384,815 |
| `rebateReserve` | 1,048,537,236,056,616,289 | **1,048,537,236,056,618,289** | +2,000 USD-wei rounding; 8.09× NAV |
| `totalSupply` / `indexPrice` | 106,279,904,209,487,811 / 1,209,900,437,215,367,553 | same / **1,219,426,902,756,749,380** | price move only |
| MSFT price / target | 462,461,974,690,000,000,000 / 18,530,148,941,697,343 | **466,103,289,240,000,000,000** / **18,670,502,221,621,293** | live Chainlink/registry |
| NVDA price / target | 140,340,205,810,000,000,000 / 212,240,195,534,441,718 | **141,014,881,800,000,000,000** / **213,692,651,397,754,342** | live |
| Gross exploit profit | $0.102572 at old NAV | **$0.103438** at fresh NAV (`test_dossier_poc_fresh`) | +$0.000866, scales with NAV |
| Gas estimate / net | 0.6–0.9M gas = $0.018–0.028; net +$0.05–0.08 | **3,310,823 gas = $0.10192** atomic; net prepared **+$0.0010**, fresh **-$0.0068**; EOA path 3.79M gas $0.1168, net **-$0.078** | **dossier gas understated 4–5×** (targetWeightOf 27-asset loop); **dossier net wrong** |
| Exit quote | MSFT/USDG deep pools, round-trip ~$0.010 | QuoterV2 sell leftover 222,135,198,852,313 raw MSFT → **103,023 raw USDG ($0.103023)**; sell all out MSFT → **13,011,431 raw USDG ($13.011431)**; pools live $193.5k/$136.3k/$51.4k | live pool price ~$465.18 vs oracle $466.10 |
| Flashloan | "Uniswap v4 flash/unlock 0.05% ~$0.0065 or capital" | **v4 PoolManager direct `take/settle` has 0 fee**, PM holds 917.825 MSFT; fork-proven borrow `27,832,886,614,366,085` repaid, balance unchanged; fee **$0** | improved vs dossier assumption; still <$5 |
| TVL / AUM | $0.12825 | $0.1296006 | live |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain (ETH is native gas token, no swap):**
  - Canonical Arbitrum Nitro bridge: L1 **Delayed Inbox** `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` (`depositEth(address)` selector `0x439370b1`), L1 **Bridge** `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, Rollup `0x23A19d23e89166adedbDcB432518AB01e4272D94` (live L1 code sizes verified in `evidence/bridges_raw.json`: inbox/bridge/outbox/router all non-zero; L1 base fee 0.256 gwei at block 26,702,573). Deposit ~10 min; fee = L1 gas only; min practical deposit small; failed L2 leg can be manually redeemed within 7 days.
  - Live Across quote: **0.01 ETH 1→4663** = `outputAmount 0.009994610136290975 ETH`, fee `0.000005389863709025 ETH` (~$0.0083), **2 s**, `minDeposit 0.000325262486826869 ETH` (~$0.50), L1 spoke `0x5c7BCd6E...` → destination spoke `0xD29C85F...`. **0.0002 ETH 1→4663** returns HTTP 400 `"Sent amount is too low relative to fees"` (our $0.10 profit cannot even be bridged in).
  - Relay 1→4663 quote for 0.01 ETH: HTTP 200, ~32.4k L1 gas, gas fee 0.00000873 ETH + relayer 0.00001977 ETH + relayer gas 0.00000076 ETH (~$0.043 total), seconds. Fallbacks: LayerZero/Stargate, Chainlink CCIP/Transporter, LiFi/0x, CEX withdrawal to Robinhood Chain (KYC/min).
- **Robinhood Chain → Ethereum L1:**
  - Canonical ArbSys precompile `0x0000000000000000000000000000000000000064` `withdrawEth` → L1 **Outbox** `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` claim after **~7-day challenge period** (`confirmPeriodBlocks 45818`) + L1 claim gas. Uneconomic for dust.
  - Live Across **0.0002 ETH 4663→1** returns HTTP 400 `"Sent amount is too low relative to fees"`; **0.01 ETH** = `outputAmount 0.009969402224098734 ETH`, fee `0.000030597775901266 ETH` (~$0.047), fill 6 s, minDeposit `0.000325262486826869 ETH` (~$0.50). Our $0.103 gross < minDeposit and gas/exit costs; profit is not repatriable.
  - Fallbacks: Relay 4663→1 available (HTTP 200 quote), Stargate/LayerZero, LiFi, CEX deposit (KYC/min). Best realistic: leave dust on Robinhood Chain or bundle with larger treasury transfer later.
- **Net repatriated value:** negative/zero — bridging min $0.50 alone exceeds the $0.103 gross, and two-hop exit (buy NVDA dust + sell MSFT) costs more than profit.

## 3. Private mempool / front-running

- Robinhood Chain is an **Arbitrum Nitro chain with a sequencer FIFO and no public mempool** (Arbitrum docs / Chainstack: no mempool, only sequencer ordering; `txpool_status` not exposed). No Flashbots Protect / MEV Blocker / bundle relay for this chain. Submission route: direct official sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (or direct/private provider); no public peer gossip, sequencer can order/censor.
- Copycat analysis: primary helper path is **one atomic transaction** (`run`) after deployment and approval; there is no intra-transaction state to front-run. A searcher cannot intercept the MSFT flashloan/repay because it settles inside PoolManager `unlock`. The only race is someone else executing the same public drain first; if so, preflight aborts (`vault MSFT == 0` or `rebateReserve <= nav`). Transaction ordering/sandwiching has no target (only token approvals flow to the helper; no DEX swap inside run). For optional exit swap, use direct sequencer/private RPC to avoid public sandwich; trade size ~$0.10 into ~$136k pool is 0.00008% liquidity, negligible price impact.
- Mitigation: bundle the deploy/approve/run via private/own sequencer connection; verify vault state in preflight immediately before broadcast; keep gas guard; L1 forced inclusion via Delayed Inbox exists but settles after L1 delay and is not warranted.

## 4. Flashloan feasibility

Hypotheses tested with exact live numbers at pin 145890649 (`evidence/live_state_pinned.json`, `economics_raw.json`, `fork_*`):

1. **Atomic flashloan of required asset (MSFT): FEASIBLE — zero fee, fork-proven.** Provider: Uniswap v4 `PoolManager` on Robinhood Chain `0x8366a39CC670B4001A1121B8F6A443A643e40951` (code size 24,009 bytes; canonical deployment). Interface: `unlock(bytes)`, callback `take(address currency, address to, uint256 amount)`, `sync(currency)`, `settle()`. Live PM MSFT balance at pin = **917,825,053,273,604,435,094 raw MSFT** (917.825 MSFT, ~$427k) vs required `A = 27,832,886,614,366,085` raw MSFT (0.027833 MSFT, $12.973) — ~33,000× cover. Fork test `test_exploit_helper_atomic` passed: borrowed `27,832,886,614,366,085` raw MSFT, repaid same amount inside unlock, `PM MSFT before == after == 917,825,053,273,604,435,094`, **fee = 0**. Exact math: borrow A → vault mint/redeem → receives `27,832,886,614,366,085 + 222,135,198,852,313` raw MSFT → repay A → net profit `222,135,198,852,313` raw MSFT (~$0.1030 at live exit).
2. **Acquisition-only flashloan:** redundant/dominated by #1; borrowing MSFT to acquire vault shares is exactly #1. Borrowing USDG to buy MSFT would add pool fee 0.3% ($0.039) + extra swap gas (~$0.004) and leave worse net (-$0.0068 fresh includes dust/exit swaps).
3. **LP/receipt/PT token flashloan:** not applicable — exploit mints/burns RBDX shares directly with vault; there is no LP/PT/receipt collateral token to flashloan, and RBDX is minted only by vault (mint/burn restricted `onlyVault`; RBDX.transfer unrestricted). No RBDX flashloan source exists/needed.
4. **Flashloan + collateralized loop:** not applicable — no collateral/borrow loop or repeated extraction; vault MSFT balance is a one-shot pool and after drain NAV ~$0.0001. Profit is bounded by old NAV; looping only adds gas/fees.
5. **Cross-chain / non-atomic variant:** non-atomic EOA path exists (approve MSFT, approve NVDA, mint MSFT, mint NVDA, transfer RBDX to fresh EOA, redeem) at block 145890649 via `test_dossier_poc_fresh`, profit $0.103438 gross; we measured its gas on fork: internal 3,660,197 + 126,000 intrinsic + 4,200 calldata + ~2,500 L1 = **3,792,897 gas = $0.11676** at 20,020,000 wei / ETH $1537.62, so even with pre-held MSFT capital its net is negative (round-trip via USDG net **-$0.07843**; holding MSFT net **-$0.01384** after exit). Cross-chain funding not needed for principal; only ETH gas is required.
6. **Final determination:** **feasible zero-fee flashloan via Uniswap v4 PoolManager** (`flashloan_feasible=true`, `flashloan_provider="Uniswap v4 PoolManager 0x8366a39CC670B4001A1121B8F6A443A643e40951 (take/settle unlock, 0 fee)"`, `flashloan_fee_usd=0`). It is not capital-gated, but economics remain far below $5 even before gas and net is ~$0.001 prepared / -$0.0068 fresh.

## 5. Minimum capital and loopability

- Atomic helper path: principal **0** (MSFT flash-borrowed and repaid same tx, fee 0); requires NVDA dust **B = 709,145,011,672 raw** (~$0.000101 at $141.015) plus gas. Gas all-in at pin: deploy 1,069,537 + approve 88,848 + run 2,152,438 = **3,310,823 gas × 20,020,000 wei = 0.0000662 ETH = $0.10192** at ETH $1537.62. Prepared minimum capital (holds dust) = **$0.10202**; fresh attacker also needs buy-dust swap (~124–127k gas = $0.0039) and MSFT-sell swap (~124,854 gas = $0.0039) → all-in **$0.1098**. Well within $500 budget; capital not the blocker.
- EOA self-funded path: needs `A = 27,832,886,614,366,085` raw MSFT (~$12.973) + B dust + gas $0.11676 = ~$13.09; still under $500 but net negative (-$0.0138 if already holding MSFT; -$0.0784 round-trip USDG).
- **Loopability:** **false, loops=0.** After one exploit vault MSFT = 0, NAV = ~$0.0001 (NVDA dust), `rebateReserve` decremented by ~$0.1295 to ~$0.920; no new NAV to extract. Binding constraints: one-shot old NAV cap ($0.1296) and live gas (~$0.10), not capital. Stop condition: vault MSFT zero / net <= 0; no repeated loop.

## 6. Maximum profit and siblings

- **Optimized size:** deposit `A` must be large enough that 1% wanted rebate ≥ maxRebateUsd ≈ old NAV; threshold ≈ `100 × NAV / 0.999` ≈ $12.973 (we used `depositUsd=12.973e18`, dust `0.0001e18`). Larger deposit adds 0.2% round-trip dev fees and lowers profit; smaller deposit caps rebate below old NAV. Optimized live gross = **$0.103438** (test profit after dust & both dev fees). Exit at live DEX bid: leftover MSFT `222,135,198,852,313` raw sells for **103,023 raw USDG = $0.103023** (QuoterV2, fee 0.3%, one tick crossed). At oracle $466.103 the profit is $0.103538.
- **Maximum extractable net at current state:** prepared attacker **+$0.001004** (gross exit value $0.102922 after dust opportunity cost − gas $0.101918); fresh attacker **-$0.006759**; gross profit before gas **$0.103438**; max extractable value before costs capped by vault NAV $0.12960. All <$5 by ~48× on gross.

Sibling table:

| Target | Chain | Address | Live value / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| RBDXVault | Robinhood Chain | `0xc3ce9C84E9E012A32dFf7B7B0E2d44A30A96477e` | NAV $0.1296006; MSFT 0.000278051 MSFT; rebateReserve $1.048537 | **$0.103438 gross / +$0.001 net prepared** | Vulnerable, one-shot | live_state_pinned.json, fork_proof_exploit_helper.log |
| MSFT/USDG v3 pool | Robinhood Chain | `0xeb60bCD1D920ad6E102690CCFC6fB488899E1510` | reserves 126.492 MSFT / 77,447 USDG; liquidity() 4.829e16; fee 3000 | exit quote 103,023 raw USDG for profit | Deep exit; 0.3% fee | live_state_pinned.json, economics_raw.json |
| MSFT/SPY v4 pool | Robinhood Chain | pool id `0x18074ca0...` (PoolManager `0x8366a3...`) | DexScreener liquidity $193.5k; tick/liquidity live | alternative cheaper fee route | Live; not needed | economics_raw.json (`dexscreener_raw`) |
| MSFT/USDG v4 pools | Robinhood Chain | ids `0x9194a5...`, `0xaa3884...`, `0x60d7f3...` | $51.4k / $937 / $981 | alternative exit | Live | live_state_pinned.json |
| SPY/USDG v4 deep | Robinhood Chain | id `0xfe2a80...` | $1.75M liquidity; `slot0`/liquidity live | fallback route | Live | live_state_pinned.json |
| Other registry assets (26 others) | Robinhood Chain | `AssetRegistry.getAssetList()` 27 assets | vault balance 0 for all except MSFT; NVDA dust 0 at pin | $0 | Not held by vault; no vault sibling at this address | live_state_pinned.json |
| Deployer `0xe7Ed...` other contracts | Robinhood Chain | deployer nonce 50, code 0 | dossier CREATE nonces 1/2/3 were RBDX/Registry/Vault only | $0 | No other RBDXVault deployment found | siblings_extra.json, dossier |
| Other chains | — | — | RobinIndex DefiLlama TVL on Robinhood Chain only; no other chain vaults in dossier/lineage | $0 | Single-chain deployment | dossier + addresses |

- **Duplicate/overlap:** `pocs/INDEX.csv` search for RobinIndex/RBDXVault/RBDX finds only EX-200; no prior EX-01…EX-198 report covers RobinIndex/RBDXVault (related-sounding EX-169 Factor V1 vault is a different protocol/vault). No sibling/duplicate overlap. Total capped by vault NAV ($0.1296) and gas/exit.

## 7. Timing, locks and maturity

- No epoch/oracle-wait gate: execution is permissionless and atomic now. Feeds fresh at pin (MSFT updatedAt 19:05:33Z, NVDA 18:18:48Z, block 20:08:51Z, max staleness 259,200 s = 3 days; both `isListed=true`). `paused()=0`.
- Cooldown 900 s bypassed trivially: helper mints RBDX to itself, transfers to fresh `Redeemer` whose `lastMintTimestamp == 0`, `redeem` only checks `msg.sender`'s timestamp; all within one tx. No lock/maturity; `maturity_days=0`, `maturity_date=""`.
- Execution calendar: T0 (already ready) → acquire ~$0.0001 NVDA dust (swap tx or pre-held) → deploy helper → approve NVDA → `run()` atomically (flash borrow MSFT, mint MSFT, mint NVDA dust, transfer RBDX to fresh Redeemer, redeem all MSFT, repay flashloan, send profit MSFT) → optional swap leftover MSFT→USDG via Uniswap v3 pool `0xeb60...` → leave on Robinhood Chain or bundle into larger treasury bridge later (canonical 7-day / Across seconds but min $0.50). No necessary wait.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgraded/paused/state changed; vault already drained / reserve invariant fixed | L | H | Preflight checks runtime hashes vault/registry/RBDX, paused, `rebateReserve > nav`, vault MSFT >0, feeds fresh; abort if changed | Low (codeview shows fixed admin Safe 2/3, not upgradeable proxy; live hashes match) |
| Smart contract: revert in mint/redeem/v4 callback; allowance or dust token transfer fails | L | M | Fork-proven exact helper at pin; preflight quotes and balances; fresh `Redeemer`; revert costs gas only | Low |
| Market: MSFT/NVDA price move or exit pool slippage/fee; oracle vs DEX basis | M | M | Live QuoterV2 exit quote $0.103023 vs oracle $0.103538; pool $136k liquidity vs $0.10 trade; trade size negligible; exit immediately | Medium-low; price move can erase ~$0.001 net |
| Execution: gas price spike / L1 data fee / higher gas than estimated | H | H | Live fork gas measured 3,310,823 including NodeInterface L1 component; gas already consumes ~99% of gross ($0.102 of $0.103); gas guard abort >0.025 gwei; worst-case loss gas $0.10 | **High: any gas/ETH price move makes net negative; still 48× below $5** |
| MEV/front-run: copycat executes same public exploit first; sequencer reordering | M | M | Atomic single tx; sequencer-only no public mempool; direct official/private RPC; preflight abort if vault MSFT 0; no sandwich target | Medium-low; value tiny |
| Bridge/funding: ETH→Robinhood canonical ~10 min / Relay/Accross seconds; exit canonical 7 days; Across min $0.50 | H | H | Do not bridge for this trade; use existing ETH gas balance / combine with larger treasury; if funding from L1 canonical inbox fixed L1 gas ~$0.02-0.05 + Across min $0.50 | High: profit cannot be repatriated economically |
| Token acquisition/dust: need ~$0.0001 NVDA listed Stock Token to mint second asset; KYC/blocklist? | L | M | Live `isListed(NVDA)=true`; Stock Token proxies `paused=false`, `isBlocked(attacker)` false in fork trace; buy dust on Uniswap or hold any listed token dust; cost $0.0001 + swap gas $0.0039 | Low |
| Regulatory/legal: exploit classification, securities/stock-token compliance, jurisdiction | M | M | Robinhood Chain Stock Tokens are tokenized equities; small unauthorized extraction; legal review before any mainnet action; avoid public promotion | Medium |
| Counterparty/admin: deployer/Safe can pause or change params (devFeeBps/maxWeightFeeBps) | L | H | Safe is 2-of-3 not attacker; state verified now; execute promptly if attempting; accept one-shot | Medium |
| Platform: Robinhood Chain sequencer downtime/censorship | L | M | Use L1 forced inclusion fallback via Delayed Inbox if needed; not warranted for dust | Low |

- **Worst-case loss:** atomic helper sender supplies **0 MSFT** (flash-borrowed and only settled if success; a reverting tx rolls back `take`/mint/redeem) and only approves NVDA dust. Worst case = gas for deploy+approve+run = **$0.10192** (plus $0.0001 dust if swapped; ~$0.11 total), not the $12.97 notional MSFT. EOA self-funded path at risk is $12.97 MSFT + gas; transaction atomic sequence could fail after depositing and leave RBDX recoverable in attacker wallet (cooldown bypassable), but market risk; we do not recommend it. Both < $500 budget.

## 9. Execution package

Files and purpose:
- `broadcast/README.md` — full commands/env names/addresses/expected output/abort/rollback/explorer/private mempool.
- `broadcast/run.sh` — default `--dry-run`: preflight.py + fork test at pinned block 145890649; no key needed. `--broadcast` delegates to `submit.sh`.
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-200`, `PRIVATE_KEY`, `RPC_URL`; runs preflight then `forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vvv`.
- `broadcast/src/ExploitHelper.sol` — optimized helper + fresh `Redeemer`; constructor approves vault for MSFT/NVDA and deploys Redeemer; `run(depositUsdWei, dustUsdWei)` pulls NVDA dust, unlocks Uniswap v4 PoolManager, flash-borrows A MSFT, mints MSFT + NVDA dust, transfers RBDX to fresh Redeemer, redeems all MSFT, repays A MSFT, settles, sends leftover MSFT profit to sender.
- `broadcast/script/Exploit.s.sol` — Foundry script reading `PRIVATE_KEY`/`RPC_URL` from env; checks chain 4663 and sender NVDA dust balance; starts broadcast; deploys helper; approves NVDA; calls run(12.973e18, 0.0001e18).
- `broadcast/preflight.py` — read-only live checks (chainid, codehashes, nav/rebateReserve invariant, vault MSFT balance, PM MSFT liquidity, dust optional).
- `broadcast/test/ExploitHelper.t.sol` — fork proof `test_exploit_helper_atomic`, gas measurement `test_gas_measure`, negative control `test_control_no_dust_no_drain`.
- `broadcast/unsigned_tx.json` — unsigned 3-tx plan: deploy helper (compiled creation bytecode), approve NVDA, call run; chainId 4663, gas limits, fee fields; no key.
- `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/`.

Exact commands (env names only):
```bash
cd execution-campaign/reports/EX-200-robinindex-rebate-reserve-drain/broadcast
bash run.sh --dry-run                 # preflight + fork proof at 145890649; no key/signing
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"  # or direct/private RPC
# export PRIVATE_KEY (only for broadcast; sender needs >= ~$0.0001 NVDA dust)
export CONFIRM_BROADCAST=YES_BROADCAST_EX-200
bash run.sh --broadcast              # guarded submit.sh -> forge script --broadcast
```
Preflight output at latest run recorded `evidence/dryrun.log`: chain 4663, codehash ok, nav `129,600,574,415,459,732`, rebateReserve `1,048,537,236,056,618,289` (8.09× NAV), vault MSFT `278,051,190,384,815`, PM MSFT balance > `917e18` raw, A `27,832,886,614,366,085`, B `709,145,011,672`. Fork proof output in `evidence/fork_proof_exploit_helper.log` (PASS, profit 222,135,198,852,313 raw MSFT, PM balance unchanged, vault MSFT 0), gas log `evidence/fork_gas_measure.log` (deploy 982,324 / approve 66,888 / run 2,130,742 internal), control `evidence/fork_control_no_dust.log` (single-asset MSFT leaves vault 556,101,727,662,333 > old 278,051,190,384,815; no drain). Simulation/fork evidence path: `evidence/fork_*.log` at pinned block 145890649 using drpc archive fork.
Private-mempool submission: direct Robinhood Chain sequencer RPC (official `https://rpc.mainnet.chain.robinhood.com` or own/private provider); no public mempool/Flashbots.
Rollback/exit plan: if deploy/approve succeed but run reverts, helper/Redeemer hold no material balance; loss gas only; abandon helper. If run succeeds, caller holds profit MSFT; exit via Uniswap v3 MSFT/USDG `0xeb60...` (approve + swap; QuoterV2 `103,023` raw USDG) or v4 MSFT/SPY route; do not bridge $0.10 profit (Across min $0.50), leave on chain / combine later. No approvals remain to vault beyond helper's own; helper can be abandoned.

## 10. Verdict and reasoning

**NO-GO · no_go · confidence HIGH.** Decisive numbers: bug live and fork-proven at block 145890649; **gross max extractable $0.103438** (nav $0.1296006) and after live gas **best-case prepared net +$0.0010**, fresh attacker **-$0.0068**, EOA path **-$0.0784**. Even gross is **~48× below $5**; live gas (3,310,823 gas = $0.10192) consumes ~99% of gross because `targetWeightOf` loops all 27 registry assets, contradicting the dossier's 0.6–0.9M gas / +$0.05–0.08 net claim. Zero-fee v4 flashloan is feasible and proven, so capital is not the blocker ($0.11 all-in), but economics and one-shot nature are; repatriation min $0.50 > entire profit. What would change verdict: vault NAV/AUM ≥ ~$4.9 (so gross rebate >$5) while parameters/invariant remain (same bug scales linearly with NAV), or MSFT weight/redeem parameters change such that gas per extraction drops dramatically; or additional deposited assets in vault (currently 0 besides MSFT). Residual caveats for parent: fork used foundry `deal` for NVDA dust only; live price feed can move slightly with ETH/MSFT; optimization of helper bytecode could recover ~$0.01–0.015 in gas but still <$5 by >100×; no broadcast.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/live_state_pinned.json` | Raw pin 145890649 reads: block/header/chainId/gasPrice/baseFee/L1 block; codehash/size vault/registry/RBDX/MSFT/NVDA/PoolManager/StateView/quoter/v3pool; vault params + balances; registry prices/targets/27-asset list; Chainlink feeds latestRoundData/decimals; roles/Safe (threshold/owners/modules/nonce); v4 PM balances; v4 StateView slot0/liquidity for 6 pools; v3 pool tokens/fee/liquidity/slot0/balances; token metadata; failed raw quote placeholder. |
| `evidence/collect_live.py` | Reproducible read-only collector for live_state_pinned.json. |
| `evidence/economics_raw.json` | Coingecko ETH $1537.62; QuoterV2 exact quotes (sell leftover `103,023` raw USDG; sell all out `13,011,431`; buy A with 12.973 USDG -> 0.0278039 MSFT; buy dust -> 701,922,952,079 raw NVDA for 100 raw USDG); NodeInterface L1 estimates for deploy/run/nvda transfer/swap proxy; DexScreener raw MSFT/MUTE pairs; A/B. |
| `evidence/collect_economics.py` | Script fetching economics_raw.json (read-only). |
| `evidence/calculations.json` | Full arithmetic: gas per tx internal+intrinsic+calldata+L1 (deploy 1,069,537 + approve 88,848 + run 2,152,438 = 3,310,823 total, $0.1019176), EOA gas 3,792,897 = $0.1167573, swap gas 124,854+127,357=$0.0077638; gross leftover sell $0.102922; net prepared +$0.0010044; fresh -$0.0067594; EOA swap -$0.078427; extra raw 222,135,198,852,313. |
| `evidence/bridges_raw.json` | Raw Across quotes 1↔4663 (0.01 ETH success / 0.0002 low), Relay 1→4663 and 4663→1 raw quotes, L1 canonical bridge addresses/code sizes/block/basefee. |
| `evidence/collect_bridges.py` | Script for bridge quotes/checks. |
| `evidence/siblings_extra.json` | Deployer nonce 50/code 0, vault MSFT balance, 27 registry assets at pin. |
| `evidence/fork_proof_exploit_helper.log` | Fork test PASS at block 145890649: helper drain, profit 222,135,198,852,313 raw MSFT, PM balance unchanged, vault MSFT 0. |
| `evidence/fork_gas_measure.log` | Fork gas measurement: deploy_gas 982,324; approve_gas 66,888; run_gas 2,130,742; total_internal 3,179,954; A/B. |
| `evidence/fork_proof_dossier_poc.log` | Fork re-run of dossier PoC at fresh pin: PASS, profitUsdSigned 103,437,946,841,044,576, vault MSFT after 0, NAV after 99,900,000,000,081. |
| `evidence/fork_proof_flashloan_raw.log` | Earlier raw FlashBorrower v4 flashloan fork proof: borrowed/repaid 27,832,886,614,366,085 raw MSFT, PM balance unchanged 917,825,053,273,604,435,094, profit 222,135,198,852,313 raw. |
| `evidence/fork_control_no_dust.log` | Negative control: single-asset MSFT without NVDA dust does not drain old vault balance (old 278,051,190,384,815 -> new 556,101,727,662,333; attacker out 27,499,476,187,283,727, net loss fees). |
| `evidence/dryrun.log` | `broadcast/run.sh --dry-run` output: latest preflight (nav, reserve ratio 8.09×, vault/PM balances, A/B) + fork test PASS. |

**UNVERIFIED:** exact sequencer mempool internals/private ordering (Arbitrum-style no public mempool documented, cannot introspect); full contract-creation history of deployer after nonce 50 (dossier confirms initial CREATE nonces 1/2/3 for the three core contracts; no other vault address found); live broadcast not executed (no keys/signing/broadcast per rule). All evidence is read-only/fork/simulation inside this EX folder.
