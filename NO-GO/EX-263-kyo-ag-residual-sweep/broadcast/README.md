# EX-263 — Kyo Ag residual token sweep — Robinhood Chain (4663) / HyperEVM / Soneium

**Verdict: NO-GO (category `no_go`).** A complete guarded package is provided so the path is auditable and reproducible. Do **not** broadcast for profit: fresh live gross token value is $0.0535 (max-pool upper bound $0.0792), sweep gas alone is ~$0.0136, and Ethereum-treasury round-trip funding/repatriation makes all-in net negative (~-$0.021). Well below the $5 floor.

## What the package does

Single transaction from a funded Robinhood Chain EOA to the Kyo Router
`0xF9F3E372fC38260034a5811b41F831f1e052Afb4`:

```
swap(logic=0x327E6a9C4dcFD787a4238F3D605555bfF54C36a2,
     srcToken=0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE,
     dstToken=0x51Ba8B360feE0C88bbe4fA613aA07A85086dab28,
     maxAmountIn=0, minAmountOut=0,
     program=concat(0x00 || token_i) for the 8 residual tokens)
```

The Router invokes the restricted SwapLogic with `msg.sender == Router`, bypassing its `UnauthorizedCaller` guard; opcode `0x00` records the full pre-existing token balances as gain and transfers all 8 residuals to the caller. No value, approval, signature, or role is needed. Fork PoC PASS at Robinhood block 149494166 (fresh balances identical at 149511764).

## Files

- `src/KyoSweep.s.sol` — `KyoSweepScript` (`forge script` entrypoint; reads `PRIVATE_KEY` from env; checks Router/Logic codehashes).
- `test/KyoSweepFork.t.sol` — fork test asserting all 8 balances move to attacker and logic balance becomes 0.
- `unsigned_tx.json` — exact unsigned transaction template (to, calldata, gas 500k, value 0, chain 4663).
- `run.sh` — preflight + dry-run simulation only (no `--broadcast`).
- `submit.sh` — requires `CONFIRM_BROADCAST=YES`, runs preflight + dry-run, then broadcasts via `PRIVATE_RPC_URL`.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version cancun.

## Required env vars (names only — never commit values)

- `RPC_URL` — Robinhood Chain (4663) RPC for preflight/fork simulation.
- `PRIVATE_KEY` — funded Robinhood gas key (read from env only; never echoed).
- `CONFIRM_BROADCAST` — must be exactly `YES` for `submit.sh`.
- `FORK_BLOCK` — optional pinned block for fork simulation (use `149494166` or `149511764`).
- `PRIVATE_RPC_URL` — optional; default `https://rpc.mainnet.chain.robinhood.com` (Robinhood Orbit sequencer; no public P2P mempool).

## Exact commands

```bash
cd execution-campaign/reports/EX-263-kyo-ag-residual-sweep/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
export PRIVATE_KEY="<funded low-balance Robinhood EOA key>"
export FORK_BLOCK=149494166
./run.sh --dry-run                 # preflight + forge simulation, NO broadcast
# For reproduction only (see warning; economics are NO-GO):
CONFIRM_BROADCAST=YES ./submit.sh  # broadcasts ONE call tx via PRIVATE_RPC_URL
```

Manual fork test (no broadcast):

```bash
forge test --fork-url "$RPC_URL" --fork-block-number 149494166 -vv
```

## Preflight / abort conditions (enforced by run.sh and submit.sh)

- `cast chain-id` must equal `4663`.
- Router codehash must equal `0x7e1355c602aae6821f5f65bf24b1b20c1449ea33908ad7b5def26855c8ac0337` (3,811 B).
- Logic codehash must equal `0xd03efeb472e34064a565ea57cb4756a9b7a5b75eb1b833be50e87d617f61b416` (24,116 B).
- Sum of the 8 residual token balances at logic must equal pinned `6030055000000000000000000`; abort on any change (re-price/re-evaluate).
- Sender ETH balance >= 0.00005 ETH for gas.
- If the call would sweep 0 tokens, abort before broadcast.

## Expected output (current state)

- Router returns `amountIn=0`, `amountOut=4000000000000000000000000` raw of token0.
- Attacker receives exactly the 8 balances listed in `evidence/live_state_raw.json`; logic balances become 0.
- Gas estimate at block 149494166: `440,474` gas; at pin gas price 20,090,000 wei = 0.000008849 ETH (~$0.0136). Sell gas 4 txs x 200k = ~$0.0248. Gross deep-mark $0.0535; all-in from Ethereum treasury ~-$0.021 (see REPORT.md §5-§6).

## Addresses / explorer links

- Router: https://robinhoodchain.blockscout.com/address/0xF9F3E372fC38260034a5811b41F831f1e052Afb4
- SwapLogic: https://robinhoodchain.blockscout.com/address/0x327E6a9C4dcFD787a4238F3D605555bfF54C36a2
- Tokens: `0x51Ba...dab28`, `0x7D5A...56948`, `0xEf1645...DaC70`, `0x15b3...e9130`, `0x0EF3...309C0`, `0xa39d...C7eFb`, `0xDFbB...a5aE`, `0xA1e8...Dd52`.

## Private mempool / ordering

Robinhood Chain is an Arbitrum Orbit L3 with a single Robinhood-operated sequencer; it has no public peer-to-peer mempool. Submit directly to the sequencer RPC or your own node; no third-party private relay is documented. The call is atomic and has no slippage parameter (`minAmountOut=0`); a copycat can at worst race to sweep the same dust first, in which case our tx is a no-op/loses only gas (~$0.014). No value is locked in the transaction.

## Rollback / exit plan

- The call is one atomic tx; if it reverts, only gas is lost (no principal/value sent).
- If it lands, all 8 tokens sit in your EOA. Exit each priced token via its Robinhood Uniswap v4 pool (DexScreener pair IDs in `evidence/dexscreener_prices_raw.json`); 3 tokens have no pair (value $0). Because total value is dust, **not economically worth executing**.
- Bridge back: Across (4663->1 native ETH, live quote 0.000338 ETH -> 0.000330022 ETH, fee ~0.00000798 ETH, seconds) or canonical Arbitrum bridge (withdraw ~7 days + claim). Funding: Across (1->4663 live quote 0.00033 ETH -> 0.000325393 ETH, fee 0.000004607 ETH) or canonical Arbitrum bridge. See REPORT.md §2.
