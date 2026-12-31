# EX-425 Manifesto WCANTO bond — guarded broadcast package (NO-GO while Canto halted)

**Status:** NO-GO at 2026-12-31. Canto mainnet (chain 7700) is halted at block **21,975,909** (timestamp 2026-08-10T14:50:24Z); `eth_getBlockByNumber(21975910)` returns `null`. This package is complete and auditable, but no transaction can be mined until Canto resumes. Do not broadcast.

## Addresses (Canto, chain 7700)
- WCANTO bond: `0xb6FdEd38434BC74d281210F2D2E0BA8bDD833FDa`
- WCANTO: `0x826551890Dc65655a0Aceca109aB11AbDBd7a07B` (note: dossier text dropped a zero; this is verified)
- NOTE: `0x4E71A2E537B7f9D9413D3991D37958c0b5e1e503`
- MNF: `0xfC65316f26949B268f82519256C159B23ACC938F`
- NOTE/WCANTO pair: `0x23791848Af6AE25e1Bcd583a93812E918969753C`
- NOTE/MNF pair: `0xF65af1E61D7aC87d73E347D17E369Dc2118E9517`
- Staking (JIT subpath): `0xbE718E9431c4E25F4Af710F085a475074e24D7Cd`

## Dry-run / preflight (default, no key)
```bash
export RPC_URL="https://evm.canto.mainnet.dteam.tech:443"   # or your own Canto RPC
./run.sh
```
Runs read-only fork tests at block 21975909: frozen state checks, fork bond deposit/redeem/sale (expects >14 NOTE net on 400 WCANTO path), and JIT flash-swap profit (2.4958 NOTE). No broadcast, no key.

## Broadcast (ONLY after chain resumes and you accept the 3-day vest)
```bash
export RPC_URL="..."          # your Canto RPC
export PRIVATE_KEY="..."      # in env only; never on command line / in files
export CONFIRM_BROADCAST=1 STAGE=1
./run.sh                      # buys WCANTO via NOTE/WCANTO pair, approves, deposit(amount=out/2)
# wait >= 259,200 seconds (vestingTerm=259200) and confirm chain still live
export CONFIRM_BROADCAST=1 STAGE=2
./run.sh                      # redeem(owner,false), sells all MNF into NOTE/MNF pair for NOTE
```
Optional `WCANTO_OUT` env (default 400e18; must be even, bond pulls 2x). `STAGE=1` preflight aborts if `bond.available()==false`, `assetPrice()!=73599700`, `bondPrice()!=271740`, insufficient NOTE, or stale chain (>1h without a new block). Stage 2 aborts if nothing redeemable.

## Expected output
- Deposit 200e18 against 400e18 WCANTO: `payoutReturn = 7,359,976,448` raw MNF; bond pulls 400 WCANTO total (double `transferFrom`); MNF totalSupply +14,719,952,896 raw (equal DAO fee to owner).
- After 259,201s: `redeem` pays 7,359,976,448 raw MNF; selling into NOTE/MNF pair yields `15,270,885,015,257,069,259` raw NOTE (~$15.27) for a 1.073251 NOTE acquisition cost (~$1.07), net `14.197634` NOTE (~$14.21) on the real one-pool acquisition route (dossier's 0.518 NOTE cost was linear and wrong).
- Optimized max across all verified WCANTO source pools + JIT is 18.34 NOTE (~$18.36) if live; see evidence/economics_calc.json.

## Private mempool / ordering
Canto is a Cosmos-SDK EVM chain with a CometBFT validator mempool; **no Flashbots/MEV Blocker/private builder relay exists**. Mitigation: keep deposit/redeem in single atomic calls, submit directly to your own/trusted Canto node, do not expose intermediate signed txs; front-running a copycat is possible because the bond is permissionless, but all paths are moot while block production is halted.

## Unsigned tx templates & rollback
- `unsigned_tx_deposit.json`, `unsigned_tx_redeem.json`: unsigned calldata templates (placeholder sender `0x...0001`; sign locally). Sequence: buy WCANTO -> approve -> deposit; then after 3 days redeem -> sell MNF.
- Rollback/exit: Stage 1 cannot be undone (WCANTO consumed, MNF vests 3 days). If Stage 2 fails/pool moves, MNF stays in your wallet and can be sold later; worst-case loss is the WCANTO acquisition (~$1.07 for 400 WCANTO) + gas (~$0.00003). Never approve more than needed if you do not trust the token.
- Cross-chain funding/repatriation: currently unavailable (Canto halted; LayerZero Canto support ended 2026-07-31). See `evidence/bridge_routes.md`.

## Files
`run.sh`, `submit.sh`, `foundry.toml`, `script/ManifestoBond.s.sol`, `test/ManifestoPreflight.t.sol`, `unsigned_tx_deposit.json`, `unsigned_tx_redeem.json`.
