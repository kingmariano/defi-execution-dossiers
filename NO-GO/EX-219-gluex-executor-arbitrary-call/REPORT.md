# EX-219 — GlueX — Base (permissionless GluexExecutor v0.5 residual-token drain)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:20:00Z (Base pin 74767176)
**Dossier:** `extractables/executable_now/EX-219-gluex-executor-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`GluexExecutor.executeRoute(Interaction[],IERC20)` at Base `0x6A5eFa07ba90C4E218185ad54E099C070B11e386` is a public, unauthenticated arbitrary-call loop; verified source matches deployed bytecode exactly, and a fresh Base fork call at block **74767176** drains all 12 live residual token balances in one transaction (504,065 gas estimate; `cast call --trace` shows 12 exact `Transfer` events; Foundry fork test passes). But the live 12-token gross is only **$0.204416**, `YOBTC` has no Dexscreener pair (realizable $0), so realizable gross is **$0.192160**; after **$0.004676** gas (L2+L1) and 0.30% exit fees the in-chain net is **$0.186908** — far below **$5**. **Expected net now: $0.1869; max: $0.1869; min capital: $0.004676 gas-only.** NO-GO: dust value < $5, one-shot residual, no loop, ETH repatriation eats further value.

## 1. Dossier re-derivation against live state

- **Live deployment:** Base chain id 8453, block **74767176**, hash `0x3b284c87d05d51773ba669a02c22afb19aae038e8912dbca7b53db1c96a3d67c`, timestamp `1798143810` (`evidence/live_state_fresh.json`). Runtime **3,441 bytes**, sha256 `b982b3bf4ec9c384791637884461a4372f29dd8c1ffafe7df4ef4d6fc1b03191`, keccak `0xa4c027edc4d117ab6e2393a34aba03755ea1dd32fed52816e0de65a8459ed37d`. Sourcify contract at `0x6A5e…e386` is **exact_match** (runtimeMatch + creationMatch exact, solc 0.8.26, optimizer disabled, 200 runs equivalent metadata; `evidence/sourcify_contract.json`, `evidence/Executor.sol`). Source confirms `executeRoute` has no caller/role/route/target validation: loop `interactions[i].target.call{value:...}(callData)`, then `outputBalanceAfter - outputBalanceBefore` on `outputToken`; only `setGasLimit` is `onlyTreasury`. No pause/upgrade or caller check on `executeRoute`; deployed runtime hash unchanged from dossier.
- **Bug path still live:** call `executeRoute(interactions, WETH)` where each interaction calls `token.transfer(attacker, balanceOf(executor))`; `outputToken=WETH` has balance 0 before and after, so delta = 0, no underflow/post-loop transfer; each token transfer returns true. Negative control: using a drained token as `outputToken` reverts with panic underflow (`0x4e487b71…0011`, `evidence/negative_control.json`), confirming why zero-balance WETH is used. Fresh `eth_estimateGas` 504,065 (`evidence/gas_estimate.json`); fresh trace `evidence/live_trace_pin.log`; fresh fork test `evidence/fork_test_fresh.log` = 2 passing tests (12-token drain + negative control).
- **Dossier vs live difference table:**

| Dossier claim (pin 74527028) | Fresh live (pin 74767176) | Difference / reconciliation |
|---|---|---|
| Executor `0x6A5e…e386`, source verified, 3,441 bytes, sha256 `b982b3bf…b03191` | Same address, exact Sourcify match, 3,441 bytes, sha256 `b982b3bf…b03191`, keccak `0xa4c027ed…9ed37d` | unchanged; pin advanced +240,148 blocks |
| 12 balances: USDT 38985, sUSDS 29810389753188452, cbBTC 49, USDC 21761, crvUSD 18328008748304912, SPX 4792429, YOBTC 25, LBTC 24, USDbC 10883, SQD 829426061306367720, VIRTUAL 23451056755807720, DAI 5234764221575783 | **all 12 raw balances identical** at fresh pin; WETH executor balance 0; executor ETH balance 0 | residual set unchanged over ~240k blocks |
| Gross ~$0.2032 | Live DefiLlama prices give **$0.204416** for 12 tokens; realizable gross **$0.192160** after excluding YOBTC (0 Dexscreener pairs) | dossier used old prices (ETH ~$1545 vs live $1536.23, etc.) and counted YOBTC $0.012255 as if sellable; **dossier overstates realizable by YOBTC + price drift** |
| Net +$0.198 after 530,168 gas at 6,040,462 wei = $0.0049 | 504,065 gas × 6,009,149 wei L2 + 14,650,298,206 wei L1 = 3,043,651,988,891 wei = 0.00000304365 ETH = **$0.004676**; after 0.30% exit fees net **$0.186908** | fresh gas estimate lower; net lower because YOBTC excluded + exit fees + price changes |
| 203-token set total ~$0.248 | 12-token set re-verified exact live; remaining 191 tokens **not re-enumerated** (Blockscout Cloudflare, Etherscan V2 Base unsupported, Alchemy/GoldRush capacity/credit limits) | **UNVERIFIED** for other 191 tokens; dossier itself says full set ~$0.248 (<$5); primary 12-token drain proven |
| Other-chain executors ~$0.227 ETH + ~$0.16 v0.1 + ~$0.002 v0.3, Arbitrum $0.103, Polygon $0.052, Optimism $0.053, Unichain $0.006, Base total $0.248 | Spot checks at fresh pins (`siblings_live_gluex_v05.json`): Ethereum v0.5 holds 0.0000005443 WETH + 0.002345 USDT (we did not enumerate all 203 tokens); Optimism v0.5 holds 0.0000034258 WETH + 425 raw USDC + 32 raw USDT; Arbitrum v0.5 zero in USDT/USDC/WETH checked; Gnosis v0.5 code present; Polygon RPC 401 | sibling totals not fully re-enumerated; dossier aggregate >$0.8 still far below $5 |
| Router fee balances not unprivileged-drainable; settlement whitelist | Not central; direct executor drain is proven; no need to touch router | not re-tested live (dossier excluded) |

## 2. Cross-chain funding and repatriation (ETH treasury mandatory)

- **ETH → Base:** live Relay quote (`evidence/` from `bridge_quotes_relay.json` for Base) `0.01 ETH → 0.00997984124052434 ETH`, impact **-$0.031021 (-0.20%)**, ~1 s, deposit tx to Relay contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`; ETH is Base gas token. Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` → L2StandardBridge `0x4200000000000000000000000000000000000010` (~minutes, L1 gas), or Across SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Minimum 0.01 ETH quote ~$15.38 is >70× the entire profit; profit cannot fund its own bridge gas.
- **Base → Ethereum (repatriation):** swap each residual token on Base DEX to USDC/WETH, then bridge via Across/Relay or Circle CCTP v2 native USDC (USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`, ~seconds; self-claim mint on Ethereum costs L1 gas ~$0.10). Exact $0.19-profit quote was **UNVERIFIED** (Relay returned 429 rate limit); the live 0.01 ETH funding quote shows ~0.20% variable + fixed cost, and L1 claim gas ~$0.10 alone consumes >50% of the $0.187 in-chain net. Fallback: hold proceeds as USDC on Base (still worth ~$0.19, far <$5) or canonical 7-day bridge. Net repatriated to ETH treasury ≤ **$0.187** (likely ~$0.08–$0.15 after fixed bridge/mint gas), still below $5 by >$4.8.

## 3. Private mempool / front-running

Base is an OP Stack L2 with a centralized sequencer and **no public pending-transaction mempool**; there is no documented Flashbots Protect or MEV Blocker endpoint for Base. Use a private Base RPC or own node that forwards directly to the sequencer (e.g. `https://base.merkle.io`, verify before use; or own node) rather than a shared public RPC. Single atomic call: copycat can only submit the same drain after observing the tx or via sequencer ordering; there is no partial state to steal before inclusion. Worst-case loss if front-run = gas only (~$0.0047); no token principal or approvals at risk. No bundle requirement; the drain is one atomic transaction.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee / repayment | Verdict / math |
|---|---|---|
| 1. Atomic flashloan of required asset | **Required borrowed asset = 0** (tokens already held by executor; gas only: 504,065 gas × 6,009,149 wei + L1 14,650,298,206 wei = 0.00000304365 ETH = $0.004676). Live lenders at Base pin 74767176 (`evidence/flashloan_providers_live.json`): Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`, USDC aToken `0x4e65fE4DbA92790696d040ac24Aa414708F5c0AB` holds **24,161,045.95 USDC**; `FLASHLOAN_PREMIUM_TOTAL()` = 5 bps (0.05%); Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **52,071.998588 USDC + 21.317217 WETH**. Borrowing 0 means fee $0/repayment $0; even an unnecessary $0.20 USDC loan would cost 0.05% × $0.20 = $0.0001, but output/repayment leg still not needed. | **Unnecessary (capital is dust):** zero principal, gas $0.004676 << $500; no flashloan fee. |
| 2. Acquisition-only flashloan | No token acquisition: all 12 tokens already sit in executor; no swap/borrow to acquire them. | **Not applicable / unnecessary.** |
| 3. LP/receipt/PT token flashloan | No LP/receipt/PT token is held or required; direct ERC20.transfer from executor. | **Not applicable.** |
| 4. Flashloan + collateralized loop | No lending/loop; one executeRoute zeros the 12 balances; cannot repeat against same state; no collateral needed. | **Impossible/not applicable**; `loopable=false`, `loops=0`. |
| 5. Cross-chain / non-atomic variant | Single atomic same-chain Base call; no lock/epoch/victim. Only gas funding from Ethereum is non-atomic (bridge quote above). | **Atomic feasible but unnecessary**; bridge fixed cost > profit. |
| 6. Final determination | **Unnecessary (capital is dust)** — required principal $0; gas $0.004676; flashloan fee $0; 0 repayment; fits $500 budget with ~$499.995 headroom. | `flashloan_feasible=false`, provider "unnecessary; gas-only zero principal", fee $0. |

## 5. Minimum capital and loopability

- **All-in minimum:** $0.004676 gas-only if Base ETH already held (0.000003044 ETH); if funded from Ethereum treasury, live Relay quote needs 0.01 ETH (~$15.38) and loses $0.031 to fees, but $15.38 < $500 budget. No token principal, no flashloan fee, no approval, no lock. Fits $500? **Yes** (gas-only $0.004676; funding route $15.4).
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint: one-shot residual balances at `0x6A5e…e386` become zero after the single call; no mechanism to repeat or scale size (fixed dust). Per-loop net: 12-token $0.186908; cumulative $0.186908; decay to $0 after sweep; stop condition: executor 12-token balances all zero or gas > gross. Future residual deposits could create a new one-shot opportunity, not a loop.

## 6. Maximum profit and siblings

- **Optimized live profit (`evidence/calculations.json`, live DefiLlama prices at pin):**

| Token | Dec | Raw live balance | USD price | Gross USD | Observable DEX exit (Base) | Liquidity USD | Realizable USD |
|---|---:|---:|---:|---:|---|---:|---:|
| USDT | 6 | 38,985 | $0.99953 | 0.038967 | Uni USDT/USDC `0xD56d…5DA1` | 510,924 | 0.038967 |
| sUSDS | 18 | 29,810,389,753,188,452 | $1.12062 | 0.033406 | Uni sUSDS/cbBTC `0xbbaa…9421` | 246 | 0.033406 |
| cbBTC | 8 | 49 | $48,352.88 | 0.023693 | Uni cbBTC/WETH `0x7AeA…abD1` | 24,749,781 | 0.023693 |
| USDC | 6 | 21,761 | $0.99978 | 0.021756 | Uni USDC/WETH `0x6c56…1372` | 71,622,900 | 0.021756 |
| crvUSD | 18 | 18,328,008,748,304,912 | $0.99752 | 0.018283 | Aero crvUSD/USDC `0xF8d5…744` | 180 | 0.018283 |
| SPX | 8 | 4,792,429 | $0.25907 | 0.012416 | Aero SPX/WETH `0xe96a…3069` | 289,499 | 0.012416 |
| YOBTC | 8 | 25 | $49,020.42 | 0.012255 | **none (0 Dexscreener pairs)** | 0 | **0.000000** |
| LBTC | 8 | 24 | $48,360.65 | 0.011607 | Aero LBTC/cbBTC `0xA44D…9aF6` | 2,555,541 | 0.011607 |
| USDbC | 6 | 10,883 | $0.99980 | 0.010881 | AlienBase USDbC/USDC `0x0E63…6019` | 62,168 | 0.010881 |
| SQD | 18 | 829,426,061,306,367,720 | $0.01005 | 0.008336 | Aero SQD/USDC `0xcfa3…8226` | 47,314 | 0.008336 |
| VIRTUAL | 18 | 23,451,056,755,807,720 | $0.32330 | 0.007582 | Uni VIRTUAL/USDC `0x529d…017C` | 319,138 | 0.007582 |
| DAI | 18 | 5,234,764,221,575,783 | $1.00009 | 0.005235 | Shark DAI/WETH `0xaE45…c823` | 49,943 | 0.005235 |
| **Total** | | | | **0.204416** | | | **0.192160** |

- Net after gas **$0.004676** and 0.30% exit fee **$0.000576** = **$0.186908** (excluding YOBTC; gross-net after gas including YOBTC would be $0.199740, but YOBTC has no real exit so its value is $0 per brief). Price impact is negligible for every tradable dust amount vs pool depth (e.g., $0.039 USDT in $510k pool ≈ 0.000004% of liquidity; sUSDS $0.033 in $246 pool ≈ 0.013% linear, <0.03% round-trip impact); 0.30% is a conservative fee cap.
- **Sibling table (`evidence/siblings_live_gluex_v05.json`, dossier mapping):**

| Target | Chain | Address | Live code/balance | Est. extractable NOW | Status/evidence |
|---|---|---|---:|---:|---|
| GluexExecutor v0.5 primary | Base 8453 | `0x6A5eFa07ba90C4E218185ad54E099C070B11e386` | 3,441 B, keccak `a4c027…`, 12-token $0.2044 gross | **$0.1869 net** | live, trace+fork proven at 74767176 |
| GluexExecutor v0.5 | Optimism 10 | same address | 3,441 B, keccak sha256 `b982b3bf…`; holds 3,425,822,984,528 raw WETH + 425 raw USDC + 32 raw USDT in sampled tokens | ~$0.005 sampled (dossier ~$0.053 unenumerated) | live code, dust; not fork-swept |
| GluexExecutor v0.5 | Ethereum 1 | same address | 3,441 B (sha256 `b9cdb59a…`); sampled 0.0000005443 WETH + 0.002345 USDT; other tokens unenumerated | ~$0.003 sampled (dossier ~$0.227) | dust; not fork-swept |
| GluexExecutor v0.5 | Arbitrum 42161 | same address | 3,441 B (sha256 `5d3f18ef…`); USDT/USDC/WETH checked = 0 | ~$0 sampled | dossier ~$0.103 unenumerated |
| GluexExecutor v0.5 | Gnosis 100 | same address | 3,441 B (sha256 `3dd3d9fa…`) | dust unenumerated | code present |
| GluexExecutor v0.1/v0.3/v1.1.4 etc. | Ethereum/other | dossier mapped legacy executors | legacy public `executeRoute` surface remains deployed | dossier ~$0.16/0.002/... | not individually re-swept; UNVERIFIED |
| Blast | Blast | dead chain per dossier (TVL $0, endpoints fail) | excluded | $0 | dead-chain exclusion |
| Duplicate check | — | all 223 dossiers/prior EX-01–EX-83 | no other GlueX dossier/report; grep only EX-219 | — | no overlap |

- Total cap = one-shot balances + real exit liquidity + gas/fees; even sum of dossier sibling residues (~$0.8+) < $5. **Duplicates:** none; other EX mentions of GlueX are unrelated.

## 7. Timing, locks and maturity

- **Gate:** none — permissionless direct call on deployed executor; no role, signature, order ID, approval, epoch, oracle, victim or wait. Executable **now** at pin 74767176; `maturity_days=0`, no maturity date/lock.
- **Calendar:** T0 preflight (chain 8453, keccak match, live balances) → same block: `executeRoute` (12 transfers, 504,065 gas) → verify executor balances 0 and recipient receipts → swap on Base DEX (gas tiny) → bridge USDC/ETH to Ethereum or hold on Base. No >24 h lock; **no way to shorten/bypass** needed. Residual is mutable/public; another caller can drain first, so act privately/promptly; future deposits create new one-shot state only.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: executor upgraded/replaced/paused or code hash changes | L | H | run.sh checks chain id + keccak `0xa4c027…`; verify exact Sourcify source; abort on mismatch | No pause/upgrade in v0.5 source; new deployments separate |
| Smart contract: arbitrary-call revert on one token blocks whole loop | L | L | Pre-simulate all interactions at pinned state; exclude any token whose transfer fails/blacklisted; test includes 12 live transfers | Gas-only loss ~$0.0047 |
| Market: dust token price/slippage/liquidity, YOBTC/illiquid token no exit | H | M | Exclude YOBTC (0 pairs, $0 realizable); use deep pools listed; cap by $0.192; static dust rates | Value could fall to $0; verdict already NO-GO |
| Execution: Base gas spike/L1 data fee, RPC failure, wrong chain/nonce, key handling | M | L | run.sh preflight chain/codehash/balance; dry-run default; private RPC; key only env; abort on failure | Gas loss; no principal |
| MEV/front-running: copycat drains residual first after seeing tx | M | M | No Base public mempool; own/private RPC directly to sequencer; single atomic tx; low profile | Could lose opportunity; max loss gas $0.0047; no principal |
| Bridge/repatriation: Across/Relay/CCTP failure, delay, min amount, L1 mint gas ~$0.10, 7-day canonical fallback | H | M | Live Relay quote 0.2% funding; CCTP v2 USDC fast; hold USDC on Base; never bridge dust if cost > value | ETH-repatriated net ≤$0.187 (likely $0.08–$0.15); still <$5 |
| Regulatory/legal: token classification, sanctions, KYC/CEX exit | L | M | Pure on-chain permissionless self-custody; no KYC contract path; user confirms jurisdiction; tiny notional | CEX off-ramp may require KYC; DEX route available |
| Counterparty/token behavior: fee-on-transfer, rebasing, blacklist, paused token, executor admin `setGasLimit` | M | L | Use exact tested tokens; `transfer` return checked by low-level call; no approval/allowance; fork test all 12 pass | One token could revert if paused/blacklisted; exclude at execution; dust only |
| Admin/authority: `setGasLimit` onlyTreasury; other contract versions hold dust | L | L | Confirm onlyTreasury source; target v0.5; no admin call needed | Treasury can change gas limit only affects native call path, not direct ERC20 calls |
| Worst-case loss incl. gas/bridge: gas $0.004676; if bridging 0.01 ETH ($15.38) to fund gas and bridge fails/locks, up to ~$15.38 at risk vs max gain $0.187 | M | M | Do not bridge new funds for this dust; use pre-existing Base ETH; test small; hold on Base | Economically dominated; NO-GO |

## 9. Execution package

Files under `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/EX219Drain.s.sol`, `test/EX219LiveState.t.sol`, `unsigned_tx.json`, `calldata.txt` (all listed in `verdict.json`). `run.sh` enforces Base chain id 8453, exact executor keccak, live balance preflight, dry-run default; dry-run simulates on local fork without key. Broadcast requires env `PRIVATE_KEY` (read only in Forge `vm.envUint`), `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX219`, `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT`, and chain-id check on `BROADCAST_RPC_URL`. Dry-run output in `evidence/broadcast_dryrun.log` (`Script ran successfully. DRY-RUN complete; no transaction broadcast.`); fresh fork test `2 passed` in `evidence/fork_test_fresh.log`. Private-mempool route: private/own-node Base RPC direct to sequencer per §3; `submit.sh` wraps `run.sh --broadcast`. Rollback/exit: no principal; failed call reverts atomically (state unchanged); after success executor balances are 0 and cannot replay; realize via Base DEX swaps and CCTP/Relay/keep on Base per §2. No keys or key-bearing URLs stored in files.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence HIGH. The bug is real and fresh-pin fork-proven: public `executeRoute` with arbitrary target/calldata drains all 12 live residual token balances from the verified executor at Base block 74767176 in one atomic call (trace, 504,065 gas estimate, 2-pass fork test; source exact match). The decisive verified blockers are economic and structural: 12-token gross is **$0.204416**, realizable gross **$0.192160** after excluding YOBTC (no DEX pair → $0), gas **$0.004676**, exit fees **$0.000576**, leaving **$0.186908** in-chain — far below the **$5** GO minimum; one-shot balances mean `loopable=false`, `loops=0`, max = expected = $0.186908; ETH repatriation costs (bridge fixed/0.2% + L1 gas ~$0.10, or funding 0.01 ETH $15.38) further reduce and dominate. **What would flip the verdict:** a persistent/new residual balance or sibling aggregate with ≥$5 net extractable after gas/exit/repatriation (roughly >$5.5–$6 gross across accessible executors), or a reliable subsidy eliminating bridge/repatriation cost while gross ≥$5; other/dust executors alone do not reach this. Read-only/fork evidence only; no broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/live_state_fresh.json` — fresh Base block/hash/timestamp/gas/basefee/code hashes + all 12 raw balances + WETH=0.
- `evidence/live_trace_pin.log`, `evidence/gas_estimate.json`, `evidence/negative_control.json`, `evidence/fork_test_fresh.log` — fresh eth_call trace (12 exact transfers), 504,065 gas estimate, underflow negative control, 2-pass fork test.
- `evidence/sourcify_contract.json`, `evidence/Executor.sol` + source files — exact Sourcify match and verified source.
- `evidence/calculations.json` — exact token/pricing/exit/gas/net arithmetic.
- `evidence/prices_defillama.json`, `evidence/exit_pairs_filtered.json` — live DefiLlama prices, canonical DEX pairs/liquidity, 0-pair YOBTC evidence.
- `evidence/flashloan_providers_live.json`, `evidence/siblings_live_gluex_v05.json` — live Aave/Balancer liquidity & sibling executor reads.
- `evidence/broadcast_dryrun.log` — run.sh dry-run output.
- **UNVERIFIED:** exact Base→Ethereum repatriation quote for $0.19 profit (Relay 429); remaining 191 of 203 executor tokens not re-enumerated (Blockscout Cloudflare, Etherscan V2 Base unsupported, Alchemy/GoldRush limits; dossier total ~$0.248); other-chain executor token sets only spot-checked; router fee balances not re-tested live (excluded by dossier); YOBTC off-DEX redeemability/OTC exit not found (0 Dexscreener pairs, treated as $0 realizable).
