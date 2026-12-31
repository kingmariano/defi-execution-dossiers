# Cronos Bet — legacy GamePool payout drain via gas-dependent RNG and contract retry

- **Target:** `cronos-bet` (Cronos Bet), queue rank 1270, wave 26, agent 10
- **Track / category:** `nft-gaming` / `Luck Games`
- **Chain:** Cronos mainnet (chain id 25)
- **Pinned block:** `113698423` (forked with Foundry 1.10.1; all state below read at this block)
- **Verdict:** `EXTRACTABLE`, confidence **HIGH**
- **Primary addresses:**
  - Legacy active GamePool proxy (ERC-1967): `0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b`
  - Legacy GamePool implementation: `0x99dd52B2110FC799886C4273ffcC4bA8A7380629`
  - Registered legacy game (only registered game): `0xFde47E023BfB76C2cdE4e732Cab4466743C86b5e`
  - Legacy game factory (created the game; owner): `0x21adD29d4d17C7c8c8B384a30af3EA51b8d793DE`
  - Legacy pseudo-VRF coordinator: `0x3eB3fdc09F5D6211a88fBd0A34b4661D1e3fD89B`
  - Current (new) GamePool: `0xdF697B906AE26a5dB263517c3d1CAf52d19bD8Ac`
  - CronosBet token proxy / implementation: `0x2A6D580Fc42E42744C691fC533af5eC757F6E1B1` / `0xF4fd0a14aa8056530ED2dd48948Ed3FF7b06F424`

## Summary of bug

The legacy active GamePool at `0x1C5759...` holds **112.105 CRO**. Its only registered
game `0xFde47E...` is payout-enabled (`getGameConfig()` returns minBet 0.01 CRO,
maxBet 1 CRO, houseEdge 500, enabled=1; `winRate()=5000`, `payoutMultiplier()=19500`,
so a 1 CRO win pays 1.95 CRO). Two coupled weaknesses combine:

1. **Caller-influenceable pseudo-random outcome.** `game.playGame(player, amount, data)`
   computes the win/loss decision synchronously from a `keccak256` seed that includes
   execution context (`gasleft()`), block context and `player`/`amount`; the caller's
   `bytes data` does not change the result. Changing only the gas limit changes the
   result from win (payout 1.95 CRO) to loss (payout 0) at fixed block/time/player/amount
   (test matrix below). The legacy game does not use genuine VRF in the active path even
   though it has a `COORDINATOR` pointer (`0x3eB3...`); the `playGame` call in this path
   makes no external coordinator call and returns `(bool win, uint256 payout)` in the same
   transaction.
2. **No EOA/`tx.origin` restriction and no retry penalty.** Legacy `playGame(address,uint256,bytes)`
   is callable by a contract (no `tx.origin == msg.sender` check, unlike the current
   GamePool) and has no per-block/cooldown limit in this implementation. A helper contract
   can therefore call the pool, revert its own inner call on a losing outcome (which unwinds
   the wager and pool state, costing only gas), and retry with another gas value/amount until
   the gas-dependent seed returns a win. On a win the pool pays 1.95x the wager to `msg.sender`.

## Path

1. Attacker deploys/calls a helper contract (or simply sends an EOA transaction with a
   gas limit chosen from the observed win range).
2. Helper calls `legacyPool.playGame{value: 1 CRO}(legacyGame, 1 CRO, abi.encode(0))`.
   Legacy pool checks `msg.value == amount`, `0.01 CRO <= amount <= 1 CRO`, registered game
   and enabled flag, then calls `legacyGame.playGame(msg.sender, amount, data)`.
3. Legacy game returns `(true, 1.95 CRO)` for a winning gas/context combination. Pool checks
   `payout <= 10% of pool balance` (1.95 CRO <= 11.2 CRO at the pinned balance) and transfers
   **1.95 CRO to `msg.sender`**, netting **+0.95 CRO** over the 1 CRO wager.
4. On a losing return `(false, 0)`, the helper reverts inside its own `try` subcall. The
   revert rolls back the pool and wager, so the only cost is gas; the helper retries the next
   candidate gas value. In the PoC the 8th candidate (starting at 120,000 gas, step 2,000)
   won; a single-value EOA transaction at gas 250,000 won on the first try.

## Before / after state (pinned block 113698423)

| State | Before | After one winning 1 CRO play |
|---|---:|---:|
| Legacy GamePool `0x1C5759...` CRO balance | 112.105000 CRO (`112105000000000000000` wei) | 111.155000 CRO (`111155000000000000000` wei) |
| Attacker EOA / helper balance | funded | **+0.95 CRO** net of wager (`+950000000000000000` wei) |
| Legacy GamePool `gameCounter` | 33 | 34 (incremented per play) |
| Current GamePool `0xdF697...` CRO | 54.360529 CRO | unchanged; current pool pays 0 due to `minPoolBalance=18,000 CRO` and `maxPayoutRatio=10%` gates |
| Legacy `totalWagered` / `totalPaidOut` / `totalGamesPlayed` | 20.4 CRO / 15.795 CRO / 24 | updated on resolved plays (pending/loss path in the legacy pool is itself inconsistent) |

Observed test evidence (`work/cronos-bet/evidence/exploit_run.log`):
- `test_eoa_gas_limit_extraction`: `atk_delta_wei = 950000000000000000`,
  `pool_delta_wei = -950000000000000000` (gas limit 250,000).
- `test_contract_retry_extraction`: 8 attempts, 1 win, `pool_delta = -0.95 CRO`,
  exploiter balance grew by +0.95 CRO over the 1 CRO attack principal.
- `test_contract_multiple_wins`: 3 consecutive attacks all won; `multi_pool_delta = -2.85 CRO`.
- `test_new_pool_no_payout`: current GamePool at `0xdF697...` accepted a 10 CRO bet but
  `payout=0` (`new_pool_gid=547`), confirming the new pool's payout gate is not the vector.

## Economics

- Max legacy bet per play = **1 CRO**; win payout = **1.95 CRO**; net profit per win =
  **+0.95 CRO** (win rate configured 50%, payout multiplier 1.95x).
- At the pinned block gas price `378.75 gwei` (CRO ≈ `$0.03234` at capture):
  a ~150,000–250,000 gas play costs ≈ `0.057–0.095 CRO` (`$0.0018–$0.0031`). Even with
  contract retries (PoC used 8 attempts, ≈1.2M gas total) the net is still strongly positive.
- Payout cap is `1000 * poolBalance / 10000` = 10% of pool balance. With 1 CRO bets,
  `1.95 CRO <= 0.1 * (B + 1)` holds while `B >= 18.5 CRO`. From `112.105 CRO` this allows
  99 consecutive max-size wins: gross profit **94.05 CRO** (`≈ $3.04`), leaving `18.055 CRO`;
  thereafter the attacker can scale the wager down (`amount <= ~B/18.5`, min bet 0.01 CRO)
  and keep draining until gas approaches the per-win profit, so **essentially the entire
  112.105 CRO** (~`$3.62`) is at risk. Net after gas is >90 CRO.
- Reproducible, capital-light, no admin/insider role required.

## PoC path / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_26/work/cronos-bet/fuzz/`
- Test: `test/CronosBetExploit.t.sol`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_26/work/cronos-bet/evidence/exploit_run.log`
- Run:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_26/work/cronos-bet/fuzz
  CRONOS_RPC=https://cronos.drpc.org forge test --match-path test/CronosBetExploit.t.sol -vv
  ```
- Results: 4/4 tests pass (EOA gas-limit win, contract retry win, 3-win repeatability,
  new-pool no-payout control). Pinned fork block `113698423`.

## Direct RNG-dependency evidence (game `0xFde47E...`)

Direct calls to `legacyGame.playGame` with `player`, `amount`, `data` and block context held
constant show:
- varying call gas limit (35k..120k) alternates win/loss (e.g., 45,000–50,000 win;
  55,000 lose; 60,000 win; 65,000–75,000 lose; 80,000–90,000 win; 105,000–110,000 win);
- varying `block.timestamp`, `block.number`, `player`, `amount` changes win/loss;
- varying `bytes data` (0..5) at fixed gas/timestamp does not change the result.
Legacy pool state is not updated with a committed external VRF request in this path;
`COORDINATOR` at `0x3eB3...` is a mock pseudo-VRF whose `requestRandomWords` callback is
synchronous and whose random words derive from `keccak256(requestId, index, block.timestamp,
block.difficulty)` (with `block.difficulty = 0` on Cronos), but the active legacy game did
not call it during the observed `playGame` path.

## Risks / notes

- There is a second legacy GamePool proxy `0x9Cf9Bb2526e23783002bd5d774987268c2Ddc115`
  (implementation `0x8ce79e1Fc2BBa1321a541Bb7C28B7173b09835cC`) created by the same deployer
  `0xB6F1...`, holding **60.448305 CRO**, currently `paused() = true`; it was not required for
  this exploit but is part of the same legacy family and should be paused/withdrawn/monitored.
  Its VRF games `0x92d3...`, `0xba40...`, `0x8e79...` are registered and have zero custody.
- The legacy pool is an ERC-1967 proxy owned by EOA `0xB6F1dA...`; owner can pause, upgrade,
  or withdraw funds (`withdrawFunds` is owner-only with `maxDailyWithdrawal=100 CRO`).
- Current GamePool `0xdF697...` holds 54.36 CRO but its state gates payout: `minPoolBalance =
  18,000 CRO` and `maxPayoutRatio = 1000` bps while minimum bets are ≥10 CRO, so its win
  branches record `win=false,payout=0` at the pinned state (verified in the last PoC test).
- CBET token (`0x2A6D...`) is an unmodified Virtuals `AgentToken` clone with 1% buy/sell tax;
  owner/factory-only admin paths, initialized proxy/implementation (`InvalidInitialization`),
  no unprivileged mint/withdraw found. Token/pair balances are outside this specific bug.

## Skill record

- `nemesis-auditor`: iterative Feynman↔state loop on the target family — lineage sweep
  discovered 16 deployer-created contracts including two legacy proxy pools and the legacy
  game factory, leading to the active legacy pool holding 112.105 CRO.
- `state-inconsistency-auditor`: mapped pool balance ↔ game outcome ↔ gas/context coupling;
  found the legacy `playGame` return path lets game return a payout without a caller-EOA
  gate, and the loss/pending branch writes an inconsistent pending record.
- `feynman-auditor`: asked why `legacyGame.playGame` has no real VRF resolution and why
  `gasleft`/context are in the outcome hash; confirmed gas-only changes flip win/loss and
  that helper-contract revert/retry bypasses the loss cost.

## Suggested remediation

Immediately pause/withdraw the legacy GamePool proxies `0x1C5759...` and `0x9Cf9Bb...`
(owner-only pause/unpause and withdraw functions exist). Migrate any remaining users to the
current pool and replace on-chain gas/context pseudo-randomness with a real commit-reveal or
verifiable VRF flow, enforce an EOA-or-staked-commitment boundary where appropriate, add
per-block/cooldown limits to legacy pools, and keep `minPoolBalance`/`maxPayoutRatio` gates
consistent with minimum bet sizing.
