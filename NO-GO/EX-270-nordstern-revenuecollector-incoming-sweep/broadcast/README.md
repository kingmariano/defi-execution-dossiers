# EX-270 broadcast package — Nordstern RevenueCollector unauthenticated incoming-token sweep

**Verdict: NO-GO** (`no_go`). The unlabelled selector `0x48d9eb36` on
`0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02` still lacks any caller/owner/role check and sweeps
`balanceOf(this) - balances[token]` to an arbitrary `destination`. At fresh Ethereum pin `26740262`
(a full inventory of all 2,706 tokens ever sent to the collector found only 34 with `diff > 0`),
all Ethereum priced marks total **$0.1823**; the only marginally liquid token is STRCx
(0.001298 STRCx, mark $0.128), whose Uniswap V2 `getAmountsOut` quote is only **57,133 raw USDC =
$0.057133**. Three tx (sweep + approve + swap) cost ~381,944 gas; at the sampled 40,287,658 wei/gas
and ETH $1,539.34 that is **$0.0237**, leaving **~$0.0334 net USDC on Ethereum** (far below $5).
iDoge 92,095.9 has no Uniswap V2/V3 pair and no observable liquid exit (scored $0). The historical
tx at block 26659371 (`18,701.9704932 BASE`, ~$2.30) was a one-off; no recurring fee stream is
observable (last real incoming was WETH 0.0225 on 2026-12-16, now tracked with diff 0). **Do not broadcast.**

## Contents

| File | Purpose |
|---|---|
| `foundry.toml` | Solidity 0.8.24, no external libs (minimal Vm interface). |
| `test/Ex270Fork.t.sol` | 5 fork tests at pin `26740453`: state/code checks, STRCx sweep, STRCx sweep+sell to USDC, iDoge sweep + zero-incoming revert, owner-only withdraw negative control. |
| `script/Ex270Sweep.s.sol` | Guarded Forge script: reads `PRIVATE_KEY` and optional `TOKEN` env (default STRCx), computes `incoming = balanceOf(collector) - balances[token]`, calls `0x48d9eb36` with `(token, incoming, attacker, false)`. Requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270`. |
| `unsigned_txs.json` | Unsigned sweep calldata templates for STRCx, iDoge, A7A5, QNT, aEthWETH, aEthUSDC, KISHU, eETH (placeholder destination). |
| `run.sh` | Guarded launcher. Default dry-run preflight + fork test; broadcast requires `--broadcast`, `CONFIRM_BROADCAST`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `TOKEN`. |
| `submit.sh` | Wrapper: `--send` → `run.sh --broadcast`. Default dry-run. |

## Addresses (Ethereum mainnet, chain id 1)

- Read RPC: `https://ethereum-rpc.publicnode.com` — env `RPC_URL`. Pinned fork needs archive RPC via `FORK_RPC_URL`.
- `RevenueCollector`: `0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02` (2,650 bytes; sha256
  `90e583dba1e498cbae7ecb533c07034e20ecfd74c15b5fd0f1898e0a8ebdc8e4`; keccak
  `0x0e77d4afcba709196595088b9bea7a8e1beaba70fad1d10bb2412ffd97db73c2`; owner
  `0x2Bfd1fc5e25a8F55C2E849492ad7966EA8A0dd9E`, direct contract, no proxy/pause).
- Function: selector `0x48d9eb36`, args `(address token, uint256 amount, address destination, bool unwrap)`.
- `balances(address)` getter selector `0x27e235e3`; owner-only `withdraw` selector `0x69328dec`.
- Top liquid unaccounted tokens: STRCx `0x1Aad217B8F78dbA5E6693460e8470F8b1A3977f3`,
  A7A5 `0x6fa0be17e4bea2fcfa22ef89bf8ac9aab0ab0fc9`, QNT `0x4a220e6096b25eadb88358cb44068a3248254675`,
  aEthWETH `0x4d5f47fa6a74757f35c14fd3a6ef8e3c9bc514e8`, aEthUSDC `0x98c23e9d8f34fefb1b7bd6a91b7ff122f4e16f5c`,
  KISHU `0xa2b4c0af19cc16a6cfacce81f192b024d625817d`, eETH `0x35fa164735182de50811e8e2e824cfb9b6118ac2`,
  iDoge `0xf25C44581100974d4655F9de8eACbEC812ff240D`.
- Explorer: `https://etherscan.io/address/0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02`.

## Environment variables (names only)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | all modes (default publicnode) | Ethereum read RPC, chain id 1 |
| `FORK_RPC_URL` | dry-run | archive-capable Ethereum RPC for pinned fork `26740453` (defaults to `RPC_URL`; use env var only, never paste key-bearing URLs into files) |
| `PRIVATE_KEY` | broadcast only | funded EOA key; read inside script via `vm.envUint`; never printed |
| `PRIVATE_RPC_URL` | broadcast only | Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` |
| `CONFIRM_BROADCAST` | broadcast only | must equal `YES_I_UNDERSTAND_EX270` |
| `TOKEN` | broadcast (optional, default STRCx) | token address to sweep |

## Exact commands

```bash
cd execution-campaign/reports/EX-270-nordstern-revenuecollector-incoming-sweep/broadcast

# 1) Dry-run (default): preflight + fork test at pin 26740453; no signing/broadcast
RPC_URL=https://ethereum-rpc.publicnode.com \
FORK_RPC_URL="$FORK_RPC_URL" \
TOKEN=0x1aad217b8f78dba5e6693460e8470f8b1a3977f3 ./run.sh

# 2) Guarded broadcast (NO-GO; do not broadcast)
RPC_URL=https://ethereum-rpc.publicnode.com \
PRIVATE_RPC_URL=REDACTED \
PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270 \
TOKEN=0x1aad217b8f78dba5e6693460e8470f8b1a3977f3 ./submit.sh --send
```

## Expected output

- Canonical state pin `26740262` (2026-12-30T02:53:23Z, hash `0x082e327b…ecfd0c27`): code 2650 B,
  owner matches, STRCx actual `64647001613998567`, tracked `63348929522183940`, incoming
  `1298072091814627`; iDoge actual `92095911611314525965860`, tracked `0`, incoming equal actual.
- Fork test pin `26740453` (2026-12-30T03:31:47Z, hash `0xe2a0e580…529b3455`): `test_pinned_state_and_code`
  pass; `test_unprivileged_sweep_STRCx` pass (`swept 1298072091814627`, sweep gas internal 106,688;
  attacker receives 1 raw less due STRCx share rounding, collector residual `tracked+1`, conservation holds);
  `test_unprivileged_sweep_and_sell_STRCx_to_USDC` pass (quoted and sold `57133` raw USDC, swap gas internal
  183,528); `test_unprivileged_sweep_iDoge_and_zero_incoming_reverts` pass; owner-withdraw negative control pass.
- Economics: 381,944 gas × 40,287,658 wei = 0.0000153876 ETH = $0.02369 at ETH $1,539.34; gross
  57,133 raw USDC = $0.057133; **max net $0.03345 USDC on Ethereum** (~$0.0215 if swapped to WETH).
- All Ethereum priced marks $0.1823; Base top-8 sibling marks $0.2470; combined marks $0.4294.

## Preflight / abort conditions

`run.sh` aborts on: chain id ≠ 1; collector code size ≠ 2650; owner changed; `incoming == 0`;
broadcast without `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270` or missing `PRIVATE_KEY`/`PRIVATE_RPC_URL`;
`PRIVATE_RPC_URL` chain id ≠ 1. Script reverts if collector code size changed, no incoming, or sweep call
fails; verifies in-tx principal (`balanceOf` and `balances` equal tracked after sweep). Recheck STRCx
actual/tracked and Uniswap V2 quote before any broadcast.

## Private mempool / ordering / copycats

Ethereum mainnet private route: **Flashbots Protect** `REDACTED` (no auth; default) or
**MEV Blocker** `https://rpc.mevblocker.io`; alternatively bloXroute/Merkle/Titan via paid account.
Submit via `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast` (raw tx to Protect RPC; Protect does
not publish until inclusion). Never send to a public RPC. A copycat seeing STRCx sweep could front-run and
take the ~$0.057 gross, leaving our tx revert; worst-case loss is gas only (~$0.008 for sweep), not
principal. Protect hides pending tx; no bundle needed for single-call atomic sweep.

## Rollback / exit plan

- If sweep reverts (incoming=0, competitor swept, code changed): gas only (~$0.008), no principal.
- If sweep succeeds, tokens land at attacker EOA; collector tracked principal mapping stays preserved
  (STRCx residual can drift ±1 raw due share rounding).
- Exit: sell STRCx via Uniswap V2 router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`, path
  STRCx/USDC pair `0x797Ceb66A09f7EF182859A7714d2bb4259e6C5e8` (getAmountsOut = `57133` raw USDC);
  optional USDC→WETH on V2 adds ~$0.01 gas. aEthWETH/aEthUSDC redeem via Aave V3 Pool
  `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2`; QNT/WETH V2 pair `0x0C4a68Cf6857cc76FE946d04Fe85faC5faE9625E`;
  A7A5/USDT V2 pair `0x14D7AAB5b4bca6a02E52aC22520B033bF35F4091`; KISHU/WETH V2 pair
  `0xF82d8Ec196Fb0D56c6B82a8B1870F09502A49F88`; eETH/WETH Sushi pair `0x6db0fe375ccB8AC3c2a0984D678Bcd99981Ddcb6`.
  Every other token's value is below its sweep+swap gas; economics favor aborting (only STRCx marginal).
- Treasury is Ethereum mainnet itself: no bridge required; profit is USDC/ETH on mainnet.
