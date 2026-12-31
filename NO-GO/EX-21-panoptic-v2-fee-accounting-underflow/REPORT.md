# EX-21 — Panoptic V2 — Ethereum

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:28:23Z / Ethereum block `26682350`
**Dossier:** `extractables/conditional/EX-21-panoptic-v2-fee-accounting-underflow.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The unchecked-subtraction bug in `PanopticPoolV2._getPremia` is indeed still in the verified implementation
`0xfb2D…3268` and the pool is still guardian-locked at `safeMode == 3` at block `26682350` (CT0 85,152.725254
USDC, CT1 72.06742269777515438 WETH unchanged). But **there is no unprivileged execution path**: fresh
`dispatch` mints and third-party settlement of another holder's position both revert `StaleOracle()`
(`0x88cce429`); positions are internal per-account `s_positionBalance` claims with no transfer function;
`dispatchFrom` does not credit short legs to the caller and reverted `AccountInsolvent(0,4)`; the historical
attacker contract has 0 legs. A re-run of the dossier's C084 5-leg settlement under lock succeeded without
revert but **debited** 2.693203 USDC + 0.000553309 WETH of premium — the dossier PoC never measured a
payout. Unlock (`RiskEngineV2.unlockPool`) is `onlyGuardian` with no permissionless trigger or date; 39/39
value-bearing pools across Ethereum/Base/Robinhood are still locked. Expected net now = **$0.00**; a guarded
attempt burns ~$0.013 gas and reverts. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Panoptic V2, Ethereum mainnet chain id 1; pinned live block **26682350**,
  hash `0x531042eae2484461b597501df6ebf2e7ee97b1596a5b26fda434c676de9c1f88`, timestamp 1797899303.
- **Addresses and live code hashes:** pool beacon proxy `0x00000000000011a63e9aDe4C4983F3Da97D2ca9D`
  (691 bytes, `0x29fe5afc…4784`), beacon `0x000000000000B0EDEAEEEB30dD448DD4afdB9BAB`
  (`implementation() == 0x000000000000fb2D57fc55f94a69cFfD01d13268`), `PanopticPoolV2` impl `0xfb2D…3268`
  (24,576 bytes, `0x0bcd84a9…233e`, verified source `PanopticPoolV2`, solc 0.8.28 runs 133),
  `RiskEngineV2` impl `0xf69c…BB4` (24,262 bytes, `0x3d73c200…468f`), CT impl `0x1d9c…8A33`
  (21,611 bytes, `0x1d0e9fae…f1a1`), RiskEngine proxy `0xffE5…4c0`, beacon owner timelock `0x70C2…a6c`.
  CT0 `0xc8aA087fD264E23c007a121d0d56ecBd1D284E05` = USDC `0xA0b8…eB48`; CT1 `0x2970…5B2d` = WETH `0xC02a…6Cc2`.
- **Bug path in deployed code (verified source):**
  - `_getPremia` (~lines 2294–2320) wraps `(premiumAccumulatorsByLeg[leg][i] − s_options[owner][tokenId][leg].slot)` in `unchecked` before multiplying by liquidity / 2^64; a snapshot larger than the current accumulator underflows and can credit an inflated short premium via `_settleOptions`/`_settleBurn`.
  - Reachability requires an existing short leg owned by the caller and an inverted fee snapshot produced by dust swaps / direct SFPM pokes. `dispatch` lines 743–760: if `s_positionBalance[msg.sender][tokenId]` is zero (fresh sender / any third party), it enters `_mintOptions` and reverts `StaleOracle()` whenever `safeMode > 2`; only `msg.sender == owner` reaches `_settleOptions` for an existing tokenId.
  - `_updateSettlementPostBurn` short-leg gate: `if (commitLongSettledAndKeepOpen.leftSlot() == 0 || msg.sender == owner)`. In `dispatchFrom` (third-party caller, settlement) `msg.sender != owner`, so short-leg premia are skipped; only the owner can realize short-leg credit.
  - `RiskEngineV2` lines: `lockPool`/`unlockPool` are `onlyGuardian`; `safeMode` adds `lockMode` (guardian lock adds 3), so `safeMode == 3` blocks fresh mints (`>2`) and forces covered mints/burns (`>1`), but does not block owner settlement or withdrawals.
- **Live state reads (raw in `evidence/live_reads_ethereum.json`):**
  - `Pool.isSafeMode()` = **3**; beacon implementation = `0xfb2D…3268`; `CT0.totalAssets()` = `85152725254` raw = 85,152.725254 USDC; `CT1.totalAssets()` = `72067422697775154380` wei = 72.06742269777515438 WETH.
  - `numberOfLegs`: C084 `0xC084…3d89` = **5**; D4E2 `0xd4e2…9cd92` = **10**; 236D `0x236d…e4d18` = **6**; historical attacker `0x5714e9f17EA7660450F03F241574ef6D05940163` = **0**; dummy fresh sender = **0**; CT0/CT1 `maxWithdraw(dummy)=0`.
  - Historical tx `0x37499293…c45d` receipt status=1, block `26660515` (0x196cea3), gasUsed 7,260,385; not an existing attacker-owned position today.
- **Fork reproduction at block 26682350 (`evidence/fork_live_panoptic.log`, source `evidence/fork_tests_panoptic.sol`):**
  - fresh sender `dispatch` mint with valid pool tokenId → revert `0x88cce429` = `StaleOracle()`; third party `dispatch` with C084's 5 tokenIds/sizes → same `StaleOracle()` revert.
  - third-party `dispatchFrom` on C084 (same-length list) → revert `0xcdef092d` = `AccountInsolvent(0,4)`; attacker CT0/CT1 assets remain 0.
  - owner C084 (fork-funded with 1e9 USDC + 1000 WETH via `vm.store` setup only) settles its 5 legs under lock without revert, but `assetsOf` **decreases**: `delta0 = −2,693,203` raw USDC (−2.693203 USDC), `delta1 = −553,309,027,232,286` wei WETH (−0.000553309 WETH). No inflated premium credit at current state.
  - Thus the dossier's statement that the fork "proves the lock bypass / extraction path" only proves non-revert of owner settlement; it does **not** demonstrate profit or a fresh-attacker path.
- **Difference table:**

| Item | Dossier claim (pin 26678119) | Live observation (pin 26682350) | Difference / implication |
|---|---|---|---|
| Pinned block | 26678119 | 26682350 | +4,231 blocks (~14 h); fresh post-dossier state |
| `isSafeMode()` / impl hash | 3 / `0xfb2D…3268` | 3 / `0xfb2D…3268` (beacon unchanged) | Lock and vulnerable bytecode unchanged |
| CT0 / CT1 totalAssets | 85,152,725,254 / 72,067,422,697,775,154,380 | identical | Pool TVL still **$192,343.65** at ETH $1487.37; no drain since pin |
| Positions | C084 5; D4E2 8/10 active; 236D 4 active; historical attacker not stated | C084 5; D4E2 10; 236D 6; historical attacker **0**; dummy 0 | Leg counts differ for vaults; no attacker-owned legacy leg remains |
| Fork "proof" | dispatch C084 5 legs succeeds; claimed residual extraction for existing short leg owner | Settlement succeeds but **pays** −2.693203 USDC / −0.000553309 WETH; fresh mint/settle revert StaleOracle | Dossier measured non-revert, not profit; no unprivileged payout |
| Residual path | "needs owning an existing short leg (users/vaults do) or guardian unlock" | Same: holder-only ownership or `onlyGuardian` unlockPool; no permissionless trigger/date | Decisive NO-GO blocker: no unprivileged actor holds a leg |
| Sibling pools | 97 pools, 39 value-bearing all safeMode ≥3 (at earlier scan) | Live scan: 39/39 value-bearing still locked (ETH 20, Base 3, Robinhood 16; safeMode 3–5); Arbitrum/Unichain/Ink/BSC 0 value pools | No unlocked value-bearing sibling found |
| Verdict | EXTRACTABLE / HIGH / conditional | **NO-GO (`no_go`)**; net $0; max unprivileged $0 | Dossier over-classified a holder-only/privileged future event as extractable |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** target is **Ethereum mainnet**, the treasury chain itself; **no bridge required**.
  Gas token is native ETH held on mainnet (live gas price ~0.084 gwei at pinned read; a reverted guard
  attempt costs ~$0.013). Fund/withdraw ETH from treasury or CEX; no wrapped-asset path.
- **Target chain → ETH:** same chain; if an executable path existed, USDC/WETH profit would be swapped to
  ETH/WETH via Uniswap V3 USDC/WETH 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (live slot0
  tick 203289, liquidity 466,609,929,680,869,602) or CoW Swap/1inch; fee 0.05% + gas; time <1 min; min
  any; fallback CEX deposit. No bridge, no exit-liquidity issue (pool is deep).
- **Net repatriated value:** **$0.00** because no unprivileged extraction path exists; no funds move.
  (Hypothetical locked pool TVL is 85,152.59 USDC + 72.0674 WETH ≈ $192.3k at ETH $1487.37, but it is
  not accessible by an unprivileged actor.)

## 3. Private mempool / front-running

- **Ethereum private routes (chain id 1 verified live):** **Flashbots Protect RPC** `REDACTED`,
  **MEV Blocker** `https://rpc.mevblocker.io/fullprivacy`, **bloXroute ETH Protect**
  `https://eth-protect.rpc.blxrbdn.com`. Submission command if a tx were valid:
  `forge script src/PanopticGuard.s.sol:PanopticGuardScript --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv`
  or `cast send --rpc-url "$PRIVATE_RPC_URL" ...`; private routing prevents public copycats/sandwiches.
- **Copycat/front-running analysis:** the historical exploit tx `0x3749…c45d` and bug are public; however,
  with `safeMode=3` no new position can be minted in the same block, and existing positions cannot be
  settled by a third party (`msg.sender == owner` gate / `s_positionBalance[msg.sender]` fresh branch).
  A searcher cannot copy or front-run a fresh-actor path that does not exist. If the guardian ever
  unlocks and a fresh path opens, it would be a known incident target and must use Flashbots Protect/MEV
  Blocker; private routing cannot bypass the lock itself. No broadcast is valid now.

## 4. Flashloan feasibility

- **Atomic flashloan of USDC/WETH (historical-path hypothesis):** if a fresh mint were possible, the
  historical exploit used Balancer V2 Vault `0xba12222222228d8ba445958a75a0704d566bf2c8` `flashLoan`
  for **190,000 USDC + 95 WETH** (historical trace; Balancer V2 Vault flash-loan fee is governed and was
  zero/nominal in the historical path; Aave V3 USDC/WETH 0.05% and Uniswap V3 USDC/WETH 0.05% pool
  are alternatives). Repayment path would be
  collateral deposit → mint short → dust/poke sequence → settle → withdraw → repay. **Current status:
  impossible to use** because `dispatch` fresh-position branch reverts `StaleOracle()` while
  `safeMode=3`; flash principal is irrelevant when the trigger cannot be created.
- **Acquisition-only flashloan:** cannot acquire an existing position — positions are internal
  `s_positionBalance[owner][tokenId]` balances, not ERC20/ERC721 transferable; no market/approval to buy
  one. Flash-borrowing collateral to deposit CT shares does not give ownership or settlement rights.
- **LP/receipt/PT token flashloan:** no position receipt token exists to borrow or transfer; CT
  shares/PLP are not a position; no feasible path.
- **Flashloan + collateralized loop:** depositing CT0/CT1 collateral then calling dispatch still hits
  the fresh-position `safeMode > 2 → StaleOracle()` revert; no collateralized position can be created
  while locked. No loop.
- **Non-atomic variants:** (a) owning a pre-existing short leg — **holder-only** (legs belong to C084,
  D4E2, 236D, etc.; no transfer function, no attacker-owned leg; historical attacker has 0 legs);
  (b) guardian unlock — **privileged** `onlyGuardian`, unscheduled; (c) `dispatchFrom` third-party
  settlement — skips short legs because `msg.sender != owner`, reverted `AccountInsolvent(0,4)` in fork.
  None gives an unprivileged feasible non-atomic funding route.
- **Conclusion:** **flashloan unnecessary/impossible for current unprivileged path**; historical
  flash capital is fork-math only and blocked by the live guard. `flashloan_feasible=false`.

## 5. Minimum capital and loopability

- **All-in minimum (attempt only):** no principal/position acquisition is possible; a fresh EOA calling
  the guarded `dispatch` reverts after ~81k–102k gas; at live gas 84,118,182 wei and ETH $1487.37, a
  reverted attempt costs **~$0.013** (~$0.02 rounded). No bridge, no flash fee, no token acquisition, no
  lock. Compare $500: trivially fits, but **expected return is −$0.013** (no path to positive).
- **Dossier hypothetical capital:** historical path required 190,000 USDC + 95 WETH flashable; own
  capital that large is unnecessary/unusable while locked.
- **Loopability:** **none** (`loopable=false`, `loops=0`). No first extraction exists for an unprivileged
  actor, so there is no loop, cumulative curve, or decay to compute. Binding constraint = guardian lock
  + holder-only position ownership. Stop condition = preflight abort (always).
- **What if guardian unlocks?** Then fresh mint/position path becomes possible only if `safeMode<=2`;
  re-derive and reprove profit at that block; there is no maturity date now.

## 6. Maximum profit and siblings

- **Live max extractable (unprivileged):** **$0**; no path. Fresh-attempt net is negative gas.
- **Locked pool exposure (not extractable):** pool `0x11a6…` holds 85,152.725254 USDC + 72.06742269777515438
  WETH = **$192,343.65** at ETH $1487.37; historical incident reported ~$404.5K est./351,024.5 USDC traced.
- **Sibling / duplicate table (live reads; details `evidence/siblings_panoptic_live.json`):**

| Target | Chain | Address | TVL / status at live scan | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| PanopticPool V2 USDC/WETH main pool | Ethereum | `0x00000000000011a63e9aDe4C4983F3Da97D2ca9D` | 85,152.73 USDC + 72.0674 WETH (~$192.3k); safeMode **3** | $0 unprivileged | LOCKED, no fresh mint | live reads/fork |
| Ethereum value-bearing pools (20 total incl. main) | Ethereum | `0x9bb5…`, `0x9c7b…`, `0x0e98…`, `0x0214…`, `0x02df…`, … | all 20 safeMode 3/4/5; totalAssets unchanged vs dossier | $0 unprivileged | LOCKED | live scan (ETH block 26682440) |
| Base value-bearing pools (3) | Base | `0x0000000000026f4a…7432`, `0x0655…2124`, `0xfe39…6b16` | safeMode 3/3/4; balances unchanged | $0 unprivileged | LOCKED | live scan (Base block 73550090) |
| Robinhood value-bearing pools (16) | Robinhood | `0x064b…ded9`, `0x09de…f57`, `0x06cd…7413`, … | all 16 safeMode 3/4; unchanged | $0 unprivileged | LOCKED | live scan (Robinhood block 143729839) |
| Arbitrum / Unichain / Ink / BSC pools | 4 chains | 4+1+8+2 pools | all CT0/CT1 totalAssets == 1 (empty) | $0 | EMPTY / not value pools | dossier pools_state + live |
| Historical attacker contract | Ethereum | `0x5714e9f17EA7660450F03F241574ef6D05940163` | 0 legs live | $0 | No reusable position | live read |
| Duplicate/overlap check | — | — | Only EX-21 covers Panoptic V2; no prior report overlap | — | — | extractables/ scan |

- **Cap:** guardian lock is the hard cap; holder-only ownership is the secondary cap; no unlocked
  value pool or fresh position path exists.

## 7. Timing, locks and maturity

- **Gate:** `RiskEngineV2.unlockPool` is `onlyGuardian` — a privileged future event, not a market gate,
  not permissionless, no on-chain schedule/date. The lock has persisted from the historical exploit
  through block 26682350.
- **Next event:** none known; cannot manufacture the trigger as an unprivileged actor. The historical
  fee inversion recipe (dust swaps + SFPM pokes + self-settlement) targets one's own position, which
  cannot be minted while `safeMode>2`, and no attacker-owned leg exists.
- **Locks > 24 h / maturity:** none applicable (`maturity_days=0`, `maturity_date=""`); this is not a
  maturity-gated opportunity but a blocked/privileged-conditional one.
- **Dated calendar (UTC):** T0 2026-12-22 00:28:23 (block 26682350): locked, sender legs=0 → preflight
  aborts → no gate date → no maturity → no exit → no repatriation. If guardian announces an unlock in
  future, re-run live re-derivation at that block; otherwise no scheduled action.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart-contract: unchecked underflow present, hidden guard, upgrade/pause, reentrancy, oracle failure | H (bug present) | H (if reachable) | No unprivileged reachability: safeMode=3 blocks fresh mint; owner-only short-leg gate; verify impl hash and safeMode each run; do not attempt | M (latent bug remains protocol risk, not attacker profit) |
| Market: price/slippage/liquidity/depeg of USDC/WETH pool | M | M | Exit pool deep; but no extraction to exit; no market exposure taken | L |
| Execution: gas, RPC, nonce/ordering, key handling; attempt reverts | H (revert guaranteed) | L | Guarded script aborts preflight; no tx broadcast; dry-run only; `run.sh` chain-id=1 check | L |
| MEV/front-running: copycats, sandwiching, builder censorship, private-mempool limits | L | L | No valid fresh-actor tx to front-run; if unlock, use Flashbots Protect/MEV Blocker/bloXroute | L |
| Bridge: contract risk, delay, wrapped asset, counterparty | L | L | No bridge (Ethereum is treasury chain); moot | L |
| Regulatory/legal: jurisdiction, sanctions, KYC/allowlist, securities; exploiting known incident | L | M | No transaction; do not act on holder-only/privileged paths; consult counsel if state flips | L |
| Counterparty: admin/guardian keys, upgradeability, off-chain keeper/settler dependence; existing owners/vaults | H (guardian controls lock) | H | Guardian/timelock are trusted; no permissionless unlock; monitor state; treat as blocked | H (verdict NO-GO) |

- **Worst-case loss:** $0 if no tx; ~$0.013 gas if someone forces a reverted guard attempt on mainnet.
  No principal, flash fee, bridge fee or lock is at risk. Upside is $0.

## 9. Execution package

- **Files:** `broadcast/README.md` (NO-GO runbook), `broadcast/run.sh` (dry-run default, chain-id=1,
  confirmation gate even though guard aborts), `broadcast/src/PanopticGuard.s.sol` (guarded preflight
  script reading `RPC_URL`/`PRIVATE_KEY` from env; aborts before `startBroadcast()` on live state),
  `broadcast/unsigned_tx.json` + `broadcast/calldata.txt` (reference C084 `dispatch` calldata; expected
  revert `StaleOracle` 0x88cce429; do not broadcast), `broadcast/foundry.toml`.
- **Exact commands:** dry-run
  `RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh dry-run`; broadcast branch (still aborts)
  `CONFIRM_BROADCAST=I_UNDERSTAND_EX-21_NO_GO PRIVATE_KEY=<secret store> PRIVATE_RPC_URL=REDACTED RPC_URL=... ./run.sh --broadcast`.
  Env names only: `RPC_URL`, `PRIVATE_RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `SENDER`.
- **Preflight checks:** chain id 1; `isSafeMode() <= 2`; beacon implementation == `0xfb2D…3268`;
  `numberOfLegs(sender) > 0` (must own a position). On live state every run reverts:
  `NO-GO: pool guardian-locked (safeMode>2); fresh mints revert StaleOracle`.
- **Expected output:** `PreflightObserved(... safeMode: 3 ... senderLegs: 0)` followed by revert and
  `Preflight aborted (expected NO-GO)... No transaction broadcast.` Evidence:
  `evidence/broadcast_dry_run_panoptic.log`, `evidence/fork_live_panoptic.log`.
- **Simulation/fork evidence:** `evidence/fork_tests_panoptic.sol` + `fork_live_panoptic.log` (6 tests
  PASS incl. fresh mint revert, victim-settle revert, dispatchFrom revert, C084 negative premium delta).
- **Private-mempool submission command:** never valid on current state; if a future state flips:
  `cast send --rpc-url "$PRIVATE_RPC_URL" ...` or Forge script with `--rpc-url "$PRIVATE_RPC_URL" --broadcast`
  using Flashbots Protect `REDACTED`, MEV Blocker `https://rpc.mevblocker.io/fullprivacy`,
  or bloXroute `https://eth-protect.rpc.blxrbdn.com`.
- **Rollback/exit:** no tx is sent; guard aborts before `startBroadcast()`. If someone ignores the guard
  and sends `unsigned_tx.json`, it reverts `StaleOracle` (loss only gas). No approvals/transfers/funds
  are made by this package.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive numbers: `isSafeMode()==3`; fresh sender `numberOfLegs==0`; `dispatch`
  fresh-mint and victim-settle both revert `StaleOracle()`; `dispatchFrom` reverts `AccountInsolvent(0,4)`;
  C084 owner settlement delta **−2.693203 USDC / −0.000553309 WETH**; historical attacker 0 legs;
  `unlockPool` `onlyGuardian`; 39/39 value pools locked; expected net **$0.00**; min attempt gas **~$0.013**.
- **Single blocking fact:** the bug is only reachable through an existing short leg owned by the caller
  (`msg.sender == owner` + stale snapshot) or after a guardian unlock; no unprivileged actor holds a
  position and new mints revert under `safeMode=3`.
- **What would flip to GO:** (1) guardian calls `unlockPool` (or otherwise `safeMode<=2`) **and** a fresh
  attacker can mint + reproduce the historical dust/poke/settlement sequence with positive net after
  gas/flash fees at that live block; and (2) proof that the extracted premium exceeds collateral
  solvency checks and is withdrawable; or (3) an unprivileged, transferable/acquirable position path is
  found (currently positions are internal, non-transferable, and `dispatchFrom` cannot credit the caller).
  Re-run the full fork derivation at that block before any execution.
- **Residual caveats for parent:** the unchecked bug is real and unfixed (protocol risk remains); the
  dossier's "fork test proves extraction" is overstated (it only proves non-revert and actually shows
  premium debit); sibling counts/leg counts changed slightly; guardian identity/unlock date is
  unverified/privileged. No keys/secrets were used; no tx was broadcast.

## 11. Evidence index

- `evidence/live_reads_ethereum.json` — raw JSON-RPC calls at block 26682350 (20 calls + header +
  code hashes/sizes + historical receipt); `evidence/pinned_block_ethereum.json` — header summary.
- `evidence/code_verification.json` — verified `PanopticPoolV2`/`RiskEngineV2` compiler, hashes,
  `_getPremia` unchecked snippet, dispatch/short-leg gates, `unlockPool onlyGuardian`.
- `evidence/fork_live_panoptic.log` + `evidence/fork_tests_panoptic.sol` — 6 live fork tests with
  reverts and C084 settlement deltas.
- `evidence/calculations_panoptic.json` — TVL at live ETH price $1487.37 ($192,343.65), attempt gas
  $0.01276, fork deltas, historical loss reference.
- `evidence/siblings_panoptic_live.json` — live safeMode/totalAssets for all 39 value pools across
  Ethereum/Base/Robinhood + zero-value chains.
- `evidence/exit_liquidity_ethereum.json` — Uniswap V3 USDC/WETH pool slot0/liquidity (no bridge needed,
  same chain); `evidence/private_mempool_checks.json` — Ethereum private RPC checks.
- `evidence/incident_anchor.json`, `evidence/broadcast_dry_run_panoptic.log`.
- `evidence/UNVERIFIED.md` — **UNVERIFIED:** holder-only inverted snapshot / whether a specific owner can
  recreate historical fee inversion on their own leg; guardian identity & unlock schedule; current
  per-leg inverse state; historical loss breakdown. Exact blockers documented there; none creates an
  unprivileged path or flips NO-GO.
