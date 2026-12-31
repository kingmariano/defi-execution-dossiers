# EX-60 broadcast package — GlazeCorp Launchpad zero-price Dutch auction buy (Robinhood Chain 4663)

> **Verdict: GO · Category `maturity_gated` (confidence MEDIUM).**
> `Auction.currentPrice()` decays linearly to 0 at `epochStartedAt + epochDuration`;
> `Auction.buy(receiver, epochId, deadline, maximumPayment=0)` then skips payment and
> transfers the auction's entire USDG balance (including `resonance.distributeRevenue`
> accrued stream) to `receiver`. At pinned block **143745762** (2026-12-22T01:16:49Z):
> 146 current auctions; 18 value-bearing; 128 zero-price auctions hold 0 USDG.
> Next zero-price windows run **6.1h..36.34h** from pin; unopposed fork next-zero sweep
> gross **653.787032 USDG → $652.17 net** after Across/exit/gas; full-vest sweep gross
> **3,552.376611 USDG → $3,547.28 net** after streams exhaust (≤7 days). Minimum
> capital **$1.49** (0.001 ETH bridged; no payment token at zero price); no flashloan.
> **High competition observed:** the dossier's top-12 auctions were all reset/bought
> between dossier pin and live pin by 6 senders; use PGA priority tip and re-check
> epoch/price immediately before broadcast. A preempted buy reverts safely
> (`maximumPayment=0`/epoch mismatch), losing only gas+tip.

## Addresses (Robinhood Chain, chain id 4663)

| Role | Address |
|---|---|
| Default highest-value target Auction | `0x07ce0B01318135464CFcAeb109770eBC056098Ff` (launch 3, epoch 249) |
| USDG token (6 dec, Global Dollar) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| WETH (native gas unwrap) | `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` |
| Current Launchpad | `0x6ff3828435e96E343678E58F4677Da1DCEEE0C17` |
| FullRange (pool wrapper) | `0x07B80789253aE7a4c5BC3d56B84Ac9e639F92800` |
| Periphery | `0xFc3268a6723C00F016C25648e1b57db7F993f11` |
| OperationsPeriphery | `0x14A22eEFD1C342A27dA6a9104a4B90701DE3e032` |
| Launchpad owner Safe (2/3) | `0x19d73c1b60519c300bb609bb3fd1d30510f3b7da` |
| L1 Delayed Inbox (ETH→L2 canonical) | `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` (Ethereum) |
| Across Robinhood SpokePool | `0xD29C85F15DF544bA632C9E25829fd29d767d7978` |
| Across Ethereum SpokePool | `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` |
| Uniswap V3 USDC/WETH 0.05% (exit) | `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (Ethereum) |

Explorer links:
- Target auction: https://robinhoodchain.blockscout.com/address/0x07ce0B01318135464CFcAeb109770eBC056098Ff
- USDG: https://robinhoodchain.blockscout.com/address/0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168
- Launchpad: https://robinhoodchain.blockscout.com/address/0x6ff3828435e96E343678E58F4677Da1DCEEE0C17

## Files
- `script/EX60Buy.s.sol` — no-dependency Foundry script; `DRY_RUN=1` warps local fork to `zeroAt` and simulates `buy(receiver, epochId, block.timestamp+600, 0)`; `DRY_RUN=0` refuses before zero and broadcasts via `vm.startBroadcast(pk)`.
- `run.sh` — preflight + chain-id 4663 + Auction code-size 3095 + USDG codehash + timing/currentPrice/value checks + dry-run default + confirmation gate + `--priority-gas-price` (PGA tip).
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `targets.json` — all 18 value-bearing auctions at pinned block with `zeroAt`, `epochId`, expected USDG at zero, and summary.
- `tx.json` / `calldata.txt` — unsigned example zero-price `buy(0x...bEEF, 249, 1797985051, 0)` for default target 0x07ce (must regenerate after re-reading epoch/zeroAt).
- `foundry.toml` — solc 0.8.24, cancun, via_ir.

## Environment variables (names only)
```
RPC_URL                  # required Robinhood Chain read RPC (chain id 4663); default public sequencer https://rpc.mainnet.chain.robinhood.com
BROADCAST_RPC_URL        # optional broadcast RPC; defaults to RPC_URL (direct sequencer or trusted/own node)
AUCTION                  # target Auction address; default 0x07ce0B01318135464CFcAeb109770eBC056098Ff; override with --auction
RECEIVER                 # USDG recipient; optional in dry-run (default 0x...bEEF); derived from PRIVATE_KEY in broadcast if omitted
PRIVATE_KEY              # broadcast only; never supply for DRY_RUN=1; never paste/commit
CONFIRM_BROADCAST        # must equal YES_I_UNDERSTAND for --broadcast
PRIORITY_FEE_WEI         # optional PGA tip per gas; default 100000000 (0.1 gwei); higher bids earlier in PGA round
```
No secret/key/RPC-key-bearing URL is stored in this package. Load keys from local env only.

## Exact commands (from this `broadcast/` directory)
```bash
# 1. Dry-run (default; no broadcast, no PRIVATE_KEY; warps local fork to zeroAt)
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
export RECEIVER="<your-receiver-address>"
./run.sh --dry-run --auction 0x07ce0B01318135464CFcAeb109770eBC056098Ff

# 2. Broadcast (only when live timestamp >= zeroAt and currentPrice()==0; preflight enforces)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export PRIORITY_FEE_WEI=100000000   # 0.1 gwei tip; raise to win contested PGA round
./run.sh --broadcast --auction 0x07ce0B01318135464CFcAeb109770eBC056098Ff
# Repeat for other targets in targets.json at/after their zeroAt while epochId unchanged.
```
Tested dry-run output at head 143757376 (2026-12-22 ~01:38Z):
```
EX-60 preflight mode=--dry-run
  chain_id=4663 block=143757376 timestamp=1797903531
  auction=0x07ce0B01318135464CFcAeb109770eBC056098Ff code_bytes=3095 epochId=249 currentPrice=3188486879818907
  epochStartedAt=1797895051 epochDuration=86400 zeroAt=1797981451 time_left_sec=...
  resonance=0xd6e793D8370e578253ad6107FB9AE5B0593d3F24 usdg_auction_balance=0 earnedRevenue=29000994 current_total_usdg=29000994 resonance_remaining=3733488864
  receiver=0x...bEEF
  mode=DRY_RUN (no broadcast). Simulating zero-price buy on a local fork (warps to zeroAt)...
Script ran successfully.
DRY-RUN complete. No transaction broadcast.
```
Expected broadcast result: `buy(receiver, epochId, deadline, 0)` succeeds only if timestamp ≥ zeroAt, currentPrice==0, and epochId unchanged; emits USDG `Transfer(auction→receiver, balance+earned)` and resets next epoch at minimumPrice. If preempted, tx reverts (epochId mismatch/nonzero price) with no payment token transfer; only gas+tip spent.

## Target schedule at pinned block 143745762 (2026-12-22T01:16:49Z; full list in `targets.json`)
| zeroAt UTC | Auction | Epoch | Expected USDG at zero | Hours from pin |
|---|---|---:|---:|---:|
| 2026-12-22T07:22:49Z | `0xFc9C682B41dFFD96533a9e93aa1093e4eCd8b89B` | 49 | 5.383345 | 6.10 |
| 2026-12-22T10:58:36Z | `0xd9BBf608A448Cd0a11A026C4858D65C27Fa339Fe` | 6 | 28.987199 | 9.70 |
| 2026-12-22T11:20:04Z | `0x9cE76bf30a61884dE251C36d828329fef07c6A07` | 38 | 26.639280 | 10.05 |
| 2026-12-22T12:56:10Z | `0x873Ad307C19513681020B57F161ec7299F3b2913` | 6 | 28.987199 | 11.66 |
| 2026-12-22T22:59:13Z | `0xdad0d89Ba590a803670d76Bb4eDE31ea937A1dAd` | 39 | 26.639280 | 21.71 |
| 2026-12-22T23:17:31Z | `0x07ce0B01318135464CFcAeb109770eBC056098Ff` | 249 | **295.342520** | 22.01 |
| 2026-12-23T00:44:19Z | `0xFe44bCdC2391aa76d5d942b763C009269846F8fe` | 39 | 142.076160 | 23.46 |
| 2026-12-23T13:37:15Z | `0xF6095a4632b26cCFDc0e7c95Ee48c62069F28725` | 23 | 71.038080 | 36.34 |

## Preflight checks and abort conditions
1. `RPC_URL` missing or chain id ≠ 4663; `BROADCAST_RPC_URL` chain id ≠4663 in broadcast.
2. `AUCTION` runtime code size ≠ 3095 bytes (not Auction family/upgraded).
3. USDG runtime codehash ≠ `0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6`.
4. `--broadcast`: `PRIVATE_KEY` missing; `CONFIRM_BROADCAST != YES_I_UNDERSTAND`; `latest timestamp < zeroAt`; `currentPrice() != 0`; or current `auction balance + earnedRevenue == 0`.
5. Script broadcast additionally requires `block.timestamp >= zeroAt`, `currentPrice()==0`, `expected>0`; transaction deadline set to zeroAt+3600 / now+600 so it lands only in the open zero window.
6. If another tx resets epoch before yours, your tx reverts on epochId/currentPrice (no payment, only gas+tip). Re-run preflight; next zero is `new epochStartedAt + 86400` (or 172800 for 0xF609).

## Private mempool / front-running (Robinhood Chain)
- Robinhood Chain is Arbitrum Nitro v3.14.0-rc.1 with a centralized sequencer and a **private mempool** (docs `priority-gas-auction`: "The mempool stays private; ... no ability to see or reorder other users' pending transactions"). There is no Flashbots Protect/MEV Blocker endpoint documented for Robinhood.
- Ordering: since 2026-12-17, **Priority Gas Auction (PGA)**: 100 ms blocks/rounds; transactions sorted by tip `min(maxPriorityFeePerGas, maxFeePerGas-baseFee)`; ties go to earliest arrival at sequencer; base fee 20,000,000 wei floor; tx data fee L1 included; reverts pay gas+tip.
- Submission: direct sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (default) or own full node/trusted RPC; command:
  `cast send --rpc-url "$BROADCAST_RPC_URL" --private-key "$PRIVATE_KEY" --priority-gas-price 100000000 "$AUCTION" "buy(address,uint256,uint256,uint256)" "$RECEIVER" "$EPOCH_ID" "$DEADLINE" 0`
  or guarded `./run.sh --broadcast --auction "$AUCTION" --priority-gas-price via PRIORITY_FEE_WEI`.
- Copycat/competition: mempool hides pending txs, but **competitors actively buy/reset auctions at positive prices** (observed 12 top auctions reset in ~6h by 6 senders; e.g., 0xFe44 buy tx `0xd51c92...` paid ~0.0653 WETH / 128.22 LP for 96.865 USDG). A preempted zero window is gone (epoch reset, price=minimumPrice). Mitigation: monitor `targets.json`; run preflight after zeroAt; set a competitive priority tip (e.g., 0.1–1 gwei; still small vs 295/142/71 USDG targets); skip dust targets; never submit before zero with `maximumPayment=0` (guaranteed revert).

## Cross-chain / funding / repatriation
- **ETH → Robinhood:** Across v3 SpokePool `0x5c7B...` → `0xD29C...` native ETH→WETH quote: 0.001 ETH fee 0.000004650 ETH, output 0.00099535 ETH, fill ~2 s, min 0.00033821 ETH; 0.01 ETH fee 0.000005299 ETH (0.053%). Canonical fallback: L1 Delayed Inbox `0x1A07...` `depositEth()` (~10 min, L1 gas ~$0.01, retryable redeem within 7 days). Gas token = native ETH (unwrap WETH or canonical deposit).
- **Robinhood → Ethereum:** Across USDG `0x5fc5...` → Ethereum USDC quote: 653.787032 USDG → 653.314832 USDC, fee 0.4722 USDG (0.0722%), fill ~8 s, min 0.500137 USDG; 3,552.376611 USDG → 3,549.875572 USDC, fee 2.501039 USDG. Then Uniswap V3 0.05% USDC/WETH pool `0x88e6...` → WETH→ETH. Fallbacks: USDG→WETH on Robinhood then Across ETH; canonical withdrawal via Outbox `0xf0ce...` 7-day challenge; Relay/LiFi/CEX. Full details in `../evidence/funding_exit_routes.md`.
- Net: next-zero sweep **$652.17**; full-vest sweep **$3,547.28** after all costs (see `../evidence/economics_calc.json`).

## Rollback / exit plan
- No principal/payment token is escrowed: `maximumPayment=0` and zero payment token transfer. If tx lands after someone preempted, it reverts (epochId/price) or if zero price open transfers USDG immediately; there is no partial state.
- If `buy` succeeds: USDG is in receiver wallet; no approval/allowance to revoke (USDG transfer is direct). Bridge/swap USDG to ETH via Across + Uniswap V3; if Across is down, hold USDG or use canonical 7-day withdrawal; if swap fails, keep USDC.
- If broadcast fails preflight (not zero/preempted), wait for next epoch or choose another target in `targets.json`; cost is gas/tip only. Revoke any stray approval if you used another wallet tool.
