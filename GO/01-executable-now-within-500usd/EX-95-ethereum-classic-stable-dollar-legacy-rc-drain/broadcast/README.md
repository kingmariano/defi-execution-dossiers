# EX-95 Ethereum Classic Stable Dollar (legacy zero-supply RC drain) — guarded broadcast package

**Verdict: GO · Category: `executable_within_budget` · Chain: Ethereum Classic mainnet (chain id 61)**
**Pinned state: block 25,990,578 (2026-12-24T19:59:08Z, hash `0x371728f084f365198cb0390c488fe3bc00ea9ff236fb023887b324ebde7cd919`); fresh cross-check at 25,990,724 (gas price / flash test).**
**Expected net now: ~$14.24 (gross 2.977711432405100631 ETC at $4.90/ETC less ETC gas, Binance withdrawal/trading/ETH-withdrawal fees, L1 gas).**
**Min capital: ~$0.18 from ETH treasury (0.03 ETC working amount + 0.004 ETC withdraw fee + ~$0.008 L1 gas + ~$0.0003 trade fees); own on-chain capital 0.006 ETC seed + 0.0119 ETC gas.**

**Never broadcast from this repo blindly. No private key or key-bearing RPC URL is stored in any file.**
The script reads `PRIVATE_KEY`/`RPC_URL` from env; dry-run is the default. The exploit is permissionless
(no role, oracle, deadline, victim or keeper), one-shot, and finite (six legacy reserves).

## Addresses (verified code size 9,464 bytes at 25,990,578 and unchanged at dossier pin 25,981,500)

| Role | Address / value |
|---|---|
| D1 (1.25% fee, 0.25% treasury) | `0x621e39a1A4e64f6C3279e55d6EAc97B7Ee8A37b5` — 0.003047226621416765 ETC |
| D2 (1.25% fee, 0.25% treasury) | `0xC45C9E450a1Cbe0A9EF675A8d1a0aDd454E5e6FD` — 0.012626586294416243 ETC |
| D3 (1.50% fee, 0.25% treasury) | `0x0699c23A6CAB375DA8368702372f5EC005371Ee0` — 1.000000000000000000 ETC |
| D4 (1.50% fee, 0.25% treasury) | `0x5F510FBB62F4c5b9edcA9fD86cF47eF43207ed6A` — 1.000000000000000000 ETC |
| D5 (1.50% fee, 0.25% treasury) | `0x44336c9E7376293fACe767Dc8E85910BeE71C792` — 1.000000000000000000 ETC |
| D6 (1.50% fee, 0.25% treasury) | `0x847CceD1eF8Dde95FaB8Eb11B281aAA23Dd014D6` — 0.015152648023335863 ETC |
| Main ECSD deployment (not drainable, negative control) | `0xCc3664d7021FD36B1Fe2b136e2324710c8442cCf` — 312.179631283945134650 ETC, sSC 1,498.899987, sRC 303.009991 |
| Oracle (shared) | `0x2fd961e20896e121EC7D499cC4F38462e286994A` — readData 69,389,154,998,905,322 wei/SC (HebeSwap `0x148a40ddb8cb3edd76319e81be3fe6c072853b2a` ETC/USDT) |
| Oracle codehash | `0x7cb7ad9f31...` (1,165 bytes) |
| ETCswap V2 WETC/USC pair (optional flash-swap proof only) | `0x8B48dE7cCE180ad32A51d8aB5ab28B27c4787aaf` — 87.533401699293639408 WETC / 468.675182 USC |
| WETC | `0x1953cab0E5bFa6D4a9BaD6E05fD46C1CC6527a5a` (18 dp) |

Explorer links: https://etc.blockscout.com/address/0x0699c23A6CAB375DA8368702372f5EC005371Ee0
(replace address for each target). Tx explorer: https://etc.blockscout.com/tx/<txhash>.

## Files

| File | Purpose |
|---|---|
| `src/EcsdBatchDrain.sol` | One-transaction drainer; payable constructor loops all six targets (seed 0.001 ETC each), requires >2 ETC profit, returns seed+proceeds to msg.sender. No owner/storage/post-deploy state. |
| `script/Drain.s.sol` | Minimal Foundry script (no forge-std dependency): asserts chain id 61, reads `PRIVATE_KEY`, validates live invariants on all six targets, then `vm.startBroadcast(pk)` + `new EcsdBatchDrain{value: 0.006 ether}()`. |
| `foundry.toml` | solc 0.8.24, optimizer 200, `evm_version = "paris"` (ETC-safe, no PUSH0). |
| `run.sh` | Guarded wrapper: chain-id/balance preflight; default dry-run; broadcast only with `--broadcast` + `CONFIRM_BROADCAST=YES`. Never prints keys. |
| `submit.sh` | Alias for `run.sh`. |
| `unsigned_txs.json` | Unsigned contract-creation tx template for the compiled `EcsdBatchDrain` bytecode (chain 61, value 0.006 ETC, gas 1.3M, example gasPrice 10.1719 gwei). |

## Exact commands

```bash
cd execution-campaign/reports/EX-95-ethereum-classic-stable-dollar-legacy-rc-drain/broadcast

# Load secrets from workspace .env only if you want its key; RPC_URL must be an ETC chain-61 RPC.
# The workspace .env RPC_URL is Ethereum mainnet (chain 1) and will abort the chain-id check.
export PRIVATE_KEY="${PRIVATE_KEY:?install signer key in env only}"
export RPC_URL="https://etc.etcdesktop.com"      # or https://geth-at.etc-network.info (public, no key)
# Signer must hold >= 0.02 ETC (0.006 seed + ~0.012 gas; recommend 0.03 ETC).

# 1) Default dry-run / simulation (NO broadcast; forge script without --broadcast):
./run.sh --dry-run

# 2) Broadcast ONLY after reviewing dry-run and funding the signer on ETC:
CONFIRM_BROADCAST=YES ./run.sh --broadcast

# Equivalent raw commands:
forge script script/Drain.s.sol:Drain --rpc-url "$RPC_URL" -vvvv
CONFIRM_BROADCAST=YES forge script script/Drain.s.sol:Drain --rpc-url "$RPC_URL" --broadcast --slow -vvvv
```

Env vars: `PRIVATE_KEY`, `RPC_URL`, `CONFIRM_BROADCAST` (must be `YES` for live send).
Never put a key or key-bearing RPC URL in a file or command history.

## Preflight checks, expected output, abort conditions

`run.sh` preflight (fails non-zero before broadcast):
1. `cast chain-id --rpc-url "$RPC_URL"` == `61`; any other chain (including Ethereum 1) aborts.
2. `PRIVATE_KEY` derives signer; prints signer address and raw balance (never key).
3. Reads all six Djed balances and sums them; aborts if sum <= 2.9 ETC (already drained/changed).
4. Solidity script additionally requires on all six: code present; `stableCoin.totalSupply()==0`;
   `reserveCoin.totalSupply()==0`; `rcInitialPrice>=1e18`; exact `fee` (12,500e18 for D1/D2, 15,000e18 for D3–D6);
   `treasuryFee>0 && <=2,500e18`; `thresholdSupplySC>0`; per-target reserve lower bounds;
   signer balance >= 0.02 ETC. Aborts on any mismatch.

Expected at current state (fork proof at 25,990,578; logs in `../evidence/`):
- `constructor_tx_gas: 1173863` (Paris bytecode), gross profit `2,977,711,432,405,100,631 wei` = `2.977711432405100631 ETC` (exact per-target profits D1 `2,984,055,722,156,024`, D2 `12,419,725,000,004,297`, D3/D4/D5 `982,480,043,750,000,626` each, D6 `14,867,520,432,938,432` wei).
- Post-state contract dust (protocol fee retained, treasury fee sent): D1 `50,559,082,767,860`, D2 `170,301,078,680,207`, D3/D4/D5 `15,014,962,500,000,000`, D6 `242,252,220,350,048` wei.
- A second call/deploy aborts with `profit below floor` (reserves already drained).

Abort conditions in the transaction itself: any target reserve already drained (no RC minted / no profit / <2 ETC profit floor) reverts the entire tx atomically, so seed+gas are not lost except gas on revert. Never reuse after another actor drains; re-run preflight and dry-run against fresh state.

## Private mempool / ordering / copycats

**Ethereum Classic has NO private mempool / builder relay** (no Flashbots Protect, MEV Blocker,
bloXroute, Merkle or Titan ETC endpoint; Flashbots/MEV Blocker are Ethereum-only, and canonical
Aave/Balancer/Morpho addresses have zero code on ETC). Transactions propagate via public ETC P2P
mempool. Mitigation used here: **deploy + drain all six inside one constructor transaction**
(`evm_version=paris`); there is no vulnerable pre-deployed helper and no multi-tx window. Submit
directly to your own/trusted ETC RPC (or a miner you know), never pre-publish the signed tx, and
keep the 1.3M gas limit/10.17 gwei gas price competitive. Copycat analysis: a searcher seeing
the creation tx in public mempool could copy the bytecode and race with higher gas; worst case
your tx reverts (loss = gas only, ~0.012 ETC ≈ $0.06; seed not spent on revert) and the copycat
still must pay the same gas/seed. There is no oracle/keeper/period gate and no other actor can
drain without broadcasting the same public interaction.

## Cross-chain funding and repatriation (ETH treasury)

**ETH → ETC (primary, live Binance API 2026-12-24):**
1. Send ETH on Ethereum to Binance ETH deposit (ETH network ETH: deposit enabled, fee 0, 6 conf; L1 gas 21,000 × 0.2483 gwei = 0.0000052 ETH ≈ $0.008 at ETH $1538.24).
2. Trade ETH/USDT → ETC/USDT (ETCUSDT TRADING; standard VIP0 taker 0.1% per leg ≈ $0.0003 on ~$0.17 working amount).
3. Withdraw ETC on ETC network: fee **0.004 ETC ($0.0196)**, min **0.02 ETC ($0.098)**, 70 confirmations, estimated 15 min, withdraw/deposit enabled, busy=false, public warning "Low Hot Wallet Balance" (withdrawEnable still true). Withdraw 0.03–0.06 ETC; receive 0.026–0.056 ETC after fee. Signer needs ≥0.02 ETC (seed 0.006 + gas ~0.012). Time ~15–25 min total.
- Gas token: ETC is native; acquired by the same Binance withdrawal (no separate swap).
- Failure modes/fallback: Binance maintenance/KYC/region/withdrawal wallet liquidity; fallback to
  Kraken ETC/USD (ticker live $4.905), Coinbase ETC-USD ($4.908), OKX/Bitfinex/Gate (DefiLlama ETC
  CEX list), or on-chain NerveBridge (ETC TVL only ~$960, fee/min UNVERIFIED — not recommended).
  Cross-chain fixed fee is negligible vs $14.59 gross; at 0.004 ETC $0.02.

**ETC → ETH (repatriation, live Binance API):**
1. Send ~2.98 ETC to Binance ETC deposit (ETC network: deposit enabled, fee 0, dust 0.00004, **70 confirmations ≈ 15 min** at ~11.6 s blocks; ETC send tx gas 21,000 × ~10.17 gwei ≈ 0.00021 ETC = $0.001).
2. Sell ETC/USDT → USDT/ETH (two 0.1% taker legs ≈ $0.029 on ~$14.6).
3. Withdraw ETH on Ethereum network: fee **0.00015 ETH ($0.2307)**, min 0.001 ETH ($1.54), 6 conf, est 2 min, enabled/busy=false. Alternative USDT fee 0.4 / USDC fee 0.7 are worse; fallback keep USDT/USDC on Ethereum or withdraw later.
- All-in expected net: `2.977711432405100631 ETC × $4.90 = $14.590786` − ETC gas `0.01215399 ETC = $0.05955` − ETC withdraw fee `$0.01960` − ETH deposit gas `$0.00802` − trading fees `$0.02969` − ETH withdraw `$0.23074` = **$14.24319**. At ETH $1538.24. No bridge/AMM slippage on ETC.
- On-chain fallback for repatriation: ETCswap V2/V3 swap ETC→USDC/USC then NerveBridge/supported bridge (thin liquidity/fees UNVERIFIED); CEX route is the only verified economical route.

## Flashloan / unnecessary proof (summary)

Atomic flash-swap is **feasible** and fork-proven: ETCswap V2 WETC/USC pair `0x8B48...`
(`etcswapV2Call` callback) borrow 0.02 WETC, fee 0.000060180541624875 WETC, repay
0.020060180541624875 WETC; net after fee `2.977651251863475756 ETC` (test at block 25,990,724).
It is **unnecessary**: own capital = 0.006 ETC seed + 0.0119 ETC gas = ~$0.09 (plus Binance
withdrawal min/fee ~$0.13 => ~$0.18 all-in), and flash-swap adds ~283k extra gas + 0.3% fee,
making net ~$0.014 worse. Aave V3/V2, Balancer V2, Morpho Blue, Euler EVK, canonical Uniswap V3/V2
addresses have zero code on ETC; ETCswap V2 is the verified DEX flash source. No LP/receipt/PT
token exists for zero-supply legacy Djed contracts; no lending/collateralized loop on ETC
(DefiLlama ETC: DEXs/bridge/one $8 TVL lender only).

## Rollback / exit plan

The exploit is one atomic transaction; there is no partial state. If the constructor reverts,
nothing except gas is spent; re-run preflight/dry-run and check whether another actor changed
reserves. After success, funds are native ETC at the signer EOA; move to Binance ETC deposit
within the 15-min confirmation window and sell/withdraw as above. If Binance ETC deposit/withdraw
is paused, hold ETC in self-custody; fallback CEX (Kraken/Coinbase) or retry later. Never send
funds to an address you do not control; verify signer address printed by `run.sh`.
