# AvaLove — RouletteGameV3 `revealMultiBet` first-seed selection lets any player force a winning reveal and drain the cUSD house pool

- **Target:** `avalove` (AvaLove), queue rank 1345, wave 27, agent 23
- **Track / category:** `prediction-launchpad` / `Launchpad`
- **Chains:** Avalanche C-Chain (43114), Robinhood Chain (4663)
- **Verdict:** `EXTRACTABLE`, confidence **MEDIUM** (HIGH for the unprivileged token extraction; USD realization is gated on cUSD par/issuer liquidity — see Economics)
- **Primary address:** `RouletteGameV3` cUSD Roulette `0x98B2973f55E1a47BF9722C71aC0E8C24FDa1844F` (Avalanche)
  - Factory: `RouletteFactoryV3` `0x001AfbeEdd4524f46f697356E19c83136f67DB9E`
  - Stake token: `CasinoUSD` cUSD `0xBbdE1692Bce2D1D2e02DdDD8AeCebD21D1CaEF9C` (6 decimals)
  - Owner / creator: `0xAA1A1c49B8fd0AA010387Cb2d8b5A0fc950205aB`
- **Secondary finding (same deployer, legacy family):** synchronous weak RNG in pre-V3 `RouletteGame` deployed by `RouletteFactory` at `0x8d0e457e9a61655153f5521e1f43d31f5490ac74` etc.; legacy pools hold ORDER/AVLO/NEWZ/ARENA — see §7.

## 1. Summary of bug

`RouletteGameV3` adds a batched `commitMultiBet` / `revealMultiBet` path to allow up to ten
number/colour/dozen bets in one transaction. Every bet in a batch stores the same
`commitBlock`. In `commitMultiBet` the caller chooses `betTypes[]`, `numbers[]`, `amounts[]`
with no uniqueness restriction, so the caller can place ten identical straight-number bets.

In `revealMultiBet(uint256[] calldata betIds)`:

```solidity
Bet storage firstBet = bets[betIds[0]];
...
bytes32 commitHash = _getCommitHash(firstBet.commitBlock);
bytes32 seed = sha256(abi.encodePacked(
    commitHash, firstBet.player, firstBet.amount, betIds[0]
));
result = uint8(uint256(seed) % 37);

for (uint256 i = 0; i < betIds.length; i++) {
    Bet storage bet = bets[betIds[i]];
    require(bet.player == firstBet.player, "Player");
    require(!bet.settled, "Settled");
    require(bet.commitBlock == firstBet.commitBlock, "Same block required");
    bool won = _isWin(bet.betType, bet.number, result);
    ...
    payout = _calculatePayout(bet.betType, bet.amount);
    payout = (payout * config.rtpBasisPoints) / 10000;
    ...
}
```

The outcome is derived **only from `betIds[0]`** (its `amount` and id), and that same result
is then applied to every bet in the array. The player controls which bet id is first after
the commit block hash becomes public. After the commit transaction is mined, the block hash
(and therefore each candidate seed/result) is public before reveal. The attacker computes
`result_j` for every one of its committed bets `j`; if **any** `result_j` equals a number the
attacker covered, the attacker puts that bet `j` first in `revealMultiBet` and settles all
bets with that result. Because all bets are on the same covered number (or a covered set),
the winning bet(s) pay 36× (× RTP 0.90 = 32.4×) while the attacker only staked 10× the
minimum/amount.

This is a seed-selection / shared-outcome bug, not merely "public randomness": a single-bet
commit-reveal is not profitable because a losing bet cannot be cancelled, but the multi-bet
path lets the attacker choose among up to ten independent candidate seeds for the same
batch and settle the batch under the most favourable one. The cost of a failed batch is only
the ten small stakes; the expected value is strongly positive (see Economics).

## 2. Exact exploit path (pinned state, Avalanche block 103,938,181 / current reads 103,941,xxx)

Pinned state of `0x98B297...` (verified via `poolBalance()`, `totalShares()`, `config()`,
`token()` and `balanceOf()`):

| Field | Value |
|---|---:|
| `token` | cUSD `0xBbdE1692...` (6 decimals) |
| `poolBalance` | `101772820000` = **101,772.82 cUSD** |
| `totalShares` | `100000000000` = 100,000 cUSD initial LP |
| cUSD token balance of game | `102398320000` = 102,398.32 cUSD (pool + 625.5 cUSD unclaimed game fees) |
| `rewardPerShareStored` | `6255000000000000` |
| `config` | `rtp=9000` (90%), `feeBasisPoints=2500` (25%), `maxWinBasisPoints=1000` (10%), `minBet=1_000_000` (1 cUSD), `maxBetPoolRatio=1000` (10%) |
| `totalBets` / `totalVolume` | live (game has activity; creator `0xAA1A...`) |

Step-by-step (all transactions are ordinary user transactions; no role/admin/insider key):

1. Attacker obtains cUSD (or already holds it; the cUSD token is an open ERC-20 — the game's
   own cUSD balance is 102,398 cUSD). Attacker calls `cUSD.approve(game, max)`.
2. Attacker calls `commitMultiBet` with ten identical bets:
   - `betTypes = [0,0,...,0]` (straight number)
   - `numbers  = [1,1,...,1]` (same number; duplicates are not rejected)
   - `amounts  = [29_000_000, ..., 29_000_000]` (29 cUSD each; total stake 290 cUSD).
   - With pool 101,772.82 cUSD: `maxBet = pool * 10% = 10,177.282 cUSD` (total 290 <=
     maxBet); `maxWin = 10,177.282 cUSD`; `totalPotentialPayout = 10 * 36 * 29 = 10,440
     cUSD <= maxWin + totalAmount = 10,467.282 cUSD` -> passes all checks.
   - Fee transfers: platform 3% = 8.7 cUSD, creator 1% = 2.9 cUSD, staker/game fee 25% =
     72.5 cUSD; `poolBalance += 205.9 cUSD` (amount after fees).
   - Bet ids `id_0..id_9` all store `commitBlock = block.number`.
3. In the next block, blockhash `H = blockhash(commitBlock)` is public. For each
   `j=0..9`, compute
   `r_j = uint8(uint256(sha256(abi.encodePacked(H, attacker, 29_000_000, id_j))) % 37)`.
   If any `r_j == 1`, the attacker picks that `j` as `betIds[0]`.
4. Attacker calls `revealMultiBet([id_j, other nine ids])`. The contract derives
   `result = 1` from `firstBet` and settles **all ten** number-1 bets as wins. Each pays
   `36 * 29 * 90% = 939.6 cUSD` -> **9,396 cUSD** paid to attacker in the same call.
   - `poolBalance` change: `+205.9 - 9,396 = -9,190.1 cUSD`.
   - Attacker net: `-290 + 9,396 = +9,106 cUSD` on the winning round.
5. If no `r_j == 1` (probability `(36/37)^10 = 76.02%`), the attacker simply repeats in a new
   block; the failed round loses the 290 cUSD stake. Expected profit is still strongly
   positive (below), and the attacker may use a helper contract to submit multiple
   `commitMultiBet` calls in the same block (e.g. 50-290 bets across calls) to raise the
   success probability to 99.9%+ while keeping total stake under the same `pool/350`
   cap.
6. Repeat until `poolBalance` is drained. Each round's maximum stake can be sized
   `totalStake <= poolBalance / 350` (from `35*S <= 10%*pool`), so the maximum payout is
   ~9.26% of pool per successful round and the expected extraction is ~1.9% of pool per
   round; theoretically nearly the entire 101,772.82 cUSD pool can be drained.

### Probability / expected-value math

For one `commitMultiBet` of 10 identical bets on number 1:
- Success probability per attempt: `p = 1 - (36/37)^10 = 0.2398` (23.98%).
- Winning payout: `10 * 29 * 36 * 0.90 = 9,396 cUSD`; total stake: 290 cUSD.
- Expected value per attempt:
  `p*9,396 - (1-p)*290 - (actually stake is paid on all attempts: 290)`
  `= 0.2398*9,396 - 290 = 2,253 - 290 = +1,963 cUSD` (approx; exact on success net vs
  failure net: `0.2398*9,106 - 0.7602*290 = +1,963 cUSD`).
  (On a failed round the ten bets lose the full 290 stake; on success the attacker nets
  +9,106 cUSD.)
- With 50 bets same number/amount split across calls in one block (stake still 290 cUSD):
  success `1-(36/37)^50 = 74.6%`, payout still 9,396 cUSD, expected net ~`0.746*9,106 -
  0.254*290 = +6,720 cUSD` per block; with 290 bets of 1 cUSD (stake 290): success 99.95%,
  payout 9,396 cUSD, expected net ~9,132 cUSD in one round.
- Gas on Avalanche at observed `gas_price = 20 gwei` (`20000000150 wei`):
  `commitMultiBet` + `revealMultiBet` for 10 bets is roughly 0.5-1.0M gas ~
  `0.01-0.02 AVAX` (~$0.06-$0.12), negligible vs ~$9,000 face payout (and negligible vs
  repeated rounds).

## 3. Before / after state (local PoC, verified exact source)

Local Foundry PoC against the exact Sourcify verified `RouletteGameV3` source (compiled
0.8.24, viaIR, optimizer runs=1, paris; runtime logic byte prefix identical to deployed
`0x98B297...` up to the appended metadata hash — 16,932 of 16,975 bytes identical):
`research/campaigns/remaining-defi-categories/waves/wave_27/work/avalove/local_min/test/AvaloveLocalExploit.t.sol`

Test `test_exploit_repeated_rounds_cusd` (3 attempts: 2 failed, 1 winning):
- `attacker_start`: `5,000,000,000` (5,000 cUSD)
- `attacker_end`: `13,526,000,000` (13,526 cUSD)
- **`attacker_delta`: `+8,526,000,000` = +8,526 cUSD** (after paying two failed 290 cUSD
  stakes and one 290 cUSD winning stake, receiving 9,396 cUSD)
- `pool_start`: `101,772,820,000` (101,772.82 cUSD)
- `pool_end`: `92,994,520,000` (92,994.52 cUSD)
- **`pool_delta`: `-8,778,300,000` = -8,778.30 cUSD** (9,396 payout minus 3 × 205.9 net
  stake added from the three commits)
- Log: `work/avalove/evidence/local_poc.log`.

Note: the local test mints 5,000 cUSD to the attacker only to pay the stakes; the contract
logic, amounts, config, and payout math mirror the pinned deployed cUSD Roulette state.
The only source difference from the deployed runtime is the Solidity-embedded metadata
hash (last 43 bytes of runtime bytecode); all executable bytecode bytes are identical.

## 4. Economics / realization gate

- **Token-denominated:** +8,526 cUSD net in 3 rounds in PoC, scaling to the full 101,772.82
  cUSD pool across repeated rounds (max payout per success ~9.26% of pool). Capital
  requirement is only the per-round stake (10-290 cUSD) plus gas; no flash loan or role is
  needed.
- **USD nominal:** cUSD is `CasinoUSD` ("Casino USD", 6 decimals, `MAX_SUPPLY` 1B, mint/burn
  by admin, `0xBbdE...`), and its sole indexed Trader Joe Liquidity Book pair
  `cUSD/USDC` (`0xb7D9cf2Fe9f21aB6bc9DA51399b6eeaB40462366`) is quoted at ~$0.999 with
  ~$929k reported reserve. **Caveat / gate:** actual on-chain reserve of that pair is
  1,000,000.308555 cUSD vs only 1.701368 USDC (ERC-20 `balanceOf`), so immediate secondary
  market USDC exit is limited; GeckoTerminal reserve/price is stale/one-sided. Realizing
  full USD depends on the cUSD issuer/par redemption or finding a deeper cUSD market.
  Since the casino's house liquidity is denominated in its own stablecoin and 786,234 cUSD
  sits across the eight cUSD games, the damage is direct protocol insolvency of 101,772.82
  cUSD (plus other cUSD game pools if other games' bugs are used), and cUSD is freely
  transferable.
- **Gate:** USD realization gate = cUSD secondary liquidity / issuer redemption, not
  attacker capability. Confidence set to **MEDIUM** for this reason; token extraction is
  **HIGH** confidence and deterministic in the winning branch.

## 5. PoC / reproduction

- Local harness: `research/campaigns/remaining-defi-categories/waves/wave_27/work/avalove/local_min/`
  - `test/AvaloveLocalExploit.t.sol`
  - `src/RouletteGameV3.sol` (exact Sourcify sources for `0x98B297...`)
  - `evidence/local_poc.log`
  - Run: `cd .../work/avalove/local_min && forge test --offline --match-path test/AvaloveLocalExploit.t.sol -vv`
- Fork harness (address/state material): `work/avalove/fuzz/test/AvaloveRouletteExploit.t.sol`,
  `work/avalove/fuzz/run_anvil_poc.sh`; earlier fork attempt failed only at local port
  collision when starting anvil (the local exact-source PoC above is the canonical proof;
  fork block state was read from Avalanche mainnet RPC).
- Sourcify proof for deployed code: `evidence/roulette_cusd_sourcify.json` (`match:
  exact_match`, solc 0.8.24+commit.e11b9ed9, viaIR true, optimizer runs 1, evmVersion
  paris; source keys include `src/RouletteGameV3.sol`).

## 6. Risks / notes

- No admin/insider path is needed. The exploit requires only two normal transactions per
  round (commit + reveal) plus token approve; no role, whitelist, signature or governance
  action.
- The deployed Roulette games on Robinhood Chain (`0x8c6Ac58DE...` and `0xc5397D...`,
  AVLO) use the same `RouletteGameV3` source and have the same bug (pools 7.34M AVLO and
  22.8 AVLO at pinned block). They are lower USD value today but drainable by the same
  code.
- Other V3 Roulette instances with smaller pools (AVLO/XENNY/WHEREMALEK/JAGENT/DISCLOSER)
  share the identical bug.
- The cUSD games were created/owned by `0xAA1A...` and were funded with cUSD; the attack
  drains the LP/house pool (`poolBalance`) and also consumes/distributes staker fee
  accounting, so later stakers/owner are harmed too.

## 7. Secondary finding — legacy pre-V3 `RouletteGame` synchronous weak RNG

The deployer `0x87a7...` also deployed eight legacy `RouletteFactory` versions plus
`RouletteFactoryV2` (code verified, e.g. `0x2cc793...`, `0x8d0e45...`, `0xd55c0f...`)
that are **not** in the DefiLlama adapter (lineage sweep addition). Their `RouletteGame`
source (`legacy_factory_src.txt`) resolves bets synchronously in `placeBet`:

```solidity
function _spin() private returns (uint8) {
    _nonce++;
    uint256 seed = uint256(sha256(abi.encodePacked(
        block.prevrandao, block.timestamp, block.number,
        msg.sender, _nonce, blockhash(block.number - 1), gasleft()
    )));
    return uint8(seed % 37);
}
```

`_spin()` uses `gasleft()` (and caller context) as seed input while settling in the same
transaction. A helper contract can call `placeBet` via a revertible subcall and retry with
different gas limits / outer gases; a losing outcome is reverted (rolling back the wager),
and a winning gas combination pays `36×` (×RTP) to the attacker. This is the same
mechanism as the documented `cronos-bet` legacy GamePool finding.

Legacy `RouletteGame` pools enumerated via `games(i)`/`getGames` (all from the same
deployer family) include:
- `0x343766783406349fba9e23c941c1833590ffd7b2` (`ORDER` token, pool 859,766.16 ORDER,
  70 bets) — ORDER has a live WAVAX pair (GeckoTerminal price ~$2.94e-7, ~$3.5k liquidity),
  pool value ~$0.25;
- `0xdf527757383eff2a93096869eaf24eb6d159a0b7` (`NEWZ`, pool 1,010,776 NEWZ, 117 bets);
- `0x22c8088408c3d2a930b204af2e92a81f317405be`, `0x796106c8...`, `0x612d3d5b...`,
  `0x597251b6...`, `0x20d3d178...` (AVLO pools ~13k-110k AVLO each);
- `0xbf7f0f9e...` (ARENA 245), plus legacy V2 games at pool 0 and a CrashFactoryV2 game
  holding 0.000937 WAVAX.
Legacy games with non-zero pool are listed in `addresses/avalove.json` and
`work/avalove/evidence/legacy_games.json`; all are unprivileged-drainable in principle,
but their current USD value is small (~$0.3 ORDER + dust) compared to the cUSD Roulette
pool. They are recorded as a secondary EXTRACTABLE surface (same result file note; no
separate EX number assigned).
