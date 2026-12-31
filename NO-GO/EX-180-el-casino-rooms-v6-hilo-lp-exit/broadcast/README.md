# EX-180 — EL-Casino Rooms V6 HiLo two-step LP exit (Robinhood Chain, chainId 4663)

**Verdict: NO-GO (`no_go`)** — the V6 `claimUnstake()` bug is real and fork-proven at block **145888100**
(2026-12-24T20:03:54Z, hash `0x82f75b2afdf808e419b0298d70b954c561ed1b3cee6b1e2cfee913da2c79bb34`),
but the dossier's profit is unrealizable:

- Dossier priced WTF at **$0.000002332/token** and counted the 899.84M WTF pool reserve as "$2,108".
  Live on-chain WTF/WETH 1% pool `0x8c0C...` `slot0` gives **995,310,084 WTF per WETH** = **$1.537e-6/WTF**
  at ETH $1,530.15; more importantly the pool holds only **0.000180423 WETH = $0.276** of exit liquidity.
  It holds 899.84M WTF (value $1,384 on paper) but the WETH side is dust.
- Fork-proven full round trip (`test/RoundTrip.t.sol`, optimal `BUY_WETH=0.0037 ETH`): buy WTF → run exploit
  → sell WTF yields **+0.000143423 WETH = $0.219** before gas. Measured gas 6,690,021 at pin gas price
  20,046,000 wei = 0.0001341 ETH = **$0.205**; Across round-trip fees ~$0.040; **all-in net ≈ -$0.026**.
- Even the hard ceiling if WTF/TEST could be sold at spot with zero fees/gas is the combined pre-existing WETH
  in both HiLo pools: 0.000180423 + 0.000242111 = **0.000422534 WETH ≈ $0.647** — below the $5 GO floor
  and below effective bridge costs/minimums.
- V7 fixes the share pricing (`_exitValue` uses `availableLiquidity()`); V6 remains live and unpaused.

**Do not broadcast for profit.** The package is complete/guarded for auditability and reproducibility.
Confirmation string for broadcast: `YES_I_UNDERSTAND_EX180`.

## Addresses (Robinhood Chain, chainId 4663, pinned block 145888100)

| Role | Address |
|---|---|
| Target V6 HiLo room (WTF) | `0x7Fa82e87c6b72c323aA60E215376450A30536d61` |
| Sibling V6 HiLo room (TEST) | `0x666C9c3C327047B6E57e0c2e12bff43374DB95F3` |
| V6 HiLo factory (`getTotalGames=2`) | `0x69EeAB0020EbD064AFAA8e35D0E64f6b8a2842b4` |
| WTF token (18 dec) | `0x334eCF7C48AF13c035d17856f980699Aa76f47fd` |
| TEST token (18 dec) | `0xF60E383667DDCdf98327601dAb236e41bF673537` |
| WETH (18 dec, token0) | `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` |
| WTF/WETH 1% pool (`0x8c0C...`, token1=WTF) | `0x8c0C346DB1fC61C710e45fe50A767a50febee776` |
| TEST/WETH 1% pool (`0xcCa4...`, token1=TEST) | `0xcCa42D24de71d557f5811dDb81d997C3Bc64013D` |
| Uniswap V3 factory on Robinhood | `0x1f7d7550B1b028f7571E69A784071F0205FD2EfA` |
| CasinoHubV6 (`feeInfo` treasury 1%) | `0x66DF90B6B074f7c49906c2bB0A8E5bf3773879d0` |
| Room owner / initial LP | `0xEFe0E7cFb9897Cc0A6EC49100342490E59a2Fbf3` |

Explorer: https://robinhoodchain.blockscout.com/address/0x7Fa82e87c6b72c323aA60E215376450A30536d61

Deployed runtime codehashes (unchanged at pin and dossier pin 145270000): target game 16,833 B
`0x4ec4f84b659620c135dd2f9dde49a6376224cf72e7f543307a8880440063ea10`; sibling 16,833 B
`0x9ac0bcdbdb9b7aeb4d654ee51e0d96895868bea3194d931a5b54ea035bf23f38`; WTF 6,692 B
`0x48370e81416e49d4b3d10891471825ca7a6bd6fc074dc4404c9e465bf55a391b`; pool 22,142 B
`0xefa1ad6619f6068e096b60b7f56f7322a0915dabf0d788d99df6295c46aea8f6`.

## Files

- `foundry.toml`, `lib/forge-std/` (vendored; unlisted) — solc 0.8.24/via_ir build config.
- `test/FreshPinProof.t.sol` — re-derives target exploit, sibling TEST exploit, and no-bets negative control at pin 145888100.
- `test/ExitLiquidity.t.sol` — direct Uniswap V3 swap of 689,783 WTF into the official pool: receives 0.000180423 WETH (all pool WETH minus 10 wei).
- `test/RoundTrip.t.sol` — full state round trip: WETH → buy WTF → exploit → sell WTF; measures real net WETH and gas (`BUY_WETH` default 0.005, optimal 0.0037).
- `script/StagedAttack.s.sol` — staged `ACTION=open|reveal|request|claim|settle` Foundry script (`vm.startBroadcast`), preflights chain/codehash/version/token/paused/shares; required for live staging because of 244 + 36,000 L2-block waits.
- `run.sh` — preflight + dry-run default (fork tests, no key needed); guarded broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180`, `PRIVATE_KEY`, `ACTION`.
- `submit.sh` — guarded wrapper delegating to `run.sh`.
- `unsigned_txs.json` — calldata templates (no keys).

## Environment variables (names only)

| Name | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Robinhood Chain RPC (chain id 4663); archive state supporting block 145888100 for fork tests (e.g. an archive provider) |
| `PRIVATE_KEY` | broadcast only | Broadcaster key from env only; never echo/store |
| `ACTION` | broadcast only | `open`, `reveal`, `request`, `claim`, or `settle` |
| `STAKE_A` | no | default `2000000000000000000000000` (2M WTF) |
| `N_BETS` | no | default `20` |
| `START_ID` | no | reveal start id; default `totalStreaks - N_BETS` |
| `STEPS` | no | settleExpired steps; default `100` |
| `PRIVATE_RPC_URL` | no | trusted submission RPC; defaults to `RPC_URL` |
| `CONFIRM_BROADCAST` | broadcast only | must equal `YES_I_UNDERSTAND_EX180` |

## Exact commands

```bash
cd execution-campaign/reports/EX-180-el-casino-rooms-v6-hilo-lp-exit/broadcast
export RPC_URL="https://robinhood.drpc.org"   # any archive chain-4663 RPC supporting pin 145888100
./run.sh                                      # DRY-RUN: preflight + all fork proof tests (no key)
# Broadcast path (deliberate negative EV; staged due to L2 block waits):
# export PRIVATE_KEY="0x..."                  # env only
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180 ACTION=open ./run.sh --broadcast
# ... wait >=2 L2 blocks, then ACTION=reveal ...
# ... ACTION=request; wait >=244 L2 blocks; ACTION=claim; wait >=36000 L2 blocks; ACTION=settle
```

Expected dry-run result at pin 145888100: 3 tests in `FreshPinProof` pass (target profit 689,783.036 WTF,
sibling 689,621.497 TEST, no-bets profit 0); 2 tests in `ExitLiquidity` pass (WTF→WETH out 180,423,336,844,850
wei); `RoundTrip` passes with default net WETH +130,423,336,844,850 wei (at optimal `BUY_WETH=0.0037`:
+143,423,336,844,850 wei). Fork logs are in `evidence/fork_fresh_pin.log`, `evidence/exit_liquidity_fork.log`,
`evidence/roundtrip_fork.log`.

## Abort conditions (also enforced in run.sh/script)

- Chain id != 4663; game codehash != `0x4ec4f84b...`; token codehash != `0x48370e81...`; `version()!=6`; paused=true;
  `token()!=WTF`; `lockedLiability!=0` before `open`; sender WTF < `STAKE_A`; pool WETH balance = 0.
- Missing `--broadcast` or `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX180`; missing `ACTION`; invalid `ACTION`.
- For `claim`: `arbBlockNumber() < exits(sender).readyBlock` reverts `TooEarly`.
- For `reveal`: run after >=2 L2 blocks and before commitBlock+242 (`REVEAL_WINDOW=240`), else a missed reveal forfeits the bet.
- For `settle`: only after `lastBlock + 36000` L2 blocks; earlier calls close nothing (no revert).
- Any state change to the pinned balances/orders after preflight: re-read and re-derive; do not reuse stale tx.

## Private mempool / ordering

Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx mempool and no
known Flashbots/MEV-Blocker/bloXroute private relay**. Submit via the official sequencer RPC
`https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC (`PRIVATE_RPC_URL`); ordering is FIFO.
Copycat risk: the sequence is observable once sequenced; an attacker could copy the SAFE-bet + exit sequence, but
realizable value is ≤ $0.647 WETH across both pools and gas alone exceeds it; no rational copycat. Still never
pre-publish signed raw txs.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood:** canonical Arbitrum Nitro Delayed Inbox on Ethereum `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`
  `depositEth()` selector `0x439370b1`, ~10 min, L1 gas only (~$0.01-0.02 at 96.7M wei L1 gas price). Fast fallback:
  Across native ETH 0.0065 ETH → 0.006494972 ETH, fee 0.000005028 ETH (~$0.0077), fill ~2s, minDeposit 0.000324 ETH.
  Gas token is ETH; working capital needs ~0.005 WETH + gas (~0.00015 ETH) on Robinhood.
- **Robinhood → ETH:** profit asset WTF is **unsupported by Across** (`INVALID_PARAM: Unsupported token on given
  origin chain`). Only official exit is WTF→WETH via pool `0x8c0C...` (extracts ≤0.0001804 WETH), then ETH/WETH→Ethereum
  across: 0.006143 ETH → 0.006122015 ETH, fee 0.000020985 ETH (~$0.032), ~6s, minDeposit 0.000324 ETH. Single-room
  profit 0.0001434 WETH is **below minDeposit** (`Sent amount is too low relative to fees`); canonical 7-day
  Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim gas also exceeds profit. Fallback: CEX/Relay if listed
  (WTF not listed), or accumulate both HiLo rooms (max 0.0004225 WETH pre-gas). Net repatriated: **negative** at target scale.

## Rollback / partial-failure plan

- No funds beyond ~0.005 WETH + gas are at risk; worst-case loss ≈ $8 if all stages are paid and WTF becomes unsellable.
- If `open` partially succeeds: state shows `lockedLiability>0`/new streak ids; wait for `reveal`+`claim` sequence or
  let `settleExpired` after 36,000 blocks; do not assume exact `N_BETS` or ids—read `totalStreaks` and `stakerShares`.
- If `reveal` misses the 240-block window: those bets become LOST and reserves release to pool (loss of bet amount);
  stop and do not continue; no profit.
- If `claim` reverts `LockedByOpenBets` (because claim > availableLiquidity): wait for `settleExpired`/expiry to release
  reserves, or claim after additional settle; shares/exit remain recorded.
- If broadcast fails mid-way, never reuse nonce blindly; inspect state via preflight reads before retrying any stage.

## Non-negotiable NO-GO facts

1. Wrong exit-liquidity read in dossier: WETH side is 180,423,336,844,860 wei = $0.2765, not $2,108.58; WTF price
   on-chain is $1.537e-6, not $2.332e-6.
2. Fork-proven full round trip net +$0.219 before gas; gas at pin ~$0.205; bridge round-trip ~$0.040 → -$0.026 all-in.
3. Hard exit cap across WTF+TEST pools = 0.000422534 WETH = $0.647 < $5; and WTF is unsupported by Across.
4. Wait/lock: `requestUnstake`→`claim` needs 244 L2 blocks (~25-60s), `settleExpired` needs 36,000 L2 blocks (~1h);
   not >24h so not maturity_gated, but a timing constraint and per-tx gas adds more loss.
