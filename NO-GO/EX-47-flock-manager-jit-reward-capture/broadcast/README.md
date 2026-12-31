# EX-47 — Flock Manager JIT reward capture — broadcast package (GUARDED / NO-GO)

Chain: Robinhood Chain, chainId **4663**. Native gas token: ETH. Pinned live state: block **143743370** (2026-12-22T01:12:18Z).
This package is complete and guarded even though the campaign verdict is **NO-GO**: at live state pending rewards across all four vaults are only **$1.72**, the $500 sequence grosses **$0.161** and costs **$0.150** in measured gas plus >$1.5 in LP acquisition round-trip; hiring/keeper resets occur every 49m/2.36h/1.29h; tx.origin blocks atomic flashloans.

## Env vars (names only — NEVER commit values)
- `PRIVATE_KEY` — EOA private key (hex `0x...`); used only by Foundry `vm.startBroadcast`.
- `RPC_URL` — Robinhood Chain RPC (e.g. public `https://rpc.mainnet.chain.robinhood.com`; may use archive `https://robinhood.drpc.org`).
- `AMOUNT` — LP token raw units to deposit (18 decimals). At pin, $500 ≈ `21867315500040372224` UP/WETH LP wei.
- `VAULT` — optional; one of the four vaults below (default `0x46a22e09662b952f952B4896281C6f1d28349c8D`).
- `CONFIRM_BROADCAST=YES` — required only to actually broadcast (default dry-run).

## Addresses (Robinhood Chain)
- WETH/UP FlockManagerVault: `0x46a22e09662b952f952B4896281C6f1d28349c8D` (LP `0x8697bb63743678640710b1270e98772a29642b3c`, gauge `0x57101f7d45B6Acf5F9f01380110a54155a469E98`)
- WETH/RVH FlockManagerVault: `0xe599c891839804292ed2776ccb7a6335f91bc459` (LP `0xfbb37297cf31a471e890dd884d0bdf4998014202`, gauge `0xf0a1cd33e5245b4f894d9c2f5da9c84babdab0dd`)
- UP/USDG FlockManagerVault: `0x3ba2e57660ef84c8431b374d3684d2510f897ac0` (LP `0x87086329b677c94df4da5dfe9a8da90c73c535bf`, gauge `0xd36e2005469581c698b94140191feb62a200fc76`)
- Giga evaUSDC/RVH GigaFlockVault: `0x8f3EA5D1333971F38026E04747D985748385F645` (LP `0xc27e13051340f51cf7ee281e3daf57e5e18fcef7`, chef `0xCA4E6055811264C185c7b3851f775Aa0933CD8d9`, pid 8)
- Tokens: WETH `0x0bd7d308f8e1639fab988df18a8011f41eacad73`, UP `0x57C0E45cB534413D1C20A4240955d6bB250BB4F1`, RVH `0x96765066f6a040a21eb027167d2315b707c82633`, USDG `0x5fc5360d0400a0fd4f2af552add042d716f1d168`, GIGA `0x5BaaeC1B70864f01dbdb747358FF59F2E2cCF7D5`, evaUSDC `0x741bd193b6b40f8703d2e116fd1965421f290f58`
- Factory owner / fee recipient (centralization risk): `0x097ba31b7acffd75b909fc7bef2e55424d2dacdc`
- Existing keeper EOAs observed: `0x3a06a6a45cbc2bae7390262848af20d02ccdb62d`, `0x734c6d8ad360dee39a72f63641da9574e1421396`

## Files
- `script/Reinvest.s.sol` — Foundry script reading `PRIVATE_KEY`, env params; preflight asserts chainId 4663, vault allowlist, `WITHDRAW_FEE()==0`, LP balance, pending>0; runs approve → deposit → reinvest → withdraw under `vm.startBroadcast(pk)`.
- `unsigned_txs.json` — unsigned example tx plan (UP/WETH, $500 at pin); illustrative placeholders for from/nonce/gas; recompute shares if state moved.
- `run.sh` — guarded runner: checks chain id, prints sender/address (never key), runs dry-run simulation by default; only broadcasts if `CONFIRM_BROADCAST=YES`.
- `submit.sh` — extra confirmation wrapper.
- `foundry.toml` + `lib/forge-std/` — vendored Foundry standard library (not listed in verdict files).

## Exact commands (copy-paste; do NOT use real key on a shared machine)
```bash
cd execution-campaign/reports/EX-47-flock-manager-jit-reward-capture/broadcast
export PRIVATE_KEY=0x<your_eoa_key>
export RPC_URL=https://rpc.mainnet.chain.robinhood.com
export AMOUNT=21867315500040372224
export VAULT=0x46a22e09662b952f952B4896281C6f1d28349c8D
# Dry-run simulation (no tx broadcast):
./run.sh
# Direct forge dry-run:
forge script script/Reinvest.s.sol --rpc-url "$RPC_URL" -vvvv
# Broadcast only after review (user must also hold LP and ETH gas):
CONFIRM_BROADCAST=YES ./submit.sh
```
The script sends 4 EOA txs: `approve` (LP), `deposit(X)`, `reinvest()` (must be from EOA because `msg.sender == tx.origin || reinvestorEnabled`), `withdraw(shares)`.

## Expected output (dry-run / fork at pin)
At block 143743370, `X=$500` UP/WETH: `pending_raw=3235757924351050986` (3.2358 UP ≈ $0.285), `vault_totalBalance=808001707252656048022`, `vault_exchangeRate=1379416224779559165`; the fork test produced LP gain `304964824590802` wei (~$0.00697) and UP bounty `64715159833715320` wei (~$0.00570), total gross **$0.01267**, gas **1,067,258** (~$0.032). All four vaults sequentially at $500: gross **$0.1611**, gas 5,039,052 gas = **$0.1496** at 0.020022 gwei × $1482.41/ETH; LP acquisition round-trip costs ≥$1.5 per vault → net negative. See `../evidence/live_math.json` and `../evidence/fork_live_500_and_negative_controls.log`.

## Abort conditions built into the package / operator checks
- Wrong chain id (must be 4663); RPC not Robinhood Chain.
- Vault not in allowlist; `WITHDRAW_FEE()!=0`; zero/insufficient LP balance; zero pending rewards; `reinvest` not sent from EOA (tx.origin guard will revert `FlockManager: NOT_ALLOWED`).
- If `pending` has been harvested by a keeper between check and broadcast (expected every ~49m UP/WETH, 2.36h UP/USDG, 1.29h GIGA), abort/re-read; do not pay gas for zero capture.
- Owner has power to change fees/bounty/slippage (onlyFactoryOwner); if changed, re-derive before sending. `reinvest()` can revert on TWAP/slippage guard (`maxSlippageBps=500`, TWAP granularity 4) or `NO_ROUTE`.
- Never broadcast if `CONFIRM_BROADCAST` is not YES; never include keys in files/commands pasted publicly.

## Explorer / bridge / private-mempool route
- Explorer: `https://robinhoodchain.blockscout.com/address/<address>` (chain 4663).
- ETH → Robinhood: canonical Arbitrum bridge `https://portal.arbitrum.io/bridge?destinationChain=robinhood-chain&sourceChain=ethereum` (~10 min, L1+L2 gas; fallback Relay/Across/LiFi/Stargate/CCIP). ETH is native gas token; wrap to WETH at `0x0bd7...` via `deposit()`.
- Robinhood → ETH: canonical Arbitrum withdrawal (7-day challenge; L1 claim gas ~$0.02-0.1 at measured Ethereum gas; fallback Relay/Across/LiFi seconds-minutes). Swap LP → WETH → ETH before bridging.
- Private mempool: **Robinhood Chain sequencer mempool is private** (no public pending-tx visibility); ordering is Priority Gas Auction by EIP-1559 `maxPriorityFeePerGas` tip per 100ms block (`maxFeePerGas` must cover baseFee+tip). No Flashbots/MEV Blocker on Robinhood. Submit all txs directly to the sequencer RPC with tip; the 3-tx sequence should be sent back-to-back to avoid copycats after the deposit block. Fast Feed is post-execution only (tickets in WETH, min 0.0007 WETH/round, max 200). See `../evidence/bridge_mempool_siblings.json`.

## Rollback / failure handling
- If `deposit` lands but `reinvest` is front-run by a keeper: pending is zero, but shares are still withdrawable immediately via `withdraw(shares)`; recover principal minus gas.
- If `reinvest` lands but `withdraw` fails, call `withdraw(shares)` again from the same EOA; shares are not locked (`WITHDRAW_FEE=0`, no cooldown).
- If LP was minted specifically for this trade, remove liquidity (burn LP) to recover WETH/paired tokens; expect ~0.6% swap/fee round-trip plus price impact.
