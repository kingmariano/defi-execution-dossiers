# EX-18 — Rezerve Money AppStaking `buyPosition` declared-value front-run (Ethereum mainnet, chain 1)

**VERDICT: NO-GO** — requires a third-party victim buyer `buyPosition(tokenId)`.
No victim orderflow exists: all-time `PositionSold` events = 26, latest at Ethereum
block **23,882,144** (2025-11-26T09:52:11Z), zero in the last ~2.9M blocks (~391 days);
AppStaking has zero direct transactions in the 12,321-block (~41h) window before the pin
and none in the last 100k blocks. The attacker cannot be both seller and buyer
(`buyPosition` reverts `Cannot buy your own position`), and two attacker addresses
round-trip at a net loss of the 1% resell fee (13 RZR on a 1,300 RZR sale).
This guarded package is complete and runnable for verification/future victim orderflow.

## Addresses (pinned block 26682321, 2026-12-22T00:22:35Z)

| Item | Address |
|---|---|
| Chain | Ethereum mainnet, chain ID **1**, gas token ETH (treasury chain) |
| `AppStaking` proxy | `0xcD43c9c6ECCA33a0C3EF6E509f7559c5C5e46399` |
| `AppStaking` implementation (EIP-1967) | `0xF5df434c01802D7629AE80985ed2e60B7f8a920A` |
| RZR token | `0xb4444468e444f89e1c2CAc2F1D3ee7e336cBD1f5` |
| Tracking token | `0x5De77CCaBC90B4681E83D0588FB91A54f8F70AaF` |
| Burner (resell fee recipient) | `0xc09efF55A915188A848aa8316Be36B5eF1096eE7` |
| Authority | `0x43A38A7Ba3417D675b7a78BF026A9cf6fA45417D` |
| Uniswap V2 RZR/WETH pair | `0xaa38D5755d313f03390Dce8b570fB01Cc591DfFd` |
| Uniswap V2 Router02 | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |
| Related Sonic legacy AppStaking proxy (not reproduced here) | `0xd060499DDC9cb7deB07f080BAeB1aDD36AA2C650` (impl `0x7b2947...064`) |

Explorer: `https://etherscan.io/address/<ADDRESS>` and
`https://etherscan.io/tx/<TX_HASH>`.

## Environment variable names (no secrets in files)

- `RPC_URL` — Ethereum mainnet RPC URL (default `https://ethereum-rpc.publicnode.com`).
- `PRIVATE_KEY` — broadcast only; never stored in files/commands.
- `SENDER_ADDRESS` — read-only simulation sender (must hold RZR/position for arm/inflate).
- `MODE` — `preflight` (default, read-only), `arm`, or `inflate`.
- `AMOUNT_RZR` — default `1000000000000000000000` (1,000 RZR).
- `DECLARED_VALUE_WEI` — default `1300000000000000000000` (1,300 RZR).
- `SPLIT_RATIO_WEI` — default `990000000000000000` (99%).
- `TOKEN_ID` — required for `MODE=inflate` (token you own).
- `TARGET_DECLARED_VALUE_WEI` — default `1300000000000000000000` (1,300 RZR) target for inflate.
- `VICTIM_CONFIRMED` — must be exactly `YES` for broadcast (after verifying a live pending
  third-party `buyPosition(TOKEN_ID)` for a token you own).
- `CONFIRM_BROADCAST` — must be exactly `YES` and `--broadcast` explicitly passed.

## Commands

From this `broadcast/` directory. Default is read-only preflight (no broadcast).

```bash
# 1) Read-only preflight (chain id, emergency pause, totalStaked, lastId, resellFee)
RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh
```

```bash
# 2) Dry-run simulation of the arm sequence (create -> split -> restore declaredValue)
#    NO broadcast; use an address that already holds RZR or your own PRIVATE_KEY env.
MODE=arm \
SENDER_ADDRESS=0xe97493f0999F14D0F38293b55a316Cf22af0b53c \
RPC_URL=https://ethereum-rpc.publicnode.com \
./run.sh
```

```bash
# 3) Dry-run simulation of the front-run inflate step on a token you already own
MODE=inflate TOKEN_ID=427 TARGET_DECLARED_VALUE_WEI=1300000000000000000000 \
SENDER_ADDRESS=<YOUR_ADDRESS> RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh
```

```bash
# 4) Broadcast (currently NO-GO; guards refuse unless a victim is confirmed)
export RPC_URL=https://ethereum-rpc.publicnode.com
export PRIVATE_KEY
export MODE=inflate TOKEN_ID=<TOKEN_YOU_OWN>
export VICTIM_CONFIRMED=YES CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

`run.sh` checks chain ID 1, `authority.underEmergencyPause()==false`, live `totalStaked`,
`lastId`; for `MODE=arm` requires sender RZR balance >= `AMOUNT_RZR`; for broadcast it
requires `CONFIRM_BROADCAST=YES`, `VICTIM_CONFIRMED=YES`, `PRIVATE_KEY` and non-preflight
MODE. `submit.sh --broadcast` enforces the same env gates before calling `run.sh`.

### Expected output (live block 26682321; dry-run verified)

- Preflight: `emergencyPause=false totalStaked=174087635622882362709041 lastId=427`;
  `variables()` = harbergerTaxRate 5%, resellFeeRate 1%, withdrawCooldown 259,200s (3 days),
  buyCooldown 86,400s (1 day), low 80%, high 95%, maxDepositFee 150%.
- Arm dry-run (4 txs): approve RZR, `createPosition` → tokenId **427**, `splitPosition`
  99% → newTokenId **428**, `increaseAmount(427,0,1287e18)` restoring declaredValue to
  1,300 RZR with zero extra RZR. Gas estimates observed: approve ~68k, create ~529k,
  split ~570k, increase ~141k (limits; measured used ~395,669 / 399,439 / 143,658).
- Inflate dry-run: one tx `increaseAmount(TOKEN_ID,0,target-current)` (gas ~141k).
- Forge prints `SIMULATION COMPLETE...` and sends nothing.

### Abort conditions

- Chain ID != 1; authority emergency pause true.
- `MODE=arm` and sender RZR balance < `AMOUNT_RZR`; bad ratio/amount params.
- `MODE=inflate` and `TOKEN_ID` missing, sender is not `ownerOf(TOKEN_ID)`, position is in
  cooldown (`withdrawCooldownEnd != 0`), or `target <= current declaredValue`.
- Broadcast without `CONFIRM_BROADCAST=YES`, `VICTIM_CONFIRMED=YES`, and `PRIVATE_KEY`.
- No live pending third-party `buyPosition(tokenId)` transaction for a token you own:
  **this is the current NO-GO blocker**; arming without a buyer burns ~$0.11 gas and locks
  ~$431 of RZR with zero revenue.

## Funding / repatriation (ETH treasury = Ethereum mainnet)

No bridge is needed: Ethereum mainnet is the treasury chain and ETH is the gas token.
- **Acquire RZR (for arming):** swap ETH→WETH→RZR on Uniswap V2 Router02
  `0x7a250d...488D` / pair `0xaa38...DfFd`. Live reserves 72,805.44 RZR / 20.8172 WETH;
  buying 1,000 RZR costs 0.290783 WETH = **$431.17** at ETH $1,482.79 (spot $423.64;
  fee+slippage ~$7.54). Gas for approve+create+split+increase ~0.000077 ETH (~$0.114).
- **Repatriate RZR profit:** swap RZR→WETH on the same pair via Router02, then unwrap WETH
  to ETH. At live reserves, selling 1,287 RZR yields 0.360533 WETH ($534.59); selling the
  retained 990 RZR yields 0.278446 WETH ($412.88); selling both separately yields $947.47
  gross before gas. No bridge risk; main cost is DEX price impact (~$18 on a 2,277 RZR sale).

## Private mempool / MEV route (Ethereum mainnet)

- The front-run requires seeing a victim's pending `buyPosition(tokenId)` transaction and
  landing `increaseAmount` before it in the same/next block. If the victim uses a public
  mempool, monitor the mempool (own node / bloXroute / Flashbots MEV-Share) and submit our
  inflate tx privately via **Flashbots Protect** `REDACTED/fast` or
  **MEV Blocker** `https://rpc.mevblocker.io` (alternatives: bloXroute, Merkle, Titan).
  Example (key in env, never in file/command history):
  ```bash
  RPC_URL=REDACTED/fast MODE=inflate TOKEN_ID=<ID> \
  VICTIM_CONFIRMED=YES CONFIRM_BROADCAST=YES ./submit.sh --broadcast
  ```
  For strict ordering, submit a Flashbots bundle via the relay:
  `cast rpc eth_sendBundle '{"txs":["<SIGNED_OUR_INFLATE_TX>","<SIGNED_VICTIM_TX>"],"blockNumber":"<NEXT_HEX>"}' --rpc-url "$FLASHBOTS_RELAY_URL"`
  (requires the user to sign locally; never paste keys into commands/files).
- If the victim submits via a private RPC/MEV-Share, we cannot observe or order against it;
  if the buyer adds a max-price check (not in current ABI), or simulates balances after
  our inflate, the victim tx reverts. Do **not** submit to the public mempool: other
  searchers can see the inflated position and warn the buyer / compete.
- Copycat/front-run: only the position owner can call `increaseAmount`/`splitPosition`, so
  a third party cannot steal the same seller action; copycats can only target other buyers
  or front-run the buyer with a competing position if the buyer's token choice is not fixed.
  The main risk is block-builder censorship/reordering and the buyer's tx being private.

## Rollback / exit plan

- If `arm` lands but no buyer appears: you own tokenId (tiny stake) + newTokenId (~990 RZR
  stake). Call `startUnstaking(newTokenId)`, wait 3 days (259,200s, live
  `withdrawCooldownPeriod`), then `completeUnstaking(newTokenId)` to recover 990 RZR; the
  small token can be unstaked the same way. Streaming tax accrues at ~5%/yr on declared
  value (0.041%/3 days on 1,300 RZR ≈ 0.53 RZR) and is capped by `amount`.
- If `inflate` lands but the victim tx fails to land/reverts: your token stays inflated;
  do not expect a buyer; either keep it or unstake the small token after 3 days. Never
  self-buy (`Cannot buy your own position`).
- If the victim `buyPosition` lands after inflate: seller receives `price - 1%` in RZR
  immediately; retained split token unstake after 3 days as above.

## Files

- `run.sh` — preflight + dry-run default + guarded broadcast (chain-id, pause, victim gate).
- `submit.sh` — explicit guarded submit wrapper.
- `script/RezerveFrontRun.s.sol` — Foundry script with `preflight|arm|inflate` modes.
- `src/RezerveFrontRunExecutor.sol` — optional on-chain helper (not required; EOA script works).
- `foundry.toml` — self-contained build config (no external libs).
- `unsigned_txs.json` — unsigned arm-sequence template from dry-run (steps 2/3 embed the
  example sender address; regenerate `cast calldata` for your own address).
- `calldata/approve_staking_max.txt`, `calldata/increaseAmount_token427_restore_1287e18.txt`,
  `calldata/buyPosition_token427.txt` — exact ABI calldata examples.
