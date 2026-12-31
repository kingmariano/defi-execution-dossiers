# EX-345 — ElysPump V2 — Elysium

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:42:31Z / Elysium block 33376030
**Dossier:** `extractables/executable_now/EX-345-elyspump-v2-zero-float-holder-reward-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The ElysPump V2 zero-float holder-reward capture is **still live and deterministic** at fresh
pin 33376030: 12 zero-eligible V2 tokens have pending holder rewards/undistributed dust that an
unprivileged actor captures by buying exactly `1e18` raw tokens through the official v4
PoolManager and calling `token.claim()`. However the **complete live on-chain value is tiny**:
measured on a fresh fork, the 12-token batch claims `4,389,535,047,855,818` wei HYPE
(`0.0043895 HYPE`) for `367,254,051,628` wei (`0.000000367 HYPE`) buy spend = `0.00438917 HYPE`
gross. Including the required attacker/runner deployment gas (**5,309,418 total tx gas** at
pinned base fee 500,050,000 wei = `0.00265497 HYPE`), **net = 0.00173419 HYPE = $0.114** at
HYPE $65.75 (and negative at base fee ≥1 gwei). Worse, `0.001734 HYPE` is below the Synthra
exit minimum of `0.01 HYPE` and fixed HyperEVM→Ethereum bridge cost, so **realizable net after
exit is $0.00**. No live accruing stream exists (35.8 h later all 326 token states and launch
count are byte-identical; self-trading loses money). **NO-GO: net < $5 and no economic exit.**

## 1. Dossier re-derivation against live state

- **Chain/pin:** Elysium chainId **99901**, fresh pin **33376030**, hash
  `0x1bf869b09745cf562db7a93f2a861ee74f4851e83e89959d70283e25844b9fae`,
  timestamp `1798600661` = 2026-12-30T03:17:41Z, base fee `500,050,000` wei
  (`evidence/pin_header_33376030.json`, `evidence/code_and_launch.json`).
- **Code:** V2 hook `0xe11CaFA5901B0aaB51eB78251488400f9e4320Cc` = 22,083 bytes, keccak
  `0xe092fe7f04001d4a23e8a3d50b1afbde84ea3abfc2d48da2e96d3cd4f947fee3` (matches dossier);
  PoolManager `0x5fb015a49f5b35073f9Ce01C2aDb287A75F89600` = 24,009 bytes, keccak
  `0xaac49acb10c57097b4926825b0cdf465f3c4037f9b20fe321924d19f89ac5a0c`;
  `launchCount()` = `0x146` = **326** (unchanged). All 326 token runtimes/state were re-read via
  Multicall3 at the pin (`evidence/v2_all_token_state_pin_33376030.json`).
- **Bug re-derived in deployed code + harness:** `ElysPumpV2Hook.beforeSwap/afterSwap` credits
  fee buckets `platform / receiver / holder / buyback`; `holderPending(token)` is flushed by
  `token.claim()` → `hook.flush(token)` → `notifyReward`; launch token `eligibleSupply()` excludes
  hook/PoolManager/`DEAD`, is 0 while all supply sits in the hook-owned v4 pool; `notifyReward`
  only distributes when `eligibleSupply()>=1e18`, otherwise it accumulates in `undistributed()`.
  No minimum holding duration/cap. Re-read dossier harness files:
  `research/.../wave_47/work/elyspump-v2/fuzz/{src/Attacker.sol,src/Interfaces.sol,test/ElyspumpV2Exploit.t.sol,test/BatchZeroFloat.t.sol}`
  and `evidence/poc_local.log`, `evidence/v2_all_token_state.json`, `recon/{C2,D,event_summary}.json`.
  Our fresh fork harness `broadcast/test/Fork.t.sol` reproduces exact claimed amount and adds
  the previously-omitted deployment gas (`evidence/fork_test_deploy_and_batch.log`).
- **Live state:** 322 native-HYPE tokens + 4 KNTQ tokens; **237** native tokens have
  `eligibleSupply()==0`; total zero-eligible pending = `4,500,437,080,799,065` wei HYPE
  (`0.0045004 HYPE`) + undistributed `417,200,000,000,000` wei (`0.0004172 HYPE`). Only 12
  tokens have pending/undistributed above the per-token profitability threshold
  (`evidence/v2_scan_summary.json`, `evidence/economics.json`).
- **V3 sibling scan:** hook `0xbacf71bf02b8cfe171853c5ec4a060ba2ac1e0cc`, `launchCount=1088`,
  total `holderPending = 36,858,206,360,075` wei (`0.0000368582 HYPE`), `undistributed=0`, low
  eligible pending `17,333,748,351,648` wei (`0.0000173337 HYPE`) — dust, not profitable
  (`evidence/v3_scan_summary.json`).

**Dossier difference table**

| Item | Dossier (block 32774000, 2026-12-28) | Live (block 33376030, 2026-12-30) | Difference |
|---|---|---|---|
| Launch count / token states | 326 launches; 12-token pending table | exact same 326 and exact same pending/undistributed values | none; 35.8 h no new launches/fees |
| Hook/PM codehash | `0xe092fe7f...fee3` / matches | exact same live codehashes and sizes | unchanged |
| Batch claim / buy spend | `4,389,535,047,855,818` / `367,254,051,628` wei | identical | none |
| Gas accounting | 4,163,834 batch-only gas + 21k intrinsic; net `0.002294449 HYPE` = **$0.1582** @ HYPE $68.965 | deployment required: 5,203,190 exec + 106,228 intrinsic/calldata = **5,309,418 gas**; net `0.001734193 HYPE` = **$0.114** @ HYPE $65.75 | dossier **omitted Attacker deployment gas** and used higher HYPE price; live net ~28% lower |
| Exit | not modeled; implies cash = $0.16 | 0.001734 HYPE < Synthra `min 0.01 HYPE` (2% fee) and < fixed bridge/gas; **realizable $0** | dossier omitted mandatory exit minimum/fixed cost |
| V3 | total `3.686e-5` HYPE, low eligible `1.733e-5` | `3.68582e-5` / `1.73337e-5` HYPE, zero undistributed | exact match within rounding |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Elysium:** Ethereum → HyperEVM (chain 999) via Relay/Symbiosis (`step.exchange`
  verified in EX-48: 0.7073 ETH → 16.25 HYPE, ~0.46% fee, ~2 s; fallbacks LiFi/deBridge/
  Symbiosis/Hyperliquid), then HyperEVM official Inbox
  `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff` `depositEth()` payable (verified code 2,242 B
  on HyperEVM 999; ~1–3 min, retryable valid 7 days; use own EOA to avoid alias). HYPE is
  native gas on both HyperEVM and Elysium. Practical minimum funding is **~$0.5–2**, already
  above the $0.114 on-chain net.
- **Elysium → ETH:** Synthra `ElysiumExitGateway` `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638`
  (Elysium code exists, 7,067 B) instant exit `exit(recipient,true,gross)`: **2% fee, min
  0.01 HYPE**, max 3 HYPE/exit, 10 HYPE/24h, ~1 min, 1-of-1 ISM (unaudited). Regular Orbit
  withdrawal: 0.3%, challenge 483,840 HyperEVM blocks (~5.6 d). Our net `0.001734 HYPE` is
  **5.8× below the instant minimum** and cannot pay fixed HyperEVM→Ethereum gas/bridge
  (~$0.3–0.6); fallback Hyperliquid HYPE→USDC withdrawal is $1 flat. **Net repatriated value
  = $0.00** (realizable), not the $0.114 on-chain mark.
- **Gas-token acquisition:** HYPE is acquired by the same ETH→HyperEVM→Elysium bridge; no
  separate swap needed. At pinned 0.50005 gwei and 5,309,418 gas = `0.002655 HYPE` (~$0.175).

## 3. Private mempool / front-running

- **EVM:** Elysium is an Orbit L3 with a single sequencer and **no public mempool**
  (no Flashbots/MEV Blocker/bloXroute/Merkle/Titan; no privileged lanes; priority-fee ordering
  within a block). Submit the single atomic create tx directly to the sequencer RPC with a
  priority tip; do not split deploy and attack.
- **Copycat analysis:** pending tx is not publicly visible, but a searcher/sequencer seeing the
  payload could reorder an identical transaction in the same block. The 12-token claim is
  first-come: after our tx `holderPending` is zeroed and `eligibleSupply=1e18`, so a copycat
  gets nothing. Worst-case loss is gas (~$0.175) + funding (~$1); no principal beyond gas.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **unnecessary** — required capital is `367,254,051,628`
   wei HYPE buy spend (`0.000000367 HYPE`, $0.000024) + gas `0.002655 HYPE` ($0.175) = ~$0.175,
   far below the $500 budget. We also verified no Aave V3 / Balancer V2 / Morpho / Euler /
   Uniswap V3 flash lender on Elysium (chain 99901, no verified lender); v4 PoolManager
   `unlock` is flash accounting requiring native settlement, not a lender (no free HYPE). A
   flashloan fee would exceed the $0.114 net even if a lender existed.
2. **Acquisition-only flashloan:** not applicable — the only acquired asset is tiny HYPE for
   exact-out buys/gas; acquisition is funded from the attacker's own balance; borrowing
   would cost more than the $0.000024 buy spend.
3. **LP/receipt/PT token flashloan:** none exists/needed; the claim is a function of the
   caller's purchased token balance, not an LP/receipt token; no lender/market for these v4
   launch tokens.
4. **Flashloan + collateralized loop:** no lending market/collateral for the 12 dust tokens;
   no loop.
5. **Cross-chain / non-atomic variant:** no advantage; the exploit is atomic and small; a
   bridge only adds fixed cost.
6. **Final determination:** **unnecessary** (capital is dust: `~$0.175` total on-chain, exact
   numbers above; gas cost exceeds net at base fee ≥1 gwei). `flashloan_feasible=false`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** on-chain requires `0.002655 HYPE` gas + `0.000000367 HYPE` buy spend =
  `0.0026554 HYPE` = **$0.1746** at $65.75; plus funding from ETH via HyperEVM→Elysium bridge
  (fixed ~$0.5–1.0) → all-in minimum **~$1.00** (`min_capital_usd=1.0`), well under $500
  (no shortfall).
- **Loopability / time accrual:** **not a live repeatable stream.** We compared the exact 326
  token states 35.8 h after the dossier pin: **all pending/undistributed values unchanged**,
  `launchCount` still 326, no new launches, no new fees. All zero-eligible native pending totals
  only `0.0045004 HYPE + 0.0004172 undistributed = 0.0049176 HYPE` (~$0.323 at $65.75); the next
  token after the 12 (`fun`, `0x47578e...d4fd`) has only `0.00008337 HYPE` pending vs ~0.00019
  HYPE per-token gas → negative. Future accrual requires third-party trading/new launches;
  self-trading pays 2% buy fee (+ sell fee) split into platform/receiver/holder/buyback buckets
  and buyback is not captured (`currentBuyFeeBps=200`, `buybackPending` accumulates separately),
  so it is loss-making and cannot be manufactured permissionlessly. The 12-token batch is
  one-shot; after claim each token has `eligibleSupply=1e18` and attacker owns all of it, so
  subsequent `claim()` yields only tiny pro-rata future fees (entry cost fixed ~3e10 wei/token
  plus gas > share). Stop condition: all 12 claims done; repeat yields $0.
  For completeness, even the full `0.0049176 HYPE` zero-eligible pool is only **$0.323** gross,
  before gas, and cannot reach $5 now or via any observed time decay/stream.

## 6. Maximum profit and siblings

- **Optimized size:** on-chain fork shows 12 tokens are exactly the positive-net set; including
  deploy gas net = **0.00173419 HYPE = $0.114** at pinned base fee. At 0.6 gwei $0.078; at
  1.0 gwei −$0.060; at 2.0 gwei −$0.405 (`evidence/economics.json`). **Max realizable = $0.00**
  after exit minimum.
- **Arithmetic:** claim `4,389,535,047,855,818` − buy `367,254,051,628` =
  `4,389,167,793,804,190` wei gross; gas `5,309,418 × 500,050,000` =
  `2,654,974,470,900,000` wei = `0.0026549745 HYPE`; net `1,734,193,322,904,190` wei =
  `0.0017341933 HYPE` × $65.75 = **$0.1140**.

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| ElysPump V2 hook (12-token zero-float batch) | Elysium | `0xe11CaFA5901B0aaB51eB78251488400f9e4320Cc` | 326 launches; 12 targets pending 0.004389 HYPE | **$0.114 on-chain / $0 realizable** | LIVE; fork-verified at 33376030 | `evidence/fork_test_deploy_and_batch.log`, `evidence/economics.json` |
| ElysPump V3 hook (`0xbacf71...0cc`, official PM `0xe2e105...`) | Elysium | `0xbacf71bf02b8cfe171853c5ec4a060ba2ac1e0cc` | 1,088 launches; total pending 0.00003686 HYPE | $0 (below gas) | LIVE; scanned 1088 tokens at pin | `evidence/v3_scan_summary.json` |
| V2 KNTQ-quote tokens (4) | Elysium | `0xfe7cf2...84da` etc. | zero-eligible Hypercat has 0 pending; others have huge eligible supply (1.48e25 / 2.84e23) | $0 | zero-eligible dust only | `evidence/v2_scan_summary.json` |
| Boxa V2/V4/V1 (same chain, different protocol) | Elysium | hooks `0xBCc1...`, `0xB3E2...`, etc. | separate Boxa bug, covered by EX-48 and EX-355 | $0 here (no overlap) | do not double count | `pocs/INDEX.csv`, EX-48/EX-355 reports |
| Other networks / ElysPump deployments | — | no other chain deployment found in recon/docs | — | $0 | only Elysium | `recon/C2.json` |

- **Duplicates/overlaps:** `pocs/INDEX.csv` contains EX-345 only for ElysPump V2; EX-48 (Boxa V1)
  and EX-355 (Boxa V2) are separate protocols/targets on Elysium. No other EX dossier targets
  `0xe11CaFA...20Cc`; no duplicate GO created. V3 is a genuine sibling but dust.

## 7. Timing, locks and maturity

- **Gate:** none permissionless beyond gas; `claim()` immediately flushes pending and pays the
  sole eligible holder (the buyer). No epoch/oracle/keeper/wait/victim.
- **Locks:** none; `maturity_days=0`, `maturity_date=""`. T0 = fund gas (ETH→HyperEVM→Elysium),
  T0+~2 min deploy+attack one atomic tx, 1–3 blocks (~1 s each) receipt; exit impossible
  economically (would need accumulate >0.01 HYPE, not available in one shot).
- **Calendar:** T0 preflight (all 326 states, codehashes, recipient, gas≤0.8 gwei) → send atomic
  create tx → receive ≤0.001734 HYPE net on-chain → **stop, do not attempt exit** (below
  Synthra 0.01 HYPE min and fixed bridge cost). Any new launch/trading stream would need
  monitoring for weeks and is not guaranteed; even all zero-eligible pending is $0.323 < $5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hook/token upgrade/pause or fee-receiver change; `flush/claim` reverts if accounting changed | L | M | Codehash checks for hook/PM/tokens + live `eligibleSupply()==0` + pending floor in script; abort on mismatch; atomic revert loses only gas | Low |
| Market: no buyer/exit; HYPE price or base fee rises; Synthra min 0.01 HYPE > proceeds | H | M | Already NO-GO; if attempted, cap gas ≤0.8 gwei, do not fund more than ~$1, treat as dust/optional | High (exit impossible at size) |
| Execution: base fee ≥1 gwei makes net negative; RPC/sequencer failure; nonce/ordering | M | L | Preflight gas price; single atomic tx; private direct RPC; gas cap in `unsigned_txs.json`; worst loss ~$0.175–$1 | Low/Medium |
| MEV/front-running: sequencer/copycat takes same 12 claims; no public mempool | L | M | Single atomic create tx; priority tip; copycat only wins if ordered ahead; no principal beyond gas | Medium |
| Bridge: HyperEVM→Elysium retryable delay/failure, address aliasing, Synthra unaudited 1-of-1 ISM/caps | M | L | Use EOA not contract; verify Inbox code; fallback Relay/Symbiosis/Hyperliquid; do not rely on exit | Medium |
| Regulatory/legal: token/claim is a micro-dust MEV-like sweep, no securities/vesting; sanctions screening not relevant at dust | L | L | None needed; keep size dust | Low |
| Counterparty/admin: hook owner `0x892E...68d5` can change fee receiver/pause/owner; launch tokens owner feeReceiver | M | L | Codehash/pending preflight; value is dust; admin has no incentive | Low |

**Worst-case loss:** funding ~$1.00 + gas 0.002655 HYPE ($0.175) if net zero; absolute worst if
base fee spikes to 2 gwei gas $0.70 → loss ~$1.5. No locked principal beyond gas/swap spend;
all txs atomic. Upside capped at $0.114 on-chain (and $0 realizable after exit).

## 9. Execution package

- `broadcast/src/ElyspumpExploit.sol` — `ElyspumpAttacker` + `ElyspumpRunner` (atomic constructor
  attack, forwards HYPE to recipient; token dust stays in helper).
- `broadcast/script/Attack.s.sol` — Foundry script enforcing chain 99901, exact hook/PM/token
  codehashes, `eligibleSupply()<1e18`, pending floors, non-zero recipient; env `PRIVATE_KEY` and
  `RECIPIENT`; `vm.startBroadcast`.
- `broadcast/test/Fork.t.sol` — fork at 33376030; two tests pass (`evidence/fork_test_deploy_and_batch.log`);
  measures deploy+batch = 5,203,190 exec gas and claims exact 4,389,535,047,855,818 wei.
- `broadcast/targets.json`, `broadcast/unsigned_txs.json` — 12 targets and unsigned create tx
  data (placeholder recipient `0x...dEaD`; regenerate).
- `broadcast/run.sh`, `submit.sh`, `README.md` — guarded dry-run default; broadcast only with
  `CONFIRM_BROADCAST=YES`; exact commands/addresses/abort conditions/explorer links/private
  mempool route/rollback plan.
- Commands: `cd broadcast && ./run.sh` (dry-run, no broadcast); `CONFIRM_BROADCAST=YES ./submit.sh`
  only after reviewing. Setup env names: `PRIVATE_KEY`, `RPC_URL`, `RECIPIENT` (values never
  written to files). Simulation evidence: `evidence/fork_test_deploy_and_batch.log`.
- **Rollback/exit:** if constructor reverts, no state changes (gas only). If it succeeds, stop:
  proceeds are already at `RECIPIENT`; attempting to bridge out loses money vs Synthra 0.01 HYPE
  minimum. Token dust in helper is not sold.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers: (1) live fork-measured on-chain net after the
mandatory deployment gas is **0.001734 HYPE = $0.114**, >40× below the $5 floor; (2) realizable
value after exit is **$0** because 0.001734 HYPE < Synthra instant exit minimum 0.01 HYPE and
below fixed HyperEVM→ETH bridge/gas; (3) no time-accruing stream — all 326 token states and
launch count unchanged over 35.8 h, all zero-eligible pending is only $0.323 gross, and
self-trading cannot manufacture profit. What would change the verdict: third-party trading/new
launches accumulating ≥~0.077 HYPE of capturable holderPending on zero-float tokens (or a
zero-fee bridge/exit enabling the 0.001734 HYPE to clear $5 after costs — still far below $5
unless pending grows ≥~45×), or a different mechanism allowing capture of `buybackPending`
(0.007? per tokens) / KNTQ rewards at scale, none currently present.

## 11. Evidence index

- `evidence/pin_header_33376030.json`, `evidence/code_and_launch.json` — block hash/time/base
  fee, chainId 99901, hook/PM gateway codehashes, launchCount.
- `evidence/v2_all_token_state_pin_33376030.json` — raw 326-token Multicall3 scan at pin
  (eligibleSupply, undistributed, totalRewards, rewardCurrency, hook, holderPending,
  buybackPending, symbol).
- `evidence/v2_scan_summary.json`, `evidence/v3_scan_summary.json` — summaries and 12-token
  batch; V3 1,088-token scan.
- `evidence/fork_test_deploy_and_batch.log` — Foundry fork at 33376030: deploy+batch gas
  5,203,190, claimed 4,389,535,047,855,818, claimed/recipient checks.
- `evidence/economics.json` — exact gas/intrinsic arithmetic, HYPE price, basefee
  sensitivity, time-accrual check, dossier reconciliation, flashloan hypotheses, min capital.
- `evidence/fee_params_pin.json` — currentBuyFeeBps=200, pending/total fees, token state.
- `evidence/hyperevm_inbox_and_route.json`, `evidence/prices_live.json` — cross-chain route
  contract checks and live prices.
- `UNVERIFIED`: exact current Relay/Symbiosis/step.exchange quote at execution (not captured;
  route verified previously in EX-48; fixed cost >$0.114 regardless); exact Synthra reserve
  state (gateway code exists; min/fee from EX-48 live evidence); no other Elysium DEX to sell
  token dust. None affects the NO-GO (already $0.114 on-chain, $0.323 all zero-eligible dust).
