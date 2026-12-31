# EX-142 — NLYRA — Robinhood Chain (4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:37:14Z / block 145,905,275
**Dossier:** `extractables/executable_now/EX-142-nlyra-legacy-vault-fee-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

LYRA Liquidity Vault v1 (`0x277Db43abE111744b1Fb7C2683c9244268ed24a6`) still has the understated-`nav()` hidden Uniswap V3 fee-capture bug: depositing 0.002 ETH mints shares priced before `withdraw()` sweeps accrued uncollected LP fees, so the fresh depositor captures part of the pre-existing LPs' fees. Re-derived at fresh block 145,905,275, the 0.002 ETH round trip returns **+57,477,073,124,782 wei gross**, **+38,598,295,332,782 wei net after L2 gas** (~$0.0595 at $1,540.48/ETH). It is atomic and can be flashloaned from the Uniswap V3 WETH/USDG 0.01% pool (0.002 WETH flash, fee 0.0000002 WETH; fork-tested), but the all-in net after funding/repatriation gas is only **~$0.0205** — far below the $5 GO threshold — and a second loop **loses** 10,114,852,610,060 wei plus gas. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / addresses:** Robinhood Chain chainId 4663. V1 `0x277Db43abE111744b1Fb7C2683c9244268ed24a6`; V2 `0xAa633E2Ed66A90d39a58cF183df01B7EC3d6756A`; NLYRA `0xB9d3824149aD8ac984153CeEc91D5a2405d1FB95`; WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`; NLYRA/WETH 1% pool `0x483C24d1e36Df01b650F1E9BEEB2a1c31C005C39`; WETH/USDG 0.01% pool `0x52e65B17fB6E5BA00Ed806f37Afcd2DaA50271Ca`.
- **Deployed code:** V1 code size **13,142 bytes**, runtime codehash **`0xa65c276a56954b9c172f5039a1be611ed7fb1d8589dc5ee3ea168b50a2fd0095`** at both the dossier pin 145,108,000 and fresh pin 145,905,275. V2 size 13,174 bytes, hash `0xc1ec3a7199adbb639f4e6337430de310d2ca3e3fdaff1f8564372f19a11876f0`, unchanged. Code has no proxy/upgrade indirection; the bug path executes against deployed bytecode in the fork tests (`evidence/fork_nlyra_fresh.log`).
- **Bug path verified live:** `deposit()` mints shares from `nav()` before hidden fees are collected; `withdraw(shares,0)` sweeps both positions via Uniswap V3 NPM `collect`, unwinds ~85% liquidity and pays the depositor's share of idle ETH plus newly collected fees. At fresh block 145,905,275, `nav()=345910590541055`, `totalShares()=300000000000000`, `positionCount()=2`, `seasonCap()=5000000000000000000`, native ETH `25622569173397`, NLYRA `33220153848557767220959`, WETH `0`. A 0.002 ETH deposit minted 1,734,552,269,884,283 shares and withdraw returned the principal plus 57,477,073,124,782 wei gross before gas (`evidence/raw_state_reads.json`, `evidence/fork_nlyra_fresh.log`).
- **Path still reachable / no pause:** deposit and withdraw both succeeded on the fresh fork; no pause/allowlist/role gate on the path; `deposit()` minimum 0.0001 ETH and cap 5 ETH are satisfied by 0.002 ETH. V2 same-root-cause path is present but not net-positive: fresh scan best gross 36,401,342,087,270 wei (0.004 ETH) vs 3,271,395 gas × 20,032,000 wei = 65,532,584,640,000 wei gas, net **−29,131,242,552,730 wei (~−$0.0449)**.

### Difference table (dossier vs live)

| Claim | Dossier said (block 145,108,000) | Live observation | Difference / explanation |
|---|---|---|---|
| V1 code hash | `0xc59370cb...` | `0xa65c276a...` at **both** 145,108,000 and 145,905,275 | Dossier code-hash string is wrong (likely source/metadata hash); runtime size 13,142 and behavior match; code unchanged across pins. |
| V1 `nav()` | 347,668,762,875,348 @145,108,000 | **347,668,762,875,348** at 145,108,000 (matches dossier); **345,910,590,541,055** at 145,905,275 | −1,758,172,334,293 wei (−0.506%) since pin due to position valuation change; idle ETH and NLYRA balances unchanged. |
| `totalShares` / `positionCount` / NLYRA balance / idle ETH | 300,000,000,000,000 / 2 / 33,220.153848557767 NLYRA / 25,622,569,173,397 wei | identical at both pins | No supply/position/balance change. |
| 0.002 ETH gross delta | 57,505,803,256,478 wei | 57,477,073,124,782 wei @145,905,275 | −28,730,131,696 wei (−0.05%) consistent with nav change. |
| Gas / basefee | 942,498 gas @20,038,000 wei = 18,885,774,924,000 wei | 942,431 gas @20,032,000 wei = 18,878,777,792,000 wei | Gas total includes 2×21,000 intrinsic; fresh measured 179,720 deposit + 720,711 withdraw + 42,000 = 942,431. |
| Net after gas | 38,620,028,332,478 wei; $0.0585 @ ETH $1,515.50 | **38,598,295,332,782 wei; $0.05946 @ ETH $1,540.48** | Dossier USD stale; wei difference −21,732,999,696 wei. |
| V2 net-positive? | Dossier said not net-positive at pin | Confirmed not net-positive: best gross 36,401,342,087,270 wei, gas cost 65,532,584,640,000 wei, net **−29,131,242,552,730 wei** | Unchanged conclusion; V2 gas ~3.27M dominates. |
| Flashloan | Dossier did not analyze | **Feasible**: WETH/USDG 0.01% Uniswap V3 pool has 4,778.41 WETH; 0.002 WETH flash works on fork; net after 1 bp fee + gas 37,143,290,532,782 wei ($0.05731) | New finding; still below $5 threshold. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Delayed Inbox on Ethereum `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector `0x439370b1`. Live `eth_estimateGas` = **92,957 gas**; at L1 block 26,702,756 basefee 104,505,206 wei (0.1045 gwei) the L1 cost is ~0.000009715 ETH (~$0.0150). Credit to the same EOA on chain 4663 in ~10 minutes (Arbitrum retryable ticket; if L2 leg fails it is manually redeemable within 7 days). Fallback: third-party intent bridge (Across/Relay) or CEX withdrawal to chain 4663; the RPC/config is not stored here.
- **Robinhood Chain → ETH (treasury):** Arbitrum canonical withdrawal via ArbSys precompile `0x0000000000000000000000000000000000000064` to Ethereum Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`; **7-day challenge period**, then claim on Ethereum paying L1 gas (estimated 130,000 gas ≈ 0.0000136 ETH ≈ $0.0209 at current L1 basefee; plus ~100,000 L2 gas ≈ 0.0000020 ETH ≈ $0.0031). Fallback: keep the tiny ETH on Robinhood Chain as future gas, or use a third-party bridge only if its fee is below the $0.059 on-chain profit; none was verified cheaper at quote time.
- **Gas-token acquisition:** ETH is the native gas token on Robinhood Chain; the same canonical deposit funds both the 0.002 ETH exploit principal and ~0.000019 ETH L2 gas (bridge ~0.00204 ETH total, ~$3.14).
- **Net repatriated value:** gross 57,477,073,124,782 wei ($0.08854) − L2 gas 18,878,777,792,000 wei ($0.02908) = $0.05946 on chain; minus canonical bridge deposit+claim+withdrawal gas ~58,709,330,571,? wei (~$0.03898) = **~$0.02048 all-in net**. The 7-day challenge means the profit is not immediately back on Ethereum; this is a material operational blocker in addition to the $5 floor.

## 3. Private mempool / front-running

- **Robinhood Chain** is an Arbitrum Nitro Orbit L2 with a single sequencer (`miner 0xA4b000000000000000000073657175656e636572`; docs expose `https://sequencer.mainnet.chain.robinhood.com` and public RPC `https://rpc.mainnet.chain.robinhood.com`). There is **no public mempool/Flashbots/MEV-Blocker private relay** for chain 4663 that we could verify; submission is direct to the sequencer.
- **Copycat/front-run:** the exploit is deterministic and any observer can copy the 0.002 ETH deposit/withdraw in the same state. Profit is only ~$0.088 gross; a copycat pays the same bridge L1 gas (~$0.015) and L2 gas (~$0.029), so stealing is not economically attractive, but if a copycat deposits first the pool of hidden fees is shared and per-attacker profit falls. Mitigation: direct sequencer submission, no pre-announcement, atomic flashloan single-tx path (WETH/USDG pool) so there is no inter-transaction exposure.
- No private bundle/builder route exists for this chain; residual ordering risk is low but real.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (native ETH):** required 0.002 ETH. Provider verified live at fresh pin: **Uniswap V3 WETH/USDG 0.01% pool `0x52e65B17fB6E5BA00Ed806f37Afcd2DaA50271Ca`** (token0 = WETH, fee = 100 = 1 bp, WETH balance 4,778.413595000249754602 WETH, liquidity 526,342,178,371,521,474). Interface `flash(address recipient, uint256 amount0, uint256 amount1, bytes data)`; borrow `amount0=0.002e18 WETH`, unwrap WETH to ETH, run deposit→withdraw, wrap and repay `0.0020002 WETH` (fee = 0.002e18 × 1 bp = **200,000,000,000 wei = 0.0000002 ETH ≈ $0.000309**). **Fork-tested at 145,905,275** (`evidence/fork_nlyra_flash.log`): `feeWei=200000000000`, `profitBeforeGasWei=57,277,073,124,782`, `gasUsed=984,081` (+21k intrinsic → `gasCostWei=20,133,782,592,000`), `netAfterGasWei=37,143,290,532,782` (~$0.05731 before bridge). A second candidate, the vault's own NLYRA/WETH 1% pool `0x483C...`, has 5.892 WETH but its flash callback reverts with `LOK` when the vault withdraw touches the same pool (negative control in `evidence/fork_nlyra_loop_negative.log`). Uniswap V3 WETH/USDG pool is a valid atomic lender. Aave V3 canonical pool address has no code on chain 4663 (`code size 0`), so Aave is unavailable there.
2. **Acquisition-only flashloan:** identical to atomic path (borrow 0.002 WETH, unwrap, deposit/withdraw same tx, repay 0.0020002 WETH). No extra acquisition cost because ETH is the required asset; works only if WETH/USDG pool liquidity remains ≥0.002 WETH.
3. **LP/receipt/PT token flashloan:** not applicable/available. V1 shares are internal ERC20 shares with no verified DEX or lending market; there is no receipt/PT market for this retired vault. Borrowing shares would not create the understated-NAV mint.
4. **Flashloan + collateralized loop:** unnecessary and unavailable: principal is $3.07 (well under $500); no Aave/Morpho/Balancer USDC/ETH loan market was verified on Robinhood Chain (canonical Aave pool code size 0), and a second exploit loop is loss-making (see §5).
5. **Cross-chain / non-atomic substitute:** own capital via canonical Delayed Inbox (10 min) is the practical funding route; the exploit itself is atomic within Robinhood Chain (two calls in one tx possible), so no non-atomic workaround is needed.
6. **Final determination: FEASIBLE** — Uniswap V3 WETH/USDG 0.01% pool, WETH 0.002, fee 0.0000002 WETH (~$0.00031), repayment 0.0020002 WETH, fork-proven; net after L2 gas $0.05731 (before bridge), all-in after canonical bridge ~$0.0182. Because the profit is far below $5 and capital is dust, the flashloan is economically irrelevant to a GO decision, but is rigourously proven feasible.

## 5. Minimum capital and loopability

- **All-in minimum capital (own-capital path):** deposit `0.002 ETH` + L2 gas `0.0000188788 ETH` + L1 deposit gas `0.0000097146 ETH` = **0.0020285934 ETH = $3.125** at $1,540.48/ETH; fits the $500 budget easily. (Flash path requires only L2 gas + bridge gas, ~$0.05 upfront, with the same ~$0.018 net.)
- **Loopability: NO.** First exploit sweeps pending LP fees and unwinds ~85.19% liquidity. Fork test second loop: another 0.002 ETH deposit/withdraw has signed delta **−10,114,852,610,060 wei** (~−$0.0156) and gas total 929,993 × basefee = 18,629,619,776,000 wei (~$0.0287); total second-loop net **−28,744,472,386,060 wei (~−$0.0443)**. Stop condition: one shot only; re-entry requires new LP fees to accrue (not present at pin). Break-even base fee for the first shot: `57,477,073,124,782 / 942,431 = 60,988,097 wei = 0.06099 gwei`; current basefee 0.020032 gwei gives ~3.05× margin, but that margin only protects a $0.059 outcome.

## 6. Maximum profit and siblings

- **Optimized size:** amount scan at pin (`evidence/fork_nlyra_fresh.log`): 0.0001 ETH gross 17,249,786,080,902 wei (net ≤0); 0.0005 ETH gross 44,282,623,883,691; 0.001 ETH gross 53,806,055,117,641; **0.002 ETH gross 57,477,073,124,782 (maximum)**; 0.003 ETH gross 55,965,030,596,565; 0.005 ETH gross 49,026,222,233,335; 0.01 ETH gross 26,501,225,517,567; 0.05 ETH delta 0, loss 171,396,337,625,482 wei. Maximum extractable net is therefore **~$0.0205 all-in** (one-shot), requiring only $3.13; no size produces >$5 net because total hidden fees are ~$0.088 and exit/gas take most of the rest.

| Sibling target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| V1 primary | Robinhood Chain | `0x277Db43abE111744b1Fb7C2683c9244268ed24a6` | 2 Uniswap V3 positions, 33,220 NLYRA + 0.0000256 ETH idle; nav 0.000346 ETH | $0.0205 net all-in | LIVE, one-shot | `evidence/fork_nlyra_fresh.log` |
| V2 same root cause | Robinhood Chain | `0xAa633E2Ed66A90d39a58cF183df01B7EC3d6756A` | 11 positions; nav 0.0016899 ETH | Negative: best gross 36.4e12 wei vs 65.5e12 wei gas (−$0.0449) | LIVE, NOT VIABLE | `evidence/fork_nlyra_fresh.log` |
| Other NLYRA suite contracts | Robinhood Chain | 77 addresses from wave-22 state/discovery (staking, desks, bridge adapter, tokens, shields) | no second LYRA Liquidity Vault beyond V1/V2 | $0 | Scanned; no other vault family | `research/.../work/nlyra/evidence/state.json` + `raw_state_reads.json` |
| NLYRA OFT on Arbitrum / BSC | Arbitrum / BSC | `0x834e80509b23dc82d79f982510a32348986b06b5` / `0x10bd775269a3d53b056f43d9f5b3eeac17166bec` | token bridges, zero vault positions | $0 | Not applicable | `state.json` |

- **Duplicate/overlap check:** searched all `extractables/`, `pocs/INDEX.csv`, `execution-campaign/reports/` for `NLYRA`, `277Db43...`, `LYRA Liquidity Vault`, `Aa633E...`; only EX-142 matches. No overlap with EX-01…EX-83 or other Wave 2 reports.
- **Cap on total:** hidden fee stock in the two V1 positions (~57.5e12 wei gross at optimum) and the exit/performance fees; V2 gas-dominated.

## 7. Timing, locks and maturity

- **Gate:** none — no oracle/epoch/victim/keeper needed; deposit→withdraw can execute atomically in the same block/transaction. Best window is immediately while the accrued hidden fees are still uncollected; if another user calls `withdraw` first, fees are socialized/swept and the opportunity decays.
- **Locks >24h:** none on the trade itself. The only >24h element is canonical repatriation to Ethereum (7-day challenge), which is why the net is discounted.
- **Dated calendar:** T0 (any time before another withdraw) bridge ~0.00204 ETH via Delayed Inbox (~10 min) → T0+10m deposit 0.002 ETH and withdraw same/next block (single tx possible) → T0+~10m profit sits as ETH on Robinhood Chain; if repatriating, initiate ArbSys withdraw → T0+7d claim on Ethereum Outbox. No maturity required for the on-chain trade.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault state/position changed, hidden guard, collect/withdraw revert | L | M | Fresh fork dry-run; require positive delta; inspect `nav`, `totalShares`, `positionCount`; no proxy upgrade; two-tx script checks shares minted | Low; principal in vault while withdrawn; no admin action required |
| Market: NLYRA/ETH price move changes fee value or share math | M | L | Execute atomically; dry-run at current nav; small $3 capital; exit same tx | Price move can reduce gross by cents; net already below $5 |
| Execution: L2 basefee spike above 0.061 gwei wipes margin; RPC/nonce failure | M | H | Abort threshold ~0.04 gwei basefee; dry-run preflight; use reliable RPC; two-tx retry if withdraw fails | Worst-case gas loss ~$0.03-0.06; no profit if basefee >0.061 gwei |
| MEV/front-running: copycat deposit/withdraw or sequencer ordering | L | M | Direct sequencer submission; atomic flashloan path; no pre-announcement; profit too small to attract copycats | If copycat shares fees, profit drops pro-rata; capital recoverable |
| Bridge: canonical deposit delay, 7-day withdrawal challenge, L1 gas increase, third-party bridge risk | M | M | Use canonical Arbitrum/Outbox; keep tiny balance on L2 if exit cost > profit; avoid unverified bridges | 7-day lock if repatriating; L1 gas can exceed $0.059 profit |
| Regulatory/legal: NLYRA token/vault jurisdiction, sanctions/KYC | L | M | Read-only permissionless contract; no KYC in path; consult jurisdiction; do not scale | Legal risk not assessed by code |
| Counterparty/admin: vault retired, owner functions, LP positions under external NPM | L | M | No role/owner call in deposit/withdraw path; code immutable; fork proof at multiple blocks; verify code hash | If Uniswap/NLYRA contracts change externally, unwind may change; no network pause observed |
| Token behavior: NLYRA fee-on-transfer/blacklist, non-standard return | L | L | Fork test actual NLYRA balance unchanged before/after except LP movement; standard ERC20 observed | Unverified source but deployed bytecode executed successfully |

**Worst-case loss:** if deposit succeeds and withdraw unexpectedly reverts or the position value collapses, principal 0.002 ETH (~$3.08) is at risk inside V1 plus ~$0.029 L2 gas + ~$0.015 L1 deposit gas = ~$3.13; if repatriating, add ~$0.021 L1 claim gas. This is bounded and does not change NO-GO; the realistic worst case is a small gas/bridge loss (<$0.05) if aborted before deposit.

## 9. Execution package

- Files: `broadcast/README.md` (commands, env names, addresses, abort conditions, bridge/private-mempool/rollback), `broadcast/run.sh` (default `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES`), `broadcast/submit.sh` (guarded broadcast wrapper), `broadcast/foundry.toml`, `broadcast/script/Exploit142.s.sol` (uses `vm.startBroadcast(pk)` only in live mode; reads `PRIVATE_KEY` and `RPC_URL` from env; no key in files), `broadcast/unsigned_txs.json` (unsigned deposit + withdraw templates and pin calldata).
- Exact commands: `cd .../broadcast; export RPC_URL="<env>"; ./run.sh --dry-run` (no key needed); then `export CONFIRM_BROADCAST=YES PRIVATE_KEY="<env>" ./submit.sh`. Optional `FORK_BLOCK=145905275` requires archive RPC; dry-run at latest fork succeeded (`evidence/broadcast_dryrun.log`).
- Preflight: `V1.nav()>0`, `totalShares()>0`, `address.code.length>0`, sender ETH balance ≥0.002 ETH + gas, `mintedShares>0`, dry-run delta>0; abort if basefee >0.04 gwei or nav/state changed. Expected output: shares 1,734,552,269,884,283 and delta +57,477,073,124,782 wei before gas at pin.
- Private-mempool submission: no Flashbots route on chain 4663; submit direct to `https://sequencer.mainnet.chain.robinhood.com` / RPC per docs; atomic flashloan path available in evidence if you prefer no inter-tx exposure.
- Rollback/exit: if deposit lands but withdraw reverts, retry `withdraw(V1.shares(sender),0)` from same EOA; shares remain redeemable and no time lock; if first tx fails, nothing locked.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified numbers: gross one-shot 57,477,073,124,782 wei ($0.08854); L2 gas 18,878,777,792,000 wei ($0.02908); on-chain net 38,598,295,332,782 wei ($0.05946); canonical bridge funding+repatriation gas ~$0.03898 → **all-in net ~$0.0205**, below the mandatory $5.00 GO floor. Even ignoring repatriation and bridge, $0.0595 is <$5; the trade is one-shot (second loop loses $0.044 and there is no ongoing fee stock large enough), and the only >24h element is the 7-day canonical withdrawal. Flashloan is feasible (WETH/USDG 0.01% pool, $0.00031 fee), but does not change the economics: flash path all-in ~$0.0182. What would change the verdict: hidden fees in V1 growing by ~85× (gross > ~$5.06) or a new sibling vault with >$5 net after costs; neither exists at pin. Residual caveats: V1 source not independently re-fetched (behavior proven against deployed bytecode); exact Outbox claim gas is an estimate (130k) — even zero bridge gas would leave only $0.059 <$5.

## 11. Evidence index

- `evidence/raw_state_reads.json` — fresh pin 145,905,275 and dossier pin 145,108,000 block hashes/timestamps/basefees; V1/V2 code hash/size; V1 `nav`, `totalShares`, `positionCount`, `seasonCap`, ETH/NLYRA/WETH balances; V2 state; flash pool token0/token1/fee/liquidity/WETH balance, NLYRA/WETH pool fee/liquidity/WETH balance; Chainlink ETH/USD Base round; L1 bridge/sequencer context.
- `evidence/fork_nlyra_fresh.log` — fork execution at 145,905,275: state, V1 amount scan (0.0001–0.5 ETH), 0.002 ETH PoC with gas/net, V2 negative scan.
- `evidence/fork_nlyra_flash.log` — fork-proven Uniswap V3 WETH/USDG 0.01% flashloan (fee, gas, net).
- `evidence/fork_nlyra_loop_negative.log` — second-loop negative control (deposit/withdraw delta −10,114,852,610,060 wei + gas) and same-pool flash revert `LOK`.
- `evidence/economics.json` — exact arithmetic for gross, gas, flash, bridge estimates, net, loop, V2 negative, min capital.
- `evidence/broadcast_dryrun.log` — `forge script` dry-run success using package (no key, no broadcast).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/Exploit142.s.sol`, `broadcast/unsigned_txs.json`, `REPORT.md`, `verdict.json`.

**UNVERIFIED / caveats:** (1) exact Outbox claim gas (estimated 130,000; provider docs show withdrawal flow; no live withdrawal executed); (2) third-party fast-bridge route to Robinhood Chain for ETH not live-quoted (canonical route used; fallback CEX not executed); (3) V1 source file referenced by dossier (`deployed/staking/.../LyraVault.sol`) is not present in this workspace snapshot, so verification is against deployed bytecode + fork execution rather than source lines; (4) USD conversion uses Chainlink ETH/USD on Base at round updatedAt 1798144772 ($1,540.48), not a Robinhood-native oracle; a different ETH price changes USD display only, not wei math.
