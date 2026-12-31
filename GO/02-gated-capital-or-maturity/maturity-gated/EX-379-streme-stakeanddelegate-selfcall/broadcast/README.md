# EX-379 — Streme StakedTokenV2 `stakeAndDelegate` self-call (Base, chain id 8453)

**Default mode is DRY-RUN/simulation. Nothing is signed or sent unless `CONFIRM_BROADCAST=YES` and `submit.sh` are used.**

## What the exploit does

`StakedTokenV2.stakeAndDelegate(delegateTo, amount)` (implementation `0x39eFc394Bfd63391172B59a43A1C613a05de6EfB`) executes
`this.stake(msg.sender, amount)` as an external self-call. Inside `stake`, `msg.sender` is the staked-token contract, so
`stakeableToken.transferFrom(address(this), address(this), amount)` passes the SuperToken `spender == holder` allowance bypass
and the self-transfer leaves the underlying balance unchanged. `_mint(to /* original caller */, amount)` mints unbacked
stTokens and credits GDA reward-pool units (`units = amount / 10**unitDecimals`) to the caller.

`StremeFarmer` repeatedly calls `stakeAndDelegate` on three vulnerable clones (tokens A/B/C) to acquire ~50% of each GDA pool:
`A_CALL=16,666,667e18`, `B_CALL=16,679,807e18`, `C_CALL=16,666,667e18` called 300 times each (3 chunks of 100 calls per pool
to stay well under Base's 40M block gas limit). Where a clone has less underlying than needed (A has 0; B has 1.97M; C has
0.698 tokens), the helper first buys the exact token amount from its Uniswap V3 pool with WETH and transfers it to the clone so
the per-call amount is available. The helper then claims and sells the accrued reward tokens to WETH via the Uniswap V3
router, paying the owner.

## Addresses (Base mainnet, chain id 8453)

| Role | Address |
|---|---|
| Vulnerable implementation | `0x39eFc394Bfd63391172B59a43A1C613a05de6EfB` |
| Staked clone A / token A / GDA pool A | `0x41f47C7dC6D77Fc9B397930d7a6009C7Bf115A06` / `0x3eb289b7ad8F1a22649a07f5D903904481A649e3` / `0x377e73d5FDCD39701d86F6Ebc13930bC16Bbb737` |
| Staked clone B (TF5) / token B / GDA pool B | `0x24e9FCf09B6Db5406b65208bfB446158bCebbB7d` / `0x235A8147a0272d6F0B87e58c817431fbE01AEB57` / `0xe709B411c42BC9D8bb2A7D168216Cd3e72c53dFA` |
| Staked clone C / token C / GDA pool C | `0x169e13C1DaD950555194471784d8A8340fE2eBD0` / `0x02aA38278BacB433837228cd79B8C0C531F447DA` / `0x5c64b909b30A7FEB8573c6D75D21452dD7207571` |
| Uniswap V3 pools (1% fee) | A `0x5b8D1deC4A3c3E5B2eD28D2d3f34C1c928baD61c`; B `0x1cF43ae192cFe053B80a39C2b14935EDB681A724`; C `0x8334b977ac43d59269A8c6A1bE02ABBDb7fC7B60` |
| SwapRouter02 / WETH / GDAv1Forwarder | `0x2626664c2603336E57B271c5C0b26F421741e481` / `0x4200000000000000000000000000000000000006` / `0x6DA13Bde224A05a288748d857b9e7DDEffd1dE08` |
| Second bug: StremeVaultAdmin (unguarded init, zero value) | `0x06F14CFaB34C2Dc83DA022987D9d8BA3b999A144`; vault `0xDa902C1F73160daDE69AB3c3355110442359EB70`; LETS `0x3Ea91263dc6037Ced4DB9FF74A7dE774DF0f5355` |

## Requirements

- `forge`/`cast` 1.10.x, network access to a Base mainnet RPC.
- Env: `RPC_URL` (Base mainnet, chain 8453). For broadcast only: `PRIVATE_KEY` (never on the command line or in files),
  and `CONFIRM_BROADCAST=YES`.
- Sender on Base needs >= 0.02 ETH for the 0.012 ETH wrap buffer + gas (leftover WETH is refunded to the owner after setup).
  Funding from Ethereum L1: Across ETH->Base (live quote 0.012 ETH: relay fee 0.00000308 ETH + L1 gas ~0.000066 ETH,
  fill ~2 s) or native Base portal; exit Base->ETH via Across (0.01-0.035 ETH quote relay fee 0.00014-0.000154 ETH, ~6 s),
  fallback CEX / Relay / LI.FI / native bridge withdrawal (7-day delay, not preferred).

## Commands

### 1) Setup dry-run (default; no signing, no broadcast)

```bash
cd execution-campaign/reports/EX-379-streme-stakeanddelegate-selfcall/broadcast
export RPC_URL="https://mainnet.base.org"   # or your Base RPC
bash run.sh
```

`run.sh` checks chain id 8453, prints the three live donation amounts and simulated setup; without `PRIVATE_KEY` it uses a
local placeholder sender and prank simulation only.

### 2) Setup broadcast (only after reviewing dry-run output)

```bash
export RPC_URL="https://mainnet.base.org"
export PRIVATE_KEY="..."                    # env only; never commit or echo
CONFIRM_BROADCAST=YES PHASE=setup bash submit.sh
```

The broadcast deploys `StremeFarmer`, wraps 0.012 ETH, buys+donates tokens, and sends 9 `stakeBatch` transactions (3 pools x
3 chunks of 100 calls; each ~25M gas). Save the deployed `StremeFarmer` address from the output.

### 3) Harvest after maturity (`PHASE=harvest`)

Earliest cumulative net >= $5 at ~4.8 days (2027-01-03T23:10Z from the 2026-12-30T04:25Z pin); maximum extraction plateau at
~20 days (2027-01-19T04:26Z). At either date (or periodically), run:

```bash
export RPC_URL="https://mainnet.base.org"
export FARMER_ADDRESS="0x<deployed StremeFarmer>"
export MIN_OUT_WETH_WEI="0"     # set a nonzero minimum-output guard for real trades
export PRIVATE_KEY="..."
CONFIRM_BROADCAST=YES PHASE=harvest bash submit.sh
```

`harvest` calls `claimAll` for each GDA pool and swaps the claimed reward tokens to WETH sent to the owner. Repeat claims as
desired; the GDA stream accrues continuously. Optional after 30 days: call `unstake` on staked clones from the helper to
recover locked donation tokens (not required for the WETH profit; by day ~20 the pools' sell-side WETH is exhausted).

## Expected output (pin 77071914, 2026-12-30T04:25:58Z)

- Donation WETH spent: `0.004855062873129256` WETH (~$7.49).
- Stake 900 calls gas (simulated): `220,081,184` gas; total setup+harvest L2 gas ~225.3M gas at 0.006 gwei = ~$2.09.
- Max WETH extracted over 20d: `0.034649600814807917` WETH; net after donation `0.029794537941678661` WETH (~$45.99);
  net all-in after gas/L1/bridge ~$43.55.
- Day 5 (120h): WETH out `0.010165581454211516`; net after donation `0.005310518581082260` WETH (~$8.20);
  all-in net ~$5.76.
- Optimized 100-call/pool plan (higher donation 0.014996 WETH): max all-in net ~$44.73, full harvest ~25 days.

## Preflight / abort conditions (script enforces)

- `block.chainid == 8453` (shell and Solidity).
- Staked clones' `stakeableToken`, `unitDecimals == 18`, `lockDuration == 2592000` unchanged; token totalSupply > 0.
- Sender balance >= wrap value + 0.003 ETH for gas.
- `PHASE=harvest`: `FARMER_ADDRESS` must have code; `MIN_OUT_WETH_WEI` optional slippage floor.
- Broadcast requires `CONFIRM_BROADCAST=YES` and env `PRIVATE_KEY`; never put keys in files/URLs.
- Abort if the implementation/clone code hash, GDA totalUnits/flowRate, or pool reserves moved materially from the pin
  (re-check state immediately before running; the live fork evidence is at block 77071914).

## Private mempool / ordering

Base is an OP-Stack L2 with a centralized sequencer and **no public pending-transaction mempool**. There is no verified
Flashbots Protect Base endpoint (tested `rpc.flashbots.net/base` returns chain id 1, i.e. mainnet). Mitigation: submit through
a direct/own Base RPC or private provider endpoint in `RPC_URL`, keep all setup transactions rapid and atomic per call
(`stakeAndDelegate` +/- donation), and do not post the plan publicly before execution. Copycats see the transaction only
after inclusion; they can replicate the free-mint and dilute future GDA share, but cannot take the helper's already-credited
units/stTokens. Worst-case loss is the gas + donation (~$10 net; WETH donation can be recovered via staked tokens only after
30d lock).

## Rollback / exit plan

- If setup reverts before any stake call, only gas is lost; wrapped WETH stays in the helper or is refunded.
- If some stakeBatch txs fail, re-run setup/review; do not resend blindly; helper owner can call `refundWeth()`/`unwrapAll()`.
- If harvest is called early, accrued rewards are paid; remaining stream keeps accruing; call harvest again later.
- If a pool's WETH is drained by a competitor before harvest, claimed reward tokens become near-worthless; stop sending gas
  and sweep any remaining WETH from helper (`refundWeth`/`unwrapAll`). Worst-case loss: setup gas $2.09 + donation WETH
  $7.49 (donation tokens recoverable after 30d if protocol remains live; otherwise total ~$9.6).
