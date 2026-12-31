# EX-79 — T2T2 soul-shares share-price/token-ignorant curve — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the bug is live and fork-proven at Ethereum block `26682616`, but the headline path nets only **≈$3.71** after gas (max aggregate with secondary 0x0aae path **≈$3.89**), below the $5 minimum-profit threshold. This complete guarded package is provided for reproducibility; see `../REPORT.md`.

## What the path does

Ethereum mainnet (chain id 1). `T2SoulSharesFinance` at `0x1250160faC87d0a238dcE5933Cde9543962c5a7b` prices room shares only from `basePrice` + quadratic curve and ignores room fund tokens. In room `7059689498325622784` (supply=2, roomEthBalance=15,639,901,398,018,006 wei, fund tokens PEPE/XEN/RLB/RNDR tracked in `T2SoulSharesSwapData` `0xB650D70EE0F45F77b78D2620D093bcD4Ef1A9A6F`):

1. EOA calls `buyShares{value: getBuyPriceAfterFee(room,1) = 10,455,000,000,000,000 wei}(room, 1)` (supply 2→3).
2. EOA calls `sellShares(room, 1, 3000)`: contract computes `sellRatio = price*1e18/getSharesTotalAmount(room)`, swaps that pro-rata slice of every room fund token to WETH via Uniswap V3 fee=3000 (`amountOutMin=0` hardcoded), unwraps WETH and pays ETH pro-rata room balance + token proceeds (supply 3→2).

`sharesCaller` requires `msg.sender == tx.origin` (or admin), so calls must come from an EOA (2 txs per cycle, 8 txs for 4 cycles). Optimal live size is **4 cycles × buy 1 / sell 1**: live fork profit `2,756,068,781,210,019 wei = 0.002756068781210019 ETH`. Cycle 5 loses `57,038,215,963,033 wei`; stop at 4.

Optional secondary stage (`EX79_STAGE=secondary`): legacy `0xaae21537320170A70833ad5863cDA7772e9FcCB` `bindRoomAddr` omits `verifySinger` when supply>0, so an empty signature hijacks rooms `7060906875327426560` / `7060916809100238848`; `sellToken(MIKE→WETH)` then `excuteBuySingle(WETH→attacker ATK)` and LP burn yields `455,288,480,069,933 wei` (gas-viable only as add-on, net ≈$0.18).

## Files

- `script/EX79T2T2.s.sol` — Foundry script (`EX79_STAGE=primary|secondary`, `EX79_PREFLIGHT_ONLY=1` read-only mode, `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))` only for real run).
- `src/AttackToken.sol` — minimal ERC20 used only by the optional secondary stage.
- `test/EX79Fork.t.sol` — local fork tests (primary cycles/grid, all 15 rooms, secondary 0x0aae, 0xa875 tokens, negative controls; uses test funds; no key).
- `run.sh` — guarded wrapper: chain-id/codehash/state/live-token/basefee preflight; dry-run default; confirmation env gate; sender balance check.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX79`.
- `unsigned_tx.json` — unsigned transaction/calldata template for one primary cycle.
- `foundry.toml` + vendored `lib/forge-std/` (not listed in verdict `files`).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| T2SoulSharesFinance v1 (primary target) | `0x1250160faC87d0a238dcE5933Cde9543962c5a7b` | https://etherscan.io/address/0x1250160faC87d0a238dcE5933Cde9543962c5a7b |
| T2SoulSharesFinance v2 early (secondary) | `0x0aae21537320170A70833ad5863cDA7772e9FcCB` | https://etherscan.io/address/0x0aae21537320170A70833ad5863cDA7772e9FcCB |
| T2SoulSharesFinance v2 | `0xA875755b23a38E06B669219AFf9bb79845F43EFd` | https://etherscan.io/address/0xA875755b23a38E06B669219AFf9bb79845F43EFd |
| SwapData used by 0x125016 | `0xB650D70EE0F45F77b78D2620D093bcD4Ef1A9A6F` | https://etherscan.io/address/0xB650D70EE0F45F77b78D2620D093bcD4Ef1A9A6F |
| SwapData used by 0xa875/0x0aae | `0x0bBE0b9781143aC6761B26d0dD899F44422F9602` | https://etherscan.io/address/0x0bBE0b9781143aC6761B26d0dD899F44422F9602 |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | https://etherscan.io/address/0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2 |
| PEPE | `0x6982508145454Ce325dDbE47a25d4ec3d2311933` | https://etherscan.io/address/0x6982508145454Ce325dDbE47a25d4ec3d2311933 |
| XEN | `0x06450dEe7FD2Fb8E39061434BAbCFC05599a6Fb8` | https://etherscan.io/address/0x06450dEe7FD2Fb8E39061434BAbCFC05599a6Fb8 |
| RLB | `0x046EeE2cc3188071C02BfC1745A6b17c656e3f3d` | https://etherscan.io/address/0x046EeE2cc3188071C02BfC1745A6b17c656e3f3d |
| RNDR | `0x6De037ef9aD2725EB40118Bb1702EBb27e4Aeb24` | https://etherscan.io/address/0x6De037ef9aD2725EB40118Bb1702EBb27e4Aeb24 |
| MIKE (secondary) | `0x516B0a03A01d32E4AEAC8d692Bc2BD254BF7360B` | https://etherscan.io/address/0x516B0a03A01d32E4AEAC8d692Bc2BD254BF7360B |
| Uniswap V2 factory / router | `0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f` / `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | https://etherscan.io/address/0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` | https://etherscan.io/address/0xE592427A0AEce92De3Edee1F18E0157C05861564 |

## Environment variables (names only)

`RPC_URL` (required; chain id 1), `PRIVATE_KEY` (required for broadcast; optional for dry-run simulation), `CONFIRM_BROADCAST` (`YES_BROADCAST_EX79` for broadcast), `EX79_STAGE` (`primary` default or `secondary`), `EX79_CYCLES` (`1..4`, default `4`), `EX79_MAX_BASEFEE_WEI` (default `500000000` = 0.5 gwei), `EX79_SWAP_FEE` (guarded `3000`), `EX79_SECONDARY_TOKEN_SEED` (default `1e24`), `EX79_SECONDARY_WETH_SEED` (default `0.01 ETH`, max `0.05 ETH`), `EX79_PREFLIGHT_ONLY` (set internally). Never put a real key or key-bearing RPC URL in a file. Use `export PRIVATE_KEY=...` locally only.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed)
export RPC_URL="https://ethereum-rpc.publicnode.com"   # any chain-1 RPC; private endpoint optional
./run.sh --dry-run
./run.sh --dry-run --stage secondary

# 2) LOCAL FORK PROOF (no signing/broadcast; test funds only)
./run.sh --fork-sim
# focused: forge test --fork-url "$RPC_URL" --fork-block-number 26682616 --match-test test_live_target_cycles_1to7 -vv

# 3) DRY-RUN forge-script simulation from sender (no tx sent; sender needs >=0.011 ETH)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run --cycles 1

# 4) PRIVATE-MEMPOOL BROADCAST — primary (after exporting real key locally)
export RPC_URL="REDACTED"            # Flashbots Protect; alt https://rpc.mevblocker.io
export PRIVATE_KEY="0x..."
export CONFIRM_BROADCAST="YES_BROADCAST_EX79"
./run.sh --broadcast --stage primary --cycles 4
# equivalent direct:
# forge script script/EX79T2T2.s.sol:EX79T2T2 --rpc-url "$RPC_URL" --broadcast --slow -vvvv

# 5) OPTIONAL secondary 0x0aae add-on (needs >=0.025 ETH for 0.01 ETH LP seed + gas)
export CONFIRM_BROADCAST="YES_BROADCAST_EX79"
./run.sh --broadcast --stage secondary
```

### Private mempool / MEV route (mandatory on Ethereum)

- **Preferred: Flashbots Protect RPC `REDACTED`** (set `RPC_URL` for `--broadcast`; no API key); alternative **MEV Blocker `https://rpc.mevblocker.io`**; or submit a signed bundle via `eth_sendBundle` to `https://relay.flashbots.net` / bloXroute protected RPC. The script uses `vm.startBroadcast(pk)` with the RPC you provide; no public-mempool command is supplied.
- Ordering requirement: primary is 8 sequential EOA txs across 4 cycles (state must restore supply 2→3→2 each cycle; cannot batch in a contract because `sharesCaller` requires `msg.sender == tx.origin`). Submit promptly and re-run preflight if pending >1 block. Secondary is EOA-only too (same `sharesCaller` check); bundle/batch not possible via contract.
- Copycat/front-run analysis: target room has been dormant since 2024 and is not a public orderflow race. A searcher who sees a public buyShares can buy first and sell into the same token pool/room, or sandwich the V3 token→WETH swaps (hardcoded `amountOutMinimum=0`). Profit is small ($3.71) so one sandwich/copycat erases edge. Use private RPC; do not submit to public mempool.

## Expected output

- `./run.sh --dry-run` (no key) prints `Preflight: room token pair balances intact ...`, `Preflight: baseFee=... gwei ...; supply=2; room tokens intact`, then `EX79 preflight-only OK`; at pinned block 26682616 reads `supply OLD_ROOM 2`, `buyPriceAfterFee(1) 10455000000000000`, `roomEthBalance 15639901398018006`, PEPE `3504965973046459603404999`, XEN `217695795094862184752123`, RLB `9353320562740132189`, RNDR `413217291724307670`, `0x0aae room1 sharesPool 796902861505489`.
- Fork proof at block 26682616 (chain id 1, basefee 66,429,061 wei = 0.066429 gwei): 4-cycle profit `2,756,068,781,210,019 wei = 0.002756068781210019 ETH`; gas est 3,930,353 (measured 3,746,353 + 8×21k intrinsic + calldata) × 66,429,061 wei = `0.000261089659 ETH`; gross **$4.0937** at ETH $1485.34; **net now ≈$3.71**. Secondary test: profit `455,288,480,069,933 wei`; conservative 5.0M gas → net ≈$0.18; combined max ≈$3.89. Both below $5 → NO-GO.
- A successful primary broadcast logs 4 cycles, each `supply restored 2`, and final `attacker balance wei` increasing by ~0.002756 ETH net before gas. Exact tx hashes/receipts are chain evidence.

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` ≠ `1`; either codehash changes (`0x125016` expected `c57b8180...bccaa`, `0x0aae` expected `f01cb200...f2d02e`).
- `0x125016.paused()` true; `sharesSupply(OLD_ROOM) != 2`; `roomEthBalance(OLD_ROOM) < 15,000,000,000,000,000`; `getBuyPriceAfterFee(OLD_ROOM,1) != 10,455,000,000,000,000`.
- Room pair balances below guards: PEPE `<3,400,000e18`, XEN `<200,000e18`, RLB `<8e18`, RNDR `<0.3e18`.
- Basefee above `EX79_MAX_BASEFEE_WEI` (default 0.5 gwei; break-even ≈0.70 gwei; script also checks maxBaseFee). At >0.5 gwei expected net shrinks; if >0.70 gwei gas exceeds gross.
- `EX79_CYCLES` outside `1..4`; `EX79_SWAP_FEE != 3000`; sender ETH balance `<0.012 ETH` primary or `<0.025 ETH` secondary; `EX79_SECONDARY_WETH_SEED` outside `(0, 0.05 ETH]`; secondary room sharesPool/mike balances changed.
- No confirmation env / no key → abort before `--broadcast`.

## Cross-chain funding / repatriation

Treasury chain is Ethereum mainnet = target chain (chain id 1). **ETH → chain: none** (native ETH; 0 bridge fee, instant, no minimum). **Chain → ETH: none** (profit is native ETH); WETH swaps inside the exploit unwrap automatically. Gas token is native ETH, already treasury asset. Fallback if capital starts elsewhere: bridge to Ethereum via canonical rollup bridge / Across / Stargate (not needed and not priced into net). Min all-in capital ≈ **$15.92** (0.010455 ETH buy + gas) for primary; combined with secondary seed ≈ $31.26 — both below $500.

## Rollback / exit if a tx lands but the next fails

1. **Buy lands, sell fails** (V3 pool/rounding/gas): you hold 1 share in `sharesBalance[room][you]`; call `sellShares(room,1,3000)` later or retry with fee 10000 if 3000 fails (room has V3 10000 pools for PEPE etc; test 3000 preferred). If sell permanently reverts, share is stuck; maximum loss is 0.010455 ETH (~$15.53) plus gas.
2. **Sell lands, later cycle fails**: stop; supply is restored to 2 and profit booked. Do not run cycle 5 (net-negative). No contract admin/upgrade needed.
3. **Secondary partial** (AttackToken/pair deployed, bind or sellToken fails): no room ETH leaves unless `sellToken` succeeds; if `sellToken` succeeds but `excuteBuySingle` fails, room owner (your EOA) can call `excuteBuySingle(room,WETH,atk,roomEth,3000,2,0)` later or hold roomEth claim; LP seed 0.01 ETH recoverable via pair burn only if pair exists. Worst case seed 0.01 ETH + gas.
4. **Basefee spike / RPC failure**: preflight aborts; a reverted tx costs only gas. Worst-case loss for primary is principal 0.010455 ETH plus gas; combined worst case ≈0.021 ETH (~$31) plus gas.
