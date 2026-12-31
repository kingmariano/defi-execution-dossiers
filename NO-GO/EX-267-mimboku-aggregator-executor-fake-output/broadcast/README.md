# EX-267 — Mimboku executor fake-output drain (Story, chain 1514)

**Status: NO-GO (dust residue ~$0.01 nominal, realizable exit value ~$0, < $5).** This package is a
complete, guarded, reproducible execution path for audit purposes. It is default dry-run.

## Addresses (Story mainnet, chain id 1514)

| Role | Address |
|---|---|
| MimbokuRouter | `0x852143a47Ac710a851B5117Cbb927bdcd3744e64` |
| MimbokuExecutor (holds residue) | `0x0fe03B89E33A1d8bebEBe1587Be7D6Da154AAb7f` |
| USDT (Bridged stgUSDT, 6 decimals) | `0x674843C06FF83502ddb4D37c2E09C01cdA38cbc8` |
| WIP (Wrapped IP, 18 decimals) | `0x1514000000000000000000000000000000000000` |

Target state checked at Story block `26307995` (hash
`0xe7f8f4a0e0780fecec9f864c0aec77cbfeebf7ce612a918d791c5d92a2ee3bfa`, timestamp
`2026-12-30T02:07:44Z`): executor holds **9,998 raw USDT = 0.009998 USDT** and **1 wei WIP**.
The victim balance is unchanged since the dossier pin. Confirmed again by fork PoC at block
`26308063`.

## What the script does

`DrainScript` (from `script/Drain.s.sol`, with `src/MimbokuDrainer.sol`):

1. Deploys `MimbokuDrainer` from your key (gas only).
2. Calls `attack(sender)`:
   - reads the executor's live USDT and WIP balances;
   - deploys a self-minted mock ERC-20 and a `FakeRouteRouter` whose
     `exactInputSingle`/`swapExactTokensForTokens` return arbitrary `amountOut` without moving
     any real token;
   - calls public `MimbokuRouter.swapMultiroutes` with two routes whose `routerAddress` is the
     fake router, `tokenOut` = USDT and WIP, `amountIn = 1` wei mock, `recipient` = drainer;
   - the executor approves the fake router and then transfers the fabricated `amountOut` from its
     own pre-existing balance to the router, which forwards it to the drainer;
   - drainer forwards the received USDT/WIP to `sender`.

No privilege, signature, victim action, allowance, or capital other than Story IP gas is needed.

## Environment variables (names only; never commit values)

```bash
export RPC_URL="https://mainnet.datarpc.io"   # or another Story mainnet RPC (chain 1514)
export PRIVATE_KEY="..."                      # only in your local shell; never in files/commands
export EXPECTED_CHAIN_ID=1514
```

Your account needs a tiny IP gas balance (PoC total ~1.43M gas at ~0.113 gwei = ~0.00016 IP,
~$0.000009 at live IP ~$0.0579).

## Commands

### 1) Dry-run / simulation (default; does not send transactions)

```bash
cd execution-campaign/reports/EX-267-mimboku-aggregator-executor-fake-output/broadcast
./run.sh
```

Runs `forge script ... --rpc-url "$RPC_URL"` without `--broadcast`. The script preflight reads the
executor's live USDT/WIP balances and reverts if both are zero.

### 2) Broadcast (only after reviewing the dry-run)

```bash
CONFIRM_BROADCAST=YES ./submit.sh
```

`submit.sh` refuses to broadcast unless `CONFIRM_BROADCAST=YES` is explicitly set and the RPC chain
id is 1514.

## Expected output

- Executor USDT after: `0`; executor WIP after: `0`.
- Sender receives `+9,998 raw USDT` (`0.009998 USDT`) and `+1 wei WIP`.
- Gas: deployment ~1,084,733 + attack ~307,988 + 2×21,000 intrinsic ≈ 1,434,721 gas.
  At 0.113135711 gwei = 0.0001623 IP ≈ $0.0000094 (live IP $0.05792).
- **Realizability caveat:** on-chain checks at pin found no observable DEX pool for this USDT on the
  Mimboku-integrated V2 factory (`getPair` returns 0), GeckoTerminal lists zero top pools/volume,
  and the token is not a LayerZero OFT (`quoteSend`/`send` absent). Fixed bridge fees exceed the
  $0.01 nominal balance. Treat realizable value as $0; the nominal dust cannot move the verdict above
  the $5 threshold.

## Preflight / abort conditions

- `block.chainid == 1514` (script and shell both check).
- Executor USDT or WIP balance > 0 (if already drained/rescued, script reverts).
- Sender has > 0 IP for gas.
- Failure of `swapMultiroutes` or zero output (e.g., protocol paused/upgraded) -> abort; the failed
  tx only loses gas.
- Abort if the executor address's `routerAddress`/router executor changed from the pinned roles
  (see `../evidence/live_state_story.json`).

## Private mempool / ordering

Story has **no public/private MEV relay** documented; submit directly through your own or a
direct Story RPC. The `attack` call is a single atomic transaction: mock deployment, fake router
deployment, router call and payout all occur in one tx. A copycat cannot extract more than the
same 0.009998 USDT/1 wei WIP (worth ~$0.01) and would have to race you; worst-case loss for you is
the ~$0.00001 gas of the failed call plus the ~1M gas deployment if already deployed. Do not submit
to a third-party public mempool; use a dedicated RPC.

## Unsigned transaction reference

`unsigned_tx.json` contains the `MimbokuDrainer` creation bytecode and the `attack(address)`
calldata template. The Foundry script is the canonical path.

## Rollback / exit plan

- If deployment succeeds but `attack` reverts, the deployed contract is inert; call `attack(sender)`
  manually with `cast send` using the template calldata. No capital is locked.
- Exit of received USDT: no liquid DEX/bridge route verified at size; hold or bridge in aggregate
  with other funds if Story bridge support is available (Stargate/deBridge/Orbiter). At $0.01 the
  fixed bridge fee dominates, so do not bridge solely for this residue.

## Explorer

- Router: https://www.storyscan.io/address/0x852143a47Ac710a851B5117Cbb927bdcd3744e64
- Executor: https://www.storyscan.io/address/0x0fe03B89E33A1d8bebEBe1587Be7D6Da154AAb7f

## Evidence

See `../evidence/` and `../REPORT.md`. Fork proof logs:
`../evidence/fork_poc_fresh.log` and `../evidence/broadcast_pkg_fork_test.log`.
