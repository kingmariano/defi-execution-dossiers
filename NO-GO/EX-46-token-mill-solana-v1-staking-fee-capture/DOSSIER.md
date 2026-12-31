# Token Mill — Solana V1 first-staker capture of accumulated pending staking fees

**Target:** Token Mill (`token-mill`, queue rank 488, Launchpad / prediction-launchpad; wave 10 agent 19)
**Verdict:** EXTRACTABLE / MEDIUM
**Primary chain / deployed program:** Solana mainnet — Token Mill V1 program `JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J`
**Also in scope (negative for this path / no larger extraction found):** Avalanche V1 `0x501ee2D4AA611C906F785e10cC868e145183FCE4` (1128 markets, 4,550.54 WAVAX), Monad V2 `0xe70d21aD211DB6DCD3f54B9804A1b64BB21b17B1` (191 markets, 92,541.07 WMON; extra chain omitted by DefiLlama), Solana V2 `JoeGXemoPqPeGPEXA3Z3UbjoPoGqqfbg8PD58M7Rqj2` (716 markets, 545.12 SOL; omitted by DefiLlama adapter).

## 1. Addresses / on-chain state used

- V1 program: `JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J`
  - ProgramData: `6zsGWJiR7AB2Fvb3WB2GpY6UVQLy5p4UCo34fprSiuTk`, upgrade authority `3pWygYMy67eX2goU3CBxRTPYD8mxr9g5EvyoZC1Z74qt`, ELF 895,200 bytes SHA-256 `c83bab75bf6c8665cf549a2bd0f35c18a993e5027590834e4a92a2eb2c0a3b21`.
  - Config PDA: `EVEVHBNUQ1gVG3LEMuJJov563CghdPdBB5nXNDHpHEA1` (authority / protocol fee recipient `CTCLCutCXYxGFdCCEg9o4s8bXC4LAiyvnuYuuMY9ycWD`, default protocol share 2,000 bps, referral 5,000 bps).
- V1 markets: 604 `Market` accounts at snapshot slots `484266754..484266931` (program account size 368 bytes; `pending_staking_fees` at offset 344).
- Top exploited market (PoC):
  - Market: `9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM`
  - Base mint: `EqcEv4eVzeXMKAwp1szsCmqZe5kcBqbqE62vi3QMVktM` (Token-2022, 9 decimals)
  - Quote mint: WSOL `So11111111111111111111111111111111111111112`
  - Market quote ATA: `Ea2WZFiU4FJwGpkW28nDH5sx591Zda92AMgcQubWAaoD`
  - `pending_staking_fees = 2,290,908` lamports; market quote balance `2,290,910` lamports (reserve 2 + pending staking 2,290,908); no `MarketStaking` account existed (fresh/non-staked market).
  - `MarketStaking` PDA seeds: `["market_staking", market]`; `StakePosition` PDA seeds: `["stake_position", market, user]`.
- Snapshot inventory: 218 / 604 V1 markets had `pending_staking_fees > 0`. **127** had a fresh accumulator (124 had no `MarketStaking` account; 3 had an existing empty account with `amount_staked=0`, `total_amount_vested=0`, `acc_reward_amount_per_share=0`), holding **71,839,618 lamports** of pending staking fees in total. **25** of those markets were net-positive after non-recoverable account rent and base transaction fee.

## 2. Bug / extraction path

Token Mill V1 splits every trade fee into protocol / creator / **staking** shares (`staking_fee_share` per market, e.g. 6,000 or 8,000 bps). The staking share accumulates on the `Market` as `pending_staking_fees` until a staker claims it through the `MarketStaking` accumulator. On a fresh market (no `MarketStaking` account, or an empty accumulator) the first depositor initializes the accumulator and owns all fees accumulated before them. No minimum stake, whitelist, signature, role, or victim action is required.

Attacker path (all instructions are permissionless; executed by one EOA):

1. Wrap `1,000,000` lamports into the attacker WSOL ATA (create WSOL ATA + system transfer + `syncNative`).
2. Buy base from the same market using the V1 `Swap` instruction (`discriminator 0xf8c69e91e17587c8`, `SwapType::Buy`, `ExactInput`) with **1 lamport**. For the top market this returns `26,967,994` raw base units and pays a small staking fee into the market (`+2` lamports of pending/quote economics).
3. If `MarketStaking` is absent, call `create_staking` (`0xb8db3d428cd47085`) paying 515,000 lamports rent (at the snapshot rent schedule). Call `create_stake_position` (`0x5ca860856679568a`) paying 618,000 lamports rent.
4. Call `deposit` (`0xf223c68952e1f2b6`) with all `base_out`: base moves from user ATA to market base ATA, `MarketStaking.amount_staked`/`StakePosition.amount_staked` are credited, and the fresh accumulator is initialized. The accumulated `pending_staking_fees` becomes claimable by this first position.
5. Call `claim_staking_rewards` (`0xe58daa456f5e0648`): V1 program transfers the pending staking fees in WSOL to the attacker's WSOL ATA and zeroes the market's `pending_staking_fees`. (A second claim returns 0.)
6. Call `withdraw` (`0xb712469c946da122`) to return the deposited base, then V1 `Swap` (`Sell`, `ExactInput`) to sell all base back to WSOL.
7. Close/keep the attacker ATAs (rent is attacker-owned and recoverable; not counted as an economic loss). The `MarketStaking`/`StakePosition` rent is non-recoverable (no close instruction in V1).

### Why this is a state-inconsistency finding, not a normal trade

`Market.pending_staking_fees` is a liability held inside the market quote balance while `MarketStaking.amount_staked == 0`. Before any staker exists, the accumulator is uninitialized. `deposit` does not reject fresh/empty state, does not allocate the pre-existing fees to a treasury/creator, and does not require the first staker to have been present while fees accrued. The first depositor therefore receives fees generated entirely by earlier traders. The EVM V1 `TMStaking.sol` sibling source explicitly comments at lines 211 and 285: *"Note that the first deposit / vesting will receive all the fees accumulated until that point."* That comment indicates the behavior may be an intended bootstrap reward rather than an unintended bug — see Risks/design ambiguity below.

## 3. Before / after state (top market, deployed-program simulation)

Simulation slot range: `484266754..484266931` (read-only `simulateTransaction` against mainnet state; no transaction broadcast). Evidence: `waves/wave_10/work/token-mill/evidence/solana_v1_capture.json` and `.log`.

| Item | Before | After (PoC simulation) |
|---|---:|---:|
| Market `pending_staking_fees` | 2,290,908 lamports | 0 |
| Market quote balance | 2,290,910 lamports | decreases by 2,290,908 (+ small trade fee split) |
| Attacker WSOL wrapped | 1,000,000 lamports | — |
| Attacker WSOL ATA after full cycle | — | 3,290,906 lamports |
| Attacker base balance after | 0 | 0 |
| Gross WSOL delta | — | **+2,290,906 lamports** |
| Non-recoverable `MarketStaking` rent (created) | — | -515,000 lamports |
| Non-recoverable `StakePosition` rent (created) | — | -618,000 lamports |
| Base tx fee (1 signature assumed) | — | -5,000 lamports |
| **Net attacker profit** | — | **+1,152,906 lamports = 0.001152906 SOL** |

At the snapshot SOL price $57.598 (DefiLlama coins API, timestamp 1797870797), top-market net is **≈ $0.0664**. Across all 25 net-positive markets: total net **11,018,739 lamports = 0.011018739 SOL ≈ $0.6347** after the same per-market non-recoverable rent and 5,000-lamport base fee assumption. User ATA rent (base ATA 767,350 + WSOL ATA 754,475 lamports) is recoverable by closing the attacker-owned ATAs and is excluded; even adding an extra close transaction fee (~5,000 lamports/market) leaves the top 25 positive (~10.8M lamports).

Representative positive markets (full list of 25 simulations in evidence JSON):

| Market | Pending staking (lamports) | Gross (lamports) | Net after rent+5k fee (lamports) | Existing staking? |
|---|---:|---:|---:|---|
| `9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM` | 2,290,908 | 2,290,906 | 1,152,906 | no (creates staking, -515k rent) |
| `GTnR9TNasHJitupY4XHEgSnBLkJJb6vQsmRkqYGjftcU` | 2,000,000 | 1,999,998 | 861,998 | no |
| `C3qv4hgCE29oPM346F2G96fB29fPnUoWixXLyNLzmtt6` | 1,767,271 | 1,767,269 | 629,269 | no |
| `DpqwssxBt7kbcVZfYKeyoXp8wN9nqwVGCAXSPKRmG6WG` | 1,664,100 | 1,664,098 | 526,098 | no |
| `3Fy2uvp9rCqWBZB4XL6BYUwD9KeWE8oqDi1mjSg7sd5C` | 1,636,363 | 1,636,361 | 498,361 | no |
| `QLsJj31Yv9LtgJB2u6kbL6tNsqZkCawaSgYX9SB9gvV` | 785,453 | 785,451 | 162,451 | yes, empty acc=0 (-618k only) |
| `8iei1s6xhodeavumFSrauHgBwjGAuVBti6LWtqAixnQN` | 654,845 | 654,843 | 31,843 | yes, empty acc=0 (-618k only) |

The path was checked on a second state class: an existing `MarketStaking` with `acc_reward_amount_per_share != 0` (e.g. `3VXW9GaPFaHYmCy9gdoqqgogMbMZhtJb661stYo2f5tR`) does **not** let a new depositor capture the old pending fees (claim returns 0; roundtrip is loss-making). Likewise markets with nonzero `total_amount_vested` (e.g. `GBy9...`) do not allow new first-depositor capture. Only fresh `amount_staked=0, total_amount_vested=0, acc=0` (or absent staking account) markets qualify.

## 4. PoC and reproduction

- Harness / PoC script: `research/campaigns/remaining-defi-categories/waves/wave_10/work/token-mill/fuzz/solana_v1_pending_fee_capture.py`
- Helper: `.../work/token-mill/fuzz/solana_props.py` (read-only Solana RPC helpers / V1-V2 roundtrip property checks).
- Run:
  ```bash
  cd [local-workspace]
  python3 research/campaigns/remaining-defi-categories/waves/wave_10/work/token-mill/fuzz/solana_v1_pending_fee_capture.py
  ```
- Outputs: `.../work/token-mill/evidence/solana_v1_capture.json`, `.../solana_v1_capture.log`; proof run slots `484266754..484266931` (actual latest run produces a new slot range and re-reads live state; numbers can drift with live trades/claims).
- Solana program code is executed directly through `simulateTransaction` against mainnet state; V1 ProgramData ELF SHA-256 is recorded above. No mainnet broadcast/private key is used.
- Deployed-program V1/V2 curve property checks: `.../work/token-mill/fuzz/solana_props.py`, output `.../evidence/solana_roundtrip_checks.json` — 10 randomized V1 buy+sell roundtrips (all loss-making; max -1,984 lamports) and 10 V2 roundtrips (all loss-making; max -12,866 lamports); wrong V2 `fee_reserve` rejected with `AnchorError caused by account: fee_reserve ... ConstraintAddress (2012)`.

## 5. Economics and gate

- **Capital/timing gate:** attacker must act before any other staker on a fresh market. At the proof snapshot 127 markets had capturable pending fees; 25 were net-positive. Pending fees grow with trades and can be consumed by another staker/claim at any time, so this is a race/monitoring opportunity rather than a permanently locked pot.
- **Working capital:** 1,000,000 lamports WSOL wrapped (recovered in-cycle) plus 1,133,000 lamports non-recoverable rent on a no-staking market (515k staking + 618k stake position) and ~5,000 lamports base fee; on an existing empty-account market only 618,000 rent is needed. No flash loan, bridge, slippage beyond the tiny 1-lamport buy/sell roundtrip (~2 lamports), or victim action is required.
- **Net result:** 25/25 simulated positive markets yield **+11,018,739 lamports (0.011018739 SOL)** total after assumed fees/rent; top market **+1,152,906 lamports**. The total value is small (~$0.63 at snapshot SOL price), which is why confidence is **MEDIUM** rather than HIGH.

## 6. Risks, design ambiguity and scope limits

1. **Possible intended design:** EVM sibling `TMStaking.sol` documents that the first deposit/vesting receives all fees accumulated until that point. If the parent treats this explicit bootstrap incentive as documented design rather than a vulnerability, Token Mill should be reclassified as **NOT_EXTRACTABLE/HIGHEST** for the remaining components (EVM V1/V2, Solana V1/V2 curve trading, V2 fee-reserve/roles, etc.). The capture itself is still a real, executable, permissionless value transfer on the deployed Solana V1 program.
2. **Tiny economics / race:** total snapshot net is ~0.011 SOL (25 markets); pending fees and first-staker state are mutable on live mainnet. A later operator/attacker can capture or change the set; the PoC is a snapshot simulation at the recorded slots.
3. **Rent schedule:** calculations use the live rent values observed at the proof slot: 72-byte `MarketStaking` 515,000 lamports, 112-byte `StakePosition` 618,000 lamports; base fee 5,000 lamports/signature. Older accounts created in the past may hold legacy higher rent (e.g. markets with existing staking), which does not affect the new accounts the attacker creates.
4. **Attacker ATA rent:** counted as recoverable attacker-owned value, not a cost; if the attacker leaves ATAs open, net value is still held in the attacker's accounts (closed later).
5. **No larger extraction found on other components:** Avalanche V1 1128 markets total 4,550.54282959907 WAVAX and Monad V2 191 markets total 92,541.06864164764 WMON have zero excess quote/base after exact reserve+pending reconciliation; top V1 and V2 markets match reserve/fee balances at pinned blocks; Safe/proxy admin roles are 2/5 multisigs and privileged; Solana V2 has 545.116891875 SOL WSOL across 716 markets with 9 permissioned markets zero quote balance; V1/V2 audits (BailSec, Sec3) issues are fixed/acknowledged and not reachable on configured standard quote assets (WAVAX/WMON/WSOL). The V2 fee reserve is address-constrained and wrong fee_reserve is rejected.

## 7. Cross-reference / evidence files

- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_10/results/token-mill.json`
- Address discovery: `research/campaigns/remaining-defi-categories/addresses/token-mill.json` (lineage for Avalanche V1, Monad V2 extra, Solana V1/V2; four families, all 2,639 markets accounted through factory/program indexes)
- Evidence: `waves/wave_10/work/token-mill/evm_state.json`, `solana_state.json`, `evidence/solana_v1_capture.json`, `evidence/solana_roundtrip_checks.json`, `evidence/v1_forge.log`
- Foundry harnesses: `work/token-mill/fuzz/test/TokenMillV1Fork.t.sol`, `TokenMillV2MonadFork.t.sol`, `TokenMillV1Invariant.t.sol`, `TokenMillV2Invariant.t.sol`, `src/Interfaces.sol`.
