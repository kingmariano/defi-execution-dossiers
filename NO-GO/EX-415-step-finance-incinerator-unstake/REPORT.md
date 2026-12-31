# EX-415 — Step Finance — Solana mainnet-beta

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T06:24:29Z (Solana state slot 487,693,183; fresh simulation slot 487,693,256)
**Dossier:** `extractables/executable_now/EX-415-step-finance-incinerator-unstake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is live on Solana mainnet-beta: the Step Finance staking program `Stk5NCWomVN3itaFjLu382u9ibb5jMSHEsh6CuhaGjB` accepts the incinerator-owned xSTEP account `5ZUfV4HWzCBHWDqNBCaqcsEFwZoY1k1quniAXpLY7hZj` as `x_token_from` because legacy SPL Token permits permissionless burns from incinerator/system-owned accounts; an attacker signer can burn 7,273.527487618 xSTEP and receive **11,693.577707537 STEP** from the vault `ANYxx…` in one transaction. Fresh mainnet `simulateTransaction` at slot **487,693,256** returns `err: null`, fee 10,000 lamports, units 56,541, and credits exactly 11,693,577,707,537 base units. **But the exit is only $1.05:** Jupiter quotes **1.050177 USDC** at slot 487,693,483 (Raydium STEP/USDC, $21,381 TVL, 0.0049% impact); after ~20,000 lamport tx fees net is **$1.048972**. The sink balance is finite and burns to zero in one shot — no loop/epoch/stream exists. **Hard cap < $5. Expected net now = $1.049; max = $1.049. NO-GO.** No transaction was signed, broadcast, or moved.

## 1. Dossier re-derivation against live state

- Protocol: Step Finance (Solana; protocol shut down Feb 2026 after Jan 2026 treasury hack). Chain: Solana mainnet-beta, genesis `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`.
- Staking program `Stk5NCWomVN3itaFjLu382u9ibb5jMSHEsh6CuhaGjB`: BPFLoaderUpgradeable Program account; ProgramData `CGAkmhCDXyzfAmfG7Jy3Hs6WgnH4ZXfJUM1UPS26LMBn`; live tag=3, deploy slot **230,276,693**, upgrade authority `29ZTqmxmo7FaFjeJKcGdRSZSkB87sHxFr17pKo8DcsiG`, ELF length **763,792 B**, sha256 **`a081524f08025b46c69ebd26e09f6917ae779e3012b3e8316a8b0d606691dd84`** (exactly matches dossier). Upgrade authority can patch/replace, but current binary is the vulnerable original.
- Live accounts at `getMultipleAccounts` context slot **487,693,183** (`evidence/raw_solana_state.json`):
  - STEP mint `StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT`: decimals 9, supply **329,979,894.702241368** (base units `329979894702241368`), mint authority null, freeze authority none.
  - xSTEP mint `xStpgUCss9piqeFUk2iLVcvJEGhAdJxJQuwLkXP555G`: decimals 9, supply `27902161535422722` = 27,902,161.535422722, mint authority = vault `ANYxx…`, freeze authority none.
  - Vault `ANYxxG365hutGYaTdtUQG8u2hC4dFX9mFHKuzy9ABQJi`: STEP token account owned by itself (PDA bump 253), mint STEP, balance `44858027233438673` = **44,858,027.233438673 STEP**.
  - Incinerator sink `5ZUfV4HWzCBHWDqNBCaqcsEFwZoY1k1quniAXpLY7hZj`: xSTEP token account owned by incinerator `1nc1nerator11111111111111111111111111111111`, balance `7273527487618` = **7,273.527487618 xSTEP**.
  - Vault nested ATA `Ce8eFHvL71r67iVBNNjkS46YxzmCBP3QhqQKgCAHKCPP` = absent (null).
  - `getTokenAccountsByOwner(incinerator, xSTEP)` = exactly **1** account (`5ZUfV4…`); `getTokenAccountsByOwner(system program, xSTEP)` = **0**.
  - Exchange rate = 44,858,027,233,438,673 / 27,902,161,535,422,722 = 1.607690041378691 STEP/xSTEP; payout = floor(7,273,527,487,618 × 1.607690041378691) = **11,693,577,707,537 base units**.
- Behavior: SPL Token legacy `process_burn` skips owner/delegate checks when source account owner is system program or incinerator; `unstake` account struct does not constrain `x_token_from.owner == x_token_from_authority.key()` nor reject incinerator/system owners; `token_to` is arbitrary attacker STEP ATA. The deployed instruction discriminator `sha256("global:unstake")[:8]` = `5a5f6b2acd7c32e1`; data includes bump 253 (`fd`) and u64 amount little-endian `82ac05809d060000` (hex `5a5f6b2acd7c32e1fd82ac05809d060000`), proven by fresh simulation.
- Fresh mainnet simulation (`evidence/simulation_fresh.json`, script script broadcast/execute.py): at **slot 487,693,256**, `err: null`, fee `10,000` lamports, units consumed `56,541`; pre: sink xSTEP `7273527487618`, vault STEP `44858027233438673`; post: sink xSTEP **0**, vault STEP `44846333655731136` (−11,693,577,707,537), attacker ATA STEP **11,693,577,707,537**. Logs: `Program log: Instruction: Unstake`, two SPL Token CPIs (burn+transfer), program success. No broadcast/signing/key.

Difference table:

| Claim | Dossier | Live/fresh | Difference / reconciliation |
|---|---|---|---|
| Assignments/INDEX pinned block | `?` | state slot 487,693,183; sim slot 487,693,256 | dossier body says 487,520,833; fresh pin 487,693,256; state unchanged |
| ELF / authority | 763,792 B, sha `a081…`, authority `29ZT…`, deploy slot 230,276,693 | identical | confirmed |
| Vault / sink balances | 44,858,027.233438673 STEP / 7,273.527487618 xSTEP | identical | confirmed unchanged |
| xSTEP supply | 27,902,161.535422722 | identical | confirmed |
| STEP mint supply | 329,980,118.185590931 | **329,979,894.702241368** (raw `329979894702241368`) | −223.483349563 STEP burned since dossier snapshot; not material |
| Simulation fee / units | 10,000 lamports / 58,041 units | 10,000 lamports / **56,541** units | same fee; CU difference (accounts/version) not material |
| Incinerator/system xSTEP accounts | only 5ZUfV4; 0 system | exactly 1 incinerator, 0 system | confirmed |
| Nested ATA Ce8e… | absent | `getMultipleAccounts` value null | confirmed absent; withdraw_nested not active |
| Exit price / net | STEP $0.0000898219 → gross $1.0503396; net +$1.04946 | STEP DefiLlama $0.0000897347 (timestamp 1798603680); Jupiter exit **1.050177 USDC**; net after ~20k lamports = **$1.048972** | fresh exit quote confirms ~$1.05; net close; dossier overstated only by ~$0.0005 |
| Token-vesting / other programs | 37,793 accounts, 0 STEP mint | program exists, authority `5vmML…`, 0 STEP/xSTEP owned; `getProgramAccounts` memcmp offset 32 = STEP returns **0**; compounder 0, reward-pool ProgramData missing, call-option absent | confirmed no sibling STEP sink found |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana (gas token SOL):** deBridge DLN chain 1→7565164 native ETH to native SOL (`evidence/bridge_routes.json`):
  - 0.0001 ETH requested (`prependOperatingExpenses=true`) → actual srcIn **0.000394315341676911 ETH ($0.62238)** → **0.002565223 SOL ($0.15455)**. Enough for operational minimum ATA rent+fees 0.00205928 SOL ($0.12405).
  - 0.0005 ETH requested → srcIn 0.000801298219558075 ETH ($1.26473) → 0.012915503 SOL ($0.77815).
  - 0.002 ETH requested → srcIn 0.002301298219558075 ETH ($3.63225) → 0.051732044 SOL ($3.11684).
  - Fallbacks: Relay/LI.FI, 1Click (NEAR Intents), Wormhole Portal, CEX withdrawal to Solana (KYC).
- **Solana → ETH repatriation:** deBridge DLN 7565164→1 native SOL→native ETH: for the full swap proceeds 0.017440813 SOL (Jupiter STEP→SOL quote), the live quote requires srcIn **0.042289614 SOL ($2.54780)** and delivers **0.000662821731715753 ETH ($1.04619)** — the fixed operating expense (~$1.50) exceeds the entire ~$1.05 gross. For 0.02 SOL requested → srcIn 0.04637661 SOL ($2.79417) → 0.000760386558625772 ETH ($1.20015). Fallbacks: LI.FI/Relay, 1Click, Wormhole, CEX SOL deposit→sell (KYC).
- **Gas-token acquisition:** native SOL from deBridge/CEX; if already holding SOL, no bridge is needed. Operational minimum: ATA rent 0.00203928 SOL + 0.00002 SOL fees = 0.00205928 SOL = **$0.12405**.
- **Net repatriated value:** gross exit 1.050177 USDC, fees $0.001205 → $1.048972 before any bridge; SOL→ETH bridge fixed cost > $1.05 means net to ETH treasury ≤ $0. Still < $5 by a wide margin. Solana has no L1 data fee; carry/opportunity cost = 0 (atomic immediate tx); flashloan fee = 0; the Jupiter quote includes Raydium pool fee and 0.0049% price impact; optional priority fee not assumed in net.

## 3. Private mempool / front-running

- Solana has **no private mempool**; transactions go to TPU/gossip toward the scheduled leader. The exploit is a single atomic legacy transaction: optional ATA create + `unstake(nonce=253, amount=7,273,527,487,618)`.
- Submission/mitigation: use `SOLANA_RPC_URL` pointing to a direct/own/staked RPC/TPU or low-latency endpoint; optional ComputeBudget priority fee; a Jito bundle is unnecessary and should be avoided if censorship sensitivity matters. The tx is atomic, so a failed burn/transfer reverts all state changes; no principal is at risk.
- Copycat analysis: anyone can call `unstake` with the same sink account and their own signer; the first landed tx burns the sink to 0 and takes the vault payout. A copycat observing gossip/your RPC could race and take it (race likelihood H/M). Worst-case loss to you is the base fee 5,000 lamports (~$0.0003) plus optional priority; no capital/principal at risk. If the sink is already 0, preflight aborts. After success the sink cannot be refilled by attacker, so there is no second attempt.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (SOL/STEP/xSTEP):** Not needed and not useful. The exploit borrows **0 tokens**: burn comes from the existing incinerator-owned xSTEP account and STEP payout is received from the vault in the same tx. Exact working capital is only ATA rent 0.00203928 SOL ($0.12285; recoverable on close) + ~20,000 lamports ($0.001205) tx fees = **$0.12405** if SOL is held (or 0.000394315 ETH / $0.62238 all-in from ETH treasury via deBridge). ATA rent and tx fees cannot be flash-borrowed in the same tx.
2. **Acquisition-only flashloan:** N/A — no token/position is acquired; attacker supplies only a signer key and their STEP ATA.
3. **LP/receipt/PT token flashloan:** N/A — no LP/receipt/PT token is required or referenced; xSTEP is burned from an existing sink, not borrowed.
4. **Flashloan + collateralized loop:** N/A — no collateral/debt or loopable stream; sink balance is one-shot.
5. **Cross-chain / non-atomic variant:** N/A — the exploit is atomic in one Solana tx; no cross-chain state is needed. Step's old Step Network/other chains are unrelated/dead.
6. **Final determination:** **unnecessary** (capital is dust ~$0.124 on-chain / $0.622 funded from ETH; token principal 0). `flashloan_feasible=false`, fee $0. Binding constraint is the finite $1.05 extraction cap, not capital availability.

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain if SOL held: 0.00203928 SOL ATA rent (temporary, recoverable by closing ATA, close tx ~5,000 lamports) + 20,000 lamports fees = **0.00205928 SOL = $0.12405** at SOL $60.2397; from ETH treasury via deBridge 0.0001 ETH requested → actual srcIn **0.000394315 ETH ($0.62238)** → 0.002565223 SOL ($0.15455), enough for ATA rent+fees. Far within the **$500** budget.
- **Loopability:** **Not loopable.** The only source is the incinerator-owned xSTEP token account `5ZUfV4…` holding 7,273.527487618 xSTEP; burning it reduces xSTEP supply and transfers pro-rata STEP; the sink becomes 0 and cannot be refilled by the attacker. There are no other incinerator-owned or system-owned xSTEP accounts (verified getTokenAccountsByOwner: 1 and 0). No staking/farm/epoch/referral/claim/stream; no time-accruing distribution. Loops = 1; profit per loop = $1.048972; cumulative stays flat; break-even for $5 requires 4.76× more STEP price or sink balance (neither exists). Stop condition: sink balance 0 or tx reverts. No maturity date.

## 6. Maximum profit and siblings

- **Maximum extractable:** 11,693,577,707,537 base units = 11,693.577707537 STEP. Live Jupiter STEP→USDC quote at slot 487,693,483 returns **1,050,177 USDC units = $1.050177** (price impact 0.004923%, route Raydium pool `4Sx1NLrQiK4b9FdLKe2DhQ9FHvRzJhzKN3LoD6BrEPnf`, $21,381 index TVL); STEP→SOL quote returns 0.017440813 SOL ($1.050056). Subtract 20,000 lamports tx fees ($0.001205) → **net $1.048972**. This is a hard cap: even zero fees gross is $1.05 < $5.
- **Sensitivity:** to reach $5 gross on 11,693.577707537 STEP requires STEP ≥ $0.000427585 (4.76× live $0.0000897347); 24h DEX volume is ~$16 and liquidity ~$21k, no buyback/listing after Step Finance shutdown (Feb 2026).
- `expected_profit_now_usd = 1.048972`; `max_profit_usd = 1.048972`; no size optimization can exceed the sink balance.

Sibling table:

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| This finding — staking `unstake` | Solana | program `Stk5NC…`; vault `ANYxx…`; sink `5ZUfV4…` | vault 44,858,027.233 STEP; sink 7,273.527 xSTEP | $1.048972 net | LIVE; fresh simulateTransaction err=null at slot 487,693,256; one-shot; `evidence/simulation_fresh.json` |
| Other incinerator/system xSTEP accounts | Solana | `getTokenAccountsByOwner` | 1 incinerator, 0 system | $0 | no additional sink; `raw_solana_state.json` |
| Compound-er `ScMpNpEQatFrV1JBQySx6h1cdMHhuvBBPNLDhHojtno` | Solana | authority 29ZT; ProgramData `6wMaXu…` | 0 STEP/xSTEP owned | $0 | no drainable balance; `siblings_state.json` |
| Reward-pool `SRwd1XTVscKXu9nMU8f6MfEf9cAzGPmbMe69CFmHvAH` | Solana | ProgramData `DVqyTS6nLh6DeNGNsvVKKhoBHzx1A91u2g6KibkfgA53` | missing | $0 | dead/unrunnable program data absent |
| Token-vesting `CChTq6PthWU82YZkbveA3WDf7s97BWhBK4Vx9bmsT743` | Solana | authority `5vmML…`, ProgramData `C6WyZi…` | 0 STEP/xSTEP owned; 0 accounts at offset32=STEP | $0 | no sibling STEP sink; `siblings_state.json` |
| Call-option-rewards `TSTRWEbxZThF6gVguT9vjieShpJsC1Ln9PBARCnGzxv` | Solana | account absent | n/a | $0 | not deployed on mainnet |
| xSTEP secondary DEX pools | Solana | e.g. `4xp4sB7Uok52ySCAKTakUppg7mDBtFjwZLiKXYLDqGN1` | xSTEP/STEP ~$81.5k indexed | $0 | xSTEP trades ~1.607× STEP near redemption ratio; no discount arb after fees |
| Vault nested ATA `Ce8eFHvL71r67iVBNNjkS46YxzmCBP3QhqQKgCAHKCPP` | Solana | absent | 0 | $0 | withdraw_nested rent-redirect not active; creating + closing net loses fees |
| Duplicate/overlap check | all | 416 `pocs/INDEX.csv` + all reports | n/a | n/a | only EX-415 covers Step Finance; EX-414 is Step App Avalanche; known EX-400/401 vs EX-51 and EX-371 vs EX-150 unrelated |

## 7. Timing, locks and maturity

- No lock/epoch/oracle/keeper/victim signature: the sink is already funded and permissionless to burn at any slot. Best execution window is immediate; race against copycats who can burn first. No scheduled gate can be manufactured — it is already open until someone burns the sink.
- Maturity: **0 days / immediate**; `maturity_days=0`; no >24h lock and no way/need to shorten/bypass. This is a one-shot, not a time-accruing stream; `maturity_gated` is not applicable.
- Dated calendar: **T0 = 2026-12-30T06:24:29Z** preflight at state slot 487,693,183 (pin simulation 487,693,256); **T0+0** run `./run.sh --dry-run` (simulate; verify err=null and credited payout); **T0+~1s** broadcast atomic tx via direct RPC; **T0+~2-5s** confirmation, sink 0, attacker STEP ATA 11,693.577707537; **T0+~10s** Jupiter swap STEP→USDC (1.050177 USDC quote at slot 487,693,483); **T0+~15s** close STEP ATA recovering 0.00203928 SOL rent; **exit to ETH:** deBridge SOL→ETH fixed cost >$1.05 → abort repatriation/economically dead.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: program upgrade/patch or `unstake` changed; ProgramData/ELF mismatch | L | H | Preflight checks ProgramData sha256 `a081…`, size 763,792, authority `29ZT…`, genesis, accounts; abort on mismatch | Authority can upgrade any slot; run fast/preflight |
| Market / exit: STEP price drops or Jupiter/Raydium liquidity moves; exit < fees | M | M | Live Jupiter quote at fresh slot; price impact 0.0049%; net computed; hard cap <$5 | Price could fall; already NO-GO at $1.05 |
| Execution: RPC 429/timeout, expired blockhash, ATA already exists, key handling | M | L | Retry logic, fresh blockhash, optional ATA create only if absent, env-only keys, dry-run default; atomic tx | Failed tx loses 5,000 lamports (~$0.0003); ATA rent only if success |
| MEV / race / copycat: anyone permissionlessly burns sink first or copies tx | M–H | H | Single atomic tx via direct RPC/TPU; optional priority fee; preflight aborts if sink 0; low value | Copycat can take the $1.05; loss only base fee |
| Bridge: deBridge/LI.FI/Relay outage/quote change; fixed cost > profit | H | M | Fetch fresh quote; don't bridge small amounts; fallbacks LI.FI/Relay/1Click/Wormhole/CEX; keep operational SOL | SOL→ETH costs ~$1.50 fixed > $1.05 gross; net negative |
| Regulatory / legal: exploiting abandoned protocol/incinerator sink, sanctions/tax/AML | L | M | Read-only default; user legal review; permissionless on-chain burn; no KYC on-chain | Jurisdiction risk if broadcast |
| Counterparty / admin: upgrade authority `29ZT…` can patch/pause; shared authority `5vmML…`; Step Finance shut down | L–M | H | Preflight detects ELF change; no off-chain keeper needed; monitor program; don't depend on team | Authority can patch any slot |
| Token behavior: legacy SPL Token xSTEP/STEP standard; no freeze authority, no transfer fee/rebase; ATA rent rule | L | L | Verified mints/decimals/freeze; preflight checks vault/incinerator; simulateTransaction before send | None beyond market liquidity |

- **Worst-case loss:** if tx fails/reverts, base fee ~5,000 lamports ($0.0003) plus optional priority; if succeeds but cannot exit, attacker holds 11,693.577707537 STEP (worth ~$1.05 on Raydium, but illiquid at size if pool moves) and paid 0.00203928 SOL rent ($0.12285, recoverable by close minus ~5,000 lamports). If funding from ETH treasury, 0.000394315 ETH ($0.62238) is converted into 0.002565 SOL, of which ~0.002059 SOL is used/locked and remaining ~0.0005 SOL stays. No leverage or principal at risk.

## 9. Execution package

- `broadcast/execute.py` — guarded read-only simulator/broadcaster with preflight (genesis, ProgramData tag/slot/authority/ELF sha256, mint/vault/incinerator ownership/balances, exactly-one incinerator account, zero system accounts, nested ATA absent, expected payout), optional ATA create + `unstake` instruction, dry-run `simulateTransaction` verification of credited payout, broadcast guard.
- `broadcast/run.sh` — default `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES` and key env.
- `broadcast/submit.sh` — guarded broadcast wrapper.
- `broadcast/unsigned_tx.json` — instruction spec, discriminator, data hex, accounts.
- `broadcast/README.md` — commands, env names, expected output, abort conditions, explorer links, private/ordering route, rollback/exit plan.

Exact commands:

```bash
cd execution-campaign/reports/EX-415-step-finance-incinerator-unstake/broadcast
export SOLANA_RPC_URL=https://api.mainnet-beta.solana.com
./run.sh --dry-run
# For broadcast only after explicit decision (NO-GO economics):
# export SOLANA_KEYPAIR_PATH=/path/to/keypair.json  (or SOLANA_PRIVATE_KEY from env)
# export CONFIRM_BROADCAST=YES
# ./run.sh --broadcast     (or ./submit.sh)
```

- Expected dry-run output: `"ok": true`, `"err": null`, `"fee_lamports": 10000`, `"units_consumed": 56541`, pre sink xSTEP `7273527487618`, vault STEP `44858027233438673`; post sink xSTEP `0`, vault STEP `44846333655731136`, attacker STEP ATA `11693577707537`.
- Preflight/abort: wrong genesis; ProgramData/authority/ELF mismatch; sink/vault/account mismatch; sink amount 0; unexpected incinerator/system accounts; simulation error or credited != expected payout.
- Simulation evidence: `evidence/simulation_fresh.json`, `evidence/broadcast_dryrun.log`.
- Private/ordering: no private mempool; direct/own RPC/TPU via `SOLANA_RPC_URL`, atomic tx; explorer `https://solscan.io/tx/<signature>`.
- Rollback/exit: tx atomic — any failure reverts ATA create + burn + transfer, loss base fee only; if copycat burned sink first, preflight aborts; after success swap STEP→USDC via Jupiter (quote route Raydium, 1.050177 USDC at slot 487,693,483), close ATA to reclaim 0.00203928 SOL. Repatriation SOL→ETH is uneconomic (fixed cost > gross) → NO-GO.

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The exploit is live and reproducible (fresh `simulateTransaction` at slot 487,693,256, err=null; ELF hash matches dossier; exactly one incinerator sink holding 7,273.527487618 xSTEP), but the decisive verified blocker is the **hard <$5 cap and one-shot nature**: maximum extraction is 11,693.577707537 STEP, live exit quote 1.050177 USDC, net $1.048972 after fees. There is no loop, epoch, referral, compound, or other time-accruing stream — burning the sink sets it to 0 and only 1 such account exists. To reach $5 would require STEP ≥ $0.000427585 (4.76× live) or ~4.76× more sink xSTEP (no other sink accounts). Repatriation via deBridge also costs more than the entire gross. **Expected net now $1.048972; max $1.048972; NO-GO.**

What would flip the verdict: STEP price rising ≥4.76× (to ~$0.000428) with persisted exit depth, or discovery of another incinerator/system-owned xSTEP balance or additional Step program sink with ≥$5 net; an airdrop/buyback/liquidity event could raise price but no such live mechanism exists. Do not broadcast at current economics. Residual caveats: upgrade authority can patch; Step Finance shut down; bridge quote fixed cost at tiny size; state slots differ slightly between account read (487,693,183) and simulation (487,693,256), all within minutes and consistent.

## 11. Evidence index

- `evidence/raw_solana_state.json` — genesis, slots (query 487,693,183 context), account infos for staking program/ProgramData (ELF sha/size/authority/deploy slot), STEP/xSTEP mints, vault, incinerator account, absent nested ATA, incinerator/system xSTEP account lists, token-vesting filter counts, sibling program metadata.
- `evidence/simulation_fresh.json` — full fresh `simulateTransaction` result (slot 487,693,256, err null, fee 10,000, units 56,541, pre/post balances, logs).
- `evidence/broadcast_dryrun.log` — execute.py dry-run JSON output; `broadcast_dryrun.err` retry log (RPC 429 retries).
- `evidence/exit_liquidity.json` — DexScreener/GeckoTerminal raw pools (Raydium $21,381, Orca $1,717, etc.), Jupiter STEP→USDC and STEP→SOL quotes at slot 487,693,483.
- `evidence/prices.json` — DefiLlama STEP ($0.0000897347, timestamp 1798603680) and SOL ($60.2397, timestamp 1798611910).
- `evidence/bridge_routes.json` — deBridge DLN ETH→SOL quotes (0.0001/0.0002/0.0003/0.0005/0.002 ETH), SOL→ETH 0.02 SOL and exact 0.017440813 SOL quotes, fallbacks.
- `evidence/calculations.json` — gross/net/fees/min capital/repatriation arithmetic.
- `evidence/siblings_state.json` — sibling program account/programdata/authority/token account checks.
- `evidence/siblings_overlap.json` — sibling table, sink checks, overlap check.
- `evidence/negative_controls.json` — sink/account/hash checks.
- `evidence/collect_solana_state.py` — read-only collector script.
- `UNVERIFIED`: none material. Token-vesting 0 STEP accounts verified via memcmp offset 32 filter; full 37,793 account enumeration not repeated (filter returned 0). Bridge quote rates are live point-in-time deBridge quotes; small-size SOL→ETH fixed cost may vary.
