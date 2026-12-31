# EX-169 Factor V1 VaultGenesis — guarded broadcast package (Arbitrum One, chain id 42161)

**Verdict: GO (`executable_within_budget`).** The live VaultGenesis `deposit()`/`withdraw()`
trusts user-supplied OpenOcean execution output to value the vault's pre-existing assets.
Repeating the inflated-share deposit/withdraw **3 times atomically** (one flashloan, D = 10,000
USDC.e, caps below) extracts **0.003746724329053629 ETH = $5.7526 gross** on Arbitrum at pinned
block **536398887**. After Arbitrum gas (~$0.166), Across funding/repatriation fees
and Ethereum L1 deposit gas (~$0.050), **expected net now = $5.5282** (see `evidence/calculations.json`).
Minimum starting capital from the Ethereum treasury is **0.0005 ETH + ~$0.020 L1 gas = $0.79**
(well inside the $500 budget). No role, victim action, lock, or maturity gate is required.

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.**
Dry-run is the default; live broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`
from env, plus `--broadcast`.

## Addresses (Arbitrum One, chain id 42161; verified at block 536398887)

| Role | Address / value |
|---|---|
| Target VaultGenesis proxy (ARDI, symbol ARDI, totalSupply 2184.905050771079651372) | `0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4` |
| VaultGenesis implementation (16316 B, codehash `0x4939bc…1a685`) | `0x707457F90a8582E0A9C15C4557cBB399aD3A993B` |
| Proxy runtime codehash (2112 B) | `0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5` |
| OpenOcean aggregation proxy / implementation | `0x6352a56caadC4F1E25CD6c75970Fa768A3304e64` / `0x94E8da4a7707b2eDD1688C1ab3B09fD0fB8267Eb` |
| Vault assets in order (ratios 2500 bps each) | GMX `0xfc5A…ad0a`, DPX `0x6C2C…EE55`, VELA `0x088c…d704`, GNS `0x18c1…A122` |
| Vault pre-existing balances (raw) | GMX `1036699294848924444`, DPX `41947753274872697043`, VELA `37336525957532661520`, GNS `1107837571750582263` |
| Denominator (USDC.e, 6 dp), depositFee 0, withdrawFee 30 bps | `0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8` |
| State flags | `vaultStarted=true`, `paused=false`, `whitelistEnabled=false` |
| Balancer V2 Vault (flashloan fee 0) | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` |
| Uniswap V3 GNS/WETH 0.3% pool (flashloan GNS) | `0xc91b7b39bbb2c733f0e7459348fd0c80259c8471` |
| Uniswap V3 VELA/WETH 0.3% pool (flashloan VELA) | `0x0ce541eac2adf14c8eeeb36d588a5db21df9e6c6` |
| Camelot V2 VELA/WETH pair (token0=VELA fee 0.5%, token1=WETH fee 0.3%) | `0x4c0a68dd92449fc06c1a651e9eb1dffb61d64e18` |
| Sushi V2 DPX/WETH pair (0.3%) | `0x0c1cf6883efa1b496b01f654e247b9b419873054` |
| Uniswap V3 SwapRouter (GMX→WETH, WETH→GNS, GNS→WETH) | `0xE592427A0AEce92De3Edee1F18E0157C05861564` |

Explorer links:
- Vault: https://arbiscan.io/address/0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4
- Implementation: https://arbiscan.io/address/0x707457F90a8582E0A9C15C4557cBB399aD3A993B
- OpenOcean: https://arbiscan.io/address/0x6352a56caadC4F1E25CD6c75970Fa768A3304e64
- Balancer Vault: https://arbiscan.io/address/0xBA12222222228d8Ba445958a75a0704d566BF2C8
- Tx template: `https://arbiscan.io/tx/<txhash>`

## Files

| File | Purpose |
|---|---|
| `src/FactorLoop.sol` | Exploit contract: nested UniV3 GNS/VELA + Balancer flashloans; 3 atomic deposit/withdraw rounds; owner-only `attack()`; unwraps WETH profit to ETH and sends to caller. |
| `script/Execute.s.sol` | Guarded Foundry script with full preflight; dry-run deploys+attacks in simulation; broadcast reads `PRIVATE_KEY` from env and uses `vm.startBroadcast(pk)`. |
| `run.sh` | Guarded launcher: default dry-run; live requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`; does state/lender preflight via `cast`. |
| `submit.sh` | Alias wrapper for `run.sh`. |
| `unsigned_txs.json` | Unsigned deploy bytecode + attack calldata template and exact cross-chain route facts. |
| `foundry.toml` | Foundry config (solc 0.8.20, via_ir, optimizer 200). |
| `lib/forge-std/` | Vendored test/script library (not listed in `verdict.json.files`). |

## Exact commands

```bash
# Env var names only (never paste key values into files/logs)
export RPC_URL=https://arb1.arbitrum.io/rpc   # or your own Arbitrum full/archive RPC
# Dry-run (no key needed; simulates at exact pin block 536398887):
./run.sh --dry-run 536398887
# Expected output:
#   Preflight OK: chain=42161 ...
#   DRYRUN_FACTORLOOP <address>
#   DRYRUN_ETH_PROFIT_WEI 3746724329053629

# Optional broadcast RPC (full RPC or private/sequencer relay):
export PRIVATE_RPC_URL=https://arb1.arbitrum.io/rpc
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=...   # read only from env; must hold ~0.0002 ETH on Arbitrum for gas
./run.sh --broadcast
```

The script deploys `FactorLoop` (tx 1) and calls `attack()` (tx 2) from the same key; the
contract records `owner = msg.sender` and `attack()` is owner-only. Anyone calling `attack()`
other than the deployer reverts `owner`.

## Preflight checks and abort conditions

`run.sh` and `Execute.s.sol` abort before signing/broadcasting unless all hold:
- RPC chain id == 42161.
- Vault proxy codehash == `0x6bec…af5`; EIP-1967 impl slot == `0x707457…993B`.
- OpenOcean proxy codehash == `0xa297…fb05`.
- `vaultStarted == true`, `paused == false`, `whitelistEnabled == false`.
- `totalSupply == 2184905050771079651372`.
- `underlyingAssetsBalance()` exactly equals `[1036699294848924444, 41947753274872697043, 37336525957532661520, 1107837571750582263]` (asset order GMX, DPX, VELA, GNS).
- Balancer Vault balances: GMX >= 36.0876, DPX >= 260,000, USDC.e >= 10,001, WETH >= 0.005.
- Uniswap V3 GNS pool GNS >= 240.928; VELA pool VELA >= 20,704.
If any check fails (vault drained/changed, paused, upgraded, lender liquidity lower, wrong chain),
the script exits non-zero and does not broadcast. If live vault state legitimately changes, re-derive
caps/rounds before using this package.

## What the attack does (one atomic transaction)

1. Balancer V2 `flashLoan` (fee 0 at pin): 260,000 DPX, 0.005 WETH, 36.0876 GMX, 10,001 USDC.e.
2. Before their pools lock, buy small buffers with 0.0003 WETH → GNS via UniV3 GNS/WETH (0.3%),
   500 VELA via Camelot V2 pair, 28,000 DPX via Sushi pair.
3. Call UniV3 GNS/WETH pool `flash` for 240.928 GNS (fee 0.722784 GNS); its callback calls UniV3
   VELA/WETH pool `flash` for 20,704 VELA (fee 62.112 VELA).
4. Inside the VELA callback, execute three rounds on the vault. Each round:
   - `deposit(D=10,000 USDC.e, receiver=this, 0, data[4])` with OpenOcean `flags=2` and
     `srcReceiver=this`; the router returns the 10,000 USDC.e deposit to the contract via `_claim`,
     while the attacker contract transfers cap tokens into the vault via `makeCalls`. The vault
     values its four pre-existing assets at `swapAmount_i / cap_i` (artificially low denominator),
     minting ≥97% of post-deposit shares.
   - `withdraw(allShares, receiver=this, owner=this, 0, data[4])` with `flags=2`, `srcReceiver=this`,
     `dstReceiver=vault`; OpenOcean `_claim` pulls the proportional underlying assets straight from
     the vault to the attacker; the contract sends 1 wei USDC.e per leg into the vault (netAmount 4 wei,
     fee rounds to 0), and the vault burns the attacker's shares.
   - Caps per round (GMX, DPX, VELA, GNS in raw wei):
     - round 0: 36.0876e18, 260000e18, 20704e18, 240.928e18
     - round 1: 3.526e18, 240000e18, 7968e18, 58.15e18
     - round 2: 0.654e18, 220000e18, 2875e18, 16.703e18
5. After three rounds, buy back GNS/VELA/DPX shortfalls from the pre-funded buffers, repay
   Balancer/UniV3 flashloans, sell leftover GNS/VELA/DPX/GMX to WETH, repay WETH principal, unwrap
   remaining WETH profit to ETH, and send ETH to the deployer/caller.

## Cross-chain funding and repatriation (ETH treasury primary)

- **ETH → Arbitrum gas funding:** Across V3 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`
  on Ethereum → destination spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` on Arbitrum, native ETH.
  Live quote: send **0.0005 ETH** → **0.000495505526715790 ETH** on Arbitrum; total relay fee
  `4,494,473,284,210 wei` (~$0.00690), estimated fill ~2 s, `minDeposit 0.000323859367308340 ETH`.
  Fallback: Relay quote (0.005 ETH → 0.004983997 ETH; fee $0.0247, ~2 s; 0.002 ETH min route tested),
  canonical Arbitrum Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAb3f` (~10 min), or CEX.
- **Arbitrum → ETH repatriation:** `FactorLoop` unwraps WETH profit to native ETH. Bridge from
  Across spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` → Ethereum spoke
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` via `depositV3`. Live quote for ~0.00413 ETH:
  output **0.004113849192247759 ETH**; total relay fee `20,010,621,741,660 wei` (~$0.0307), fill ~6 s,
  `minDeposit 0.000323859367308340 ETH`. Fallback: Relay quote (fee ~$0.0296, ~4 s), keep ETH/WETH
  on Arbitrum, CEX withdrawal, or canonical 7-day Outbox exit.
- **Net after all costs:** gross fork profit $5.7526 − Arbitrum gas $0.1663 − Across forward fee
  $0.0069 − Ethereum L1 deposit gas ~$0.0204 − Across return fee $0.0307 = **$5.5282 net now**
  (Ethereum L1 gas priced at 73,708,539 wei, 180k gas estimate; see `evidence/calculations.json`).
- **Minimum capital:** 0.0005 ETH funding ($0.7677) + Ethereum L1 deposit gas (~$0.0204) =
  **$0.788**. Fits the $500 budget.

## Private mempool / ordering

Arbitrum One has **no public mempool**: transactions are ordered FIFO by the centralized Arbitrum
sequencer and are not gossip-broadcast before inclusion. Flashbots Protect/MEV Blocker do not serve
Arbitrum One; bloXroute Protect or your own/private Arbitrum RPC can be used. Recommended:
`PRIVATE_RPC_URL` = your private Arbitrum RPC or bloXroute Protect endpoint; send deployment and
`attack()` back-to-back (owner-only attack prevents third parties calling your deployed contract).
For raw submission directly to the sequencer endpoint (write-only endpoint, does not serve
`eth_chainId`), sign locally and use:
`cast publish --rpc-url https://arb1-sequencer.arbitrum.io/rpc <signed_raw_tx>`.
A copycat who copies the deployed bytecode could deploy its own contract, but with no public mempool
it must observe the chain after deployment; owner-only + rapid deployment/attack + low absolute
value (~$5.5) limits this. Residual risk: if deployment is observed before attack, a copycat can
replicate the hardcoded caps; worst-case loss is gas + funded ETH (~$0.20 if attack not sent), not
principal.

## Rollback / exit plan

- If deploy tx succeeds but attack tx reverts: the vault and all loans are atomic and revert only
  the attack tx; the deployed contract holds no funds and is owner-only. No funds are locked. Re-run
  `attack()` only after re-validating preflight state or abandon; cost is gas only.
- If deploy tx fails/aborts: no state change; only Arbitrum gas (or only L1 bridge fee if funding tx
  failed).
- If the bridge back fails after profit is received as ETH on Arbitrum: funds remain in your
  Arbitrum wallet; retry Across/Relay or keep ETH on Arbitrum.
- Do not run `--broadcast` unless you control `PRIVATE_KEY`, have funded Arbitrum gas, and the
  preflight passes all checks at the current state.

## Expected dry-run output (reproduced in `evidence/broadcast_dryrun.log`)

```
Preflight OK: chain=42161 state matches EX-169 pin (supply/balances/impl/codehash/lenders).
DRYRUN_FACTORLOOP 0x5aAdFB43eF8dAF45DD80F4676345b7676f1D70e3
DRYRUN_ETH_PROFIT_WEI 3746724329053629
```
