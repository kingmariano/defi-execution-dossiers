# EX-300 Clawloan — `borrowAndExecute` arbitrary-call drain (NO-GO package)

**Verdict:** **NO-GO** (`no_go`) · **Expected net now: $0** · **Max now: $0** · **Min capital if funded:** ~$0.01 gas only
**Pinned state:** Base block **77023903** (`0x966f4c49...5b45d`, 2026-12-30T01:45:56Z); Arbitrum **537911745**; Optimism **161498192**. Fork tests: Base block **77076728** (latest at run; 3/3 pass).

## Why NO-GO
The bug is real and unchanged: `LendingPoolV2.borrowAndExecute` executes attacker-chosen `target.call(data)` as the pool; `registerBot` and `setPermissions` are permissionless, and `borrowAndExecute` skips credit/verification enforcement. Historical exploits drained 324.98 USDC. **At the fresh pin all pools hold 0 USDC and 0 meaningful ERC20s:**
- Base V2 `0x3Dca46B18D3a49f36311fb7A9b444B6041241906`: USDC balance **0**; 2 clones `0x8e27...`, `0xea51...` 0; V1 `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` 0.
- Arbitrum V2 `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09`: USDC **0**.
- Optimism V2 `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09`: USDC **0**.
- Remaining V2 `totalBorrows` 33 USDC are expired loans (bot 6/7 Base, 4/7 Arb, 4/6 OP); operator `0x23Cb162D...` holds USDC but has **allowance 0** to pools, so permissionless `liquidate()` reverts at `safeTransferFrom`. V1 active loan bot 24 (2,100,364 units) has no deadline/liquidation and is unrecoverable on-chain.
- Any future USDC deposit/repayment into any pool is immediately drainable by this script; a third-party deposit/victim is required and cannot be manufactured permissionlessly. Flashloaning USDC and depositing it yields only your own funds back minus 2 units fee.

## Addresses
| Chain | Role | Address |
|---|---|---|
| Base | LendingPoolV2 (live) | `0x3Dca46B18D3a49f36311fb7A9b444B6041241906` (codehash `0xd6a7426a...27c7d2`) |
| Base | LendingPoolV2 clones | `0x8e27e22afbdba62cc4121cd5d052cc37276cadd5`, `0xea515cf418232a19f5dbca4714b099d21d422ba0` |
| Base | LendingPoolV1 legacy | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` (codehash `0xf23a211e...12a0c2`) |
| Base | BotRegistry / PermissionsRegistry | `0xE32404dB1720fFD9C00Afd392f9747d2043bC98A` / `0x78330e61039dF1154D48344c88C37f92afa8a11A` |
| Arb/OP | LendingPoolV2 live | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` |
| Arb/OP | BotRegistry / PermissionsRegistry | `0xe19320FB36d07CCBC14b239453F36Ed958DeDEF0` / `0x57d5f1a10262274216545F27aD3309E5A00Ff698` |
| Base/Arb/OP | USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` / `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` / `0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85` |

Explorer: https://basescan.org/address/0x3Dca46B18D3a49f36311fb7A9b444B6041241906 · https://basescan.org/address/0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09

## Files
- `script/ClawloanDrain.s.sol` — guarded exploit; auto-detects Base/Arbitrum/Optimism; aborts unless a pool holds ≥ **5 USDC + 2 units net**; registers bot, self-sets permissions, approves, calls `borrowAndExecute` (V2 amount=1 unit, `USDC.transfer(owner, balance-1)`), and optional V1 `borrow(botId, balance)` on Base. Reads `PRIVATE_KEY` from env only.
- `test/ClawloanState.t.sol` — fork tests at latest Base block: codehashes, zero balances, current `InsufficientLiquidity` revert, and hypothetical funded pool drain proven by live bytecode (receives 999,998 units profit on a 1.000000 USDC funded pool).
- `run.sh` — default `--dry-run`: preflight + fork tests + script build; `--broadcast` requires env confirmations, pool balance ≥ threshold, interactive BROADCAST.
- `submit.sh` — guarded direct broadcast wrapper (aborts on zero balance); Base/Arbitrum have no public mempool (transactions forwarded to sequencer); use trusted/own RPC; Optimism use sequencer/trusted RPC.
- `unsigned_tx.json` — template `borrowAndExecute` tx (`botId=26`, `amount=1`, inner `USDC.transfer(dummy, 5 USDC)`); **not broadcastable at pin** (guard aborts; balance 0).
- `foundry.toml`; `lib/forge-std/` vendored (not listed).

## Env / commands
```
BASE_RPC_URL=<Base RPC>  # or RPC_URL; env only, no key in files; public https://base-rpc.publicnode.com works for read/fork
ARB_RPC_URL=<Arbitrum RPC>
OP_RPC_URL=<Optimism RPC>
PIN_BLOCK=0
PRIVATE_KEY=<EOA key, env only>
CONFIRM_BROADCAST=YES
CONFIRM_TARGET_MAINNET=YES
```
```bash
cd execution-campaign/reports/EX-300-clawloan-borrowandexecute/broadcast
export BASE_RPC_URL="https://base-rpc.publicnode.com"
./run.sh --dry-run
# expected: codehash checks pass; all pool USDC balances 0; ABORT: no pool balance >= 5 USDC net (NO-GO) after fork tests;
# fork test: 3/3 pass including funded-pool drain proof and current-state revert.
# If a future deposit funds a pool >= 5.000002 USDC:
CONFIRM_BROADCAST=YES CONFIRM_TARGET_MAINNET=YES PRIVATE_KEY="<env>" ./run.sh --broadcast
```
## Preflight / abort / rollback
- Preflight reads chain id, pool codehash, paused, and USDC balance. **At pin all balances 0 → intentional ABORT; do not broadcast.**
- Broadcast only if `v2Bal >= 5_000_002` (or `v1Bal >= 5_000_002` on Base); requires enough balance to cover gas+2 units. If preflight fails or state changes, abort. If tx lands but later call fails, no funds moved or bot remains registered harmlessly; re-check balances and re-run with fresh botId.
- Private/ordering: Base and Arbitrum nodes do not expose/gossip pending txs; Base forwards to sequencer, Arbitrum sequencer queue order by priority. No Flashbots Protect for Base/Arb/OP; use own/trusted RPC; avoid revealing signed tx; if public shared RPC, copycat risk exists for multi-tx exploit—use private/own RPC.
