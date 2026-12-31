# EX-174 Gaia DAO — GaiaIDO.claim recipient misbind (Avalanche C-Chain)

**Dry-run by default. No signing/broadcast happens unless you explicitly run `submit.sh` with `CONFIRM_BROADCAST=YES`.**

## What it does
Deploys `GaiaClaimSweeper` in a single atomic transaction. Its constructor:
1. calls `GaiaIDO.claim(0xe25C0E141b98A5a449fbd70CFDA45F6088486C74)` — deployed code zeroes the victim's `purchasedAmount` and transfers the 1 GAIA to `msg.sender` (the new contract);
2. approves TraderJoe router `0x60aE616a2155Ee3d9A68541Ba4544862310933d4`;
3. swaps the 1 GAIA to USDC.e via `swapExactTokensForTokensSupportingFeeOnTransferTokens` (path GAIA→USDC.e);
4. transfers the 1,399,763 raw USDC.e (1.399763 USDC.e) to the deployer.

Expected gas: ~345,585 (forge simulation at pin 104003209); at 20.075 gwei ≈ 0.00694 AVAX ≈ $0.041; maxFee 40.075 gwei ≈ 0.01385 AVAX ≈ $0.082. Expected proceeds 1.399763 USDC.e. **All-in net from ETH treasury ≈ $1.10; already-funded target-chain net ≈ $1.26 after exit / $1.36 holding USDC.e — below the $5 GO floor; this package is a reproduce/audit artifact for a NO-GO.**

## Addresses (Avalanche C-Chain, chain id 43114)
- GaiaIDO: `0x86792a4e48C4234Ce9a9B79279fe3006c632FDE3`
- Victim allocation holder: `0xe25C0E141b98A5a449fbd70CFDA45F6088486C74` (unclaimed `purchasedAmount = 1,000,000,000`)
- GAIA: `0x9f6aEDcA032b1092E08b848FC9D6F29139370837`
- USDC.e: `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664`
- TraderJoe router: `0x60aE616a2155Ee3d9A68541Ba4544862310933d4`
- JLP pair: `0x6Ca7AAc252FeD4894132Ae6E6d96bFc739d9FC3a`

## Files
- `src/GaiaClaimSweeper.sol` — atomic claim+approve+swap+return contract.
- `script/Exploit.s.sol` — Foundry script; reads `PRIVATE_KEY` from env for broadcast; dry-run can use `ATTACKER_ADDRESS` with no key.
- `test/ExploitFork.t.sol` — fork tests at pin 104003209 (EOA path, atomic sweeper, negative controls).
- `run.sh` — dry-run simulation command (never broadcasts).
- `submit.sh` — guarded broadcast; requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`.
- `unsigned_tx.json` — unsigned deployment transaction template (chainId 43114, data = creation bytecode, gasLimit 450000).
- `foundry.toml`, `lib/forge-std/` (vendored, not listed in verdict files).

## Dry-run (no keys, no broadcast)
```bash
cd execution-campaign/reports/EX-174-gaia-dao-ido-claim-recipient-misbind/broadcast
export AVAX_RPC="https://avalanche-c-chain-rpc.publicnode.com"   # or your RPC env var
export ATTACKER_ADDRESS="0x<your-avalanche-address>"
./run.sh          # forge script simulation without --broadcast
# pin-specific fork test (no key):
AVAX_RPC="$AVAX_RPC" forge test --fork-url "$AVAX_RPC" --fork-block-number 104003209 --match-path test/ExploitFork.t.sol -vv
```
`test/ExploitFork.t.sol` expects fork block 104003209 in its `setUp`; use `--fork-url` + `--fork-block-number` and `AVAX_RPC` env set to the same RPC.

## Broadcast (only after you have reviewed the NO-GO and still want to reproduce on-chain)
1. Fund the deployer address with ≥0.02 AVAX (~$0.12).
2. Set env vars locally (never commit them):
```bash
export PRIVATE_KEY="<your-deployer-key>"          # read by forge via env; never printed
export PRIVATE_RPC_URL="<private-or-direct-rpc>"  # e.g. own node/private provider
export CONFIRM_BROADCAST=YES
./submit.sh
```
`submit.sh` aborts unless `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` and `PRIVATE_RPC_URL` are set. It runs `forge script ... --broadcast --slow` and does not echo the key.

## Preflight / abort conditions
- chain id 43114;
- `GaiaIDO.finalized() == true`, `cancelled() == false`;
- `purchasedAmount(0xe25C...) == 1,000,000,000`;
- GaiaIDO GAIA balance ≥ 1,000,000,000;
- constructor reverts atomically if claim/swap/transfer fails (no partial claim/approve state; deployment reverts).

## Private mempool / ordering
Avalanche C-Chain has no canonical Flashbots-style private builder relay. The package is a single atomic deployment tx; submit through your own/private RPC or a direct validator peer to minimize public propagation. If a copycat sees the creation bytecode and front-runs it, they consume the single 1 GAIA allocation (max loss = gas only, ~$0.04). Do not submit to a public mempool if you care about the ~$1; use `PRIVATE_RPC_URL`.

## Expected output / explorer
- On success: deployer USDC.e balance increases by `1399763` raw (1.399763 USDC.e); `GaiaIDO.purchasedAmount(victim)` becomes 0; `GaiaClaimSweeper` emits `Swept(1000000000, 1399763)`.
- Explorer: `https://snowtrace.io/tx/<txhash>` (or `https://routescan.io/tx/<txhash>`).

## Rollback / exit plan
- If the deployment tx reverts, no state changes; gas is lost only if included and reverted.
- If it succeeds, the claim is final and USDC.e is in the deployer wallet. Exit on Avalanche: USDC.e→WAVAX/AVAX via TraderJoe or bridge USDC.e→ETH via Relay (`evidence/relay_usdce_avax_to_eth_1.4.json`); or bridge back to ETH via Relay/USDC.e bridge. There is no second claim to recover.
