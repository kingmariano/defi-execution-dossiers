# EX-63 — Quantum Pools — Base (Aero/Slipstream keeper sandwich)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:04:56Z (pinned Base block 73555606)
**Dossier:** `extractables/conditional/EX-63-quantum-pools-aero-keeper-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Quantum Pools' `QuantumVaultV2` Aero vault `0xeBdfa...` derives the new one-sided range
from **spot** (`VaultMath.oracleTick(pool, 0)`) while the out-of-range decision uses the
TWAP, so a sandwich around an authorized keeper's `executeKeeperAction(tokenId, 2, rp)`
can extract the vault's mispriced range placement. The historical fork at Base block
71273410 reproduces it: `+18,647` raw cbBTC (`0.00018647` cbBTC ≈ **$8.37 gross** at live
BTC $44,878.75; no-keeper control `−14,504` raw). **Live now it is not executable:** at
pinned block 73555606 (and latest cross-check 73563656) the only active position
`8476370` is **IN RANGE** (tick `−60382` / `−60386` vs `[−60900, −59900)`),
`outOfRangeSince == 0`, `executeKeeperAction(..., 2, ...)` from an authorized keeper
reverts `NotTracking()` (`0xc8509791`), action 1 reverts `NotOutOfRange()` (`0x1342aee9`),
and any attacker call reverts `NotKeeper()` (`0xf512b278`). **Expected net now: $0.**
Even if the trigger recurs, flash-loan net is only ~$4.60 and own-capital needs
~$7,405 (> $500). **NO-GO: keeper-trigger-dependent, currently ineligible, sub-$5
flash net, and own-capital conversion loses more than the gross profit.**

## 1. Dossier re-derivation against live state

- **Deployed contract:** `0xeBdfa133432bC0321ed1073Fe776F4701956E0e7`, Base mainnet
  chain ID 8453. Runtime **24,416 bytes**, keccak
  `0x03851f6b526438d055ca62fbddfb4b772d3af40800fec14fe795635b5d038a9c`, sha256
  `bee0bad5936f30c0464583491632c30e7ce6b4b64fd1df9580f7a3aa99b40f8e`; unchanged at
  pinned block 73555606 and latest cross-check. `paused() == false`,
  `totalActivePositions() == 1`, `allTokenIds() == [8476370]`.
- **Bug path in deployed code:** `executeKeeperAction(tokenId, 2, rp)` calls
  `_rebalanceAuto`, which computes `int24 spot = VaultMath.oracleTick(pool, 0)` and
  places the new one-sided `rangeWidthTicks = 1000` range relative to that spot. The
  out-of-range/time gate was decided earlier from the TWAP
  (`twapInterval = 1800`, `maxTwapDeviationTicks = 1000`). `_validateRange` only
  enforces the TWAP deviation band; a front swap moving spot ~937 ticks passes the
  guard (reverts `TwapDeviation()` `0x64a78d82` at 0.17 cbBTC), letting the attacker
  sell EURC back into the vault's newly placed one-sided inventory.
- **Live state read (pinned block 73555606, 2026-12-22T01:04:56Z):**
  - Pool `0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C` (EURC/cbBTC, tickSpacing 100)
    `slot0().tick = -60382`, pool liquidity `18,909,995,640`, unlocked `true`.
  - NPM `0x4857DB576eE0e45F10525eC59527BfD10beeC60b` `positions(8476370)`:
    `tickLower = -60900`, `tickUpper = -59900`, liquidity `360,886,618`,
    `tickSpacing = 100`.
  - `strategies(8476370) = (rangeWidth=1000, rebalanceDelay=18000,
    outOfRangeSince=0, autoSnuggle=true, autoCompound=true, feeMode=2/SPLIT,
    compoundBps=5000, armed=false, armedAbove=false, feeModeSet=true)`.
  - Authorized keepers: `0x9606c0315c55bF94Df0fd48419323c2FC45bd24F` and
    `0xe57422bD9f16354D59d27270635a6C775D14C7e4` both `true`.
  - `executeKeeperAction(8476370, 2, (0,0,0,0,2000000000))` from keeper
    `0x9606...`: **revert `NotTracking()` (`0xc8509791`)**.
  - `executeKeeperAction(8476370, 1, ...)` from keeper: **revert `NotOutOfRange()`
    (`0x1342aee9`)** because tick `-60382` is inside `[-60900, -59900)`.
  - Same action 2 from `0x...dEaD`: **revert `NotKeeper()` (`0xf512b278`)**.
- **Is the bug still present / path reachable?** The code defect is still present, but
  the only live position is in range and not tracking, so action 2 is not reachable
  now. It would require (1) spot/TWAP to move outside `[-60900, -59900)`, (2) an
  authorized keeper to call action 1 and set `outOfRangeSince`, (3) 18,000 s
  (5 hours) continuous out-of-range, and (4) authorized keeper action 2. None of these
  can be manufactured by an unprivileged attacker; action 1 does not even succeed now.
- **Historical PoC rerun:** copied wave_13 `SandwichAero.t.sol` to scratch and reran at
  Base block 71273410 against deployed bytecode (all 5 tests pass, see
  `evidence/historical_fork_reproduction.log`): 0.15 cbBTC → `+1,399` raw; 0.16 →
  `+12,106`; 0.165 → `+18,647`; 0.17 → revert `TwapDeviation()`; no-keeper 0.16
  control → `−14,504` raw.

### Difference table (dossier vs live)

| Item | Dossier claim | Live observation (block 73555606 / latest 73563656) | Difference |
|---|---|---|---|
| Code hash/size | 24,416 bytes, keccak `0x03851f6b...` | Same bytes/keccak; code unchanged | None |
| Live position/range | tokenId `8476370`, rangeWidth 1000, delay 18000, `outOfRangeSince=0`; expected future action 2 when OOR+delay | Position exists; NPM range `[-60900,-59900)`; tick `-60382` at pin (`-60386` latest) **in range**; `outOfRangeSince=0` | Dossier implies future action 2 once OOR+delay, but action 2 also requires keeper action 1 first; currently in-range/no trigger |
| Keeper action 2 live | Not claimed currently callable | Keeper eth_call reverts `NotTracking()`; action 1 reverts `NotOutOfRange()`; attacker `NotKeeper()` | Live executable = $0 |
| Historical profit 0.165 cbBTC | `+18,647` raw cbBTC; ~$7.93 at BTC $42,545.83 | Same raw profit reproduced; BTC $44,878.75 → **$8.3685** gross | +$0.44 due BTC price; profit raw identical |
| Capital | 0.165 cbBTC ≈ $7,020.06 | 0.165 cbBTC ≈ **$7,404.99** at live BTC | +$384.93; still hugely >$500 |
| Flash net | ~$4.38 after 0.05% fee/gas | Fee `0.0000825` cbBTC = $3.7025; gas $0.0287; exit/bridge ~$0.03 → **~$4.60** | +$0.22 mostly BTC price; still <$5 |
| Control | −14,504 raw no-keeper | Reproduced exactly | None |
| Gas | Base base fee ~5e6 wei; <$0.05 | Pinned baseFee `5,000,000` wei, gasPrice `6,000,000` wei; 3.23M gas ≈ **$0.0287** | Consistent |
| Trigger | Conditional on keeper action 2 | Keeper-only, currently in-range and not tracking; no permissionless manufacture | Dossier conditional; live stricter (action1 + 5h delay) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across v3 SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Live 0.01 ETH quote: output
  `0.009997135461262427 ETH`, fee `2,864,538,737,573` wei (`0.02865%`), fill ~2 s,
  min deposit `0.000337730585557289 ETH` (~$0.50). Fallback: canonical Base
  `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` →
  `L2StandardBridge 0x4200000000000000000000000000000000000010` (~minutes, L1 gas);
  withdrawal via `OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` has a
  7-day challenge.
- **Gas token:** Base gas is ETH; fund via Across/canonical bridge. No separate gas
  token acquisition. At pin base fee 5e6 wei (0.005 gwei) / gas price 6e6 wei.
- **Acquiring cbBTC:** Uniswap V3 Base cbBTC/USDC 0.05% pool
  `0xfBB6Eed8e7aa03B138556eeDaF5D271A5E1e43ef` holds `70.9626435` cbBTC and
  `1,362,648.03` USDC (liquidity `1.3817e12`, tick `-61054`); QuoterV2
  `0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a` quotes 0.165 cbBTC → `7,388.593949`
  USDC and 7,470 USDC → `0.16656690` cbBTC. Pool 0.01% `0xE9e25...` has only 0.00498
  cbBTC (too thin). Round-tripping the ~$7.4k principal through cbBTC loses ~$11.1+ from live quotes
  (0.165 cbBTC sells for 7,388.59 USDC; 7,470 USDC buys 0.1665669 cbBTC), **exceeding the $8.37 gross profit**.
- **Base → ETH (profit):** Swap profit cbBTC→USDC on the 0.05% pool; Quoter 18,647 raw
  cbBTC → `8,351,792` raw USDC (`8.351792` USDC). Across Base USDC→Ethereum USDC
  8.37 USDC → `8,354,849` raw, fee `15,151` raw (0.015151 USDC), fill ~7 s, min
  `0.500109` USDC. Then Uniswap V3 mainnet USDC→ETH 0.05% pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (~$0.015 L1 gas at base fee
  0.06475 gwei). Fallbacks: CCTP or canonical 7-day bridge or CEX.
- **Net repatriated value:** Dossier conditional gross $8.3685; exit cbBTC→USDC gives
  $8.3518; Across+swap costs ~$0.03 → **~$8.32** if attacker already holds 0.165
  cbBTC on Base. From ETH treasury, acquiring/redeeming the $7.4k principal costs
  far more than that; flash route avoids principal conversion.

## 3. Private mempool / front-running

- **Base:** OP Stack L2 with centralized sequencer and **no public pending-tx
  mempool**. No documented Flashbots Protect/MEV Blocker Base endpoint. Use a
  private Base RPC or own node forwarding directly to the sequencer
  (`https://base.merkle.io` is one keyless private example; verify before use) or a
  builder/sequencer bundle if available. Do not submit through a public shared RPC.
- **Copycat analysis:** The exploit is two swaps around an authorized keeper tx. A
  searcher who sees the front leg/keeper tx can race the back-run or front-run earlier;
  Base's sequencer-private queue removes public mempool gossip but not sequencer/
  builder visibility. Because the keeper's transaction is external and the position is
  currently in range, there is no trigger to observe or sandwich now. Worst realistic
  outcome of a race is loss of swap fees/slippage (~$6.4 control round trip on 0.16
  cbBTC) or being left holding EURC if no keeper action follows.

## 4. Flashloan feasibility

- **Atomic flashloan of 0.165 cbBTC (front leg):** **Feasible in principle only if
  keeper action 2 is included in the same tx/bundle**; standalone two-tx execution
  cannot use an atomic flash. Providers at Base:
  - Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`, cbBTC reserve
    aToken `0xBdb9300b7CDE636d9cD4AFF00f6F009fFBBc8EE6` holds **3,351.32161438 cbBTC**
    at pin; `FLASHLOAN_PREMIUM_TOTAL() = 5` bps = 0.05%; fee on 0.165 cbBTC =
    `0.0000825` cbBTC = **$3.7025**.
  - Uniswap V3 Base cbBTC/USDC 0.05% pool `0xfBB6...` holds 70.9626 cbBTC; Uniswap V3
    flash fee = pool fee 0.05% (`0.0000825` cbBTC = $3.7025); `flash` selector present.
  - Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds only
    `0.01699849` cbBTC — **insufficient** for 0.165.
  - Slipstream pool `0xCc8C...` bytecode contains **no `flash` selector (`0x490e6cbc`)**
    — no direct pool flash; its 1.5035 cbBTC balance cannot be flash-borrowed via
    Uniswap `flash`.
- **Acquisition-only flashloan:** borrow cbBTC, execute both swaps + keeper action,
  repay cbBTC + fee; net `0.00018647 − 0.0000825 = 0.00010397` cbBTC = **$4.666**,
  minus gas $0.0287 and exit/bridge ~$0.03 → **~$4.60**. Conditional only; trigger
  unavailable now.
- **LP/receipt/PT token flash:** not applicable; target liquidity is a concentrated NFT
  position, not a fungible share token; no ERC-4626/receipt market for this vault.
- **Collateralized loop:** not applicable; no debt/collateral market for this
  NFT/vault position; none needed for the historical path.
- **Non-atomic substitute:** two separate transactions (front before keeper, back after
  keeper) require own feathered cbBTC inventory; no atomic flash possible across the
  keeper tx unless bundled with the keeper action. Own capital 0.165 cbBTC = $7,405.
- **Verdict:** Flash feasible on Aave/Uni V3 for the principal, **not executable now
  because the atomic keeper trigger is missing**; net if it existed ~$4.60 (<$5).

## 5. Minimum capital and loopability

- **Minimum all-in capital (flash route):** Bridge min deposit 0.000337730585557289
  ETH (~$0.50) + Base gas ~$0.029 ≈ **$0.53** (flash fee is taken from the profit
  repayment; no cbBTC principal needed). Fits $500. Own-capital route:
  `0.165 cbBTC = $7,404.99` + gas/bridge ≈ **$7,405** — exceeds $500 by
  **~$6,905** and cannot be sourced from ETH treasury profitably.
- **Loopability:** **Not loopable / no execution.** There is no eligible keeper action
  now. Even when a keeper action occurs, the single historical event consumes the
  position's old state and mints a successor; profit depends on the next eligible OOR
  episode and keeper calls (>=18,000 s delay after action 1). The historical state
  had one action; no guarantee of repeat frequency. Binding constraint: authorized
  keeper trigger + 5-hour delay, not capital. Stop condition: if position returns in
  range before action 2 or `spot` deviation exceeds `maxTwapDeviationTicks` (~1,000
  ticks / ~0.17 cbBTC), action reverts and no extraction occurs.

## 6. Maximum profit and siblings

- **Live-state maximum executable profit: $0.** At pinned 73555606 the position is
  in range and `outOfRangeSince=0`; action 1 and action 2 both revert.
- **Historical conditional optimum:** tested sizes 0.15/0.16/0.165 cbBTC → profit
  1,399 / 12,106 / 18,647 raw; 0.17 reverts `TwapDeviation()`. Optimized gross at
  historical pin = `18,647` raw = **$8.3685** at live BTC; flash net ≈ **$4.60**;
  own-cbBTC-held net ≈ $8.29; own-capital funded from ETH ≈ **−$24** after
  round-trip cbBTC conversion (before bridge). Dossier's $7.93 difference is only
  BTC price ($42,545.83 → $44,878.75).
- **Cap:** old position liquidity 366,340,862 represented ~2.68% of pool liquidity
  13.65e9 at historical pin; live pool liquidity larger (18.91e9) and active position
  liquidity 360,886,618 (~1.9% of pool). Profit is bounded by TWAP deviation band
  (`maxTwapDeviationTicks=1000`), pool depth, and position share; no scaling to large
  values.

### Sibling / duplicate table

| Target | Chain | Address | TVL/liquidity/status | Estimated extractable | Status/evidence |
|---|---|---|---|---|---|
| Base Aero vault (primary) | Base | `0xeBdfa...` | 1 active position `8476370`, pool liq 18.91e9, in range; codehash verified | $0 now; conditional ~$4.60 flash net / $8.37 gross | `base_live_reads_pinned.json`, historical fork log |
| Base V2 vault 0x9597 | Base | `0x9597f68203d1bc85744A5Fc11D890aA7777e386B` | 6 active positions; Uniswap V3 venue, paused=false, live code 23,370 bytes | Not fork-tested; same keeper-action-2 spot-placement family; conditional only | `siblings_live_quantum_pools.json` |
| Base V2.1 vault 0x0e8A | Base | `0x0e8A7c9Fd76e718202B3c3530f3B587ba52FB1A8` | 5 active positions; Uniswap V3 venue; live code 23,855 bytes | Not fork-tested; conditional | same |
| Base Pancake/other vaults 0x57cB/0x1b88/0x3a0a | Base | see json | 0 active positions each | 0 | same |
| Robinhood vaults 0x5433/0xd3AA | Robinhood 4663 | `0x5433...`, `0xd3AA...` | 4 and 36 active positions; live | Not fork-tested; no live trigger eligibility checked | same |
| Binance vault 0x9597 | BSC 56 | `0x9597...` | 1 active position | Not fork-tested | same |
| Arbitrum/Ethereum/Flare vaults | various | see json | 0 active positions each | 0 | same |
| Other EX dossiers | — | — | grep `extractables/` and `pocs/INDEX.csv` | No duplicate Quantum Pools EX; only EX-63 references Quantum/Aero | unique |

## 7. Timing, locks and maturity

- **Gate:** authorized keeper `executeKeeperAction(tokenId, 2, rp)` with
  `outOfRangeSince != 0`, TWAP out-of-range, and `block.timestamp >=
  outOfRangeSince + 18000`. Live gate is **closed**: position in range at pin and
  latest, `outOfRangeSince=0`.
- **Sequence to become eligible (not controllable by attacker):** price moves out of
  `[-60900, -59900)` in a direction that keeps oracle/spot outside → authorized keeper
  calls action 1 (starts tracking at timestamp T1) → 18,000 s (5 h) elapsed with
  position continuously OOR → authorized keeper calls action 2. If price returns in
  range, action 3 (keeper) or owner manual actions reset tracking; a `setStrategy`
  also clears `outOfRangeSince`.
- **Maturity/locks >24h:** No lock in the exploit path itself; the delay is 5 hours
  from tracking, shorter than 24 h, but timing is keeper-off-chain dependent and
  indefinite. Maturity days = 0 (no lock instrument).
- **Dated calendar:** T0 = attacker front swap immediately before keeper action 2
  (requires action 1 already occurred ≥18,000 s earlier); same block/adjacent block:
  keeper action 2; back-run immediately after; then swap profit cbBTC→USDC, bridge
  Base→Ethereum (~7 s Across), swap to ETH (~minutes). Cannot date because trigger
  not scheduled/live.
- **Can trigger be shortened?** No. Only authorized keepers can call actions; owner
  timelock 2 days can change strategy/pause but not attacker-controlled; position is
  in range so action 1 reverts `NotOutOfRange`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: keeper-only action and state gate (current in-range, NotTracking) | H | H | Verified live eth_call reverts; abort broadcast unless action-2 eth_call succeeds; no false GO | H (decisive NO-GO) |
| Smart contract: vault upgrade/pause/config change (timelock 2 days, owner Safe 2-of-2) | M | H | Codehash/paused/twapInterval/maxTwapDeviationTicks preflight; abort on change | M |
| Market: EURC/cbBTC price move, slippage, thin exit | M | M | Live tick/range check; control round-trip −$6.5; min-out; tiny size | M |
| Execution: ordering around external keeper tx / separate tx legs | H | H | Base no public mempool; private RPC/bundle; atomic bundle required for flash; currently no trigger | H |
| MEV/copycat/front-run | M | M | Private submission; small profit; copycat races back-run; no trigger now | M |
| Bridge/repatriation: Across/canonical/CCTP failure or fee | L | L | Across ~2-7s + canonical 7-day fallback; profit tiny; can leave USDC/cbBTC on Base | L |
| Regulatory/legal: MEV sandwich characterization/sanctions | L | M | Permissionless public DeFi; no KYC/sanctions contracts; small $; counsel if policy requires | L |
| Counterparty: keeper never acts or uses private orderflow; owner changes strategy | H | H | Cannot manufacture trigger; abort; monitor keeper txs/state | H (decisive) |

- **Worst-case loss:** If front leg executes without keeper action, helper holds EURC
  bought with 0.16–0.165 cbBTC ($7,180–$7,405) and selling back loses ~$6.5 or more
  under adverse EURC move; plus gas/bridge (~$0.06). With a flash attempt spanning
  separate txs, repayment fails/reverts or leaves no profit. If attacker funds from
  ETH treasury via own cbBTC, principal conversion loss ~$11.1+ exceeds gross profit.
  Current broadcast is blocked; dry-run only.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/calldata.txt`,
  `broadcast/src/AeroSandwich.sol`, `broadcast/script/EX63Sandwich.s.sol`,
  `broadcast/test/EX63LiveState.t.sol`.
- **Exact dry-run command:**
  `cd broadcast && RPC_URL=https://mainnet.base.org ./run.sh --dry-run`
  (no key; preflight + pinned fork test; output in `broadcast/README.md` and
  `evidence/broadcast_dryrun.log`).
- **Broadcast (NOT RECOMMENDED / blocked):** requires `PRIVATE_KEY`,
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX63`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_CONDITIONAL_KEEPER_TRIGGER`, and the keeper
  action-2 eth_call must succeed; current state aborts with the in-range gate.
- **Preflight/abort checks:** chain ID 8453; vault codehash; paused=false; active
  positions=1 and tokenId 8476370; tick in range/strategy/oorSince; keeper action 2
  eth_call; any mismatch aborts.
- **Private-mempool route:** Base has no public mempool; use private Base RPC
  (e.g. `https://base.merkle.io`) or own node/sequencer; no Flashbots on Base.
- **Simulation/fork evidence:** `evidence/historical_fork_reproduction.log`,
  `evidence/live_state_fork_test.log`, `evidence/broadcast_dryrun.log`.
- **Rollback/exit plan:** if front leg lands and keeper action is delayed/absent,
  helper holds EURC; `sweep(EURC)` or `backRun` when possible; worst-case as above.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence HIGH.** Decisive facts: (1) at pinned live block
73555606 the sole position `8476370` is in range (`tick -60382` inside
`[-60900,-59900)`), `outOfRangeSince=0`; keeper action 1 reverts `NotOutOfRange()`,
action 2 reverts `NotTracking()`, attacker reverts `NotKeeper()`; (2) live executable
profit = **$0**; (3) even if a future keeper action 2 becomes eligible, historical
gross is only **$8.37** and flash-loan net after fee/gas/bridge is **~$4.60 (<$5
threshold)**; own-capital needs **$7,405 (>$500)** and ETH-treasury round-trip
conversion costs ~$11.1+ > gross profit; (4) trigger is authorized-keeper-only with an
additional action-1 + 18,000 s (5 h) delay not manufacturable by attacker; (5) no
duplicate sibling lifts the total (other vaults have active positions but same keeper
gate, not optimized/verified; zero positions elsewhere).
**What would flip it:** a live authorized keeper action 2 becoming eligible (position
out of range, keeper action 1 + 18,000 s delay already served), with attacker able to
order front/back around it (e.g., confirmed bundle/orderflow) and larger pool/position
sizing such that net > $5; or a sibling vault/market proving larger net extraction > $5
with verifiable keeper ordering. Until then, NO-GO.
**Residual caveats:** Base Blockscout direct source blocked; RH source matched via
Etherscan; future keeper behavior off-chain; current codehash/state verified.

## 11. Evidence index

- `evidence/base_live_reads_pinned.json` — pinned read call results at block 73555606
  (code hash/size, pool slot0 tick `-60382`, pool liquidity, NPM positions range
  `[-60900,-59900)`, strategy, keepers, all three revert selectors, gas price).
- `evidence/pinned_block_73555606.json` — raw block header JSON (hash, parent, timestamp
  1797901496 = 2026-12-22T01:04:56Z).
- `evidence/historical_fork_reproduction.log` — rerun of historical block 71273410
  PoC (all 5 tests pass, exact +18,647 raw / −14,504 control).
- `evidence/live_state_fork_test.log` — pinned live fork test (4 tests pass; in-range
  and reverts).
- `evidence/broadcast_dryrun.log` — actual `run.sh --dry-run` output.
- `evidence/siblings_live_quantum_pools.json` — live codehash/active position scan of
  Quantum vault deployments across chains.
- `evidence/bridge_quotes.json` — Across/quoter/prices/bridge routes.
- `evidence/calculations.json` — arithmetic for profits, gas, flash fee, capital.
- `evidence/UNVERIFIED.md` — exact blockers for future trigger, keeper ordering,
  sibling profitability, direct Blockscout source and gauge emissions.
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/EX63Sandwich.s.sol`, `broadcast/src/AeroSandwich.sol`,
  `broadcast/test/EX63LiveState.t.sol`, `broadcast/foundry.toml`,
  `broadcast/calldata.txt` — complete guarded package (including NO-GO package).
