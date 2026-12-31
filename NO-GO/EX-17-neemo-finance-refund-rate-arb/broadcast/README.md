# EX-17 — Neemo Finance `requestRefund` refund-rate spread (Soneium, chain 1868)

**VERDICT: NO-GO** (dust, all-in net negative after acquisition/repatriation; one-shot).
This guarded package is complete and runnable for reference/verification. Read the
report at `../REPORT.md` first. Do **not** broadcast unless the pool gap widens enough
to clear all-in costs (it would need >100x the current $0.03 gross edge).

## Addresses (pinned block 32382099, 2026-12-22T00:22:29Z)

| Item | Address |
|---|---|
| Chain | Soneium, chain ID **1868**, gas token ETH |
| ASTR (WETH? no, Soneium bridged ASTR) | `0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441` |
| nsASTR | `0xc67476893C166c537afd9bc6bc87b3f228b44337` |
| `NeemoRefundManagerNsASTR` | `0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6` |
| Sonex V3 ASTR/nsASTR pool fee 500 (used) | `0xA220915d382D249FCD60E340cCD26958B17345cA` |
| Sonex V3 factory | `0x3E4ff8662820E3dec3DACDb66ef1FFad5Dc5Ab83` |
| Sonex QuoterV2 | `0x715be426a0c8e0a14abc0130f08f06aa41b1f218` |
| Sonex SwapRouter (reference) | `0xDEf357D505690F1b0032a74C3b581163c23d1535` |
| Kyo V3 ASTR/WETH fee 3000 (acquisition/exit) | `0x38c5ecB00b719E52beF611ed48Bb2507b2C26344` |
| Kyo QuoterV2 | `0x60eb4B04932797374a291380349008dc8cc40426` |
| Kyo SwapRouter | `0x0dC73Fe1341365929Ed8a89Dd47097A9FAD254D0` |
| WETH (OP Stack predeploy) | `0x4200000000000000000000000000000000000006` |
| L1StandardBridge (Ethereum) | `0xeb9bf100225c214Efc3E7C651ebbaDcF85177607` |
| L2StandardBridge (Soneium) | `0x4200000000000000000000000000000000000010` |
| OptimismPortal (Ethereum) | `0x88e529a6ccd302c948689cd5156c83d4614fae92` |
| Relay depository (Soneium) | `0x4cD00E387622C35bDDB9b4c962C136462338BC31` |
| Across SpokePool (Soneium) | `0x3baD7AD0728f9917d1Bf08af5782dCbD516cDd96` |

Explorer: `https://soneium.blockscout.com/address/<ADDRESS>` and
`https://soneium.blockscout.com/tx/<TX_HASH>`.

## Environment variable names (no secrets in files)

Required/optional **names only**:
- `RPC_URL` — Soneium RPC URL (default `https://rpc.soneium.org`; set your own Soneium RPC; do not reuse an Ethereum RPC).
- `PRIVATE_KEY` — only for broadcast and for key-based simulation; never write it to a file/command line.
- `SENDER_ADDRESS` — read-only simulation sender (e.g. an address that already holds ASTR on Soneium).
- `ASTR_IN` — trade size in wei (default `1725000000000000000000` = 1,725 ASTR; max allowed 3,000 ASTR).
- `MIN_PROFIT_WEI` — minimum net ASTR profit in wei (default `8000000000000000000` = 8 ASTR).
- `CONFIRM_BROADCAST` — must be exactly `YES` and `--broadcast` explicitly passed to send a tx.

## Commands

From this `broadcast/` directory. The default is **preflight + dry-run (no broadcast)**.

```bash
# 1) Read-only preflight + fork simulation using an existing ASTR holder as sender (no key needed)
RPC_URL=https://rpc.soneium.org \
SENDER_ADDRESS=0xA0b7108f28b4449354152334E14140b7A6d2070B \
./run.sh
```

```bash
# 2) Dry-run with your own key loaded into env (still NO broadcast; forge script without --broadcast)
export RPC_URL=https://rpc.soneium.org
export PRIVATE_KEY   # loaded locally in your shell only; never echo it
./run.sh
```

```bash
# 3) Broadcast ONLY after report/verdict re-check (currently NO-GO)
export RPC_URL=https://rpc.soneium.org
export PRIVATE_KEY
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

`submit.sh --broadcast` requires both `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`; `run.sh`
also checks chain ID 1868, `refundStatus.isRefundActive()==true`, `paused()==false`,
the exact rate `868625700000000000`, sender ASTR balance, and a fresh QuoterV2 quote with
positive gross spread before running `forge script ... --broadcast`.

### Expected output (live block 32382099; fork dry-run verified)

- Preflight: `refundActive=true rate=868625700000000000 paused=false`
- `quoted_nsASTR_out=1995849412075762439444` (1,995.849412075762439444 nsASTR for 1,725 ASTR)
- `quoted_refund_astr=1733646092658897601995 gross_profit_astr=8646092658897601995`
  (8.646092658897601995 ASTR ≈ **$0.02924** at ASTR $0.00338151)
- Once deployed in the previous session, execute gas measured 387,163; this dry-run
  deploys the helper and executes in 3 transactions (`deploy`, `approve`, `execute`).
- Forge prints `SIMULATION COMPLETE. To broadcast these transactions, add --broadcast...`
  and no tx is sent.

### Abort conditions (hard exits)

- `cast chain-id` != `1868`.
- `refundStatus.isRefundActive()` false, `paused()` true, or `refundRate` != `868625700000000000`.
- Sender ASTR balance < `ASTR_IN`.
- Fresh QuoterV2 quote produces a refund <= `ASTR_IN` (spread gone).
- `NeemoArbExecutor.execute` reverts with `LOSS` (round-trip negative) or `MIN_PROFIT`
  (profit below `MIN_PROFIT_WEI`).
- Gas/basefee spike makes the $0.03 gross edge unprofitable; any price/gap move between
  quote and landing (atomic tx avoids partial state, but landing block price matters).

## Cross-chain route (ETH treasury, priced in REPORT.md)

- **ETH → Soneium (gas token is ETH):** native OP Stack bridge via Superbridge
  (`L1StandardBridge 0xeb9bf1...7607` → `L2StandardBridge 0x4200...0010`, no bridge fee,
  source L1 gas only, usually a few minutes). Alternative: Relay depository
  `0x4cD00E...BC31` (quote at 2026-12-22: 0.005 ETH in → 0.0049836687 ETH on Soneium,
  ~$0.024 fee, seconds). Consume extra L1 gas (~$0.01) or Relay fee.
- **Acquire ASTR on Soneium:** wrap ETH to WETH, swap WETH→ASTR on Kyo V3 fee-3000 pool
  `0x38c5...6344` (Quoter `0x60eb...4026`; 0.004 WETH → 1,735.985 ASTR). Deepest live
  ASTR route ~$4.2k liquidity; Sonex fee-3000 pool is ~$2.9k and thinner. ASTR can also
  be bridged from Astar via Astar Portal CCIP (not cheaper for $6).
- **Profit → ETH:** swap ASTR→WETH on Kyo `0x38c5...6344`, then Relay Soneium→Ethereum
  (`0x4cD00E...BC31`; 0.00395578 ETH in → 0.0039317332 ETH out, ~$0.036 fee), or native
  OP bridge (≈7 day challenge, L1 prove/finalize gas). **At $0.03 gross, Relay's
  minimum ~$0.0267 fee alone consumes nearly all profit; all-in net is negative.**

## Private mempool / MEV route

- Soneium has a **private mempool visible only to the Sequencer**; there is no public
  mempool, no Flashbots Protect/MEV Blocker endpoint for Soneium, and no builder market
  documented. Soneium docs: transactions are executed in **priority fee order**.
- Submit directly to the Soneium sequencer RPC (`RPC_URL`, e.g. `https://rpc.soneium.org`),
  use a sufficient priority fee, and keep the whole swap+refund atomic in
  `NeemoArbExecutor.execute` (`MIN_PROFIT`/`LOSS` guards). Do **not** split the swap and
  refund into public txs on an L2 with priority ordering.
- Copycats: the edge is public state (pool slot0 + fixed refundRate); any bot reading
  Soneium state can compute it and submit a higher-priority-fee tx. The swap moves the
  pool to/through the refund rate in one shot, so a front-run either captures the same
  dust or reverts your tx at the 1-wei price boundary. Private submission helps hide
  intent only marginally on a sequencer-only mempool; do not assume exclusivity.

## Rollback / exit plan

- The helper is atomic: if `execute` reverts (`LOSS`/`MIN_PROFIT`), no swap/refund state
  change persists (only a failed tx gas cost).
- If the helper deployment/approve land but `execute` fails, ASTR remains in your EOA;
  revoke the EOA→executor allowance with `approve(executor,0)` if desired; the deployed
  executor holds no user funds.
- If a legacy non-atomic route is used and the swap lands but refund fails/reverts:
  you hold nsASTR in your EOA; the manager is still live and permissionless (`paused()`
  false, refund active) so retry `requestRefund` later, or sell nsASTR back into the
  pool/other Soneium pools (accepting loss).

## Files

- `run.sh` — preflight + dry-run default + guarded broadcast (chain-id/confirmation gates).
- `submit.sh` — explicit submit wrapper (requires `CONFIRM_BROADCAST=YES` + explicit flag).
- `script/NeemoArb.s.sol` — Foundry script `NeemoArbScript.run()`, reads `PRIVATE_KEY`
  and `RPC_URL` from env.
- `src/NeemoArbExecutor.sol` — atomic Uniswap-V3-callback helper (buys nsASTR, refunds ASTR).
- `foundry.toml` — self-contained build config (no external libs).
- `unsigned_txs.json` — unsigned tx template (deploy, approve, execute) from dry-run.
- `calldata/execute_default.txt` — ABI calldata for `execute(1725e18, 8e18)`.
