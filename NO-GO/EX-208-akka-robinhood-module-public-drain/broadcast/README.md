# EX-208 broadcast package — AKKA `NonLinearSwapModule` (Robinhood Chain, chain ID 4663)

**Verdict: NO-GO (economic floor < $5; all-in from an empty Ethereum treasury is negative).**
This package is complete and reproducible so the adjudication is auditable. Default mode is a
local dry-run/simulation; nothing in this package signs, broadcasts, approves, or moves funds by
itself.

## Addresses

| Role | Address |
|---|---|
| AKKA Router | `0x0B00004Ccc39408Fa289e9F6853BFE4eac3E52c8` |
| `router.nonLinearSwapModule()` / vulnerable module | `0xAE3FBA9dbc5226A23e4E95EE2C729143d3dB5c6e` |
| Uniswap V4 `PoolManager` | `0x8366a39CC670B4001A1121B8F6A443A643e40951` |
| Module-held token (`0xeC90...`, 18 dp) | `0xeC90adc7157d68d9213a88627b66956950374a3e` |
| Robinhood WETH sentinel | `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` |
| V4 pool id (`fee=900000,tickSpacing=9000,hooks=0`) | `0xce335d21578d52dccee3f55882ee79029ff089e7735dbdebdc0bdb0eb9d9e2fb` |
| Robinhood canonical Delayed Inbox (Ethereum L1) | `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` |
| Robinhood canonical Outbox (Ethereum L1) | `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` |

Explorer: `https://robinhoodchain.blockscout.com/address/0xAE3FBA9dbc5226A23e4E95EE2C729143d3dB5c6e`

## What the call does

`executeNonLinearSwap(0,0,route,recipient,type(uint256).max,address(0))` on the module has no
caller authentication. The route spends the module's own `0xeC90...` balance (`80,000,000,000e18`
raw) through its existing inline V4 pool (`fee=900000`, `tickSpacing=9000`, `hooks=0`,
currency0=native ETH, currency1=`0xeC90...`) and pays native ETH to the caller-specified
recipient. At block **145909537** (2026-12-24T20:45:40Z) the fork simulation returned
`33,150,325,995,800` wei ETH (0.0000331503259958 ETH, ~$0.0510) and drained the module balance to 0.

## Environment (names only; never commit or paste values)

```bash
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or your own Robinhood Chain RPC
export SIM_SENDER="0x000000000000000000000000000000000000a11c"  # optional dry-run sender
# For real broadcast only (never pass keys on the command line):
# export PRIVATE_KEY="<your funded Robinhood EOA private key>"
# export CONFIRM_BROADCAST="YES"
```

## Commands

Dry-run simulation (default; no transaction sent):

```bash
cd broadcast
./run.sh --dry-run
# or explicitly:
forge script DrainModule.s.sol:DrainModuleScript \
  --rpc-url "$RPC_URL" -vvvv
```

Real broadcast (ONLY if you deliberately decide to proceed despite the NO-GO; needs ETH for gas):

```bash
cd broadcast
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

The broadcast gate requires both `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` in env; `submit.sh`
never prints the key. The script uses `vm.startBroadcast(pk)` with the env key, checks chain ID
4663, checks the module balance still equals `80_000_000_000e18`, and reverts before sending if
the state changed.

## Expected output / preflight abort conditions

- Chain must be Robinhood Chain `4663`.
- `0xeC90...balanceOf(0xAE3F...c6e)` must equal `80000000000000000000000000000` raw.
- The route uses the live V4 pool key above and should return ~`3.3e13` wei ETH; the script
  requires `receivedToken == WETH_SENTINEL`, `out > 0`, and module balance `== 0` after the call.
- Abort if the module balance changed (someone else drained it or a new balance arrived), if
  chain ID differs, if the V4 pool/key/fee changed, or if simulation output is `0`.
- Gas estimate at pin: `129,938` gas at `20,000,000` wei (0.02 gwei) = `2.599e-6` ETH (~$0.0040).

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum-style bridge on Ethereum: call `depositEth(address)`
  selector `0x439370b1` on Delayed Inbox `0x1A07...7a2D` (L1 gas ~91k-93k gas, no bridge fee,
  ~10 minutes; contract deposits are aliased, EOA deposits arrive at same address). Fast fallback
  from LI.FI quote: Across 0.001 ETH → 0.00099285 ETH on Robinhood, ~2 s, fee ~$0.011 + L1 gas
  ~$0.053.
- **Robinhood Chain → Ethereum:** canonical withdrawal is three steps: initiate on L2, wait the
  ~7-day challenge period (45,818 L1 blocks, ~6.4 days), claim on Ethereum via Outbox
  `0xf0ce...3DE9` paying L1 gas. Fast alternative quoted by LI.FI/Layerswap at pin:
  0.0000331503259958 ETH → 0.00002661 ETH, ~17 s, fee ~$0.0100 + source gas ~$0.0055.
- **Why NO-GO:** gross is $0.0510; net after exploit gas is ~$0.0470; best repatriated value with
  pre-funded gas is ~$0.0314, far below the $5 floor. Starting from an empty Ethereum treasury,
  the fixed bridge-in/out gas and fees (~$0.03) exceed the output (all-in net ≈ -$0.034).
- **Fallback exit:** canonical Outbox after ~7 days (uneconomic), or keep ETH on Robinhood
  (not treasury ETH).

## Private mempool / ordering

Robinhood Chain is an Arbitrum Orbit L2 with a single sequencer; there is no documented
Flashbots/MEV Blocker/bloXroute private mempool for chain 4663. Submit directly to the sequencer
RPC (`RPC_URL`) in a single atomic transaction. The call spends the module's full balance in one
transaction; a copycat must race the sequencer. Do not pre-announce the calldata. Worst case if
front-run is gas loss (~$0.004) and no state change for you.

## Rollback / exit plan

Single atomic call: either it succeeds (module balance 0 and recipient receives native ETH) or it
reverts (no state change, only gas spent). There is no second leg. If the call lands you simply
hold native ETH on Robinhood Chain; repatriate via Layerswap/LI.FI (~17 s) or the canonical bridge
(~7 days).

## Files

- `DrainModule.s.sol` — Foundry broadcast script (env key/RPC, state guards, dry-run capable).
- `unsigned_tx.json` — unsigned raw transaction template (calldata + gas + chainId, no signature).
- `run.sh`, `submit.sh` — dry-run default / guarded broadcast launcher.
- `foundry.toml`, `remappings.txt`, `lib/forge-std/` — build configuration (vendored lib).
- Evidence: `../evidence/raw_live_state.json`, `../evidence/fork_test.log`,
  `../evidence/calculations.json`, `../evidence/lifi_quotes.json`, `../evidence/duplicate_overlap_check.txt`.
