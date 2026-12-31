# EX-422 — Fortress — Avalanche

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:20:30Z / Avalanche C-Chain block 104491104 (hash `0xe0290e44ae86b673d8e18b2015ce54f43c79c11691d279de123eb331ac28a7a9`)
**Dossier:** `extractables/conditional/EX-422-fortress-sfusd-residual-redeem.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Fortress is a dead 2022 Olympus fork on Avalanche C-Chain. `sFUSD` at `0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D` still holds **101,194 raw USDC.e ($0.10117)** of residual redemption backing, and anyone can buy cheap FUSD (0.101295295295295296 FUSD costs **1,040,093,555,581 wei AVAX = $0.00000595** via TraderJoe WAVAX→MIM→FUSD), mint/burn sFUSD through public `burnToRedeem`, wait the **30-day `claimDelay`**, and claim **101,194 raw USDC.e**.
Fresh fork at pin 104491104 proves the full drain (sFUSD USDC.e 101,194 → 0). But max gross is **$0.10117** — **49× below the $5 floor** — and on-Avalanche net after fresh gas/swap is only **+$0.03074** (615,831 gas × 20.00000015 gwei × AVAX $5.718 = $0.07043 + $0.000006 swap). All-in from an ETH treasury is **negative**: live Relay/LayerSwap funding quotes add ~**$0.20+** fixed fees/L1 gas, more than the entire gross, and $0.101 is below any bridge/CEX exit minimum; net repatriated value **$0**. 30-day non-transferable claim lock, one-shot capped balance, no loop/stream. **NO-GO (`no_go`).**

## 1. Dossier re-derivation against live state

- **Fresh pin:** Avalanche C-Chain block **104491104**, timestamp `0x6b359fce` = **2026-12-31T00:20:30Z**, hash `0xe0290e44ae86b673d8e18b2015ce54f43c79c11691d279de123eb331ac28a7a9` (`evidence/pin_block_raw.json`); `eth_chainId` = `0xa86a` = **43114**; basefee 20,000,000,000 wei, gasPrice 20,000,000,150 wei (`evidence/gas_fresh.json`). Dossier pin was 104481076 (+10,028 blocks).
- **Deployed code unchanged:** sFUSD runtime **8,046 B**, keccak `0xf8d25c25025b1bef96087102b7f326cec73fe66c61202638034d92052ed097b6`; FUSD 7,747 B `0x3bc19f25...`; USDC.e 12,716 B `0x4ad56fbb...`; Staking 6,410 B `0xd813749d...`; Treasury 13,539 B `0x069017b1...`; TraderJoe factory 11,088 B `0x27281f85...` (`evidence/code_hashes_fresh.json`).
- **Live state at pin** (`evidence/state_reads_raw.json`, `evidence/decoded_summary.json`):
  - sFUSD: owner **`0x57E04786E231Af3343562C062E0d058F25daCE9E`**, `claimDelay` = **2,592,000 s**, `redemptionFee` = **10** (10 bps), `totalSupply` = **14,464,424.410895323121317623e18**, USDC.e balance = **101,194 raw** (0.101194 USDC.e), attacker claims/timestamps = 0.
  - FUSD totalSupply = 129,430.745159631199889292e18; USDC.e decimals 6; FUSD decimals 18.
  - sFUSD `burnToRedeem(value, token)` is public, burns caller's sFUSD, records `claims[msg.sender][token] += value * (10000-10) * 10^decimals / 10^22`, and sets `claimTimestamps[msg.sender] = block.timestamp + claimDelay`; `claim(token)` is public after delay and transfers recorded token. No role, oracle, allowlist or victim. Owner-only `withdraw(token, amount)`, `setClaimDelay`, `setRedemptionFee` are privileged.
  - TraderJoe markets: MIM/FUSD pair `0xc24cda5F...` reserves **2.610088891613253947 MIM / 600.224791746412261893 FUSD**; FORT/FUSD `0x4829...` **198.078357395380926007 FUSD / 103,815.494815 FORT**; no FUSD/WAVAX or FUSD/USDC.e pair. Router quote for 1,040,093,555,581 wei AVAX at pin = 101,295,295,295,353,337 FUSD (>= min burn), and `getAmountsIn(101,295,295,295,295,296 FUSD)` = **1,040,093,555,581 wei AVAX**.
- **Fresh fork proof** (`evidence/fork_test.log`, `evidence/FreshPinPoC.t.sol`, fork at block 104491104):
  - `test_fresh_max_exploit_and_controls` PASS: swap 1,040,093,555,581 wei AVAX -> 101,295,295,295,353,337 FUSD; approve/mint/burn 101,295,295,295,295,296 FUSD; `claims[attacker][USDC.e]` = **101,194**; pre-delay `claim(USDC.e)` reverts; attacker `withdraw` reverts; after warp `claimDelay+2` (`timestamp 1801268432`) `claim(USDC.e)` succeeds, attacker USDC.e = **101,194 raw**, sFUSD USDC.e **101,194 → 0**; gas total **615,831** (swap 233,632 + approve 68,407 + mint 107,908 + burnToRedeem 118,426 + claim 87,458; includes 5×21k intrinsics); leftover FUSD 58,041 raw (~5.8e-14 FUSD).
- **Dossier reconciliation** (`evidence/dossier_reconciliation.md`): state unchanged (101,194 raw; owner/delay/fee/supply/reserves same). Dossier probe burned 0.10129 FUSD → 101,188 raw leaving 6 raw and guessed ~101,193 max; exact min burn for full **101,194** claim is 0.101295295295295296 FUSD and fresh fork drains sFUSD to **0** (+1 to +6 raw correction, immaterial). Live 1.3e12 wei quote is **0.12660 FUSD** vs dossier 0.10672 (+18.6%, WAVAX/MIM pair moved while MIM/FUSD unchanged). Fresh gas 615,831 vs dossier 622,587; AVAX $5.718 vs $5.5016; net **+$0.03074** vs dossier +$0.03264. Dossier "no flash loan" conclusion confirmed but hypothesis proof added; dossier omitted ETH-treasury funding/repatriation costs (negative all-in).

## 2. Cross-chain funding and repatriation (ETH treasury)

Raw: `evidence/bridge_routes.md`, `evidence/lifi_quote_0.0001eth_to_avax.json`, `evidence/lifi_quote_0.001eth_to_avax.json`, `evidence/lifi_quote_0.01eth_to_wavax.json`, `evidence/bridge_quotes_fresh.json` (later LI.FI attempts got HTTP 429 rate limit), `evidence/economics_calc.json`.

- **ETH → Avalanche C-Chain:** LI.FI live quotes (2026-12-31 ~00:16-00:23Z): **Relay** 0.001 ETH -> **0.262259950930718011 AVAX** (min 0.25604439), 1 s, fees **$0.117** + L1 gas **$0.0841** (~$0.201 fixed); **LayerSwap** 0.0001 ETH ($0.162) -> **0.01196655 AVAX** (min 0.01168253, 14 s), fees **$0.09368** + L1 gas **$0.1142** + input $0.162 = ~$0.370 for $0.06842 of AVAX — and 0.01196655 AVAX is below the required **0.01231662 AVAX gas + 0.00000104 AVAX swap = 0.01231766 AVAX**; LayerSwap 0.01 ETH -> 2.82687445 WAVAX (unwrap to AVAX), fee $0.0399+$0.0611, L1 gas $0.1118. Fallbacks: Avalanche Bridge/Core (canonical AVAX bridge, no keyless quote captured; slower/L1 gas), CEX AVAX withdrawal (KYC/min usually >$0.101). **Gas-token acquisition:** AVAX is native gas; same routes deliver AVAX/WAVAX (unwrap). Fixed funding cost **≥$0.20 > entire $0.10117 gross**.
- **Avalanche → ETH repatriation:** after claim (0.101194 USDC.e), swap to AVAX/ETH on TraderJoe or send USDC.e to CEX. $0.101 is below bridge/CEX fixed fees and minimums; Relay/LayerSwap fixed fees observed $0.09-$0.20 and L1 gas $0.08-$0.11; CEX withdrawal minimum typically >$1. Exact exit quote **UNVERIFIED** (LI.FI 429 at 00:35), but inbound funding already exceeds gross, so no positive ETH-treasury value is possible. Fallback: leave on Avalanche (net **$0.03074**, still <$5).
- **Net repatriated value:** **$0** (all-in negative).

## 3. Private mempool / front-running

- **Avalanche C-Chain has a public validator mempool; no verified permissionless Flashbots-style private relay** in this session. Submit directly through an own node/trusted RPC (or provider private endpoint via env only; never in files).
- **Copycat / owner risk:** the burn tx is visible; any observer can buy FUSD for ~$0.000006 and race the 101,194 raw USDC.e residual (first-come claims; total claims can exceed balance and later claims revert). Owner `0x57E0...` can call `withdraw(USDC.e, amount)`, `setClaimDelay`, or `setRedemptionFee` at any time during the 30-day window. Claim cannot be atomic with burn. Worst-case loss on burn = 528,373 gas (swap+approve+mint+burn) × 20.00000015 gwei = 0.010567 AVAX ($0.0604) + swap dust $0.000006; if claim later fails, +87,458 gas ($0.0100) => total worst-case **~$0.0704** (plus funding/bridge sunk cost if from ETH treasury, ~$0.20+).

## 4. Flashloan feasibility

Full detail `evidence/flashloan_hypotheses.json`, live provider checks `evidence/flashloan_providers_fresh.json`.

1. **Atomic flashloan of required asset (FUSD / AVAX):** live at pin: **Aave V3 Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD` code 2,400 B, `FLASHLOAN_PREMIUM_TOTAL` = **5 bps**, aWAVAX `0x6d80113e...` holds **10,154,324.177796356857778253 WAVAX (~$58.06M)**; USDC.e not listed (aToken 0), FUSD not listed. **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` code 24,512 B, flash fee **0 bps**, WAVAX balance **1,548.522390693481029835 WAVAX (~$8,855)**, USDC.e 99,113 raw, **FUSD balance 0, sFUSD balance 0**. Morpho Blue/Euler/Uniswap V3 0 bytes code. **Atomic repayment is impossible** even where lenders exist: the only proceeds are the 101,194 raw USDC.e claim, which is locked until `burnTimestamp + 2,592,000` (30 days) and callable only by `msg.sender`; a same-tx flashloan would need separate pre-held collateral equal to principal+fee, defeating the purpose. **Acquisition-only** amount to buy FUSD is 1.040093555581e-6 AVAX (**$0.00000595**) — dust.
2. **Acquisition-only flashloan:** unnecessary — swap cost $0.00000595; any flash receiver/callback gas exceeds it; claim still 30 days delayed.
3. **LP/receipt/PT token flashloan:** sFUSD itself is the receipt token but has no AMM/lending market; wsFUSD totalSupply 469,530,000 raw (~4.7e-10) and 0 USDC.e; no PT/wrapper. Even borrowed sFUSD must be repaid same tx while claim is 30 days later. **Not applicable/does not help.**
4. **Flashloan + collateralized loop:** no lending/leverage market for sFUSD/FUSD; owner withdrawable; one-shot capped at $0.10117; no loop. **Not applicable.**
5. **Cross-chain / non-atomic variant:** attack is inherently non-atomic (30-day delay). Best non-atomic funding: hold AVAX on Avalanche (min capital **$0.07043** incl gas); bridging from ETH costs ~$0.20+ fixed (live Relay/LayerSwap quotes) > gross.

**Final determination:** atomic flashloan **impossible for repayment** (30-day claimDelay); acquisition-only **unnecessary** (dust $0.00000595; min capital incl gas $0.07043); live lenders exist but unused. `flashloan_feasible=false`, provider = Aave V3 5 bps / Balancer V2 0 bps but unused, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **On-Avalanche minimum:** gas 615,831 × 20,000,000,150 wei = 0.01231662009237465 AVAX × $5.718 = **$0.070426** + swap 1.040093555581e-6 AVAX = $0.00000595 → **$0.070432** (well under $500). From ETH treasury, fixed funding ~$0.20+ makes all-in ≥$0.27+ just to obtain AVAX, while profit capped at $0.10117.
- **Loopability:** one-shot, **not loopable** (`loopable=false`, `loops=0`). Max claim drains sFUSD USDC.e 101,194 → 0; no leftover to repeat. No epoch/reward/rebase/referral/compound/vesting stream. Claim is non-transferable (`claimTimestamps[msg.sender]`); no early exit/shortening; secondary market absent. Cumulative profit is fixed at ≤$0.10117.
- **Break-even:** net negative if gas price > **28.73 gwei** (fresh gas 20 gwei) or AVAX > **$8.21** at 20 gwei (fresh AVAX $5.718). Margin $0.03074.

## 6. Maximum profit and siblings

- **Optimized size / max:** capped by sFUSD USDC.e balance **101,194 raw**. Min burn `101,295,295,295,295,296 FUSD` (cost 1,040,093,555,581 wei AVAX) → claim **101,194 raw USDC.e = $0.101173** gross; net on Avalanche after fresh gas/swap **$0.030740**; max to ETH treasury **$0**.
- **Sibling table** (full detail `evidence/sibling_overlap_check.md`):

| Target | Chain | Address | Live balance/TVL at pin 104491104 | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| sFUSD residual redeem (primary) | Avalanche | `0x85a0A3A7...f41D` | 101,194 raw USDC.e ($0.10117) | gross $0.10117; net Avalanche $0.03074; ETH treasury $0 | LIVE fork-proven; drains to 0 |
| wsFUSD wrapper | Avalanche | `0x1cBf6A83...e701` | totalSupply 469,530,000 raw (~4.7e-10); USDC.e 0 | $0 | dust |
| Treasury | Avalanche | `0xb8e8D2E9...a056` | 1.8801 LP1 + 14,464,047.3734 sFUSD + 0.01 WAVAX; 0 USDC.e | $0 unprivileged | 3-of-N multisig manager; withdraw only manager |
| Staking/sFORT/wsFORT | Avalanche | `0x4D8ba7...` / `0x6B8F...` / `0xF382...` | FORT 658,550.371349431 = sFORT circulating; wsFORT 38,800.9189 sFORT | $0 | balanced, admin-gated; dossier 14 tests+51,200 invariant calls |
| SwapUSDC (dossier) | Avalanche | address not re-located after cleanup | dossier: 31.55135 wsFORT + 4.675742 USDC.e | **≤$4.6757 even if free** | below $5 hard cap; owner-only withdraw per dossier |
| FUSD pairs | Avalanche | MIM/FUSD `0xc24c...` / FORT/FUSD `0x4829...` | 600.2248 FUSD / 198.0784 FUSD | cheap FUSD source only | 798 FUSD total visible, enough for 0.1013 |
| DefiLlama/cross-chain siblings | Avalanche only | `fortress` id 928 chains=["Avalanche"] | — | — | 50 direct CREATEs by 2 EOAs; no factory/cross-chain sibling |
| Duplicate/overlap | all 435 pocs/INDEX.csv + EX-01..EX-416 | only EX-422 mentions Fortress/sFUSD/these addresses | — | — | no duplicate GO; same dead-Olympus residual-redeem family as EX-421 Empyrean/Aurora (different protocol/chain/contracts) and fixed-rate redeem family EX-423/EX-431; not double-counted |

- **Caps:** sFUSD USDC.e balance $0.10117; owner withdrawal/30-day race; cross-chain fixed cost > gross; SwapUSDC ≤$4.68 < $5.

## 7. Timing, locks and maturity

- **Gate:** 30-day `claimDelay` = **2,592,000 s** after `burnToRedeem`; cannot be shortened, claim non-transferable, no secondary market/early exit. At fresh pin timestamp 2026-12-31T00:20:30Z, earliest claim is **2027-01-30T00:20:30Z** (fork warp timestamp 1801268432 = 2027-01-30T00:20:32Z with +2 s). Owner can withdraw/change fee/delay during the lock.
- **Other gate:** none to burn (public, permissionless, cheap FUSD available); owner/competition race is the main risk. No epoch/oracle/keeper/manufacture needed.
- **Dated calendar:** T0 = 2026-12-31T00:20:30Z burn (swap/approve/mint/burnToRedeem) → lock 30 days (cannot shorten) → earliest **2027-01-30T00:20:30Z** claim 101,194 raw USDC.e → exit on Avalanche net ~$0.0307 or ETH treasury ≤$0 (uneconomic). No profitable window; NO-GO regardless of maturity because gross $0.10117 < $5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/function behaviour changed or hidden guard | L | M | Fresh sFUSD codehash `0xf8d25c...` verified; claimDelay/fee/owner/balances preflight; abort on change | Low |
| Market: AVAX price/gas rises above break-even (28.73 gwei or AVAX $8.21), cheap FUSD route dries | M | H | Fresh gas/price/route quote in preflight; profit already $0.0307 <$5; do not execute | Thin margin closes; max loss gas |
| Execution: 5 txs across 30 days, partial/revert, RPC failure | M | M | Stage guards; burn stage records claim for sender; claim stage checks timestamp/claims/balance; abort on mismatch | Sunk gas ~$0.060 + swap dust |
| MEV/front-running: copycat/owner races residual during 30 days; public Avalanche mempool | H | H | No verified private relay; use own node/direct RPC; claim immediately at maturity; burst; accept race | Residual can be stolen; worst-case loss ~$0.0704 |
| Bridge/funding: fixed bridge fees+L1 gas ~$0.20 > $0.101 gross; LI.FI 429/outage | H | H | Live Relay/LayerSwap quotes saved; fallback Avalanche Bridge/CEX; NO-GO | All-in negative ~-$0.10+ |
| Regulatory/legal: CEX KYC/AML/sanctions; token classification | L | L | Compliant venue if any; dead protocol dust; no securities issuance | Minimal |
| Counterparty/admin: owner 0x57E0 withdraws USDC.e or changes delay/fee | H | H | Preflight owner/delay/fee/balance checks at burn and claim; abort if changed; cannot prevent withdrawal | Claim fails, loss gas+$0.000006 FUSD |
| Token behavior: USDC.e standard/blacklist; sFUSD rebasing math | L | L | Fresh fork mint/burn/claim succeeded exact 101,194; codehash verified; USDC.e standard | None material |

- **Worst-case loss:** on Avalanche gas+swap ~**$0.0704** (if burn succeeds but claim fails; +claim attempt ~$0.010 included); if funded from ETH treasury add sunk ~$0.20 fixed bridge/L1 gas => ~$0.27; still <$500 and no collateral/lock beyond dust.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/script/Ex422ResidualRedeem.s.sol`, `broadcast/test/Ex422Fork.t.sol`, vendored `broadcast/lib/forge-std/` (unlisted).

- `run.sh`: default dry-run/preflight only (no key needed); `--fork-sim` runs fork at pin 104491104; `--stage burn|claim`; chain-id 43114 enforced; key-bearing RPC URLs refused. `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX422` and `PRIVATE_KEY`; burn stage requires AVAX ≥ `EX422_AVAX_IN` + 0.012 AVAX gas buffer, claim stage ≥0.002 AVAX; script checks sender USDC/claims; never prints key. `submit.sh` explicit broadcast wrapper.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-422-fortress-sfusd-residual-redeem/broadcast
  RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./run.sh --stage burn # dry-run preflight
  RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./run.sh --fork-sim   # fork test pin 104491104
  # NO-GO; guarded broadcast path:
  RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_BROADCAST_EX422 EX422_STAGE=burn ./run.sh --broadcast
  # wait >= 2592000s (earliest 2027-01-30T00:20:30Z)
  RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_BROADCAST_EX422 EX422_STAGE=claim ./run.sh --broadcast
  ```
- **Expected output / abort conditions:** preflight logs chain=43114, sFUSD USDCe=101194, claimDelay=2592000, fee=10, owner=0x57E0..., quote >=101295295295295296 FUSD. Fork sim 1/1 PASS gas 615,831, claim 101,194, sFUSD->0. Aborts if chain≠43114, codehash changed, delay/fee/owner changed, balance≠101194 (burn) or <101194 (claim), quote<min burn, existing claim during burn, claim before timestamp+delay, no recorded claim, insufficient AVAX. Explorer links in `broadcast/README.md`. Private mempool: none verified; own node/direct RPC, immediate claim; rollback: if owner/copycat drains, claim reverts and sunk cost is gas + FUSD dust; do not top up.

## 10. Verdict and reasoning

**NO-GO (`no_go`, HIGH confidence).** Decisive blockers:
1. **Hard value cap <$5:** max gross = **101,194 raw USDC.e = $0.101173** (sFUSD balance; fresh fork drains 101,194→0; min burn 0.101295295295295296 FUSD). **49× below $5** even with zero gas/bridge.
2. **On-Avalanche net only $0.03074:** 615,831 gas at 20.00000015 gwei = 0.01231662 AVAX ($0.07043) + swap $0.00000595; break-even 28.73 gwei or AVAX $8.21.
3. **All-in from ETH treasury negative:** live Relay/LayerSwap funding fixed cost ~$0.20+ > $0.10117 gross; 0.0001 ETH route yields 0.01197 AVAX < required 0.01232 AVAX; exit/repatriation of $0.101 below bridge/CEX minimum (exact exit quote UNVERIFIED due 429 but not material) → net $0.
4. **30-day lock + one-shot + admin/race risk:** claimDelay 2,592,000 s (earliest 2027-01-30T00:20:30Z), non-transferable, owner can withdraw/change terms, first-come race; after claim balance 0, no loop/time stream reaching $5.
5. **Flashloan can't help:** live Aave V3 5 bps / Balancer V2 0 bps exist but 30-day delayed claim makes same-tx repayment impossible; acquisition-only dust ($0.00000595).

**What would flip verdict:** sFUSD USDC.e backing increasing to >~$5 (with same public burn/claim path and cheap FUSD market) or a permissionless path capturing >$5 (e.g., >$5 unprivileged in another Fortress custody contract with liquid exit). Dossier corrections: true full drain 101,194 (not 101,188), live quote changed (0.12660 vs 0.10672 FUSD per 1.3e12 wei), net $0.03074 vs $0.03264 due AVAX price, and dossier omitted negative cross-chain all-in. No broadcast/sign/transfer performed; all work read-only/forked.

## 11. Evidence index

- `evidence/pin_block_raw.json`, `gas_fresh.json`, `all_rpc_raw.json` — raw pinned block 104491104 chainId/gas/RPC log.
- `evidence/code_hashes_fresh.json`, `state_reads_raw.json`, `decoded_summary.json`, `router_quotes_fresh.json`, `extra_live_checks.json`, `flashloan_providers_fresh.json` — live state, code hashes, Router quotes, pair reserves, Aave/Balancer balances/fees.
- `evidence/fork_test.log` + `FreshPinPoC.t.sol` + `negative_controls.json` — fresh fork proof and negative controls.
- `evidence/economics_calc.json` + `economics_calc.py`, `prices_fresh.json` — all-in arithmetic.
- `evidence/bridge_routes.md`, `bridge_quotes_fresh.json`, `lifi_quote_0.0001eth_to_avax.json`, `lifi_quote_0.001eth_to_avax.json`, `lifi_quote_0.01eth_to_wavax.json` — live funding quotes (and 429 rate-limit record).
- `evidence/flashloan_hypotheses.json`, `dossier_reconciliation.md`, `sibling_overlap_check.md`, `UNVERIFIED.md` — hypothesis proof, dossier diffs, siblings/overlap, unverified items (LI.FI exit quote 429; SwapUSDC fresh address; Avalanche Bridge quote; full bytecode scan; Avalanche private relay).
