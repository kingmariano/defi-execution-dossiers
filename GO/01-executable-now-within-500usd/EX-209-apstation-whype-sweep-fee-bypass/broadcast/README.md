# EX-209 broadcast package — ApStation legacy router WHYPE sweep (HyperEVM, chain ID 999)

**Verdict: GO / executable_within_budget.** Expected net now ≈ **$68.05** all-in from an
Ethereum treasury (≈ $68.13 if HYPE gas is already on HyperEVM), with 1 WHYPE (≈ $68.5-$68.75)
swept in one atomic call. Default mode is a local dry-run/simulation; nothing in this package
signs, broadcasts, approves, or moves funds by itself.

## Addresses

| Role | Address |
|---|---|
| Vulnerable legacy ApStation router (holds 1 WHYPE) | `0x909e24e764869839e0cA8328925562a6B8C742FC` |
| Current ApStation proxy (0.01 native HYPE not sweepable) | `0x4f4b84b42059E8CaabB211Aa8F02A9cab53A6c4e` |
| Current implementation | `0xBba484b900b1E602d7a26981DfEb2996ffDF91CE` |
| WHYPE (wrapped HYPE) | `0x5555555555555555555555555555555555555555` |
| HyperSwap V3 SwapRouter02 (optional exit) | `0x6D99e7f6747AF2cDbB5164b6DD50e40D4fDe1e77` |
| HyperSwap V3 fee-3000 WHYPE/USDC pool | `0xe712D505572b3f84C1B4deB99E1BeAb9dd0E23c9` |
| Native HyperEVM USDC (6 dp) | `0xb88339CB7199b77E23DB6E890353E22632Ba630f` |
| CCTP V2 TokenMessengerV2 | `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` |
| HyperCore <-> HyperEVM HYPE system address | `0x2222222222222222222222222222222222222222` |

Explorer: `https://hyperevmscan.io/address/0x909e24e764869839e0cA8328925562a6B8C742FC`

## What the call does

`curveSwapCallback(address,address,address,uint256,uint256)` selector `0xe413f48d` on the legacy
router ignores `msg.sender` and transfers `amount` of `token` from its own balance to `msg.sender`.
At block **54786042** (2026-12-24T20:46:33Z) the legacy router holds exactly
`1,000,000,000,000,000,000` raw WHYPE and `paused()` is false; an `eth_call` from an arbitrary
address with calldata `0xe413f48d` + `(0,0,WHYPE,1e18,0)` returns `0x` (success). A fork test at the
same pin confirms the caller receives `1e18` WHYPE and the router drops to `0`.

## Environment (names only; never commit or paste values)

```bash
export RPC_URL="https://rpc.hyperliquid.xyz/evm"
export SIM_SENDER="0x000000000000000000000000000000000000a11c"  # optional dry-run sender
# For real broadcast only (never pass keys on the command line):
# export PRIVATE_KEY="<your funded HyperEVM EOA private key>"
# export CONFIRM_BROADCAST="YES"
```

## Commands

Dry-run simulation (default; no transaction sent):

```bash
cd broadcast
./run.sh --dry-run
# or explicitly:
forge script Sweep.s.sol:SweepScript \
  --rpc-url "$RPC_URL" -vvvv
```

Real broadcast (single atomic sweep; requires HYPE gas on HyperEVM):

```bash
cd broadcast
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

The gate requires both `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` in env; `submit.sh` never prints
the key. The script checks chain ID 999, requires the legacy router's WHYPE balance to still equal
`1e18` (aborts if changed), broadcasts `0xe413f48d(0,0,WHYPE,1e18,0)`, and asserts the recipient
received `1e18` WHYPE and the router balance is 0.

## Expected output / preflight abort conditions

- Chain must be HyperEVM `999`.
- `WHYPE.balanceOf(0x909e...42FC)` must equal `1000000000000000000`; abort if any other value.
- `paused()` on the legacy router is false; `eth_call` from any address must return `0x`.
- Expected result: caller WHYPE balance +`1e18`; legacy balance `0`.
- `eth_estimateGas`: `38,646` gas at `0.1` gwei = `3.8646e-6` HYPE (~$0.00027).
- Abort if the balance changed (someone else swept it), chain ID differs, or the call does not
  return success.

## Exit / repatriation route (at pin)

1. After the sweep you hold **1 WHYPE**. Unwrap with `withdraw(uint256)` on
   `0x5555...5555` (or swap WHYPE directly) — tiny HYPE gas.
2. **Primary exit (fast, verified live quote):** LI.FI/Relay native HYPE on HyperEVM → native ETH
   on Ethereum. At pin: **1 HYPE → 0.044238303493660733 ETH** ($68.1358 at quote), min
   `0.044017111976192430 ETH`, ~5 s, fees ~$0.41 + source gas ~$0.0014. For the all-in treasury
   route including gas funding, 1.0219146 HYPE → `0.045209481851583609 ETH` ($69.6316).
3. **Fallback exit:** swap WHYPE → USDC through HyperSwap V3 fee-3000 pool `0xe712...23c9`:
   QuoterV2 `0x03A918...5C7C` returns **68.495179 USDC** for 1 WHYPE at pin (0.3% fee + tiny
   impact; pool holds ~6,124 WHYPE / ~437,040 USDC). Then either bridge native USDC via CCTP V2
   (`TokenMessengerV2 0x28b5...cf5d`, HyperEVM domain 19 → Arbitrum domain 3, ~18 min), or
   transfer USDC/HYPE to HyperCore (`0x2222...2222` for HYPE) and withdraw to Arbitrum with the
   legacy Bridge2 `0x2df1c51e09aecf9cacb7bc98cb1742757f163df7` ($1 fee, 3-5 min).
4. **ETH funding route (gas token acquisition):** Relay via LI.FI quote at pin: **0.001 ETH →
   0.021907930742781215 HYPE** on HyperEVM, ~2 s, fees ~$0.028 + L1 gas ~$0.0401 ($1.5402 total;
   output $1.5062). Fallback: Hyperliquid Bridge2 deposit from Arbitrum USDC (min 5 USDC, $1
   withdraw), then HyperEVM swap USDC → HYPE.
5. **Net:** all-in from an empty Ethereum treasury ≈ **$68.05** (entry $1.5803 total cash+gas,
   exit $69.6316 quote less gas/unwrap ≈ $69.63, net $68.05). With HYPE gas pre-funded on
   HyperEVM, net ≈ **$68.13**. Minimum capital ≈ **$1.58** (well under the $500 budget).

## Private mempool / ordering

HyperEVM has no documented Flashbots Protect / MEV Blocker / bloXroute / private relay endpoint;
transactions are submitted directly to the Hyperliquid sequencer through the RPC (`RPC_URL`).
There is no public EVM mempool to sandwich in, but the sweep is permissionless and visible once
submitted, so a copycat can race the same target. Mitigation: submit directly to your own RPC
connection in a single atomic transaction, no pre-announcement, adequate gas price, and check
`balanceOf(legacy)` immediately before submission. Worst case if front-run is gas loss
(~$0.0003) and the WHYPE is gone.

## Rollback / exit plan

Single atomic sweep. If it reverts, no WHYPE moved and only gas is spent. If it succeeds you hold
1 WHYPE; execute the exit above. If the exit bridge fails, you still hold WHYPE/HYPE on HyperEVM
and can use the fallback DEX/CCTP/HyperCore route; no protocol lock or maturity.

## Files

- `Sweep.s.sol` — Foundry broadcast script (env key/RPC, state guards, dry-run capable).
- `unsigned_tx.json` — unsigned raw transaction template (calldata + gas + chainId, no signature).
- `run.sh`, `submit.sh` — dry-run default / guarded broadcast launcher.
- `foundry.toml`, `remappings.txt`, `lib/forge-std/` — build configuration (vendored lib).
- Evidence: `../evidence/raw_live_state.json`, `../evidence/fork_test.log`,
  `../evidence/calculations.json`, `../evidence/lifi_quotes.json`,
  `../evidence/hyperswap_exit_quote.json`, `../evidence/siblings_live.json`.
