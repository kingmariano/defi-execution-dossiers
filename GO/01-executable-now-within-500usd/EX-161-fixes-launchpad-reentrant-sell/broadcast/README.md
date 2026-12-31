# EX-161 Fixes Launchpad broadcast package

**Verdict:** GO · **Category:** executable_within_budget
**Chain:** Flow mainnet (Cadence) · **Pinned proof height:** 175445626 (block id `52d8974c5b8e0bbe41db5f3de443f00025f78a8d733876b640b2795c6ebce52a`, timestamp 2026-12-24T19:52:00.637Z)
**Target contract:** FixesTradablePool `0xd2abb5dbf5e08666` (child bonding-curve pools listed in `plan.json`).

No transaction was signed or broadcast during this work. Default mode is a local Flow fork dry-run.

## What the exploit does

`FixesTradablePool.sellTokens` withdraws FLOW from `flowVault`, sends `recipient.deposit(payment)` at line 1408, and only deposits the sold token vault into `self.vault` at line 1412. A custom `FungibleToken.Receiver` resource re-enters `sellTokens` inside `deposit`, so every nested chunk is priced on the unchanged pre-sale circulating supply. The combined transaction buys tokens from the bonding curve and performs the 4-sale reentrant drain atomically (`rounds=3` means 4 sales). It fits Flow's max compute limit 9999 (deeper 5/6-sale variants or split buy+attack exceed 9999 when combined; the proven 4-sale variant extracts ~97% of each pool's FLOW reserve).

## Files

- `contracts/ReentrantSeller.cdc` — receiver resource implementing the recursive sell (deployed to the attacker account).
- `tx/deploy_attack.cdc` — deploys `ReentrantSeller` (argument: contract code string).
- `tx/attack_combined.cdc` — atomic buy + 4-sale reentrant drain transaction. Uses `0xATTACKER` placeholder; `run.sh` substitutes `$FLOW_ADDRESS` in a temp copy only.
- `tx/fund.cdc` — test-only funding helper for fork dry-run.
- `scripts/get_flow_balance.cdc`, `scripts/pool_flow.cdc`, `scripts/token_balance.cdc`, `scripts/preflight_state.cdc` — read-only checks.
- `plan.json` — 15 profitable active pools in bootstrap order (smallest cost first), exact `cost`, `chunk`, `rounds=3`, expected net FLOW, and capital path starting from 471.316 FLOW.
- `EX161DryRunFork.cdc` — fork test at height 175445626; reads the package tx files and asserts $RDB pool drains from 301.32536912 FLOW to <1 FLOW while attacker gains >290 FLOW.
- `flow.json` — public Flow network endpoints only (no keys).
- `run.sh` — default dry-run; broadcast only with `CONFIRM_BROADCAST=1` and env key/address.
- `submit.sh` — guarded broadcast wrapper.

## Environment variables (names only)

- `FLOW_CLI` — path to Flow CLI v2.19.0 (or `flow` on PATH).
- `FLOW_PRIVATE_KEY` — funded Flow account private key (broadcast only; never written to repo; temp config in `/tmp` deleted by trap).
- `FLOW_ADDRESS` — 0x Flow account address of signer.
- `FLOW_SIG_ALGO` / `FLOW_HASH_ALGO` — defaults `ECDSA_P256` / `SHA3_256` (override if your account uses other key config).
- `FLOW_ACCESS_NODE` — defaults `access.mainnet.nodes.onflow.org:9000`.
- `CONFIRM_BROADCAST=1` — explicit broadcast confirmation.

## Commands

Dry-run (no keys, no broadcast; requires Flow CLI v2.19.0):

```bash
chmod +x run.sh submit.sh
./run.sh
```

Broadcast (explicit env confirmation; signs/sends deploy + 15 pool transactions, compute limit 9999 each):

```bash
CONFIRM_BROADCAST=1 FLOW_PRIVATE_KEY=... FLOW_ADDRESS=0x... ./run.sh
# or
CONFIRM_BROADCAST=1 FLOW_PRIVATE_KEY=... FLOW_ADDRESS=0x... ./submit.sh
```

## Funding and exit (see ../REPORT.md §2, §5, §6)

- Minimum all-in capital: **6.20 USDC** (~$7.53 including Stargate fee/L1 gas) → 471.316 FLOW on Flow Cadence, which bootstraps all 15 pools in `plan.json` order; max single-pool cost is 882.464 FLOW at the last step after earlier profits accumulate.
- Funding route: ETH→USDC on Ethereum (Uniswap V3 0.05%), USDC Ethereum→Flow EVM via StargatePoolUSDC `0xc026395860Db2d07ee33e05fE50ed7bD583189C7` → StargateOFTUSDC Flow EVM `0xAF54BE5B6eEc24d6BFACf1cce4eaF680A8239398` (quoteSend nativeFee `0.000819020517990788 ETH`, EID 30336), Flow VM bridge USDC Flow EVM→Cadence, swap USDC→FLOW on Increment SwapRouter `0xa6850776a94e6551` pair `0x2a4891e141a64884`.
- Exit route: reserve 122 FLOW for Stargate nativeFee (`121.899018825 FLOW` live quote) + EVM gas; swap remaining FLOW→USDC on Increment pair `0x2a4891e141a64884` (0.3% fee), Flow VM bridge USDC Cadence→Flow EVM, StargateOFTUSDC `0xAF54BE5B6eEc24d6BFACf1cce4eaF680A8239398` → Ethereum StargatePoolUSDC EID 30101 (0.1564% protocol fee plus nativeFee in FLOW), then Uniswap V3 USDC→WETH→ETH. Expected net after all costs ~$6.34 (gross attack profit 716.0101 FLOW ≈ $9.28).

## Preflight / abort conditions

- Flow account must exist with >= 471.32 FLOW (funded route) and storage for one contract + inscriptions; verify `FLOW_ADDRESS` and key match.
- Before each pool, read `scripts/preflight_state.cdc(poolAddr)` and compare `getFlowBalanceInPool()` to `plan.json.flow_before`; abort if pool is not active (`isLocalActive=false`), flow differs materially (>0.5%), or tx simulation fails. If earlier pools fail/revert, recompute remaining plan from live state; a reverted tx costs only Flow compute fee (atomic rollback of buy).
- Flow compute limit must be 9999 (max); do not lower.
- Abort if any tx errors; do not send the next pool until current tx sealed/succeeded.

## Explorer links

- Fixes main account: `https://www.flowdiver.io/account/0xd2abb5dbf5e08666`
- $RDB pool child account: `https://www.flowdiver.io/account/0x84509c2a28c0de41`
- Increment pair FLOW/USDC: `https://www.flowdiver.io/account/0x2a4891e141a64884`

## Private mempool / ordering

Flow has no EVM-style public pending-transaction mempool or Flashbots private relay. Transactions are gossiped to collection/consensus nodes. Mitigation: submit through a trusted/own Access node, keep buy+exploit atomic in one transaction (no intermediate token-holding tx), and avoid public announcement. A copycat cannot drain a pool after a successful atomic tx; front-running the same pool before inclusion is possible in principle but every tx is atomic and reverts cleanly only costing gas. Do not split buy and attack into separate transactions.

## Rollback/exit plan

If `deploy_attack.cdc` succeeds but an attack tx fails, the contract at your account is harmless and no funds were spent beyond compute fees. Because each attack tx is atomic, a failed attack reverts the buy too (no stuck tokens). If a later pool fails, stop and recompute with live state; accumulated FLOW profit from completed pools can be exited via the route above.
