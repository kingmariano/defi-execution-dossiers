# EX-354 — bow.fun slot-3 launch dev-buy sandwich — broadcast package (GUARDED / NO-GO)

Chain: **Robinhood Chain, chainId 4663** (Arbitrum Orbit Nitro L2 on Ethereum; native gas ETH; ~100 ms blocks).
Fresh pinned state: block **149526321** (`0xed63788a8ff575d241e96f5b22168b94cddc996548ac1555a4d6b4e62aeb0dae`, 2026-12-30T03:48:43Z, baseFee 20,038,000 wei).
Explorer: `https://robinhoodchain.blockscout.com/address/<address>`.

**Verdict: NO-GO.** This package is complete and guarded for audit/reproduction, but the exploit cannot be
broadcast profitably now: Robinhood Chain has a **private sequencer mempool** (PGA orders by tip; feeds publish
only after ordering/execution), so the required front-run around a victim `Hub.launch` cannot be observed/ordered.
There has been **no Hub launch since block 136400885 (2026-12-12T15:01:58Z; 17.53 days)** and `launchCount=204`
unchanged since dossier pin 148486000. Self-triggering a launch loses ETH (0.0048096 ETH self-sandwich loss at fresh pin).

## Addresses (verified at pin 149526321; all codehashes unchanged from dossier pin 148486000)
- FactoryHub proxy `0x229Faa919ABf14279E2461Dba53F039c5B4C7E29` (130 B, hash `0x79bdc1e6...2ccbf`)
- Hub implementation `0xda788f3CFcD27d145F4b16372f6B655F835FeCCb` (21,643 B, hash `0x1d9def1f...5b982`)
- Slot-3 helper `0x3f3E64A488F9642768Cb82e05120F4484cebBFa7` (8,129 B, hash `0xa2a4cce...a814b0`; selectors `0x9389daa4`, `0x8f853750`)
- **Correct** Uniswap v4 PoolManager `0x8366a39CC670B4001A1121B8F6A443A643e40951` (24,009 B, hash `0xbd388118...95626`). **Dossier typo:** it printed `0x8366a39C670B4001A1121B8F6A443A643e40951` (41 hex chars, invalid); correct from Hub `getSlotConfig(3).poolManager`.
- Reference pool key `(address(0), NVDA 0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC, fee 10000, tickSpacing 200, hooks 0x0)`
- Slot-3 config: active=true, launchEnabled=true, receiverBps=3500, poolFee=10000, tickSpacing=200, whitelist=false, whitelister `0x4FEb91a4dDAc6a4648364a0e5dD78a6c36BE04f6`.
- Slot-4 seed helper path `0x8f853750`: same missing minOut but slot4 `isWhitelistEnabled=true`; attacker not whitelisted.

## Files
- `script/Sandwich.s.sol` — `SandwichAttacker` (V4 unlock callback front-buy/back-sell; owner-only) + `SandwichScript` guarded Foundry script. Script checks chain id, code sizes/hashes, Hub implementation slot, slot-3 config, logs state; default is preflight only.
- `tx_unsigned.json` — unsigned templates: deploy bytecode, `buy()` (value 0.05 ETH), `sellAll()` calldata; placeholder sender/address; no signature.
- `run.sh` — dry-run default; chains checks; adds `--broadcast` only with explicit `CONFIRM_BROADCAST` + `PRIVATE_KEY` + `ACTION`.
- `submit.sh` — hard env-gate wrapper (`CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST`, `PRIVATE_KEY`, `RPC_URL`, `ACTION`).
- `foundry.toml` — solc 0.8.26, `via_ir=true`; no vendored libs.

## Env vars (names only — never commit values)
- `RPC_URL` — Robinhood Chain 4663 RPC (e.g. `https://robinhood.drpc.org` or own node).
- `PRIVATE_KEY` — EOA key for `SandwichAttacker` owner; only read by Foundry `vm.envOr` when broadcasting; never printed.
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST` — required to arm broadcast; default absent => dry-run.
- `ACTION=deploy|buy|sell` — required when armed; `ATTACKER` (deployed contract address) for buy/sell; optional `FRONT_WEI` (default 0.05 ETH).

## Exact commands
```bash
cd execution-campaign/reports/EX-354-bow.fun-launch-devbuy-sandwich/broadcast
export RPC_URL=https://robinhood.drpc.org
# Dry-run preflight (default; no tx sent; no key required):
bash run.sh
# Equivalently:
forge script script/Sandwich.s.sol:SandwichScript --rpc-url "$RPC_URL" -vvvv
# Guarded broadcast (DO NOT run without a live victim tx + ordering route; none exists):
# export PRIVATE_KEY=0x<your_eoa_key>
# export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST ACTION=deploy
# bash submit.sh
```

## Expected output (dry-run at pin 149526321; see ../evidence/broadcast_dryrun.log)
```
hub_launchCount: 204
slot3_version: 5
slot3_poolFee: 10000
slot3_tickSpacing: 200
slot3_whitelister: 0x4FEb91a4dDAc6a4648364a0e5dD78a6c36BE04f6
slot3_receiverBps: 3500
helper_eth_wei: 0
dry_run: 1
warn_no_live_victim_and_private_mempool: 1
```
Fork replay at pin 149526321 (`../evidence/fork_sandwich_fresh.log`), with hypothetical 0.1 ETH external
victim launch: front 0.05 ETH -> 0.055338980060190990 ETH final = **+0.005338980060190990 ETH ($8.23)**
gross; gas ~0.0000324 ETH ($0.05); all-in conditional net ~**$7.75** at ETH $1,542.45. Optimized conditional
front 0.30 ETH -> +0.025167644184537374 ETH gross; all-in net ~**$36.22** (capital ~$463, under $500).
Unconstrained max conditional at 1.50 ETH front -> +0.050927780030193559 ETH gross; all-in net ~**$66.05**
(capital ~$2,314). All conditional on an external victim that does not exist and cannot be front-run.

## Abort conditions (script reverts / operator must stop)
- Wrong chain id (must 4663); any codehash/code-size mismatch for Hub proxy, Hub impl, helper, PoolManager, NVDA.
- Hub implementation slot changed; slot-3 inactive/disabled/whitelisted/PM mismatch.
- No live external victim launch with `buyEth > 0` and ineffective `devBuyMinTokens`, or no ordering route (always true on private mempool).
- Sender lacks ETH for `FRONT_WEI` + gas; base fee/tip spike; preflight state changed since pin (re-read `launchCount` and codehash).
- Do not broadcast `ACTION=buy` unless a victim transaction will be ordered in the next block by a mechanism you control; on Robinhood Chain none exists publicly.

## Private mempool / ordering
- Robinhood Chain is an Arbitrum Orbit Nitro L2 with a **private sequencer mempool**; no public pending-tx feed.
  PGA (live since 2026-12-17) orders each block by `maxPriorityFeePerGas` tip, ties by arrival, but docs state
  "The mempool stays private. PGA does not give anybody the ability to see or reorder other users' pending
  transactions." Public/Fast sequencer feeds publish only **after** the sequencer has ordered/executed.
- No Flashbots Protect / MEV Blocker / builder relay exists on this L2. Submit via own full node or trusted RPC
  directly to the sequencer (`cast send`/`forge script ... --broadcast` with EIP-1559 tip). Private route cannot
  overcome unobservable pending victim; mitigation is not applicable because trigger requires external victim.
- Copycat: an observer of your front-buy sees NVDA price already moved; cannot see victim either; but if you
  pre-buy without victim you carry NVDA inventory risk and lose roundtrip fees (no-victim loss 0.0010766 ETH).

## Rollback / exit
- `SandwichAttacker` holds no funds between calls. If `ACTION=buy` lands and no victim follows, call
  `ACTION=sell` with `ATTACKER=<deployed>` to unwind NVDA -> ETH via `sellAll()`, forwarding all ETH to owner;
  expected roundtrip loss ~0.0010766 ETH ($1.66) plus gas. If victim tx is censored/reverted, same unwind.
- No approvals, no external calls to unknown contracts beyond official V4 PM; attacker contract is owner-gated.
- Never leave ETH/NVDA in the contract; `sellAll()` sweeps both.

## Bridge / funding route
- ETH -> Robinhood: LI.FI Layerswap/Across quote (fresh 2026-12-30): 1 ETH -> 0.99745968 ETH (0.254%); 0.3 ETH ->
  0.29923761 ETH (0.258% incl gas, ~10 s); 0.06 ETH -> 0.05984134 ETH (0.264%, ~2 s). Canonical Arbitrum Orbit
  bridge: L1 Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, L1 Bridge
  `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, deposit ~10 min; fallback other LI.FI route.
- Robinhood -> ETH: 0.3 ETH -> 0.29917297 ETH (0.277%, ~22 s, Layerswap); 1 ETH -> 0.99725703 ETH; canonical
  withdrawal via L2 ArbSys + L1 Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` ~7-day challenge + L1 claim gas.
- Gas token is native ETH on both chains; no gas-token swap. L1 data fee ~100–200 L1 gas units × 867,148 wei ≈ negligible.
