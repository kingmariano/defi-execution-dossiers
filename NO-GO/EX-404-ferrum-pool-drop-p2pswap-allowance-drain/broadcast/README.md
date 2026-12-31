# EX-404 — Ferrum legacy PoolDrop / P2pSwap allowance drain — execution package

**Verdict: NO-GO (`no_go`).** This package is complete and auditable, but current economics are negative:
gross drain ≈ **$0.06442** vs full-cycle gas **1,510,686 gas × 0.07 gwei = $0.1630** → net **−$0.0986**.
Do **not** broadcast unless state/economics change. Never paste private keys into files or commands; use env vars only.

## Files

- `FerrumDrain.s.sol` — self-contained Foundry script:
  - `STAGE=preview` (default): read-only preflight; logs chain id, block, victim balances and Uniswap V2 quotes. Sends nothing and needs no key.
  - `STAGE=drain`: deploys `FerrumDrainer` (constructor deploys `FakeBoolToken` and pulls the six live balances from PoolDrop/P2pSwap), calls `sellAll()` (FRM/2KEY/PHNX → WETH→ETH via Uniswap V2 router), sweeps ETH to sender. Reads `PRIVATE_KEY` only from env and calls `vm.startBroadcast(pk)` only in this stage.
- `run.sh` — guarded runner; default dry-run (`--dry-run`). `--broadcast` refused unless `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL` are set.
- `submit.sh` — broadcast wrapper; requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`; forces `STAGE=drain`.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version cancun.
- `unsigned_txs.json` — unsigned transaction templates (deployment bytecode + `sellAll()` + `sweep(address)`); no signatures, placeholders must be reviewed.

## Addresses (Ethereum mainnet, chain id 1; pin block 26740804)

| Role | Address |
|---|---|
| PoolDrop old (no SafeERC20) | `0x953816f333952F2132f132df8EDd9B703582B30F` |
| PoolDrop new (SafeERC20; USDT/USDC path) | `0x9AaB2992923F5a744Dd770ee63D3D08c23bD7941` |
| P2pSwap (FRM/2KEY path) | `0xe65D22fA1b79f98e2336CF37B60C045E0d9bFDbB` |
| Non-executable USDT-only P2pSwap variants | `0xaC97262883f44BBeFBcd5E077f0d538e2e6f1dA2`, `0xd579d4704FfF2339D6086ec867CfBc0cD8c55D34`, `0x390C8B4e5C5DdAC6f0E5CdbaE596903041389223`, `0x3aC588Dced8704CA76513aAb64e24eb916676B0B` |
| Safe controls (negative controls) | `0x6aCC523bfC2C7a3739308b161b2efcF1873BD1ec`, `0xDa3C8a854413e34E4b550D1335CEd146c17736cc` |
| Victims | `0x304a1A973CF322cB2B95869537A65270B95fdCb0` (USDT/USDC), `0x1354D7Ae6cB27220721eeb7870751fE1b9817eA8` (2KEY), `0xfC9440ACb6E5c06d63AD2D2778d0d0F07CdeC3B8` (PHNX), `0xBbd32C3eC5F124845089154231227D896889b1Ac` (FRM), `0x47DE4206Fc00914C3F29B03B4a1fD4dD2aFC3E92` (2KEY) |
| Tokens | USDT `0xdAC17F958D2ee523a2206206994597C13D831ec7`, USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`, FRM `0xE5CAeF4Af8780E59Df925470b050Fb23C43CA68C`, 2KEY `0xE48972fCd82a274411c01834e2f031D4377Fa2c0`, PHNX `0x38A2fDc11f526Ddd5a607C1F251C065f40fBF2f7` |
| Uniswap V2 Router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| Exit pairs | FRM/WETH `0x92330d8818e8a3b50f027c819fa46031ffba2c8c`; 2KEY/WETH `0x63e7aa05b78144013cfa4b23c9b61599d0a29023`; PHNX/WETH `0xdfe317f907ca9bf6202cddec3def756438a3b3f7` |

## Exact commands

Run from this `broadcast/` directory:

```bash
export RPC_URL=<mainnet RPC URL>          # value only in your shell; never write keys/URLs into files

# 1) Default read-only preflight (no key, no tx):
./run.sh --dry-run

# 2) Optional local simulation of drain stage (dry-run, no tx sent; needs PRIVATE_KEY env only for simulation):
STAGE=drain PRIVATE_KEY=${PRIVATE_KEY} ./run.sh --dry-run

# 3) Broadcast (NOT RECOMMENDED — NO-GO; requires explicit confirmation + private mempool RPC):
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=drain ./submit.sh
```

Environment variable names: `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`, `STAGE`.

## Preflight checks and expected output

Default `./run.sh --dry-run` prints (see `../evidence/broadcast_dryrun.log` at fork block 26740804):

```
chainid: 1
block: 26740804
victim304a_USDT_raw: 6000
victim304a_USDC_raw: 6375
victimBBD3_FRM_raw: 423133551
victim47DE_2KEY_raw: 188666666666666666666
victim1354_2KEY_raw: 666666666666
victimFC94_PHNX_raw: 600046064540
quote_FRM_WETH_wei: 5854666383984
quote_2KEY_WETH_wei: 27907382140379
quote_PHNX_WETH_wei: 27288
```

Abort if: chain id ≠ 1; any victim raw balance is zero/mismatched; contracts’ codehash changed from `../evidence/fresh_state_raw.json`; quote total ETH value dropped; gas price > break-even **0.02766 gwei** (for positive net, still gross only $0.064) or any unexpected funded state appears; `PRIVATE_RPC_URL` missing or not a private endpoint; `CONFIRM_BROADCAST` not exactly `YES`.

Expected output of `STAGE=drain`: `drainer_USDT_raw 6000`, `drainer_USDC_raw 6375`, `sold_WETH_wei ~33,762,048,551,651` (market-dependent), sweep ETH to sender; net still negative at current gas.

## Explorer links

- Block pin: `https://etherscan.io/block/26740804`
- Contracts: `https://etherscan.io/address/0x953816f333952F2132f132df8EDd9B703582B30F`, `https://etherscan.io/address/0x9AaB2992923F5a744Dd770ee63D3D08c23bD7941`, `https://etherscan.io/address/0xe65D22fA1b79f98e2336CF37B60C045E0d9bFDbB`.

## Private mempool route

Ethereum mainnet: use **Flashbots Protect** `REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io` as `PRIVATE_RPC_URL`; `submit.sh` will pass it to `forge script --broadcast` (or submit the same unsigned deployment tx via `cast send --rpc-url "$PRIVATE_RPC_URL"`). Do not submit the drain to a public mempool: a copycat can replicate the same public allowance drain; the transaction is atomic, and value is dust, so worst-case copycat cost is gas.

## Rollback / exit plan

- If the deployment/drain transaction reverts, nothing changes on victims; only gas is lost (atomic constructor).
- If the drain lands and `sellAll()` fails (e.g., router failure), tokens remain in `FerrumDrainer`; call `sellAll()` then `sweep(attacker)` from the owner address in a follow-up transaction. `USDT` and `USDC` are already cash in the drainer and can be swept only as ERC-20 via `sweep`-like function? `sweep` sends ETH only; USDT/USDC remain in contract unless withdrawn (no generic token-sweep function in this NO-GO package; add/use token transfer from owner if ever executed).
- If a copycat drains first, our tx reverts on over-balance; stop and do not retry. No funds are at risk beyond gas.
