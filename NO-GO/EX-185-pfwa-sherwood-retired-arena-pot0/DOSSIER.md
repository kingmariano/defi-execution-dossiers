# PFWA Sherwood — retired `SherwoodArena` stranded `pot(0)` capture

- **Protocol:** PFWA Sherwood (PvP arena / Uniswap v4 hook game on PFWA)
- **Chain:** Robinhood Chain (chain ID 4663)
- **Pinned fork block:** 145282557 (timestamp 1798074261, 2026-12-24T01:04:21 UTC; base fee 20,006,000 wei)
- **Verdict:** EXTRACTABLE — confidence HIGH (deterministic fork PoC against deployed verified bytecode; unprivileged fresh EOA)
- **Exploited contract:** retired `SherwoodArena` `0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1` (21,788 B, code hash `84863dafeb857cf61bafc8cec6bbad680dd6e17f6a46b3e29d6c0092fc81cdc0`, Sourcify exact match)
- **Stranded value at pin:** `4,244,046,945,969,413` wei = `0.004244046945969413 ETH`, all in `pot(0)`
- **Token:** PFWA `0xa934bA4F59070149d37A93F8A002Af79BAe35563`
- **Attacker:** any unprivileged EOA (PoC uses `0xA11CE`; no roles, approvals, or prior state)

## Bug

The retired `SherwoodArena` was deployed with its game state at `currentRound = 1234` but never played in round 0. Its ETH balance `4,244,046,945,969,413` wei sits entirely in `pot(0)` (also `pot(0) == address(this).balance`), while `playerCount(0) == 0`, `pendingFlips(0) == 0`, and `result(0).settled == false`. The retired contract was never removed and remains fully callable.

The core defect is that `settle(round, maxPlayers)` accepts an **empty round** (`playerCount(round) == 0`) with a non-zero pot and rolls 83% of that pot into the **current live round's pot** as if it were normal rollover. A new player can therefore enter the live round as its only player and claim the top1 and king prizes, taking the stranded ETH. There is no role/owner gate on `settle`, `play`, or `claim`.

## Path

1. **Call `settle(0, 100)` from any EOA.** The empty round 0 settles; 83% of `pot(0)` is credited to `pot(1234)` (`currentRound` remains 1234):
   - `pot(0)` before: `4,244,046,945,969,413` wei
   - rollover to `pot(1234)`: `3,522,558,965,154,613` wei (exact floor of 83%)
   - buyback leg (17%): `721,487,980,814,800` wei
2. **Call `play(0, 0, address(0))` with `0.001 ETH` (`1,000,000,000,000,000` wei)** from the same EOA. It is the only player in round 1234, has 1 point, and receives `27,550,754,133,495,999,850,317` raw PFWA (`27,550.754133495999850317 PFWA`) held in its own wallet.
3. **Warp past `roundEnd(1234) + SETTLE_DELAY + 1`** (`ROUND_LENGTH = 3600`, `SETTLE_DELAY = 900`) and call `settle(1234, 100)`. Attacker is both `top[0]` and `king`; `result(1234).settled = true`.
4. **Call `claim(1234)`**. `heldToClaim` passes because attacker still holds the PFWA bought in play. Contract pays:
   - top1 prize: `1,409,023,586,061,845` wei
   - king prize: `281,804,717,212,369` wei
   - **total prize:** `1,690,828,303,274,214` wei (`0.001690828303274214 ETH`)
5. Attacker started with `0.01 ETH` test capital, spent `0.001 ETH` stake, ends with `10,690,828,303,274,214` wei before gas. Net over stake = **+690,828,303,274,214 wei** gross (`0.000690828303274214 ETH`), plus the unsold PFWA bag. After gas (1,777,988 gas at 20,006,000 wei base fee = `35,570,427,928,000` wei), **net +655,257,875,346,214 wei** (`0.000655257875346214 ETH`, ≈ **+$0.998** at ETH ≈ $1,523.62), plus 27,550.7541 PFWA.

## Before / after state at block 145282557

Before:
- `SherwoodArena` `0x097A...` ETH balance: `4,244,046,945,969,413` wei
- `pot(0)`: `4,244,046,945,969,413` wei
- `currentRound()`: `1234`; `GENESIS()`: `1793631600`; `ROUND_LENGTH()`: `3600`; `SETTLE_DELAY()`: `900`; `playFeeBps()`: `0`; `taxQueue()`: `0x0`
- `playerCount(0)`: `0`; `pendingFlips(0)`: `0`; `result(0)`: `settled = false`
- Attacker EOA balance: `10,000,000,000,000,000` wei (`0.01 ETH` test capital)
- PFWA balance of attacker: `0`

After `settle(0, 100)`:
- `pot(0)` = `0` (empty round settled); `pot(1234)` = `3,522,558,965,154,613` wei
- buyback leg = `721,487,980,814,800` wei

After `play(0,0,0)` with `0.001 ETH`:
- `playerCount(1234)` = `1`; `points(1234, attacker)` = `1`
- attacker ETH balance: `9,000,000,000,000,000` wei
- attacker PFWA balance: `27,550,754,133,495,999,850,317` raw (`27,550.754133495999850317 PFWA`)

After warp + `settle(1234, 100)` + `claim(1234)`:
- `result(1234)`: settled, `top[0] = attacker`, `king = attacker`, `kingReign > 0`
- top1 prize = `1,409,023,586,061,845` wei; king prize = `281,804,717,212,369` wei; total = `1,690,828,303,274,214` wei
- attacker ETH final: `10,690,828,303,274,214` wei; net over `0.001 ETH` stake = **+690,828,303,274,214 wei gross**; after gas **+655,257,875,346,214 wei**
- attacker PFWA: still `27,550.754133495999850317 PFWA` (not sold in PoC)

## Economics

- Gross extraction over the 0.001 ETH stake: `0.001690828303274214 - 0.001 = 0.000690828303274214 ETH`.
- Gas: PoC test uses `1,777,988` gas; at fork base fee `20,006,000` wei, cost = `35,570,427,928,000` wei (`0.000035570427928 ETH`).
- Net after gas: `655,257,875,346,214` wei (`0.000655257875346214 ETH`), ≈ $0.998 at on-chain Blockscout exchange rate ≈ $1,523.62/ETH.
- Additional unsold value: `27,550.754133495999850317 PFWA` received from the 0.001 ETH play, not counted in the ETH net.
- No flash loan, bridging, slippage, or capital lockup beyond the 0.001 ETH stake and gas. The attack is four permissionless calls plus time warp (on mainnet simply wait for round end + 900s settle delay, or bundle after round end).

## PoC path and results

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_26/work/pfwa-sherwood/fuzz/test/OldArenaCapture.t.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_26/work/pfwa-sherwood/fuzz/old_arena_capture.log`
- Test: `test_capturePot0()` — `[PASS]` gas `1777988`
- Logged values:
  - `pot0: 4244046945969413`
  - `startRound: 1234`
  - `liveRound after settle0: 1234`
  - `livePot after settle0: 3522558965154613`
  - `pfwa received: 27550754133495999850317`
  - `top1 prize: 1409023586061845`
  - `king prize: 281804717212369`
  - `prizeTotal: 1690828303274214`
  - `attacker balance final: 10690828303274214`

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/pfwa-sherwood/fuzz
RH_RPC_URL=https://robinhood.drpc.org forge test \
  --fork-url https://robinhood.drpc.org \
  --fork-block-number 145282557 \
  --match-test test_capturePot0 -vvv
```

The test forks Robinhood Chain at block 145282557, pranks fresh EOA `0xA11CE`, and executes the four public calls against the deployed retired Arena. It asserts `pot0 > 0`, empty round 0, rollover after `settle(0,100)`, sole-player play receiving PFWA, and `prizeTotal > 0.001 ETH` after `claim`.

## Discovery / scope notes

DefiLlama's `pfwa-sherwood` adapter lists only the v1 (`0x0C9D...`) and v2 (`0xc33c...`) hooks. Full lineage/repo discovery found **23 Sherwood-family target contracts** across five generations and three support contracts, all on Robinhood Chain (4663), plus 14 external dependencies:

- S1 hook `0x0C9DDD9E45817252D56f70ec015A4E828212a0cc` (ETH 0.000522678357050407 at pin)
- S2 hook `0xc33c907127b94303F578d6Be551C36F45939e0cC` + launcher `0x805879dB0A279f718f951BfF2b6b6fD850549a44` (ETH 0.000151219688109952)
- V2.1 WIF hook `0x45aC5C394f4fD8194fC4868c63A75d606a8A20CC` (ETH 0.005244816358224353)
- Current Arena family: Arena `0x817063839b465823180BedC11601681A42E7d92f` (ETH 0.001667006578553666 + 1,528,482.802310540701103295 PFWA = totalHoldings 1,023,543.863116895736796596 + spare 504,938.939193644964306699), vault `0xE0bF...`, adapter `0x2507...`, deployer `0x8Cbe...`
- **Retired Arena family (exploited):** Arena `0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1` (4,244,046,945,969,413 wei in pot(0)), vault `0x77BC34F3669Ff7dd41C9C2Ca8F0201022f3Cbc68`, adapter `0x195554e3ec0678bF34e37b0E9aBdc5C0b5d89D52`, deployer `0xF178379a521bCc695c3896FD01bCD65b18239D9d`
- Stale Arena family (`0xd872...`/`0x9621...`/`0xbE86...`/`0xcE8D...`) and hidden earlier family (`0xF71d...`/`0x7687...`/`0x69b3...`/`0xc243...`), all 0 ETH/PFWA and no players/pots
- Support: `PonsFeeSplitter 0x9C5d...` (0 ETH), `HoodRand 0xbE51...` (60,000,000,000,000 wei), `PoolPriceAlign 0xbdA0...` (0 ETH)

Lineage: primary deployer/admin `0x420944b441715E34Dd672AE0Eb4526A7AD7d1EEF` (EIP-7702 to CaliburEntry; 43 creations = 33 direct + 10 via Arachnid CREATE2 proxy `0x4e59...`); the four Arena families were each deployed through an intermediate `SherwoodArenaDeployer`; S2 was deployed through `ProjectFactory 0x9C9D...` from tx sender `0xcECc...` via launcher `0x8058...`. All 43 deployer creations were inspected; non-Sherwood creations (PFWA markets 121+, orderbook, Credence, Ham, unidentified) hold no Sherwood-family roles and are listed in `addresses/pfwa-sherwood.json` lineage.

### Secondary residual value noted (not required for the EX)

- Current Arena holds 0.001667006578553666 ETH and 1,528,482.8023 PFWA (1,023,543.8631 totalHoldings + 504,938.9392 spare). Its round 60 has zero players and pot 579,791,159,189,240 wei; no capture path through empty round was demonstrated for current Arena because its active round accounting/constructor may differ, and owner-only spare send/operator buyback are gated.
- V2.1 WIF hook holds 5,244,816,358,224,353 wei, S1 522,678,357,050,407 wei, S2 151,219,688,109,952 wei (plus S2 reserves); these are live game pots and not part of the verified legacy capture.
- Retired old Arena 0x097A... may still hold additional residual ETH after the capture sequence (rollover/buyback legs outside attacker payouts); not counted.

## Risks / caveats

- **One-time stranded pot / race:** once any actor executes `settle(0,100)` and completes the sequence, pot(0) is zero and the opportunity is gone. Another actor could front-run `settle(0)` or play in round 1234 first, changing the payout split. At fork block 145282557 the state is live and unclaimed; verify `pot(0)`, `currentRound()`, `playerCount(0) == 0` immediately before execution. The test executes at the pinned block state.
- **Round timing:** round 1234 ends at `GENESIS + 1234 * 3600` (after block 145282557) and has a 900s settle delay; on mainnet the attacker must wait past round end + delay (or use a post-round fork/state where round 1234 has ended). The attack can use a later live round instead if the same stranded pot is rolled into whatever round is current.
- **Claim holding check:** attacker must still hold the PFWA bought in `play` (or satisfy `heldToClaim`); the PoC holds it and never sells. Selling or transferring before `claim` could reduce/forfeit the prize.
- **Economics:** net ~$1.00 plus 27,550 PFWA at pin; meaningful only as a low-capital permissionless extraction / demonstrates legacy contract risk. The PFWA bag value is not counted in the ETH net; its market price/liquidity is outside this PoC.
- **Source verification:** retired Arena source matches Sourcify exactly and bytecode hash `84863daf...`; no proxy/upgrade admin; owner/operator cannot block public settle/play/claim (no pause in source).
- **Admin/role paths excluded:** owner/operator functions (e.g., `buybackAndBurn`, `sendSpareTokens`, `setOwner`/`setOperator`/`setRoundLength`) are privileged and not counted. The capture uses only public functions.
