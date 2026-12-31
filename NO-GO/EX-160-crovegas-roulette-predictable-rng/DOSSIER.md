# CroVegas — legacy Roulette predictable/attacker-seeded RNG and permissionless settlement (EXTRACTABLE)

- **Target:** CroVegas (`crovegas`, queue rank 1146, Luck Games, primary track `nft-gaming`)
- **Chain:** Cronos (chain id 25), pinned block **113663269** (timestamp 1798055487)
- **Affected contract:** legacy **Roulette 0x6d52893E273FdF990F891D732Ade3Cc197C58399** (verified source `Roulette.sol`, runtime 9163 bytes, codehash `0x5adde90403345903bb8c...`; creator `0x3aAA91749948Ba8aC29aC1EF2D75E0F7E40519Fc`, legacy CroVegas deployer `0x36F93aa71DEbB8f5932f7c9bD598B03a7153C5D7`; referenced in the archived 2025-02 CroVegas frontend bundle as Roulette with its ABI).
- State at pinned block: native balance **0.679188797682279 CRO**; KITTY (`0x4d7c922D6C12CfbF5BC85F56c9ccB1F61f49bf61`) balance **388,533.449968403074119881 KITTY**; `bets.length = 0`; `necessaryBalance = 0`; `nextRoundTimestamp = 1745351181` (long past); `whitelistedTokens[KITTY] = true`; `minBetToken[KITTY] = 2000e18`, `maxBetToken[KITTY] = 10000e18`; `payouts = [2,3,3,2,2,36]`; `numberRange = [1,2,2,1,1,36]`; `creator` and `houseTaxCollector` are EOAs.

## Bug
`spinWheel()` is **public** and settles all queued bets using a deterministic, attacker-influenceable value:

```solidity
Bet memory lb = bets[bets.length - 1];
uint256 winningNumber = uint256(keccak256(abi.encodePacked(
    block.timestamp, block.prevrandao, blockhash(block.number - 1),
    lb.betType, lb.player, lb.number
))) % 37;
```

- On Cronos, `block.prevrandao` is 0 and `blockhash(block.number-1)` / `block.timestamp` are known on-chain; the **last bet is attacker-supplied** via `betToken`/`betETH`, and `player` is the attacker.
- There is no settlement deadline/forced draw: a bettor can place a main bet, then place a tiny seed bet chosen so the resulting `winningNumber` equals the exact number of the main bet (36x payout), then call `spinWheel()` in the same transaction. Because the seed bet is placed after the main bet, it becomes `bets[bets.length-1]`; the helper contract can compute the resulting W off-chain or on-chain and choose the main bet's number `W` to match.
- `betETH`/`betToken` have no reentrancy guard but no callback is needed; `spinWheel` is not access-controlled; `cashOut` is public and zeroes `winnings` before transfer.

## Path / PoC
Harness: `research/campaigns/remaining-defi-categories/waves/wave_23/work/crovegas/fuzz/test/ExploitCroVegas.t.sol` (Foundry, forks deployed Cronos code at block 113663269).

1. Start with 5 CRO (attacker EOA/contract). Buy KITTY on the VVS KITTY/WCRO pair `0xdc1ff76d4737b2F54bbF42656FB998650b7A2b00` with 1 CRO → **19,795.5286 KITTY** (reserves `r0=366,955,103.3414 KITTY`, `r1=18,480.6635 WCRO`).
2. Approve Roulette for KITTY.
3. Choose seed bet `betType=0` (color), `number=0`, `player=address(this)`, `seed amount=0.01 CRO` (minBetETH). Compute W = keccak256(abi.encodePacked(block.timestamp, block.prevrandao, blockhash(block.number-1), 0, address(this), 0)) % 37 (0..36).
4. `betToken{value: 1 CRO}(KITTY, 10,000 KITTY, 5, W)` — exact-number bet at 36x; `necessaryBalance + 360,000 KITTY <= 388,533 + 10,000 = 398,533 KITTY`, passes. The 1 CRO msg.value is forwarded to `creator`.
5. `betETH{value: 0.01 CRO}(0, 0)` — becomes last bet (`lb`), paying 6% bet tax to `houseTaxCollector` (netBet 0.0094 CRO, payout 0.0188 CRO <= contract balance).
6. `spinWheel()` — computes the same W from the seed bet; main exact-number bet wins → `winnings[this][KITTY] += 36 * 10,000 = 360,000 KITTY`; `necessaryBalance[KITTY]` reduced by 360,000; bets deleted.
7. `cashOut{value: 1 CRO}(KITTY)` — 1 CRO forwarded to creator; transfers **360,000 KITTY** to attacker.
8. Sell all KITTY (`369,795.5286`) back to the VVS pair → **18.5512 CRO** unwrapped from WCRO.

## Before / after and economics (pinned block 113663269)
| item | before | after |
|---|---:|---:|
| attacker CRO (start 5 CRO) | 5.000000 CRO | **20.541209120789085529 CRO** |
| Roulette KITTY | 388,533.449968 KITTY | 38,533.449968 KITTY |
| Roulette native | 0.679188797682 CRO | ~0.678588797682 CRO (seed net added, tax sent) |
| attacker KITTY after cashout | 19,795.528578 | 369,795.528578 (then sold) |

- **Net profit: +15.541209120789085529 CRO** (~$0.502 at CRO $0.03231), after 1 CRO betToken fee + 0.01 CRO seed + 1 CRO cashOut fee and 0.3% AMM fees; gas on Cronos negligible. Gross value paid out from Roulette = 360,000 KITTY (~17.63 CRO at the pinned VVS price); attacker's KITTY profit = 350,000 KITTY.

## Risks / notes
- `maxBetToken[KITTY]` caps the main bet at 10,000 KITTY, so a single cycle extracts 350,000 KITTY (~19.5 CRO worth at the pinned VVS price, net ~15.54 CRO); repeated cycles are limited by remaining KITTY (38,533) and the 2 CRO per-cycle creator/cashOut fees.
- KITTY price/liquidity is thin (VVS KITTY/WCRO reserves 18,480 WCRO / 367M KITTY); the pinned-block calculation uses actual reserves, and selling 369,795 KITTY is ~0.1% of the pool.
- Secondary observations on the same CroVegas family (not relied on for the EX): CoinFlip v2 `0xbD28...` holds ~$1.01 tokens and `fetchRandom(100)` returns 1..100 with `>=50` giving a 51% win tail at 2x payout (positive ~2% token bet EV) with weak block-field randomness (`block.difficulty` = 0 on Cronos); MultiTokenLottery v2 `0xba5b...` holds ~$102.5 priced tokens + 100 CRO but all `requestRandomness`/`fulfillRandomness`/`startLottery`/whitelist functions are owner-gated (revert for attacker) and `buyTicket` requires an EOA and token transfer.
- Fix: use a verifiable randomness source (Witnet/Chainlink VRF), API3/VRF commit-reveal with block commitment, and/or make settlement forced/automatic and decouple the outcome from the last bet's fields; require bet settlement deadline.

## Reproduction
`cd research/campaigns/remaining-defi-categories/waves/wave_23/work/crovegas/fuzz && forge test --match-path test/ExploitCroVegas.t.sol -vvv` — PASS at Cronos block 113663269 (W=25; net +15.541209120789085529 CRO = 15541209120789085529 wei); log in `evidence_crovegas.log`, state summary in `../pinned_state.json`.
