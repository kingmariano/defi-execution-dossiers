# EX-56 broadcast package — FanTech bond-curve drain (Mantle)

> **Verdict: NO-GO (`no_go`).** Three live FanTech pools still allow an atomic round trip that
> pays the whole `pool.value` for a 1–2 share sell. A single constructor transaction yields
> **1.805405537960697912 MNT** gross (~$0.34555), **0.33859 USD** net in-kind after gas, or
> **~$0.3140** after full Relay exit — far below the **$5** threshold. The package is complete
> and guarded; **do not broadcast unless you explicitly accept dust profit**. Never put a key
> in a file or command; use env variables only.

## Addresses (Mantle mainnet, chain ID 5000)

| Role | Address |
|---|---|
| FanTech proxy | `0x53167401aeebFf5677C31E1DDA945628422D7Ed2` |
| FanTech implementation (v0.3.0) | `0x20Aa28a1F66A6cBd97dE8EB1907a5643Eef7A108` |
| Vulnerable subject P1 | `0xd1ECf659e88d0195Dc59B5F888aFa375394642f4` |
| Vulnerable subject P2 | `0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38` |
| Vulnerable subject P3 | `0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6` |
| Companion Gift proxy (not exploited) | `0xD42A821E584513e18cFB77e56Bf635C551dE5D63` |
| Mantle L2StandardBridge (fallback) | `0x4200000000000000000000000000000000000010` |
| Relay Mantle deposit contract | `0x6328ea02d28131e58b28e55c6258258a30d90e05` |
| Relay Ethereum deposit contract | `0x4cd00e387622c35bddb9b4c962c136462338bc31` |

Expected codehashes:
- Proxy `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e`
- Impl `0x16bc16a86b92048746ce3c281e8c260eebcd63fc08c2734ccf843bec5b68e18a`

Explorer links:
- https://mantlescan.xyz/address/0x53167401aeebFf5677C31E1DDA945628422D7Ed2
- https://mantlescan.xyz/address/0xd1ECf659e88d0195Dc59B5F888aFa375394642f4
- https://mantlescan.xyz/address/0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38
- https://mantlescan.xyz/address/0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6

## Files

- `src/FanTechDrain.sol` — one-shot atomic constructor contract: buys 1 share P1, sells 1; buys
  1 share P2, sells 1; buys 2 shares P3, sells 2; requires profit ≥ 1 MNT and refunds all MNT to
  `msg.sender`. No owner, no storage, no persistent callable helper.
- `script/EX56FanTechDrain.s.sol` — Foundry script reading `RPC_URL`, optional `BLOCK_NUMBER`;
  `DRY_RUN=1` default creates local fork and executes constructor without key/broadcast;
  `DRY_RUN=0` broadcasts the single CREATE tx via `vm.startBroadcast(PRIVATE_KEY)`.
- `run.sh` — preflight (chain 5000, codehashes, EIP-1967 impl slot, exact P1/P2/P3 state), dry-run
  default, broadcast gates (`CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, chain id, MNT balance).
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned single CREATE tx (value 9.02 MNT, creation bytecode + ABI args).
- `calldata.txt` — constructor args and regeneration notes.
- `foundry.toml` — solc 0.8.24, cancun, vendored `lib/forge-std/` (not listed in verdict files).

## Environment variables (names only)

```
RPC_URL                 # required Mantle mainnet read RPC (chain id 5000), e.g. https://rpc.mantle.xyz
BROADCAST_RPC_URL       # optional; default https://rpc.mantle.xyz (Mantle sequencer, no public mempool)
PRIVATE_KEY             # broadcast only (never set in dry-run, never commit/paste)
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO       # must equal YES_I_UNDERSTAND_PROFIT_BELOW_5USD for --broadcast
BLOCK_NUMBER            # optional dry-run fork pin (e.g. 104885530)
ATTACKER_ADDRESS        # optional dry-run address (default 0xBEEF)
```

No key or key-bearing URL is stored in this package.

## Exact commands (from this `broadcast/` directory)

```bash
# 1) Dry-run (default; no key; no broadcast)
RPC_URL="${RPC_URL}" BLOCK_NUMBER=104885530 ./run.sh --dry-run

# 2) Broadcast — NOT RECOMMENDED (NO-GO, net ~$0.31). Requires explicit double acknowledgement:
export PRIVATE_KEY="${PRIVATE_KEY}"
export RPC_URL="${RPC_URL}"
export BROADCAST_RPC_URL="https://rpc.mantle.xyz"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_PROFIT_BELOW_5USD"
./submit.sh
```

Expected dry-run output at pin 104,885,530 (measured):
```
dry_run_net_mnt_wei 1805405537960697912
dry_run_net_usd_1e18_approx 345547300851626687
```
Actual constructor tx gas measured in fork test: **726,921** at 50 gwei = 0.03634605 MNT ≈
$0.006956; net in-kind **1.769059487960697912 MNT = $0.33859**; after Relay exit ≈ **$0.3140**.

## Preflight checks / abort conditions

1. `RPC_URL` missing or chain id != 5000.
2. Proxy/impl codehash mismatch or EIP-1967 impl slot != `0x20Aa28...A108`.
3. Any pool supply/value differs from pinned state (`P1 2/994911782935272739`,
   `P2 2/988974965981579548`, `P3 2/2526341626595034275`) or `run.sh` buy-price mismatch.
4. `--broadcast`: missing `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, missing
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_PROFIT_BELOW_5USD`, missing `PRIVATE_KEY`,
   `BROADCAST_RPC_URL` chain id != 5000, attacker MNT < 9.1 MNT.
5. Script checks chain id 5000, codehashes, pool state, exact buy prices; constructor itself
   reverts if profit < 1 MNT or args invalid. Dry-run rejects `PRIVATE_KEY` set.

## Private-mempool / ordering route

- Mantle is an OP-stack-derived L2 with a centralized sequencer and **no public mempool**; there
  is no Flashbots Protect/MEV Blocker endpoint for Mantle.
- Submit directly to the Mantle sequencer `https://rpc.mantle.xyz` (default `BROADCAST_RPC_URL`)
  or your own/private node.
- The exploit is a **single atomic constructor tx**; there is no persistent helper contract and
  no intermediate state. Copycat/front-run risk is negligible (and profit is dust); do not split
  into deploy + call transactions.

## Cross-chain funding / repatriation / gas token

- **ETH → Mantle:** Relay quote `0.001 ETH` → `7.516094127817013584 MNT` (impact -2.21%, quoted
  time 4) or `0.01 ETH` → `76.501937972409701235 MNT` (-0.47%). Origin contract on Ethereum
  `0x4cd00e387622c35bddb9b4c962c136462338bc31`. Fallback: canonical Mantle L1 bridge
  `0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012` / OptimismPortal
  `0xc54cb22944F2bE476E02dECfCD7e3E7d3e15A8Fb` / L2 bridge `0x4200...0010`; CEX.
- **Capital:** 9.02 MNT working (exact buy budget) + 0.036 MNT gas = 9.056 MNT (~$1.73 in MNT;
  ~$1.79 acquired via Relay). Minimum total capital well below $500.
- **Mantle → ETH:** Relay origin contract on Mantle `0x6328ea02d28131e58b28e55c6258258a30d90e05`;
  quote `1.805405538 MNT` → `0.000216367212789946 ETH` ($0.3202, impact -7.89%, time 5);
  post-gas 1.769059 MNT estimated `0.000211659527 ETH` ≈ $0.3140. Fallback: MNT→USDC on Mantle
  DEX then bridge; canonical withdrawal 7-day challenge; hold MNT in kind.
- Full detail: `../evidence/funding_exit_routes.md`; raw quotes `../evidence/bridge_quotes.json`.

## Rollback / failure plan

- Constructor reverts atomically on state/profit failure; no contract persists, no funds remain
  locked. Worst-case loss = failed-tx gas (~0.036 MNT ≈ $0.007) + optional bridge/ETH gas.
- If tx succeeds, caller receives 9.02 MNT budget + 1.805405537960697912 MNT net in the same tx;
  no rollback needed. Exit via Relay or hold MNT.
