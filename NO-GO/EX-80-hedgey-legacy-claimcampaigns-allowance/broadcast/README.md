# EX-80 — Hedgey legacy ClaimCampaigns dangling allowance (Polygon) — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the bug is live and fork-proven at Polygon block `99465324`, but gross residual is only **$0.0555** and live expected net is **≈$0.026** after gas (single-chain), far below the $5 minimum; Across repatriation requires a **0.500115 USDC minimum** (> residual by ~9×). Complete guarded package is provided for reproducibility; see `../REPORT.md`.

## What the path does

Polygon PoS (chain id 137). Legacy `ClaimCampaigns` at `0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511` (runtime 7,555 B, keccak `0x725bc4ce48b9a71a4fd491b1f7bdcf29c772d92f8ee7a5cd6c3264f570f70db4`) accepts any caller-supplied `claimLockup.tokenLocker` in `createLockedCampaign` and `cancelCampaign` never resets the resulting `safeIncreaseAllowance`. For each residual token (USDC 30,000 units = 0.03; WPOL 0.1; USDT 20,000 units = 0.02):

1. Attacker (EOA) holds the residual amount of the token and `approve(LEGACY, residual)`.
2. `createLockedCampaign(id, Campaign(manager=attacker, token, amount=residual, end=now+1d, tokenLockup=1, root=0), ClaimLockup(tokenLocker=attacker,0,0,1,1), empty Donation)` pulls attacker's deposit and sets `allowance(LEGACY, attacker) += residual`.
3. `cancelCampaign(id)` returns the deposit to attacker and leaves `allowance(LEGACY, attacker) == residual` (permanent dangling allowance).
4. `token.transferFrom(LEGACY, attacker, residual)` as the approved tokenLocker pulls the legacy contract's **pre-existing** residual; attacker ends with 2× residual (deposit returned + drained residual). Legacy balance becomes 0.

All three assets are dust ($0.0555 total). Gas measured on fork: USDC 587,320 + WPOL 519,687 + USDT 561,732 = 1,668,739 EVM gas; +12 EOA tx intrinsics (12×21k) = 1,920,739 gas. At live gas price 275 gwei (basefee 250 + 25 priority) = 0.528203 POL = **$0.02929** at POL $0.055454 → **net ≈$0.0262**.

## Files

- `script/EX80Hedgey.s.sol` — Foundry script (`EX80_PREFLIGHT_ONLY=1` read-only; `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))` only for real broadcast; dust-cap guards; unique IDs; sequential USDC/WPOL/USDT).
- `test/EX80Fork.t.sol` — local fork tests: drains all 3 assets + negative controls (no-allowance transferFrom reverts, fixed v2 `tokenLockers(attacker)==false`, cancel by non-manager reverts); test whale funds used only in fork test.
- `run.sh` — guarded wrapper: chain-id/codehash/residual/dust-cap/gas-price preflight; dry-run default; confirmation env gate; sender token/POL balance checks.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX80`.
- `unsigned_txs.json` — unsigned calldata templates for all 3 tokens (approve/create/cancel/transferFrom; placeholder sender 0x...bEEF only for illustration).
- `foundry.toml` + vendored `lib/forge-std/` (not listed in verdict `files`).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| Legacy ClaimCampaigns (vulnerable) | `0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511` | https://polygonscan.com/address/0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511 |
| Fixed ClaimCampaigns v2 (negative control) | `0x8A2725a6f04816A5274dDD9FEaDd3bd0C253C1A6` | https://polygonscan.com/address/0x8A2725a6f04816A5274dDD9FEaDd3bd0C253C1A6 |
| USDC (Polygon native) | `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` | https://polygonscan.com/address/0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359 |
| WPOL | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` | https://polygonscan.com/address/0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270 |
| USDT (PoS) | `0xc2132D05D31c914a87C6611C10748AEb04B58e8F` | https://polygonscan.com/address/0xc2132D05D31c914a87C6611C10748AEb04B58e8F |
| Across Polygon SpokePool | `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` | https://polygonscan.com/address/0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096 |
| Across Ethereum SpokePool | `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` | https://etherscan.io/address/0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5 |

## Environment variables (names only)

`RPC_URL` (required; chain id 137), `PRIVATE_KEY` (required for broadcast; optional for dry-run simulation), `CONFIRM_BROADCAST` (`YES_BROADCAST_EX80` for broadcast), `FORK_BLOCK` (optional numeric block for `--fork-sim`), `EX80_PREFLIGHT_ONLY` (set internally). Never place a real key or key-bearing RPC URL in a file.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key)
export RPC_URL="https://polygon-bor-rpc.publicnode.com"   # or private/auth RPC
./run.sh --dry-run

# 2) LOCAL FORK PROOF + negative controls (no signing/broadcast; fork test funds only)
./run.sh --fork-sim
# or pin block:
FORK_BLOCK=99465324 ./run.sh --fork-sim

# 3) DRY-RUN forge-script simulation (no tx sent; sender must already hold residual tokens)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run

# 4) PRIVATE ROUTE BROADCAST (after acquiring residual tokens + POL locally)
export RPC_URL="https://polygon.blxrbdn.com"   # placeholder: authenticated bloXroute Polygon endpoint; see below
export PRIVATE_KEY="0x..."
export CONFIRM_BROADCAST="YES_BROADCAST_EX80"
./run.sh --broadcast
# equivalent direct (with any Polygon RPC):
# forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" --broadcast --slow -vvvv
```

### Private mempool / MEV route (Polygon)

- Polygon PoS has a public Bor mempool and **no keyless Flashbots Protect**. Preferred private route: **bloXroute Polygon protected/private RPC** (`https://polygon.blxrbdn.com` with your `Authorization` header/token; or bloXroute `private_tx` API at `https://api.blxrbdn.com/`), or **Polygon Private Mempool** official endpoint (free tier, URL from Polygon dashboard; set `RPC_URL="$PRIVATE_RPC_URL"`). Authenticated header pattern (env names only): `RPC_URL=https://polygon.blxrbdn.com BLXR_AUTH="$BLXR_AUTH" forge script ... --rpc-url "$RPC_URL" --rpc-headers "Authorization: $BLXR_AUTH" --broadcast --slow`; or `cast rpc --rpc-url "$RPC_URL" --rpc-headers "Authorization: $BLXR_AUTH" eth_sendRawTransaction "$RAW_TX"`.
- Fallback if no private endpoint: use your own Bor node or submit one tx at a time; because the path is not front-runnable for theft (only the tokenLocker/manager attacker can call `cancelCampaign`/`transferFrom`; allowance is to attacker only), the main public-mempool risk is a copycat seeing the create tx and racing to drain the same dust first. With $0.055 gross this risk is low-value but real; do not public-broadcast if a copycat can race. Do not submit from a public RPC if you want to avoid copycats.
- Copycat/front-run analysis: a searcher who sees `createLockedCampaign` with arbitrary `tokenLocker` learns the legacy contract has residual for that token and can copy the same sequence with their own id/deposit (they need only the tiny residual amount). If they see your `approve`/create in public mempool, they can drain before you. No profit is stealable from your existing allowance (spender is only you), but the residual opportunity itself is copyable. Atomic EOA-only? A helper contract could do all 4 steps atomically in 1 tx, but deploy/gas > dust; not included. Private submission or pre-existing Polygon automation is advised.

## Expected output

- `./run.sh --dry-run` (no key) prints `Preflight: chain=137 legacy=0xBc45... USDC_residual=30000 WPOL_residual=100000000000000000 USDT_residual=20000`, then `EX80 preflight-only OK` with `block`, `chainid 137`, residuals. At pinned block 99465324: USDC 30000, WPOL 1e17, USDT 20000.
- Fork proof at block 99465324: `test_live_polygon_drain_all3` passes; logs USDC residual 30000 / attacker_bal_delta 60000 / exec_gas 587320; WPOL residual 1e17 / attacker_bal_delta 2e17 / exec_gas 519687; USDT residual 20000 / attacker_bal_delta 40000 / exec_gas 561732. Negative controls pass: direct transferFrom without allowance fails, fixed v2 `tokenLockers(attacker)==0`, cancel by non-manager fails.
- Single-chain net at live prices: gross $0.055524 (0.03 USDC + 0.1 WPOL + 0.02 USDT) − gas $0.029291 (1,920,739 × 275 gwei = 0.528203 POL) = **$0.02623**. Two-token path (dossier) net $0.01609. Both far below $5.

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` ≠ `137`; legacy codehash ≠ `0x725bc4ce48b9a71a4fd491b1f7bdcf29c772d92f8ee7a5cd6c3264f570f70db4`.
- Any of USDC/WPOL/USDT residual == 0 (already drained / state changed) or above dust caps (USDC ≤1,000,000 raw = 1 USDC; WPOL ≤1e18 = 1 WPOL; USDT ≤1,000,000 raw = 1 USDT). If residual exceeds caps, abort: unexpected larger balance must be reviewed manually before any drain.
- Gas price `> 400 gwei` guard (break-even ≈521 gwei at $0.0555 gross; conservative abort at 400 gwei). Basefee/priority changes can reduce net to zero.
- `usedIds(ID_USDC/ID_WPOL/ID_USDT)` already true; sender lacks temporary residual token balance for any token; sender POL <0.001 POL; no confirmation env / no key.
- For dry-run with key, sender must already hold residual tokens or the simulation reverts at `createLockedCampaign` deposit pull (expected; use preflight-only or fork-sim).

## Cross-chain funding / repatriation (ETH treasury)

- **Treasury chain = Ethereum mainnet.** Target chain = Polygon PoS (137).
- **ETH → Polygon:** primary **Across V3 Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`**; live quote for 0.01 ETH: fee `0.000003794144876148 ETH` (~$0.0056), output `0.009996205855123852 ETH` WETH on Polygon, fill ~2 s, minDeposit `0.000337714617639509 ETH` (~$0.50). So funding from Ethereum requires ≥~$0.50 bridge deposit + fee; gas token POL is acquired by swapping WETH→WPOL on QuickSwap router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` then WPOL.withdraw(), or CEX POL withdrawal. Fallbacks: Polygon PoS bridge (deposit ETH/USDC, slower exit ~30 min–3 h), Stargate/LayerZero, CEX.
- **Polygon → Ethereum (profit repatriation):** primary **Across Polygon SpokePool `0x9295...` → Ethereum SpokePool `0x5c7B...`**. Live quote: 0.055 USDC → **HTTP 400 "Sent amount is too low relative to fees"**; minDeposit **0.500115 USDC**. 1 USDC → fee **0.014645 USDC**, output 0.985355 USDC, fill ~7 s. Residual USDC alone (0.03) is ~17× below the minimum; even combining all three residuals (~$0.055) needs a top-up to 0.50 USDC and pays ~$0.0146 fee (≈$0.012 left before swapping WPOL/USDT/gas). Canonical Polygon PoS bridge withdrawal requires checkpoint + Ethereum claim gas (>$0.5), far above gross; CEX deposit/KYC minimum also exceeds. **Conclusion: cannot repatriate the residual economically to the ETH treasury; single-chain net $0.026 is below $5 and treasury-net is ≤~$0.012 or negative after swap/gas.**
- **Net repatriated value after all costs:** <$0.02 to Ethereum treasury (best case holding on Polygon: $0.0262). Min all-in capital on Polygon: residual tokens $0.0555 + gas $0.0293 = **$0.0848**; if starting from Ethereum via Across, initial bridge deposit minimum $0.50 + fee $0.0056 (most of deposit returns as WETH on Polygon).

## Rollback / exit if a tx lands but the next fails

1. **Approve lands, create fails**: no allowance to legacy was changed by approve? approve is from sender to LEGACY; harmless; hold tokens; retry create with an unused id or stop. Worst loss gas.
2. **Create lands, cancel fails**: allowance(LEGACY, sender)=residual exists but only sender can spend; retry `cancelCampaign(id)` (manager=sender) later; deposit is recoverable, legacy contract holds deposit+residual. No third party can cancel or spend.
3. **Cancel lands, transferFrom fails**: dangling allowance remains to sender; retry `transferFrom(LEGACY,sender,residual)` later (allowance unchanged). If residual was already moved by a copycat, transferFrom reverts; loss only gas + temporary deposit returned.
4. **Partial across tokens**: each token's sequence is independent; stop or continue; worst-case loss = gas (~$0.03) + at most the tiny deposit if cancel is never recoverable (but cancel by manager always recoverable while contract exists), not $500.
