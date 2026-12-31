# EX-380 — UniDerp — Unichain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:25:57Z / Unichain block 67856398
**Dossier:** `extractables/conditional/EX-380-uniderp-fake-auction-migrate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

UniDerp's current launcher (`0xb42B...`) still has the permissionless `launch` → fake-auction → `migrate` path: a caller can pay the 0.00069 ETH deployFee, register an attacker-controlled factory/auction whose `currencyRaised()`/`clearingPrice()` are trusted, and make the launcher spend its own ETH as Uniswap v4 liquidity at attacker-influenced price. The bug is real and reproduced on a fresh fork, but the launcher's live ETH balance at block 67856398 is only **901,111,808 wei** (0.000000000901 ETH). The path succeeds and pays the attacker **883,089,571 wei** gross = `floor(0.98 × 901,111,808)`, which is far below the **690,000,000,000,000 wei** deployFee. Net before gas is **-689,116,910,429 wei** (-0.0006891169 ETH, **-$1.0958** at ETH $1,570.34); all-in including gas/L1 and a $0.15 Ethereum→Unichain funding reserve is **-$1.2458**. Maximum profit now is **$0**. The bug is not fixed, but the extractable value is already gone and no launch fees have accrued for ~39.34 days; this is a **NO-GO**.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Unichain chainId 130; fresh pin block **67856398**, hash `0xd9647b1f8f7521fbba4632cd55c9b669fe845770495bdaa0e2fb90cd444bd2eb`, timestamp 1798604757 (2026-12-30T04:25:57Z). Dossier pin was 67747622; state is unchanged between pins for the launcher.
- **Launcher proxy** `0xb42B41140d921b621246016eC0ecb8dbE3216948`: 855 bytes; EIP-1967 implementation slot `0x1b2bad098d6d54c58ac67be2b7ded59c87ffd260` (22,311 bytes). `deployFee()` = **690,000,000,000,000 wei**; `hooks()` = `0x782d2a5624cfac246fd8f001ccd4d7582a0b8444`; `teamRecipient()` = `0xb27561ddf899fbb868418f8ac668925ba0befa83`; `version()` = 5; admin slot zero. Code hashes and size match dossier.
- **Bug path in deployed code** (decompiled `research/.../recon/heimdall_launcher/decompiled.sol`): selector `0x87252692` launch requires `msg.value == deployFee` (`"invalid fee"`) and accepts arbitrary factory/auction arguments; selector `0xce5494bb` `migrate(address arg0)` checks only that `storage_map_a[arg0]` has code, calls `sweepCurrency()`/`sweepUnsoldTokens()`, then trusts `currencyRaised()` and `clearingPrice()` staticcalls from the attacker auction and spends the launcher's ETH into Uniswap v4 PoolManager (`0x1F98400000000000000000000000000000000004`). No role check, no canonical allowlist, no check that currency/token/price corresponds to real funds.
- **Live state raw values** (`evidence/raw_state_unichain_block_67856398.json`): launcher ETH **901,111,808 wei**; launcher e7ca (`0xE7CAc5Aa0eF1bFa66315Cb740db4Fd3F327eA338`, "DONCCA", 18 decimals, total supply 100B) balance **30,000,000,000,000,000,000,000,000,000 raw** (30B); launcher c36f (`0xC36F9fB7bEefcf44F4cc6578F24367aDB3d53466`, "AAAA/BBBB" mock, 18 decimals, supply 100B) balance **29,999,999,999,999,999,999,551,777,773 raw** (~30B). Both tokens have **no DexScreener pairs** (`pairs: null`); no observable DEX exit, so realizable value is $0.
- **Fork re-derivation** (`evidence/UniDerpFork.t.sol`, `evidence/fork_test_output.log`):
  - Current fork at 67856398 with exact deployFee: launcher before 901,111,808 wei; helper deploys with exact historical creation bytecode; attacker gross proceeds **883,089,571 wei**; launcher ends 1,520,107,520 wei (a PoolManager refund raises it); net after deployFee **-689,116,910,429 wei**. Test asserts `gross < deployFee`.
  - Historical replay at 64457529: launcher 191,820,000,000,000,000 → 901,111,808 wei; gross 187,983,600,000,000,000 wei; launcher loss 191,819,999,098,888,192 wei; matches dossier.
  - Synthetic balances 0.004 ETH and 0.01 ETH at the current fork produce gross 0.00392 ETH and 0.0098 ETH exactly, proving `gross = floor(0.98 × launcher pre-balance)` and that the deployFee is not part of gross. Break-even launcher balance is **0.0007120263 ETH**; net ≥$5 needs **0.0039610298 ETH** (balance after 6 new 0.00069 ETH launches ≈0.00414 ETH).
  - Patched-recipient test: replacing the last 20 bytes of creation bytecode with `0x...bEEF` and deploying via a factory on the historical fork sends the exact 187,983,600,000,000,000 wei gross to the patched recipient; confirms the generic exploit construction in `broadcast/`.
- **Historical transaction:** `0x86bb7b321eb8677eb95fe469ac510eb663e4924659587adba5564c4c5f529654` at block 64457530, creation from `0x04b078...` nonce 0 with value 690,000,000,000,000 wei, input 4,793 bytes (`exploit_creation.hex`), gasUsed 4,962,923, effectiveGasPrice 4,127,659 wei, contractAddress `0x0a1b8cfc...`. The creation bytecode constructor args are `(launcher 0xb42B..., attacker/recipient 0x04b0...)`.

**Difference table (dossier vs live):**

| Item | Dossier claim | Live at fresh pin 67856398 | Difference |
|---|---|---|---|
| Launcher ETH balance | 901,111,808 wei at pin 67747622 | **901,111,808 wei** | unchanged |
| deployFee | 690,000,000,000,000 wei | **690,000,000,000,000 wei** | unchanged |
| Implementation/hook | 0x1b2bad..., 0x782d... | same; code hashes/sizes match | unchanged |
| Historical exploit result | 187,983,600,000,000,000 wei gross; post 901,111,808 | replay exact | confirmed |
| Repeat profitability | "negative until fees accumulate" (not quantified) | **net -689,116,910,429 wei (-$1.0958 before gas)**; gross = 0.98×balance | quantified; materially negative now |
| Fee accumulation since exploit | "whenever launcher accrues" | balance unchanged for 3,398,868 s (39.34 days) since block 64457530; no launches | no live accrue stream |
| Sibling old launchers | "old launcher/referral/hook families all mapped"; not mentioned value | 4 old proxies hold **0.00759 ETH** total (0x505e 0.00276, 0x1392 0.00207, 0x56c3 0.00138, 0xe3bf 0.00138) but are not vulnerable (no migrate selector; admin-only withdrawETH) | dossier missed their balances; still $0 extractable |
| Launcher tokens | "unpriced; not part of ETH profit" | 30B DONCCA + 29.999999999955B mock AAAA/BBBB; no DexScreener pairs, realizable $0 | confirmed $0 |
| Base / other chains | zero code | Base zero code at checked addresses | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Unichain:** OP Stack canonical bridge. Ethereum `L1StandardBridgeProxy` **`0x81014F44b0a345033bB2b3B21C7a1A308B35fEeA`** (addresses from live Superchain registry) → Unichain L2 predeploy `0x4200000000000000000000000000000000000010`; `OptimismPortalProxy` `0x0bd48f6B86a26D3a217d0Fa6FfE2B491B956A7a2`; asset native ETH; L1 gas ~$0.10–0.30 at live ~0.78 gwei + ~$0.001 L2 gas; ETA ~1–5 minutes; practical minimum to attempt ≈0.00071 ETH (~$1.12); failure modes L1 congestion/reorg/sequencer outage. Fallback: Relay/Across fast bridge (live quote UNVERIFIED) or CEX withdrawal of ETH to Unichain. Gas token is ETH on Unichain — funded by the same bridge.
- **Unichain → Ethereum:** native ETH via L2StandardBridge predeploy `0x4200...0010` → Ethereum `OptimismPortalProxy` `0x0bd48f6B86a26D3a217d0Fa6FfE2B491B956A7a2`; canonical withdrawal has a **7-day challenge period**, L1 finalization gas ~$0.10–0.50. Fast fallback: Relay/Across (minutes, fee 0.1–1%, UNVERIFIED). At current state there is no positive balance to repatriate; an attempt leaves the attacker with ~0 ETH minus ~$1.25.
- **Net repatriated value:** $0. Maximum extractable at current state is $0; expected all-in loss if attempted is -$1.2458 (deployFee $1.0835 + gas/L1 $0.0122 + $0.15 funding reserve).

## 3. Private mempool / front-running

Unichain is an OP Stack L2 with a centralized sequencer; no canonical Flashbots Protect/MEV Blocker/builder relay was verified for Unichain. Use the direct sequencer RPC `https://mainnet-sequencer.unichain.org` or public `https://mainnet.unichain.org` and submit a single atomic transaction. A copycat/front-runner sees the same creation bytecode and could replay it, but at current state copying only loses ~$1.10 (they pay the same 0.00069 ETH deployFee and receive 883,089,571 wei), so there is no positive-value MEV to steal. If the launcher later accrues ≥~0.004 ETH, the path becomes profitable and atomic; a searcher could copy the call, so use a private/sequencer route (if made available) and submit only after re-running the fork preflight. No transaction was submitted in this work.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (ETH):** The only required capital is the deployFee 690,000,000,000,000 wei (~$1.08), which is dust under the $500 budget. More decisively, the exploit's gross proceeds at current state are **883,089,571 wei**, which cannot repay a 690,000,000,000,000 wei flashloan — shortfall **689,116,910,429 wei** before any fee. A flashloan therefore turns a -$1.09 loss into at least the same loss plus lender fee; it cannot create value. We did not rely on an unverified Unichain Aave deployment; the math proves non-repayment regardless of provider. (If a provider were used, Aave V3-style fee 5 bps on $1.08 = $0.00054; insufficient to change the sign.)
2. **Acquisition-only flashloan:** The exploit mints its own mock token `c36f` via the attacker's mock factory; no pre-existing token needs acquiring. Borrowing ETH to pay deployFee is the same non-repayable case above; no other asset acquisition exists.
3. **LP/receipt/PT token flashloan:** No external LP/receipt/PT token is needed; the launcher's own balance is the value source. The historical mock token and launcher-held tokens have no market. Not applicable and cannot repay >883,089,571 wei.
4. **Flashloan + collateralized loop:** A loop cannot manufacture launcher fees or increase the launcher balance; the exploit extracts 98% of a tiny balance and costs 690e12 wei. Loop net is negative; no collateralized source of launcher fees exists.
5. **Cross-chain / non-atomic variant:** Non-atomic funding from the attacker's own ETH wallet is possible but loses ~$1.25; no cross-chain borrow can make a 690e12 wei deployFee repayable from 883,089,571 wei proceeds.
6. **Final determination: unnecessary (capital is dust: deployFee $1.0835 < $500) and non-repayable from proceeds (shortfall 689,116,910,429 wei).** `flashloan_feasible=false`, fee $0; even a zero-fee flashloan does not flip the NO-GO.

## 5. Minimum capital and loopability

- **All-in minimum to attempt:** deployFee 0.00069 ETH = $1.0835 + gas/L1 (4,962,923 gas × 1.5 gwei + 341,438,309,187 wei L1 reference) = $0.0122 + Ethereum→Unichain funding reserve $0.15 = **$1.2458** (≤$500). Even a tiny capital base cannot be profitable because the gross recovery is only $0.0000014.
- **Expected net now:** **-$1.2458** all-in (on-chain attack net -$1.0958). Maximum profit now **$0**.
- **Loopability:** false, loops 0. The first successful exploit leaves the launcher with only ~901m–1.52e9 wei; balanced equation shows attacker loses the deployFee each attempt. New deployFee accrual from launches is the only way to grow balance, and no launches occurred in 39.34 days. To reach break-even requires launcher balance ≥ 0.0007120263 ETH (≈1.03 new launches from current dust); to reach ≥$5 net requires ≥0.0039610298 ETH (≈6 launches). There is no permissionless way to trigger launches or fee payments; the launchpad appears dead.

## 6. Maximum profit and siblings

- **Optimized size:** The launcher balance is fixed at 901,111,808 wei; gross = 883,089,571 wei; max extractable net = **$0** (actual net -$1.0958 before gas / -$1.2458 all-in). Increasing transaction size or reusing the historical mock auction does not help: `migrate` still spends only the launcher's own residual balance (901m wei); gas alone (~$0.012) exceeds that balance by ~10,000×. Launcher token balances have no observable exit liquidity (DexScreener null) → realizable $0.
- **Sibling table (from live state; full JSON in `evidence/sibling_checks.json`):**

| Target | Chain | Address | Balance / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Current launcher (this dossier) | Unichain | 0xb42B41140d921b621246016eC0ecb8dbE3216948 | 901,111,808 wei ETH (~$0.0000014) + 30B each DONCCA/mock (no market) | $0 (gross 883,089,571 wei < 690e12 deployFee) | LIVE bug, NO-GO | raw state, fork log |
| Old launcher proxy 1 (impl 0x970d...) | Unichain | 0x505e4baf3227d4b89c6a64b6a48e543c779b55ee | 2,760,000,000,000,000 wei (~$4.33) | $0 | No migrate selector; only role-gated withdrawETH (admin Safe) | raw state; h_impl_970d decompiled |
| Old launcher proxy 2 (impl 0x54a7...) | Unichain | 0x56c3de7b88ec1e159015e7b1bc42493aae36e949 | 1,380,000,000,000,000 wei (~$2.17) | $0 | No migrate selector; admin-only withdrawETH | raw state; h_impl_54a7 decompiled |
| Old launcher proxy 3 (impl 0xbadac...) | Unichain | 0x1392b12d07d441aec729375a5e7902c33e10933a | 2,070,000,000,000,000 wei (~$3.25) | $0 | Same older selector clade; admin-only withdrawETH | raw state; cast selectors |
| Old launcher proxy 4 (impl 0x9fc3...) | Unichain | 0xe3bf45c4455618dbedb215a1fdc543c40a82171a | 1,380,000,000,000,000 wei (~$2.17) | $0 | Same older selector clade; admin-only withdrawETH | raw state; cast selectors |
| Base deployments | Base | same addresses | 0 code | $0 | not deployed | raw state base_checks |
| Historical exploit helper/mock/token | Unichain | 0x0a1b..., 0xa6a2..., 0x0c4f..., 0xc36f... | mock token no market; no residual ETH | $0 | spent/exhausted | historical tx; DexScreener |

The total old-proxy ETH (0.00759 ETH ≈ $11.9) is admin-gated and not reachable via the `migrate` bug; no other launcher implementation with the vulnerable `migrate` selector exists among the 54 created contracts/38 code clusters checked (dossier recon) and no other chain has live code.

## 7. Timing, locks and maturity

- No gate: `launch`/`migrate` are permissionless at any time; the only “gate” is launcher ETH balance ≥ deployFee+profit. Current balance is far below deployFee; no time accrual has happened for 39.34 days and no live launch flow exists. Break-even requires additional fee inflow; ≥$5 net requires ~6 new launches at 0.00069 ETH, but the protocol is inactive and cannot be permissionlessly triggered.
- No lock/maturity. `maturity_days=0`, `maturity_date=""`.
- Dated calendar: not applicable (no execution scheduled); if monitoring, re-check launcher balance and event logs; only act if balance ≥0.0039610298 ETH and a fresh fork confirms positive net after gas.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: launcher implementation upgraded/fixed/guard added | L | M | Verify impl slot/code hash/deployFee/hooks at fresh block and fork-test before any action | Low; state currently unchanged |
| Smart contract: bug path changes/reverts on new launcher version | L | M | Fork replay each time; the 4 old proxies have no migrate selector | Low |
| Market/liquidity: launcher-held tokens have no observable exit | H | L | Valued at $0; do not count token balances | Current valuation $0 |
| Execution: Unichain gas/L1 fee > launcher balance | H | M | Gas ~$0.012 already exceeds 883,089,571 wei (≈$0.0000014) by ~10,000× | Decisive; NO-GO |
| MEV/front-running: copycat replays creation | M | L | Attack is negative EV; no positive value to steal; use direct sequencer if ever profitable | None at current state |
| Bridge: ETH→Unichain canonical bridge delay/failure; 7-day withdrawal | L | M | Fallback Relay/Across/CEX; $0 profit so don't bridge | Funding loss if attempted |
| Regulatory/legal: exploit of protocol fee custody, sanctions/KYC | L | M | Do not execute; no broadcast performed | None |
| Counterparty/admin: Safe owner can upgrade or change deployFee/hooks | L | H | Preflight code/hash/params; no admin role used | Bug may be patched later |
| Token behavior: mock token/factory edge cases | M | L | Historically proven; fork replay; no external token needed | Low |

**Worst-case loss:** if someone ignores the NO-GO and attempts the attack from Ethereum, they lose ~$1.25 (deployFee + gas/L1 + funding), plus any bridge fee; no locked collateral beyond that. If they also bridge more ETH than needed, up to the bridged amount is exposed to bridge/withdrawal delay.

## 9. Execution package

- `broadcast/README.md` — commands, addresses, env names, expected output, abort conditions, bridge/private-mempool routes, rollback.
- `broadcast/run.sh` — dry-run preflight only (no key read; refuses `CONFIRM_BROADCAST=YES`).
- `broadcast/submit.sh` — guarded broadcast; requires `CONFIRM_BROADCAST=YES`, `ALLOW_NEGATIVE_EV=YES`, `PRIVATE_KEY`, `RECEIVER` env names.
- `broadcast/script/EX380.s.sol` — Foundry script; reads `UNICHAIN_RPC`; preflights live launcher balance/`deployFee()`; default returns after emitting `Preflight`; `SIMULATE_ATTACK=YES ALLOW_NEGATIVE_EV=YES` locally simulates without broadcast; `vm.startBroadcast(pk)` only when confirmations set; patches creation bytecode recipient and deploys via `ExploitFactory`.
- `broadcast/exploit_creation.hex` — exact historical 4,793-byte creation bytecode; `broadcast/foundry.toml`; `broadcast/unsigned_tx.json` — direct creation template (replace placeholder recipient).
- **Exact dry-run command:**
  ```bash
  cd execution-campaign/reports/EX-380-uniderp-fake-auction-migrate/broadcast
  UNICHAIN_RPC=https://mainnet.unichain.org ./run.sh --dry-run
  ```
  Expected: `Preflight(chainId: 130, ..., launcherBalanceWei: 901111808, deployFeeWei: 690000000000000, grossProceedsAtCurrentBalanceWei: 883089571, ...)` and `Script ran successfully.`
- **Simulation evidence:** `evidence/broadcast_dry_run_preflight.log` (live preflight), `evidence/broadcast_simulate_attack.log` (local simulation receiverAfter 883,089,571 wei, launcherAfter 1,520,107,520 wei), `evidence/fork_test_output.log`, `evidence/patched_recipient_test.log`.
- **Private-mempool submission:** Unichain has no verified Flashbots/MEV-Blocker relay; if ever used after state changes, submit via direct sequencer RPC `https://mainnet-sequencer.unichain.org` or public RPC.
- **Rollback/exit:** no approvals/transfers; a failed create returns deployFee (only gas/L1 lost). No broadcast or signature was performed in this work.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — decisive verified blockers:**
1. Launcher live ETH **901,111,808 wei** at fresh pin 67856398 vs `deployFee` **690,000,000,000,000 wei**. Fork-replayed current-state exploit succeeds but pays attacker **883,089,571 wei** gross, net **-689,116,910,429 wei** (-0.0006891 ETH ≈ **-$1.0958**) before gas; all-in expected net **-$1.2458**. There is no positive extractable value now; max profit $0.
2. The launcher balance is identical to immediately post-historical-exploit (901,111,808 wei) for 3,398,868 seconds (**39.34 days**); no launch fees accrued. Break-even needs ≥0.0007120263 ETH and ≥$5 net needs ≥0.0039610298 ETH (≈6 new 0.00069 ETH launches); there is no permissionless way to manufacture launches/fees, and the launchpad is inactive.
3. Launcher-held tokens (30B DONCCA, 30B mock AAAA/BBBB) have no observable DEX market (`DexScreener pairs: null`); realizable value **$0**.
4. Four old launcher proxies holding 0.00759 ETH are not exploitable via this bug (no `migrate(address)`, admin-only `withdrawETH` with role held by Safe); Base has zero code; no other vulnerable sibling found.
5. Flashloan cannot help: at current state proceeds 883,089,571 wei < deployFee 690,000,000,000,000 wei by 689,116,910,429 wei (non-repayable even at zero fee); capital is dust ($1.24<$500).

**What would change the verdict:** launcher balance accruing to ≥0.00396103 ETH (≈6 new launches at 0.00069 ETH, or a new fee source), plus a fresh fork confirming gross = 0.98×balance yields net ≥$5 after gas/L1 and bridge; or the launcher acquiring a token balance with a real DEX market/exit that `migrate` can spend. If those occur, rerun preflight/fork and reclassify (capital <$500 → likely `executable_within_budget`).

**Residual caveats for parent:** old implementations `0xbadac38e...` and `0x9fc3a869...` not individually decompiled (selector clade + raw balance checked); no bridge quote API key; did not broadcast/sign/transfer; output folder cleaned of out/cache.

## 11. Evidence index

- `evidence/raw_state_unichain_block_67856398.json` — full live calls: block header, launcher balance/storage/code hashes, `deployFee`, `hooks`, `teamRecipient`, `version`, token metadata/balances, old proxy balances/impls, historical tx/receipt summary, DexScreener null responses, Base zero-code checks, ETH price.
- `evidence/calculations.json` — all arithmetic: gross 883,089,571 wei, net -689,116,910,429 wei, gas/L1, -$1.0958 / all-in -$1.2458, break-even 0.0007120263 ETH, ≥$5 threshold 0.0039610298 ETH, 6 launches needed, 39.34 days since exploit.
- `evidence/UniDerpFork.t.sol` + `evidence/fork_test_output.log` — Foundry fork tests at 67856398 and historical 64457529, synthetic balance slope, current-state negative-control; all 4 PASS.
- `evidence/patched_recipient_test.log` — proof creation bytecode recipient can be patched and factory-deployed.
- `evidence/exploit_creation.hex` — exact historical creation bytecode copy.
- `evidence/negative_controls.json`, `evidence/sibling_checks.json`, `evidence/duplicate_check.json`, `evidence/bridge_routes.json` — controls, siblings, INDEX/report duplicate checks, ETH<->Unichain routes/private mempool.
- `evidence/broadcast_dry_run_preflight.log`, `evidence/broadcast_simulate_attack.log` — live dry-run/simulation outputs.
- `evidence/source_notes.md`, `evidence/unverified.md` — decompiled-function citations and UNVERIFIED caveats.
