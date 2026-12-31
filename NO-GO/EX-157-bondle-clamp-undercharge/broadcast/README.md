# EX-157 Bondle (Shibarium, chain id 109) — guarded broadcast package

**Verdict: NO-GO** — the bug is live, deterministic and reproduced on a fresh fork at block
**20462624**, but all-in expected net is only **~$2.03** (< $5 threshold; max ~$2.03). See
`../evidence/economics.json` and `REPORT.md`. This package is complete and guarded so the path is
auditable/reproducible and can be reused if BONE/SHIB prices or exit backing changes.

**Default mode is DRY-RUN: nothing is signed or sent unless you pass `--broadcast` AND set BOTH
`CONFIRM_BROADCAST=YES` AND `CONFIRM_NO_GO_OVERRIDE=YES` (and provide `PRIVATE_KEY`/`RPC_URL` in env).**
Never put keys or key-bearing URLs in files; this package contains none.

## What this script does (per token, 11 active profitable tokens)
1. Reads live manager/formula code hashes and storage slots (slot2 formula, slot4 tokenList length 26).
2. For each token: reads `tokens(token)`, clamps `maxV=(2500-b)/(0.99)`, confirms formula returns
   `clamp k > tokenbalance`, reads undercharged `P=computePriceForMinting(b,supply,tb)`, computes
   `actual=P+1%`, calls `buy{value:maxV}(token)` (manager refunds unused ETH in same tx and migrates
   all remaining tokens + liquidity into a new Bondle-router pair), approves the Bondle router for
   all received tokens, swaps them to native BONE via `swapExactTokensForETH` (router's WETH is
   `WBONE` 0xC76F...), and requires each token trade to be profitable live.
3. Aborts if code hashes/storage/token states changed; sends no tx in default dry-run mode.

Target addresses (verified at pinned block 20462624, hash `0xc159366c…b7cc429`, gas price 1.5 gwei):
| Role | Address |
|---|---|
| BondingCurveManager v2b | `0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e` (code hash `0xa0a75779…181ab2ca`, 16,804 bytes) |
| BancorBondingCurve formula (slot 2, slope 23,226,700,000, reserveRatio 800,000) | `0xEE30D66Bd10C4a7077baACeb18A4CFD552B282e0` (code hash `0xfd60bd67…eb106d`) |
| Bondle router | `0x2875F2D86d83635A859029872e745581530cEec7` |
| Router WETH (canonical wrapped BONE) | `0xC76F4c819D820369Fb2d7C1531aB3Bb18e6fE8d8` (symbol WBONE) |
| Shibaswap V1 factory (flash-swap pair WBONE/USDC) | `0xc2b4218F137e3A5A9B98ab3AE804108F0D312CBC`; pair `0x856e62a7551390c9F6a0C805d0c9bd46F98aa776` (reserves 4,978.219 WBONE / 1,140.562 USDC) |
| WBONE/SHIB exit pair (realizable exit) | `0xe1812d1484fC58E7C0d8380D1cC4EeB336670B66` (343,923,675 SHIB / 32,286.327 WBONE) |
| PoS bridge root manager / child predicate | Ethereum `RootChainManagerProxy 0x08C4b60fda8aA6239b7de7d165BCF6F1686Cad82`, `ERC20PredicateProxy 0x6Aca26bFCE7675FF71C734BF26C8c0aC4039A4Fa`; Shibarium `ChildChainManagerProxy 0xc107664eeEEA2c84e51D56F1B7a479EbCf9541c4` |
| Child SHIB (burn/withdraw source) | `0x495eea66B0f8b636D441dC6a98d8F5C3D455C4c0`; root SHIB `0x95aD61b0a150d79219dCF64E1E6Cc01f0B64C4cE` |
| Official Shibarium BONE bridge (non-POS/Plasma) | Ethereum `DepositManagerProxy 0x885fcE983b6a01633f764325B8c3c5D31032C995` / `WithdrawManagerProxy 0x5F683665ca87dbC3D1358913da80e3C71c328Fb0`; root BONE `0x9813037ee2218799597d83D4a5B6F3b6778218d9` |

The 11 profitable active tokens are hardcoded in `BroadcastBondle.s.sol` (`DUDS, FLXI, Gu, DRONE,
DOER, WOOF, PePe, Krypto, $LTT, BMFv2, DEN`); the 2 dust tokens (`Shipup`, `X-π`) and 9 fresh
zero-balance tokens are excluded. The dossier's **v2b formula slope claim (23,219,818,720) is wrong**:
live/pinned slope is **23,226,700,000**; it does not affect the clamp price because
`computePriceForMinting` uses only reserve `b`, supply and reserveRatio for nonzero supply.

## Commands (from repo root)
```bash
export RPC_URL="<Shibarium chain 109 JSON-RPC endpoint>"
export PRIVATE_KEY="<your key from env; disposable/funded only for broadcast>"   # env only, never commit
# Default DRY-RUN (forge simulates; no --broadcast):
bash execution-campaign/reports/EX-157-bondle-clamp-undercharge/broadcast/run.sh
# Or explicitly:
bash execution-campaign/reports/EX-157-bondle-clamp-undercharge/broadcast/run.sh --dry-run
```
Expected dry-run output: chain 109, manager/formula hashes check, `manager_balance_wei` ~124.757e18,
per-token logs `token`, `tokenbalance`, `ethBalance`, `actual_cost_wei`, `profit_wei`, then
`TOTAL_PROFIT_WEI` ≈ 62.08e18 and `TOTAL_PROFIT_BONE` ≈ 62.08 (at live 1.5 gwei gas).
For a read-only fork proof without mainnet broadcast use the recorded pin: run anvil with
`--fork-url "$RPC_URL" --fork-block-number 20462624 --chain-id 109 --hardfork shanghai --accounts 0`
and run `forge script ... --fork-url http://127.0.0.1:8545 -vvvv`.

Broadcast (NOT RECOMMENDED — verdict NO-GO; expected net $2.03):
```bash
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES bash execution-campaign/reports/EX-157-bondle-clamp-undercharge/broadcast/run.sh --broadcast
```
Explorer links:
- Manager: https://shibariumscan.io/address/0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e
- Formula: https://shibariumscan.io/address/0xEE30D66Bd10C4a7077baACeb18A4CFD552B282e0
- WBONE/USDC flash pair: https://shibariumscan.io/address/0x856e62a7551390c9F6a0C805d0c9bd46F98aa776
- WBONE/SHIB exit pair: https://shibariumscan.io/address/0xe1812d1484fC58E7C0d8380D1cC4EeB336670B66
- RootChainManager: https://etherscan.io/address/0x08C4b60fda8aA6239b7de7d165BCF6F1686Cad82
- Shibarium explorer was intermittently Cloudflare 1033 during packaging; verify tx hashes on any indexer.

## Abort conditions (script/submit.sh enforce; do not bypass)
- `RPC_URL` missing or chain id != 109; `PRIVATE_KEY` missing.
- `--broadcast` without `CONFIRM_BROADCAST=YES` OR without `CONFIRM_NO_GO_OVERRIDE=YES`.
- Manager/formula code hash mismatch, slot2 != formula, slot4 tokenList length != 26.
- Any of the 11 tokens already listed, zero tokenbalance, clamp branch not triggered, `actual > maxV`,
  received tokens != `tokenbalance`, or token trade not profitable live. Stop; do not force.

## Private mempool / ordering
Shibarium is an EVM-compatible L2 (chain 109) with a validator/sequencer set; **no verified public
Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan relay exists for chain 109** (those
relays target Ethereum mainnet; do not assume an Ethereum endpoint works). No private endpoint is
confirmed by this package (`UNVERIFIED`; RPC was public `rpc.shibarium.shib.io` at pin). Mitigation:
each `buy`+`approve`+`swap` triple is atomic within one attacker-controlled sequence; if broadcasting
a subset, send buy/approve/swap back-to-back; front-running risk is limited because the exploit's
clamp profit is only ~$2 and the first successful tx migrates the token; worst-case loss is gas
(~$0.01 at 1.5 gwei) plus small slippage. A searcher seeing `buy(token)` can copy the next token
before you; with $2 total value and 1.5 gwei gas, copycat economics are marginal. Use a direct RPC
and do not submit to a public mempool if a private RPC becomes available later.

## Rollback / exit plan
- If a `buy` tx lands but approve/swap fails: you hold that token balance; approve+swap immediately
  (new nonce/gas) using `unsigned_txs.json` templates; if a token is already migrated by a copycat,
  skip it. If a buy reverts, no state change (gas only).
- **Exit economics (the NO-GO blocker):** 62.079889 BONE net after gas at live 1.5 gwei. The apparent
  Shibarium WBONE/USDC and WBONE/USDT pools quote ~$0.20–0.23/BONE, but the PoS predicate holds only
  **0.190070 USDC** (vs child USDC supply 19,793.72) and **0.904373 USDT** (vs child USDT supply
  12,779.52), so those pools are not redeemable at $1. The realizable exit is WBONE/SHIB pair: 62.0799
  BONE → 658,048 SHIB = **$2.100** at $0.00000319178; then withdraw SHIB via PoS bridge (child SHIB
  `withdraw(uint256)`, root predicate holds 90,946,554.6 SHIB ≥ needed 658,048; RootChain last child
  block 20,463,132 current; ~30 min checkpoint) and sell SHIB on Ethereum (~$0.071 gas) → **~$2.03 net**.
- Cross-chain funding: ETH → buy BONE on Ethereum (ShibaSwap/Uniswap, ~$85.63 for 2525 BONE) → approve
  BONE (`0x9813…`) → `DepositManagerProxy.depositERC20ForUser(BONE, recipient, amount)` (non-POS
  Shibarium bridge; root DepositManager holds 12.413M BONE; time/checkpoint `UNVERIFIED`; fallback:
  flash swap on Shibarium or buy WBONE with USDC at premium ~$578 > $500 budget). Exit back to ETH as
  above via SHIB PoS bridge; BONE Plasma withdrawal UI warns up to 7 days.
- Flash swap variant (no $86 capital): borrow WBONE from Shibaswap V1 pair 0x856e…
  `swap(uint256 amount0Out, uint256 amount1Out, address to, bytes data)`; reserve 4,978.219 WBONE,
  fee 0.3%. Borrow 2,525 WBONE → repay ceil(2525×1000/997) ≈ **2,532.598 WBONE** (fee ≈7.575 WBONE
  = $0.255). All 11 buys need ~43.16M gas > Shibarium block gas limit 20,000,000, so one atomic flash
  tx can run only a subset (~5 tokens); top-5 profit after fee ≈45.3 BONE ≈ $1.52 gross (still < $5,
  lower than the capital-based $2.03). Single-token BMFv2 flash slice nets ~21.78 BONE ≈ $0.67.
