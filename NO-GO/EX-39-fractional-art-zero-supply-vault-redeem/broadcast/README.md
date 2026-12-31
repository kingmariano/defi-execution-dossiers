# EX-39 — Fractional Art zero-supply Vault.redeem() — Broadcast Package

**Verdict: NO-GO · `no_go` · Ethereum mainnet (chainId 1) · pinned block `26682390`**
**DO NOT broadcast for profit.** The zero-supply `Vault.redeem()` bug is live (gas-only extraction of NFT Basket `0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0` token 0 and five The Healing Project 1/1 ERC1155 items from inactive vault `0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be`), but current realizable exit liquidity is **$0** (OpenSea bestListing/bestOffer/lastSale null, 0 listed/owners/volume; Rarible no offer/listing markers; Blur 404), so expected/max realizable profit is **$0** after spending ~$0.134 gas. Complete guarded package retained for verification/reproduction only.

**Never put a private key or secret in any file/command history. Commands read env vars only.**

## Files
- `src/FractionalRedeemer.sol` — atomic constructor-only executor. Preflights vault state `0`, `fractionsID=28`, `totalSupply(28)=0`, Basket owner, five storefront balances = 1; calls `FERC1155.setApprovalForAll(Vault,true)`, `Vault.redeem()`, five `Basket.withdrawERC1155`, forwards Basket NFT + all five ERC1155s to deployer `msg.sender`.
- `script/Redeem.s.sol` — Foundry script with `vm.startBroadcast()`. Dry-run branch (`DRY_RUN=true` default) uses a simulation-only address and sends nothing; broadcast branch reads `PRIVATE_KEY` from env (`vm.envUint("PRIVATE_KEY")`) and broadcasts only when forged with `--broadcast`.
- `run.sh` — preflight, chain-id check, dry-run default, `CONFIRM_BROADCAST` gate.
- `unsigned_tx.json` — unsigned deployment transaction JSON (creation bytecode, no constructor args, chainId 1, value 0). No signature/key.
- `foundry.toml` — solc 0.8.26, no external libs required.

## Exact addresses (Ethereum mainnet, verified at block 26682390)
| Role | Address |
|---|---|
| Vulnerable Vault (factory 0x04BB... vault 12, fractionId 28) | `0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be` |
| VaultFactory (v2, 1,256 vaults) | `0x04BB19E64d2C2D92dC84efF75bD0AB757625A5f2` |
| FERC1155 fraction token | `0xb2469a7dD9E154c97B99b33E88196F7024F2979e` |
| Basket ERC721 (token 0 owned by Vault) | `0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0` |
| OpenSea Shared Storefront ERC1155 (five Episode items) | `0x495f947276749Ce646f68AC8c248420045cb7b5e` |

Five Episode ERC1155 tokenIds:
- Episode_01 `22591671881073184979188980425269911072676308641140636301202818598613393866753`
- Episode_02 `22591671881073184979188980425269911072676308641140636301202818599712905494529`
- Episode_3 `22591671881073184979188980425269911072676308641140636301202818600812417122305`
- Episode_04 `22591671881073184979188980425269911072676308641140636301202818601911928750081`
- Episode_05 `22591671881073184979188980425269911072676308641140636301202818603011440377857`

## Env vars (names only)
- Required for all: `RPC_URL` — Ethereum RPC. Dry-run: use keyless `https://ethereum-rpc.publicnode.com`. Broadcast: use private mempool RPC `REDACTED` (Flashbots Protect) or `https://rpc.mevblocker.io` (MEV Blocker) or your own node.
- Broadcast only: `PRIVATE_KEY` (never echoed/logged), `CONFIRM_BROADCAST=YES_BROADCAST_EX-39`.
- Optional: `DRY_RUN=true|false` set by `run.sh`; `SIM_SENDER` not required.

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-39-fractional-art-zero-supply-vault-redeem/broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"
./run.sh --dry-run
```
Direct equivalent:
```bash
DRY_RUN=true forge script script/Redeem.s.sol:RedeemScript \
  --fork-url "$RPC_URL" --fork-block-number 26682390 -vvv
```
Expected dry-run output (pinned block 26682390):
- `chain=1`, preflight passes, `Script ran successfully.`
- `Estimated total gas used for script: 986776`
- `Estimated amount required: 0.000152... ETH` at max fee (actual pinned gasPrice gives ~0.0000902 ETH = $0.134).
- `SIMULATION COMPLETE.` and **no transaction signed/broadcast**.

Broadcast (private mempool; only after you review dry-run and accept):
```bash
cd execution-campaign/reports/EX-39-fractional-art-zero-supply-vault-redeem/broadcast
export RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
export PRIVATE_KEY="<your key loaded from secret manager>"   # never commit/echo
export CONFIRM_BROADCAST=YES_BROADCAST_EX-39
./run.sh --broadcast
```
Exact private-mempool submission route: Flashbots Protect (`REDACTED`) or MEV Blocker (`https://rpc.mevblocker.io`). Both accept normal `eth_sendRawTransaction` from Foundry/cast; set `RPC_URL` to one of them for `./run.sh --broadcast`. Do **not** use a public mempool: `setApprovalForAll`+`redeem` in public mempool could be copied/front-run by a searcher; the single-tx deployment hides the action until inclusion, and private RPC prevents copy of deployment bytecode.
Manual unsigned-tx option: sign/broadcast `unsigned_tx.json` with your own wallet (chainId 1, `to=null`, `value=0`, `data` creation bytecode, `gas_limit=1200000`); the constructor sends all assets to the deploying EOA. Explorer after inclusion:
- tx/deployer: `https://etherscan.io/address/<your_eoa>`
- Basket: `https://etherscan.io/token/0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0?a=0`
- Vault: `https://etherscan.io/address/0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be`

## Abort conditions (any true => do not broadcast / script reverts)
- Chain id != 1 (`run.sh` aborts before simulation/broadcast).
- `Vault.auctionState() != 0` (already live/ended/redeemed) or `winning() != 0x0`.
- `Vault.fractions() != 0xb246...`, `fractionsID() != 28`, `token() != 0x3A6B...`, `id() != 0`.
- `FERC1155.totalSupply(28) != 0`.
- `Basket.ownerOf(0) != Vault` or any of the five `balanceOf(Basket,id) != 1`.
- Missing contract code; any preflight revert; gas estimate unexpectedly large; RPC chain mismatch.
- If dry-run fails or post-check recipient does not own Basket after simulation.

## Cross-chain / bridge route (Ethereum treasury)
- None required: Ethereum mainnet **is** the treasury chain. Gas is native ETH already on Ethereum. Extracted assets (Basket ERC721 + 5 ERC1155) stay on Ethereum. No bridge/bridge fee/minimum/lock/slippage; no gas-token acquisition.
- Exit/repatriation: sell on Ethereum NFT marketplaces (OpenSea/Rarible) for ETH/WETH (unwrap WETH to ETH on Ethereum) or hold the NFTs. No cross-chain step. Current OpenSea order book for `the-healing-project` has zero bids/offers (see `evidence/market_liquidity_check.json`); sale requires a new buyer. Fallback: hold transferable NFTs and list on Rarible/OpenSea; no instant DEX exit exists.

## Rollback / recovery
- The transaction is atomic: if any step reverts, no state change occurs and only gas is spent.
- After the tx lands, the deployer EOA owns Basket token 0 and all five items; no approvals/custody remain in the helper. If you want the older 2-tx EOA route instead (approve then redeem then 5 withdrawals) it is less safe against public-mempool copying; this package uses the atomic helper.
- No funds are locked in the helper after construction (`receive` exists only in case of forced ETH; there is no withdrawal function, so do not send ETH to it).
