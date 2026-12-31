# EX-40 — Salvor ArtMarketplace buyNFTs() msg.value reuse — Broadcast Package

**Verdict: NO-GO · category `no_go` · Avalanche C-Chain (chainId 43114) · pinned block `103755700`**
**DO NOT broadcast for profit.** On-chain net after gas is ~`0.0471 AVAX` (`$0.269`) before cross-chain bridge, `< $5`, and bridge fees wipe it out. Package is complete for verification/reproduction and guarded against accidental broadcast.

## Files
- `src/SalvorExecutor.sol` — atomic constructor-only executor. Deploys `SalvorSeller40`, buys ChunkMunkz tokenIds 70 and 184 at `0.143 AVAX` each, self-lists both at `P=0.08754 AVAX`, calls `ArtMarketplace.buyNFTs([pool,pool],[70,184]){value:P}` so both payouts draw from ArtMarketplace balance, sweeps seller proceeds (`1.7P`), forwards two NFTs + AVAX to deployer `msg.sender`.
- `script/Exploit.s.sol` — Foundry script with `vm.startBroadcast()`. Dry-run default uses a fork-funded simulation-only EOA (no key; cannot broadcast); broadcast branch reads `PRIVATE_KEY` from env and requires `--broadcast`.
- `run.sh` — preflight, chain-id check, dry-run default, `CONFIRM_BROADCAST=YES_BROADCAST_EX-40` gate.
- `unsigned_tx.json` — unsigned deployment transaction JSON (creation bytecode, no constructor args, chainId 43114, value `373540000000000000 wei = 0.37354 AVAX`). No signature/key.
- `foundry.toml` — solc 0.8.26, via_ir, no external libs required.

## Exact addresses (Avalanche C-Chain, verified at block 103755700)
| Role | Address |
|---|---|
| Vulnerable proxy `ArtMarketplace` (paused=false, balance `0.08754 AVAX`) | `0x64813357113500b9829Fd47956E6fa58EbB56f66` |
| Implementation (EIP-1967 impl = below) | `0x3B56C9985CE06934109d4F60c47377F31C389eEB` |
| ChunkMunkz pool (ERC721) | `0x544995dc5A744cAfC646517F5ae813C61F023873` |
| PaymentManager proxy | `0xd106ec6e81E9B7F5Bd33A6091A3c3e45B6183dc3` |
| VeArt (commission receiver) | `0x72b73fa1569dF9fF1aE9b29CD5b164Af6c02EbaA` |
| Royalty receiver (EIP-2981 5%) | `0xAe9cda1d8EE9718Be130aE545019496ae1413258` |
| Live floor listings (sellers) | tokenId 70 seller `0x2962f50C660287834A617D0A8De7Dd1A5AffcF44`; tokenId 184 seller `0xb607e0dd91D4AA3fB8671EC6a89dE0de2c38Bab1`; both price `0.143 AVAX`, active |

## Env vars (names only)
- Required for all: `RPC_URL` — Avalanche C-Chain RPC. Dry-run: keyless `https://api.avax.network/ext/bc/C/rpc`.
- Broadcast only: `PRIVATE_KEY` (never echoed/logged), `CONFIRM_BROADCAST=YES_BROADCAST_EX-40`.

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-40-salvor-artmarketplace-buyNFTs-msgvalue/broadcast
export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
./run.sh --dry-run
```
Direct equivalent:
```bash
DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
  --fork-url "$RPC_URL" --fork-block-number 103755700 -vvv
```
Expected dry-run output (pinned block 103755700):
- `chain=43114`, `Script ran successfully.`
- `Estimated total gas used for script: 1893444`
- `Estimated amount required: 0.028412... ETH` at max fee (actual Avalanche 7.5 nAVAX base fee -> `0.01420083 AVAX` = `$0.0812`).
- `SIMULATION COMPLETE.` and **no transaction signed/broadcast**.

Broadcast (not recommended; NO-GO; guarded):
```bash
cd execution-campaign/reports/EX-40-salvor-artmarketplace-buyNFTs-msgvalue/broadcast
export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
export PRIVATE_KEY="<your key loaded from secret manager>"   # never commit/echo
export CONFIRM_BROADCAST=YES_BROADCAST_EX-40
./run.sh --broadcast
```
Explorer after inclusion:
- ArtMarketplace: `https://snowtrace.io/address/0x64813357113500b9829Fd47956E6fa58EbB56f66`
- ChunkMunkz: `https://snowtrace.io/token/0x544995dc5A744cAfC646517F5ae813C61F023873`
- Deployer EOA: `https://snowtrace.io/address/<your_eoa>`
Manual unsigned-tx option: sign/broadcast `unsigned_tx.json` with your own wallet (chainId 43114, `to=null`, `value=0.37354 AVAX`, `data` creation bytecode, `gas_limit=2100000`); constructor forwards everything to deploying EOA.

## Abort conditions (any true => do not broadcast / constructor reverts)
- Chain id != 43114.
- `ArtMarketplace.balance != 87,540,000,000,000,000 wei` (live D changed; if larger, P could be re-optimized but reconsider economics first).
- `ArtMarketplace.paused() == true`; PaymentManager paused; missing code.
- `listedNFTs(pool,70)` or `(pool,184)` seller = 0, price != 0.143 AVAX, !isRewardable, commission != 1000, or pool `ownerOf` != ArtMarketplace.
- `P > allowableMaxPrice` (`floor * (10000+incPct)/10000`), or deposit slots node 0 / node 1 active.
- `msg.value != 0.37354 AVAX`; insufficient payer balance; dry-run fails; post-check sender did not receive both NFTs / AM balance != 0.

## Cross-chain / bridge route (ETH treasury -> Avalanche -> ETH)
- **ETH → Avalanche**: Li.Fi/Layerswap quote (`evidence/bridge_repatriation_check.json`) for `0.003 ETH $(4.46)` → `0.77494972 AVAX` (~16s), LiFi fixed fee `0.0000075 ETH` + LayerSwap fee `0.00001324 ETH` + send gas `0.0000364 ETH` (~$0.085 total). Alternative: Avalanche Bridge/Core `ETH→WETH→AVAX`; fallback CEX (KYC, fixed withdrawal fee). Capital needed on Avalanche: `0.37354 AVAX` principal + `0.01420 AVAX` gas = `0.38774 AVAX` (~$2.22).
- **Avalanche → ETH**: Li.Fi/Layerswap quote for gross `0.061278 AVAX` → `0.00018358 ETH` (`$0.273`, min `0.00018175 ETH`, ~25s); fees `0.000153195 AVAX` + `0.01365785 AVAX`, send gas `0.00493 AVAX`. Net after gas `$0.269` becomes ~`$0.21` or less after bridge/destination gas. Fallbacks: Core Avalanche Bridge AVAX→WETH on Ethereum (contract bridge + Ethereum claim gas > value); swap AVAX→USDC on Trader Joe + CCTP USDC→Ethereum + swap (multi-step gas/fees > value); CEX (KYC, minimum/fee > value). **Every route is uneconomic for this dust size; no profitable repatriation.**
- **Gas token acquisition**: AVAX is the gas token; fund via the ETH→AVAX route above or hold a small AVAX balance (needs ~0.028 AVAX at max-fee estimate, ~0.0142 AVAX at 7.5 nAVAX).

## Private mempool / ordering
- Avalanche C-Chain has **no canonical Flashbots-Protect-style public private-mempool RPC**; sequencer/validator ordering and public RPC mempool exposure exist. No private-mempool provider verified. Mitigation used: single atomic deployment transaction so there is no partial-state/front-run window; submit via own node or direct `eth_sendRawTransaction` to a trusted Avalanche API/validator RPC; keep timing/state preflight tight. Copycat risk: a watcher who sees the deployment bytecode in public mempool could copy the call, but value is ~$0.27 and copying still requires paying 0.37354 AVAX; economically irrelevant.

## Rollback / recovery
- Atomic constructor: any failure reverts entire tx (only gas lost). On success deployer EOA holds 2 ChunkMunkz NFTs and receives `0.148818 AVAX` from the contract (net cash after having paid 0.37354 AVAX = -0.224722 AVAX + 2 NFTs); reselling the NFTs at ~0.143 each is required to realize the ~$0.27 gross surplus. No funds remain in executor/seller contracts.
