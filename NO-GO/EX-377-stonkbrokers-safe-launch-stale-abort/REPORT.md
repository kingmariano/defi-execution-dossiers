# EX-377 — StonkBrokers Safe Launch — Robinhood Chain / Arbitrum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:36:16Z / Robinhood Chain block 149550708 (`0x2c5ca92a652e0aa3566e8eac83e0f084c624da9f1a277635289eca7a34882e65`)
**Dossier:** `extractables/conditional/EX-377-stonkbrokers-safe-launch-stale-abort.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The bug is real and still live** at fresh Robinhood Chain pin 149550708: unpatched `StonkSafeLaunchpadV2.abort(id)` lacks `if (l.aborted) revert AbortedLaunch()` and `if (launchIdOfToken[l.token] != id) revert TokenInUse()`, and transfers `IERC20(l.token).balanceOf(address(this))` (entire pad token balance) to the stale creator. Fresh fork PoC PASS with synthetic 100 WETH victim arm (`evidence/fork_test.log`); 256-run fuzz PASS.
- **There is no live victim / armed external-token supply to steal.** All 16 unpatched pads have unchanged launchCounts vs the dossier pin; all 5 pre-existing aborted launches have zero pad token balance and `launchIdOfToken=0`; active external launches hold nonzero token mappings, so `createLaunch(token)` reverts `TokenInUse` and no attacker-owned stale id can be created for them.
- **Permissionless stray-sweep path exists but is dust:** 28 reachable entries across unpatched pads total **$0.020625 gross** at live DEX/pool prices; the best single entry is $0.007858, below one sweep's gas (~$0.0126). Fork proved PEPONS 11e18 on 0x0c3b and NVDA 25e18 on 0xee96 are sweepable without a victim. Tokens with no observable exit are $0 (e.g., NVDA 25e18 has no DEX pair/pool).
- **Expected net now = $0; max profit now = $0.** Conditional value if a future third-party victim arms 100 WETH would be $155,572 at $1,555.72/ETH, but it requires a victim `createLaunch+arm` transaction that cannot be forced or manufactured.
- **Verdict NO-GO (`no_go`); confidence HIGH.** Minimum capital ~$0.013 gas (V2orig; 0 launch fee) or ~$0.39 fee on v1quoted; flashloan unnecessary and atomic victim capture impossible; loopable/maturity false/0.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** StonkBrokers Safe Launch, Robinhood Chain (4663) and Arbitrum One (42161). Representative pad `0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4` (24,257 B, codehash `0xd668fca053f7a82cfeb38a9afd2a57829c90236ba42e470fe1be87fc66437133`, quote STONKBROKER `0xe934e36A439C94017B64a3FecE66AF12099aBF50`, owner `0x3914e01a0b567535b3aaeffc4e8265115383ae76`, launchCount 145, launchFeeWei 0).
- **Deployed family verified fresh (`rpc_state.json`):** 8 V2 original unpatched pads (24,257 B): `0x0c3b…`, `0x4b9d…`, `0x8f67…`, `0xb045…`, `0xd4f2…`, `0xdb3c…`, `0xee96…` (codehash `0x742a8791…`), `0xfcd6…`; 8 V1 quoted unpatched pads (24,486 B, launchFeeWei `250,000,000,000,000` wei = 0.00025 ETH): `0x2e51…`, `0x77103b…` (hash `0xc882dad9…`), `0xa70a…`, `0xabea…`, `0xbab1…`, `0xccfe…`, `0xd312…`, `0xfdeb…`; 1 V1 ETH pad (24,456 B, `0xeca5…`) with launchFeeWei `1,000,000,000,000,000,000,000,000` wei (1,000,000 ETH) blocking new createLaunch. Patched siblings spot-checked live: r2 `0x5bce…` 24,307 B (6 launches), late `0x0144…` 24,394 B (0), Arbitrum `0x9540AC41…` 24,394 B (20 launches).
- **Exact bug path in deployed code (source anchors read from wave_51; fresh bytecode execution):** `createLaunch` allows `p.token != quote` external tokens; `arm` loads supply (`loadedSupply = balanceOf(pad)`) and sets `launchIdOfToken[token] = id`; unpatched `abort(id)` checks only `msg.sender == l.creator`, `!l.bonded`, `l.buyCount == 0`, then sets `l.aborted=true`, clears `launchIdOfToken[l.token]=0`, and transfers the whole `IERC20(l.token).balanceOf(address(this))` to `l.creator`. It has no `l.aborted` guard, no current-mapping check, and no `loadedSupply` cap. Patched r2/late/Arb pads add `if (l.aborted) revert AbortedLaunch(); if (launchIdOfToken[l.token] != id) revert TokenInUse(); bal = min(loadedSupply, balanceOf)`.
- **Fresh live state:** all 16 unpatched pads launchCount identical to dossier pin 148,673,216 (0x8f67=145, 0x77103b=82, 0xfcd6=428, 0x0c3b=29, 0x4b9d=50, 0xb045=15, 0xd4f2=47, 0xdb3c=6, 0xee96=23, 0xa70a=7, 0xabea=62, 0xbab1=9, 0xccfe=7, 0xd312=1, 0xfdeb=3, 0xeca5=601); fees unchanged (V2orig 0, v1quoted 2.5e14, v1eth 1e24); native ETH balances 0; all pads non-empty code; codehashes match unpatched bytecode.
- **Fresh fork proof:** `evidence/fork_test.log` — `test_exploit_stale_abort_steals_victim_supply` PASS (pad 0x8f67, attacker id 146, victim id 147, attacker receives 100e18 WETH, pad 0; gas 1,042,947) and `testFuzz_stale_abort_steals_valid_params` 256/256 PASS (default fuzz runs). Foundry's reported `block.number` 26740892 is the same stale-header tooling artifact the dossier noted (26731996); state reads match launchCount 145 and fresh pin reads.
- **Fresh stray sweeps:** `evidence/stray_sweep_fork.log`, `stray_sweep_result.txt`, `stray_sweep_pepons_result.txt` — `StraySweepCheck.t.sol` PASS: PEPONS 11e18 swept from pad 0x0c3b via createLaunch(id=30)+abort (gas 379,233); NVDA 25e18 swept from pad 0xee96 via createLaunch+abort (gas 403,815).
- **Dossier vs live difference table:**

| Claim | Dossier (pin 148673216) | Live fresh (pin 149550708) | Reconciliation |
|---|---|---|---|
| Representative pad codehash/launchCount | 24,257 B `0xd668fca0…`, launchCount 145 | identical; all 16 pad launchCounts unchanged | unchanged |
| Existing aborted launches | 5 across pads, all zero token balance | 5 confirmed: pad token balance 0, launchIdOfToken 0 for all (`negatives_and_siblings.json`) | confirmed |
| Stray value | V2orig transferable strays < $0.0002 (PEPONS/MARCO/HOODIE; other USDG/PONS/AGI no pool) | 28 reachable entries total **$0.020625 gross**; 13 stray tokens have active/existing v3 WETH pools; TSLR 7e18=$0.005456, USDG 0x0ef3 5e18=$0.007858, MARCO=$0.000109, HOODIE=$0.0000077; **still < per-sweep gas** | Dossier omitted TSLR/USDG-pool entries and said no pools for others; corrected total still dust and NO-GO |
| NVDA 25e18 on pad 0xee96 | not priced in dossier economics | transferable and fork-swept; DexScreener pairs=null, no v3/clFactory pool, Blockscout exchange rate null -> **$0** observable exit | added check; no value |
| AVNT 2,026e18 on 0xee96 | blocked by Vyper token hook | transfer-from-pad eth_call reverts; unsweepable | confirmed |
| v1eth pad CLOCKIN strays | unreachable under fee 1e24 | launchFeeWei 1e24 confirmed; unreachable | confirmed |
| Arbitrum pads | 21 patched, aggregate 22 launches, 0x9540 launchCount 19 | 21 patched (spot 0x9540 24,394 B), 0x9540 launchCount **20** | one new launch since recon; still patched |
| Fork block number artifact | CI log 26731996 vs state 148673216 | our log 26740892 vs state latest | same Foundry/RPC stale header artifact; state/fork PASS unaffected |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Robinhood Chain (4663):** Live Relay quote (2026-12-30, `evidence/bridge_quotes.json`): 0.01 ETH -> `0.009980418768097383` ETH, relayer fee `0.000019581231902617` ETH (~$0.0304), time estimate ~1 s; origin deposit contract `0x4cd00e387622C35bdDB9B4c962c136462338BC31` on Ethereum. Fallback: Across V4 L1 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (680 B) -> Robinhood SpokePool `0xD29C85F15DF544bA632C9E25829fd29d767d7978` (225 B), or canonical Arbitrum Nitro bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3` / Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` on Ethereum (2,201 B; deposit ~10 min, 7-day withdrawal via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`).
- **Robinhood Chain -> ETH:** Relay live quote: 0.0001 ETH -> `0.000080914141885764` ETH on Ethereum, relayer fee `0.000019085858114236` ETH (~$0.0296), time estimate ~4 s (~19% fixed-fee impact at dust size). Fallback: Across spoke 0xD29C... -> L1 0x5c7B... (~seconds, small fee) or ArbSys precompile `0x0000000000000000000000000000000000000064` sendTxToL1 + 7-day challenge + Outbox claim on Ethereum, or CEX.
- **Gas-token acquisition:** native ETH is the gas token on 4663; bridge ETH directly from Ethereum via Relay/Across/canonical.
- **Net repatriated value now:** **$0** (no victim; standing strays $0.0206 gross < per-sweep gas). Conditional if a victim ever armed 100 WETH: gross $155,572 at $1,555.72/ETH, less attacker gas ~$0.013, bridge fixed fees ~$0.06, and token exit slippage/fees (would depend on victim token; 100 WETH itself can be swapped/repatriated via Relay or Across).
- Debt/legal/repatriation caveat: stolen victim ERC-20 may be a restricted/fee-on-transfer token; `arm` rejects FoT, and transfer/swap of arbitrary victim tokens may fail or have taxes; this is another reason the conditional path is not executable now.

## 3. Private mempool / front-running

- **Robinhood Chain (Arbitrum Nitro):** centralized sequencer; no documented public pending-tx mempool. Use official RPC `https://rpc.mainnet.chain.robinhood.com` (or configured blockvectra endpoint); no Flashbots Protect/Merkle/Titan/bloXroute private relay verified for 4663. No private endpoint exists to hide a pre-squat.
- **Submission command (if ever used):** `CONFIRM_BROADCAST=YES ACK_NO_GO=YES ACTION=squat PAD=$PAD TOKEN=$TOKEN PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh --broadcast`; README documents guarded commands. Not recommended (NO-GO).
- **Copycat/front-running analysis:** pre-squatting external token X is public state (`launchIdOfToken[X]=id1`, then 0 after abort). A competing attacker can front-run the squat and win the token slot (`TokenInUse`), or pre-squat other likely victim tokens; because `abort` is atomic and only `l.creator` can call it, a copycat cannot steal an already-owned stale id, but it can deny the token slot. A victim's `createLaunch(X)+arm` in a future tx could be observed by the sequencer/copycats; the stale creator's second `abort(id1)` front-runs any victim abort and sweeps the entire pad balance. This race is why the conditional path is fragile; no private route exists to hide the stale id.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required standing asset is **0 principal** on V2orig pads (launchFeeWei=0) plus ~$0.013 gas; on v1quoted pads optional 0.00025 ETH ($0.389) launch fee (dust, self-fundable). No verified lender on Robinhood Chain (`evidence/lenders.json` at latest): Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` code 0; Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` code 0; Euler `0x27182842E098f60e3D576794A5bFFb0777E025d3` code 0; `0xBA12222222228d8Ba445958a75a0704d566BF2C8` has 2,109 B code but `getAuthorizer()` returns empty (not the Balancer Vault). No loan needed; fee 0.
2. **Acquisition-only flashloan:** not applicable; attacker acquires no token/position, only calls public createLaunch+abort; v1quoted fee is dust under budget.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token exists for this launchpad path or lender on 4663.
4. **Flashloan + collateralized loop:** not applicable; no lending market/loop/collateral; self-arming with borrowed tokens returns only attacker's own tokens (no gain).
5. **Cross-chain / non-atomic variant:** the profitable path is inherently **non-atomic**: T0 pre-squat + first abort, then a third-party victim must independently `createLaunch(X)+arm` (future tx), then T2 stale abort sweeps. An atomic flashloan cannot force or acquire the victim tx and cannot repay from victim supply in the same tx. Best non-atomic funding is own gas ETH bridged via Relay/Across (~$0.03 fixed) or already held on 4663.
- **Final determination: unnecessary/impossible — squat cost is dust (0 launch fee + ~$0.013 gas) and profit requires a separate victim tx; no verified lender on 4663.** `flashloan_feasible=false`, `flashloan_provider="none / impossible — no verified lender on 4663; victim arm tx is non-atomic"`, `flashloan_fee_usd=0` (`evidence/flashloan.json`).

## 5. Minimum capital and loopability

- **All-in minimum:** V2orig squat = 0 launch fee + gas for createLaunch+abort (~400k gas * 20,046,000 wei = `0.000008094875 ETH` = **$0.01259**, plus intrinsic tx gas ~$0.002; ~$0.0126-0.015); v1quoted adds 0.00025 ETH = **$0.3889** per token; native ETH balance 0 at pin; no approval/lock. If funding gas from ETH treasury, Relay fixed fee ~$0.0304 (0.01 ETH quote) -> min ~$0.045. All << $500.
- **Loopability:** **not loopable now.** Binding constraint = absence of a victim armed supply. The stale id is reusable for repeated sweeps of any future pad balance of that token (victim supply, sellbacks, strays), but the supply event is a single external victim action, not time accrual; no epoch/reward/reinvest stream. Standing strays: 28 tokens each require a separate createLaunch+abort (2 txs ~$0.013 gas; v1quoted also $0.389 fee); best single token gross $0.007858 < gas $0.013; total gross $0.020625 < gas+fees; cumulative profit curve is flat at $0 (negative if executed). Stop condition: no victim; stop before spending gas. `loops=0`, `loopable=false`, `maturity_days=0`.
- If a victim ever appears, one stale id can sweep 100% of the pad balance of that token in one abort (~$0.013 gas), then resweep later balance; profit per victim event = victim armed supply minus gas/bridge/exit. No deterministic schedule.

## 6. Maximum profit and siblings

- **Optimized size / max now:** **$0** at current state. Permissionless stray sweep optimized = $0.020625 gross across all 28 reachable entries, but every individual sweep loses money vs gas/fees (best $0.007858 < $0.013); net max now = **$0**. Conditional victim path max is unbounded by protocol (victim chooses armed supply; PoC demonstrates 100 WETH = $155,572 at $1,555.72), but it requires a victim who does not exist and cannot be forced; `max_profit_usd=0`, `expected_profit_now_usd=0`.
- **Sibling table (live at pin; full unpatched details in `rpc_state.json`, patched spot-check in `negatives_and_siblings.json`):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable now | Status / evidence |
|---|---|---|---:|---:|---|
| V2orig unpatched pads (8) | Robinhood 4663 | `0x0c3b…`, `0x4b9d…`, `0x8f67…`, `0xb045…`, `0xd4f2…`, `0xdb3c…`, `0xee96…`, `0xfcd6…` | quote balances/escrow; strays $0.0101 gross | $0 now (strays net-negative; victim 0) | bug live, 24,257 B, launchFee 0; fork PASS |
| V1quoted unpatched pads (8) | Robinhood 4663 | `0x2e51…`, `0x77103b…`, `0xa70a…`, `0xabea…`, `0xbab1…`, `0xccfe…`, `0xd312…`, `0xfdeb…` | strays $0.0105 gross | $0 now | bug live, 24,486 B, fee 0.00025 ETH |
| V1eth unpatched pad (1) | Robinhood 4663 | `0xeca5726d…d71f9` | huge CLOCKIN strays (800M+ etc) but launchFee 1e24 wei | $0 (blocked) | squat impossible at 1,000,000 ETH fee; huge strays unreachable |
| r2 patched (8) | Robinhood 4663 | e.g. `0x5bceefba…a3b3` | 6 launches | $0 | 24,307 B; l.aborted + TokenInUse + loadedSupply cap |
| late patched (45) | Robinhood 4663 | e.g. `0x014435…e8ea` | 36 launches | $0 | 24,394 B; patched |
| Arbitrum V3 patched (21) | Arbitrum 42161 | e.g. `0x9540AC41…cD22` | 20 launches on 0x9540 (fresh) | $0 | 24,394 B; patched abort |
| Stray tokens with no exit | Robinhood 4663 | NVDA `0x5dd716…`, CLOCKIN, SPROUT, AGI, etc. | NVDA 25e18 transferable, no DEX pair/pool | $0 | DexScreener pairs null; Blockscout xr null; fork sweep PASS worthless |

- **What caps total:** no live armed victim; strays total $0.021 < gas; v1eth blocked by fee; patched families fix the bug; no other chain/address family with unpatched abort found (Arbitrum all patched). Sibling pads share the same bug but same victim constraint.
- **Duplicate/overlap:** `pocs/INDEX.csv` (416 rows) contains only EX-377 for StonkBrokers Safe Launch; no address hits for unpatched pads; no prior EX-01..EX-223 report references these pads; no overlap with EX-400/401/51 or EX-371/150; related wave negatives (stonkbrokers-books/smart-lp/etc.) are different products, not duplicates (`evidence/duplicates_check.json`).

## 7. Timing, locks and maturity

- **Exact gate:** a future third-party victim must perform `createLaunch(X)` for an external token `X != quote` and then `arm(id, supplyWei)` on one of the 16 unpatched pads after the attacker pre-squats and aborts `X`. This is a victim action, not an oracle/epoch/keeper; it cannot be manufactured or forced. At pin there is **0 existing victim** (5 aborted launches zero balance; active external launches have nonzero mapping blocking squat; 16 pad launchCounts unchanged over 2 days).
- **Next occurrence:** unknown/unscheduled; no way to be first reliably because pre-squat is public state and faces copycat race; no deterministic maturity date.
- **Locks >24h:** none on attacker (only gas); victim's armed supply is locked in pad until abort/bond. No time-accruing stream; maturity 0 days; `maturity_date=""`.
- **Dated calendar:** no valid deterministic calendar now. Hypothetical only: T0 attacker `createLaunch(X)`+`abort(id1)` (same block, ~$0.013 gas) -> T_victim unknown `createLaunch(X)+arm(id2,supply)` -> T_victim+Δ attacker stale `abort(id1)` sweeps whole pad X balance -> same/next blocks swap X on DEX or bridge -> repatriate ETH via Relay/Across (~4 s). Without a victim, never progresses.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Victim/counterparty: requires future victim external-token arm; 0 live victims, launchCounts unchanged | H (no victim) | H (profit $0) | Do NOT execute; NO-GO; only re-evaluate if an on-chain victim arms valuable X | Decisive blocker |
| Smart contract: unpatched abort bug is live; only creator can call | H (bug exists) | H (to future victim) | Classified NO-GO; patched families fix; owner could set prohibitive launchFee (privileged) | Harm only if victim appears |
| Market: permissionless strays total $0.0206 gross, best token $0.00786 < gas $0.0126; no exit for NVDA/CLOCKIN etc. | H | M (dust loss) | Fork-test and value strays before tx; do not sweep; value no-exit tokens $0 | Net-negative if attempted |
| Execution: gas ~$0.013/two txs, nonce/RPC failure, v1eth fee 1e24 blocks | L | L | Preflight codehash/chain/token mapping; use official RPC; 403,815 gas measured | Low; gas only |
| MEV/front-running: copycat pre-squats token first or sequencer reorders; public stale id | H (if victim appears) | H (miss whole victim supply) | No private relay on 4663; pre-squat public; race cannot be hidden; only atomic abort after victim arm | Conditional path fragile/unsafe |
| Bridge: Relay/Across/canonical 4663 route fixed fees ~$0.03 each way or 7-day canonical | M (fixed fees > standing dust) | L now; M conditional | Pre-funded 4663 gas avoids bridge; Relay/Across live quotes; canonical fallback | Standing value $0; conditional needs bridge/slippage check |
| Regulatory/legal: theft of victim's armed ERC-20 / sanctions/tokenized-stock restrictions | H (if executed) | H | Do not execute; NO-GO; disclose vulnerability; victims should not launch external tokens on unpatched pads | High if victim path used |
| Counterparty/admin: owner 0x3914... can raise launchFee/upgrade? pads immutable/direct, no proxy; pendingOwner 0 | L (no attacker admin role) | M (could block future squat) | Preflight launchFee/codehash; owner action not accessible | Cannot patch/exploit via admin |
| Token behavior: FoT rejected at arm; AVNT and USDG 0x98b2 transfer-from-pad revert; arbitrary victim token may have hooks/blacklists | M | M (sweep/swap reverts or taxed) | Simulate transferFrom/abort and swap before broadcast; fork tests | Conditional path may fail/reduce proceeds |

- **Worst-case loss:** standing attempt loses gas only ~**$0.013** per create+abort (~$0.39 + gas on v1quoted if paying launch fee); no approvals/locks; if a stale id is squatted and never used, loss remains gas ~$0.013. Conditional if victim appears, worst-case is missed/denied by copycat or token transfer/exit failure; no attacker principal at risk. Legal exposure if stealing a victim's token is high — do not execute.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/StonkStaleAbort.s.sol`, `broadcast/unsigned_txs.json`, `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted). Evidence: `rpc_state.json`, `pools.json`, `dexscreener.json`, `fork_test.log`, `stray_sweep_fork.log`, `stray_sweep_result.txt`, `stray_sweep_pepons_result.txt`, `StonkSafeLaunchPoC.t.sol`, `StraySweepCheck.t.sol`, `calculations.json`, `calculations.md`, `flashloan.json`, `lenders.json`, `negatives_and_siblings.json`, `duplicates_check.json`, `price.json`, `bridge_quotes.json`, `bridge_code.json`, `bridge_notes.md`, `broadcast_dryrun_preflight.log`, `broadcast_dryrun_sweep.log`, `source_notes.md`, `unverified.md`.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-377-stonkbrokers-safe-launch-stale-abort/broadcast
  export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
  ./run.sh                              # dry-run preflight only (dummy key 1, no tx)
  ACTION=sweep_stray PAD=0x0c3b4eded41696eff0ed70841f132b519d81c947 \
    TOKEN=0xd2a577e92438fd0c1f2485f4fb91b9f866eb1e6c ./run.sh   # dry-run simulation, no tx
  # NOT RECOMMENDED: CONFIRM_BROADCAST=YES ACK_NO_GO=YES ACTION=squat PAD=${PAD} TOKEN=${TOKEN} PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh --broadcast
  ```
- **Env var names only:** `RPC_URL`, `ACTION`, `PAD`, `TOKEN`, `ID`, `PRIVATE_KEY` (broadcast only), `CONFIRM_BROADCAST=YES`, `ACK_NO_GO=YES`. No keys/secrets/key-bearing URLs in files.
- **Preflight checks / expected output:** chain 4663; pad in 16-pad unpatched set with exact codehash; token != quote; `launchIdOfToken(token)==0`; abort checks creator==sender, !bonded, buyCount==0; dry-run logs pad state and NO-GO note (`evidence/broadcast_dryrun_preflight.log`), sweep simulation logs "swept id 30 / swept token amount 11000000000000000000" (`evidence/broadcast_dryrun_sweep.log`). Abort conditions: any mismatch/missing env; shell checks chain id, pad byte length in {24257,24486,24456}, token mapping.
- **Simulation/fork evidence:** `evidence/fork_test.log` (stale-abort victim PoC PASS + fuzz), `evidence/stray_sweep_fork.log` + result files (live PEPONS 11e18 and NVDA 25e18 sweeps PASS).
- **Private-mempool submission:** none verified on 4663; direct official RPC; atomic single tx per action; no way to hide pre-squat.
- **Rollback/exit plan:** failed tx reverts and costs gas only; stale id remains reusable. Successful stray sweep transfers ERC-20 to creator; approve/swap via Uniswap V3 pools (factory `0x1f7d7550b1b028f7571e69a784071f0205fd2efa`, up CL factory `0x1ac9db4a2608ba45d6127b1737949b51bb54b7f3`) or bridge/CEX, then repatriate ETH via Relay/Across. If victim supply swept, same exit path; no pad funds locked for attacker, no approvals required.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. **No live victim / armed supply:** all 16 unpatched pads have unchanged launchCounts vs dossier; 5 pre-existing aborted launches have zero pad token balance and launchIdOfToken=0; active external-token launches have nonzero token mappings (createLaunch reverts TokenInUse), so no attacker-owned stale id can be created for them; no armed supply shares a token with an attacker id. The bug is victim-dependent and the trigger (`createLaunch+arm`) cannot be manufactured or forced.
  2. **Permissionless strays are dust and net-negative:** 28 reachable entries total **$0.020625 gross** at live prices; best single entry $0.007858 (USDG 0x0ef3 5e18 on v1quoted pad 0x77103b; also pays $0.389 launch fee) or TSLR $0.005456; per-sweep gas $0.0126. NVDA 25e18 is transferable/fork-swept but no DEX pair/pool -> $0 realizable. v1eth pad CLOCKIN strays blocked by 1e24 wei fee. Expected net now **$0**.
  3. **Non-atomic/flashloan impossible for victim capture:** profit requires a future victim transaction; standing cost is 0 principal + ~$0.013 gas so flashloan unnecessary; no verified lender on 4663; atomic capture/repayment impossible.
  4. **Copycat/race risk high even if victim appears:** pre-squat is public; no private mempool/relay on 4663; competing squatter can win TokenInUse.
- **What would change the verdict:** a real third-party victim performing `createLaunch(X)+arm` of a valuable external token on an unpatched pad after an attacker pre-squat (or owner lowering V1eth fee/creating a valuable new stray — owner action, not attacker; or a valuable stray with liquidity >$5 arriving). Even then it is theft of a victim's supply with legal/reputational risk and copycat race; re-evaluate only with observed victim arm and exit liquidity.
- **Residual caveats for parent:** dossier understated permissionless stray value (<$0.0002 vs live $0.0206) and omitted pool tokens/NVDA; none changes NO-GO. Dossier's 0x9540 Arb launchCount now 20 vs 19; patched. Foundry stale block.number artifact persists; fork tests pass on live state. Package is audit-reproducibility only; do not broadcast expecting profit.
- **Numbers:** `expected_profit_now_usd=0`, `max_profit_usd=0`, `min_capital_usd=0.0126`, `flashloan_feasible=false`, `loopable=false`, `loops=0`, `maturity_days=0`, `pinned_block=149550708`.

## 11. Evidence index

- `evidence/rpc_state.json` — fresh pin 149550708 header/hash/timestamp/gasPrice; all 16 unpatched pads code size/hash, launchCount, quote, owner/treasury, launchFeeWei, escrow, balances; fresh `getLaunch` for all aborted/external launches; all 35 stray token metadata/codehash and per-pad balance/mapping/transfer simulation.
- `evidence/pools.json`, `evidence/dexscreener.json` — live v3/clFactory pool discovery, slot0/liquidity/balances and DexScreener responses for all 35 stray tokens.
- `evidence/fork_test.log`, `StonkSafeLaunchPoC.t.sol` — fresh live-state fork stale-abort victim PoC PASS + fuzz 256/256.
- `evidence/stray_sweep_fork.log`, `stray_sweep_result.txt`, `stray_sweep_pepons_result.txt`, `StraySweepCheck.t.sol` — fork proof of permissionless PEPONS 11e18 and NVDA 25e18 sweeps via createLaunch+abort (gas 379,233 / 403,815).
- `evidence/calculations.json`, `evidence/calculations.md` — stray valuation total $0.020625, per-sweep gas $0.012593, fee math, conditional $155,572, min capital/loopability.
- `evidence/flashloan.json`, `evidence/lenders.json` — all 5 flashloan hypotheses + live Robinhood lender code checks (Aave/Morpho/Euler 0 code; 0xBA12 not Balancer Vault).
- `evidence/negatives_and_siblings.json` — 5 aborted launch zero balances/mappings; patched r2/late/Arbitrum code sizes + launchCounts.
- `evidence/duplicates_check.json`, `evidence/price.json`, `evidence/bridge_quotes.json`, `evidence/bridge_code.json`, `evidence/bridge_notes.md` — duplicate/overlap checks, live ETH price, Relay quotes, Across/canonical fallback addresses.
- `evidence/broadcast_dryrun_preflight.log`, `evidence/broadcast_dryrun_sweep.log` — guarded Foundry dry-run logs (no tx sent).
- `evidence/source_notes.md`, `evidence/unverified.md` — source anchors, fresh pin state, UNVERIFIED notes (future victim unknowable; stale Foundry block-number artifact; historical-stack state-window limitation; no verified lender/private relay).
- **UNVERIFIED:** future victim behavior (0 to date; decisive blocker); Sourcify source not re-fetched in this pass (wave_51 Sourcify full-match source + fresh matching codehash/bytecode + fork PASS); stray 28-entry swap simulation not run because spot ceiling < gas and < $5; NVDA/no-exit tokens valued $0. None changes NO-GO.
