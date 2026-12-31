# EX-53 broadcast package — Clip Finance PCLBase 0x7811 sweep (Linea, chain id 59144)

**Verdict: GO — category `executable_within_budget`.** Expected net now **≈$11.34**
at recommended Linea gas 0.1 gwei (plus Aave V3 flashloan scaling; **≈$8.03 at 0.5 gwei**
network estimate), all-in minimum capital **≈$492.77–$495.73** (fits $500), no lock, atomic
one-tx exploit. Helper gross profit **$13.048598** (own 12 USDC + 481 USDT = $493 plus
atomic Aave V3 flashloan 55 USDC + 2,455 USDT, premium $1.255).
State pinned at Linea block **32957423** (timestamp 1797901341 = 2026-12-22T01:02:21Z;
latest observed blocks 32957546–32957627 have identical target state).

> **Linea has no Flashbots Protect / MEV Blocker.** The Linea sequencer runs a
> private FCFS mempool; `eth_sendBundle` is a permissioned private beta only through
> Infura nodes. Submit the atomic helper transaction directly to the sequencer via
> your RPC (prefer a private/own Infura/Alchemy/QuickNode/BlockPI endpoint). The
> helper executes depositPair → withdrawPair → withdrawAll in **one transaction**, so
> no searcher can interleave a deposit between our deposit and sweep. Copycats can
> only race inclusion with their own identical atomic tx; if they land first our
> `minProfit` require reverts and loses only gas. Do **not** run the steps as separate
> EOA transactions: a copycat who deposits 0.1 USDC after our deposit can sweep the
> residual (fork-proven: thief recovers 2,056,473 atomic USDC and victim keeps only
> worthless shares).

## Addresses (Linea mainnet, chain id 59144)

| Role | Address |
|---|---|
| Vulnerable PCLBase (`PCLBase - Pancake USDCe-USDT`) | `0x7811D7B33747F854cf918b9b64Ee4531944467C0` |
| PCL EIP-1967 implementation (codehash `0x04d7e886…93fece`, 24,252 B) | `0xc65b03f5bb2cf07f3ceabe6094cc6971cf6fe407` |
| Underlying Gamma/PHyper hypervisor | `0xEEea7dD3c998aFd9f298C041E4AA8A3c41b02A6C` |
| Hypervisor implementation (codehash `0x7db1027f…1f7673`, 22,450 B) | `0xed0ffb4f9fa1650789a0d801ec0b7e876470ec05` |
| Underlying Pancake V3 pool (codehash `0x5cf79f29…d008e1d`, 22,962 B) | `0x6a72F4F191720c411Cd1fF6A5EA8DeDEC3A64771` |
| Deposit/quote token (6 dp, symbol `USDC`, name `USDC`) | `0x176211869cA2b568f2A7D4EE941E073a821EE1ff` |
| Pair token (6 dp, symbol `USDT`, name `Tether USD`) | `0xA219439258ca9da29E9Cc4cE5596924745e12B93` |
| StrategyRouter / VaultRegistry (read-only context) | `0x03A074D130144FcE6883F7EA3884C0a783d85Fb3` / `0x5A9B5E22be45d04c753863A916c4311f07bd4dF0` |

Explorer: https://lineascan.build/address/0x7811D7B33747F854cf918b9b64Ee4531944467C0
· https://lineascan.build/address/0xEEea7dD3c998aFd9f298C041E4AA8A3c41b02A6C

Expected pinned state (checked by `run.sh`; abort on any change):
PCL USDC=0, PCL USDT=363, HYP USDC=236070, HYP USDT=9563, PCL totalSupply(0)=54,442,512,
totalSupply(1)=222,083,473, compoundShareRate=1,054,767,541,165,228,349,
getAllPendingReward=1,834,202,522,751,340,136, totalRewards=84,974,471,866,377,369,
HYP totalSharesIssued=288,689,050, HYP getTotalAmounts=(236070, 289596368, 1931013108358).

## Files

- `src/EX53ClipSweepHelper.sol` — atomic helper; pulls own USDC+USDT, optionally borrows USDC+USDT from Aave V3 Linea flashloan, deposits pair, withdraws shares-1, sweeps with `withdrawAll()`, approves repayment+premium, enforces `minProfit` on own capital, returns all tokens. Implements ERC-1155 receiver and Aave `executeOperation` hooks.
- `script/EX53ClipSweep.s.sol` — Foundry script reading `PRIVATE_KEY`/`DRY_RUN`/amounts from env (`RPC_URL` via `--rpc-url`); dry-run uses in-memory token deal and a keyless simulation sender; broadcast deploys helper + 2 approvals + atomic attack.
- `test/EX53Fork.t.sol` — 7 fork tests at block 32957423 (state, no-flash atomic profit, flashloan profit, dust path, zero-share revert, sibling negative control, cross-tx front-run theft).
- `tx.json` — unsigned example transactions (helper deployment bytecode + approvals + attack calldata, placeholder addresses; regenerate for your address).
- `calldata.txt` — human-readable calldata/selectors.
- `run.sh` — preflight + chain-id/codehash/state checks + gas cap + dry-run default; `--broadcast` requires `PRIVATE_KEY` and `CONFIRM_BROADCAST=YES_I_UNDERSTAND`.
- `submit.sh` — delegation wrapper to `run.sh --broadcast` (use private RPC).
- `foundry.toml`; `lib/forge-std/` vendored (not listed as authored).

## Environment variables (names only; never store values in files)

```
RPC_URL               # required Linea mainnet read RPC (chain id 59144)
PRIVATE_KEY           # broadcast only; never for dry-run; never commit/paste
ATTACKER_ADDRESS      # signer; derived from PRIVATE_KEY in broadcast
BROADCAST_RPC_URL     # optional broadcast RPC (default RPC_URL); use own/private node
CONFIRM_BROADCAST     # must equal YES_I_UNDERSTAND for --broadcast
A0_USDC=12000000      # default own 12.0 USDC
A1_USDT=481000000     # default own 481.0 USDT
B0_USDC=55000000      # default Aave flashloan borrow 55 USDC (set 0 to disable)
B1_USDT=2455000000    # default Aave flashloan borrow 2455 USDT (set 0 to disable)
MIN_PROFIT_UNITS=12000000 # default 12.0 units floor on profit vs own capital
GAS_PRICE             # optional e.g. 0.1gwei; if unset forge uses network estimate
MAX_GAS_PRICE_WEI=800000000 # default abort threshold 0.8 gwei
PIN_BLOCK=32957423    # dry-run fork block
```

## Exact commands

```bash
cd execution-campaign/reports/EX-53-clip-finance-pclbase7811-fee-sweep/broadcast
export RPC_URL="https://rpc.linea.build"      # or your full Linea RPC; env only

# 1. Dry-run (default, no key, no broadcast): preflight + 7 fork tests + script simulation
./run.sh --dry-run

# 2. Broadcast (only after you have funded signer with ≥12 USDC + ≥481 USDT on Linea)
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export BROADCAST_RPC_URL="<your private Linea RPC, e.g. Infura/Alchemy/QuickNode>"
# optional low-fee legacy tx (observed Linea txs accepted at 0.036–0.05 gwei):
GAS_PRICE=0.1gwei ./run.sh --broadcast

# 3. Direct wrapper (same gates):
CONFIRM_BROADCAST=YES_I_UNDERSTAND ./submit.sh
```

Expected dry-run output (measured at block 32957423):
- 7/7 tests pass; `EX53ForkTest.test_HelperAtomicProfit` (no flashloan) returns +10,482,550 units; `test_FlashLoanProfit` returns +13,048,598 units (**$13.048598 gross** on $493 own capital after Aave premium).
- Script logs `EX53 profit_units 13048598`, `EX53 USDC_units 14194229`, `EX53 USDT_units 491854369`.
- Flashloan helper deploy + approvals + attack total ~5.5–5.6M gas. At 0.1 gwei ≈ $0.83; at 0.5 gwei ≈ $4.14; break-even $5 net ≈0.866 gwei.
- Note: broadcast script uses actual signer balance; dry-run deals tokens in memory only.

## Preflight checks & abort conditions (enforced in `run.sh` and script)

1. `RPC_URL` chain id must be `59144`; head age ≤ 900 s.
2. PCL/HYP proxy codehash must remain `0xb4ff3c7f…f21484356`; EIP-1967 implementations must remain `0xc65b03f5…6fe407` / `0xed0ffb4f…70ec05`; implementation and pool codehashes must match pins.
3. `depositToken()==USDC`, `liquidityHypervisor()==HYP`.
4. Exact state guard: PCL USDC=0, PCL USDT=363, HYP USDC=236070, HYP USDT=9563, totalSupply(1)=222083473, rate=1054767541165228349, pending=1834202522751340136, totalRewards=84974471866377369, HYP totalSharesIssued=288689050, getTotalAmounts=(236070,289596368,1931013108358). Any change → abort and re-derive (state may be partially swept).
5. Aave V3 Linea Pool `0xc47b8C00b0f69a36fa203Ffeac0334874574a8Ac`: proxy codehash `0xfc2e5683…41f7b26`, EIP-1967 impl `0xb077ca6f…4cf1bfc2`, `FLASHLOAN_PREMIUM_TOTAL()==5` (0.05%), aToken USDC/USDT liquidity ≥ requested borrow; else abort.
6. Effective broadcast gas price > `MAX_GAS_PRICE_WEI` (0.8 gwei default) → abort; break-even for $5 net is ~0.866 gwei at 5.6M gas. Broadcast defaults to legacy `GAS_PRICE=0.1gwei` (observed Linea txs accepted at 0.036–0.05 gwei); if tx stalls, resubmit same nonce higher (FCFS).
7. Helper reverts atomically if shares ≤1, profit < `MIN_PROFIT_UNITS`, or any pull/transfer fails.
8. In `--broadcast`: `PRIVATE_KEY` missing, `CONFIRM_BROADCAST != YES_I_UNDERSTAND`, signer lacks USDC/USDT, `ATTACKER_ADDRESS` mismatch, or `BROADCAST_RPC_URL` chain id ≠ 59144 → abort.

## Funding route (ETH treasury → Linea) and gas token

Chosen budget trade: **12.0 USDC + 481.0 USDT = $493 own principal** + optional **Aave V3 flashloan 55 USDC + 2,455 USDT** (0.05% fee $1.255); gross helper profit **+$13.048598** after flashloan repayment (no-flashloan: +$10.48255). Aave liquidity at pin: aUSDC 298,673.824311 USDC, aUSDT 85,293.312035 USDT (Pool `0xc47b8C00b0f69a36fa203Ffeac0334874574a8Ac`).
- **ETH → stablecoins:** swap on Ethereum Uniswap V3 0.05% pools (WETH/USDC `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`; WETH/USDT `0x11b815efB8f581194ae79006d24E0d814B7697F6` — verified via Uniswap V3 factory `getPool(...,500)`). ExactOutput quotes at pin (ts 1797904741): 12 USDC = `0.008087156196015167 ETH`, 481 USDT = `0.323900529504428757 ETH`; plus Across input fees (15,535 atomic USDC + 61,098 atomic USDT) = `0.3320394777 ETH` ($491.30). L1 gas ~0.06 gwei, negligible (~$0.04 total).
- **USDC/USDT mainnet → Linea:** Across SpokePool deposit (Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, Linea SpokePool `0x7E63A5f1a8F0B4d0934B2f2327DAED3F6bb2ee75`; Across API suggested fees at pin: 12 USDC fee 15,535 atomic, time ~1 s; 481 USDT fee 61,098 atomic, time ~2 s; min deposit ~0.5003). Fallbacks: Linea native bridge CCTP V2 for USDC (free standard 13–19 min; `TokenMessengerV2` `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`, domain 11), but USDT is not CCTP — keep a bridged-USDT fallback (Relay quote 0.34 ETH→USDT available) or swap USDC→USDT on Linea DEX with slippage; Across USDT is cheapest live route.
- **Gas ETH on Linea:** Relay native ETH (0.001 ETH `0x000…0`) → Linea native ETH: at pin 0.001 ETH input → 0.000980624847757108 ETH, fee ~$0.0287, time ~1 s; or Across WETH 0.001/0.003 ETH → Linea WETH (fee ~0.0000104 ETH, time 2 s; unwrap) or Linea native bridge ETH (fee-free, ~20 min). For 0.5 gwei gas (5.6M × 0.5 gwei = 0.0028 ETH) send ≥0.003 ETH Relay input (0.003 → 0.0029598 ETH, fee ~$0.06, covers 0.5 gwei with ~0.00016 ETH residual); for 0.1 gwei 0.001 ETH input (0.00098 ETH) covers 0.00056 ETH gas with ~0.00042 ETH residual. Keep leftover gas ETH; it is not a loss.
- **Exit Linea → Ethereum → ETH:** Across USDC/USDT back to Ethereum SpokePool (`0x5c7BCd…35C5`): at pin fees ~0.01776 USDC (7 s) + ~0.0855 USDT (8 s); then Uniswap V3 0.05% USDC/USDT→WETH on mainnet and unwrap to native ETH. Total exit stablecoin swap cost embedded in quotes ~0.1% of notional.
- **Net arithmetic (own 493, flashloan helper gross +13.048598):** ETH in for 12 USDC + 481 USDT incl. Across input fees = 0.3320395 ETH ($491.30); exit tokens after Across out fees (14,176,401 USDC + 491,768,458 USDT) quote to 0.34034669 ETH ($503.59); stable P&L after funding/exit swap + Across fees = **+$12.292**. Net after 5.6M Linea gas + Relay fee + L1/L2 gas: **$11.34 at 0.1 gwei**, **$8.03 at 0.5 gwei**, **$6.37 at 0.7 gwei**. Break-even gas for $5 net ≈0.866 gwei.
- **All-in minimum capital:** 0.3320395 ETH for stable principal + Across in fees ($491.30) + 0.001 ETH gas top-up ($1.48) = **$492.77**; at 0.5 gwei 0.003 ETH top-up → **$495.73** (both ≤$500; exit costs paid from proceeds). Flashloan borrowed amount is not owned capital; fee paid from profit.

## Private mempool / MEV route (Linea)

- No Flashbots Protect, MEV Blocker, bloXroute or builder bundle endpoint on Linea. The Linea sequencer operates a **private FCFS mempool** (no public pending pool; FIFO ordering; fixed minimum gas price; single sequencer operated by Linea/Consensys; `eth_sendBundle` exists only as a permissioned Infura private beta). Docs: Linea API `eth_sendBundle`, Linea sequencer lifecycle docs.
- **Route used:** `run.sh --broadcast` submits via `BROADCAST_RPC_URL` (use your own or private Infura/Alchemy/QuickNode/BlockPI Linea endpoint for lowest latency to the sequencer). If you have Infura `eth_sendBundle` access you may bundle the 4 signed txs atomically with the exact next block; otherwise the attack tx itself is atomic and only needs to land; approvals/deploy are not profit-sensitive.
- **Copycat analysis:** all profit is in the atomic `attackWithFlashLoan()` call; a searcher cannot front-run between deposit and withdraw. A copycat can only submit its own atomic helper tx first, consuming the finite ~$13–15.5 fee pool; our helper then reverts on `minProfit` and we lose gas only. Because the sequencer is FCFS and has no public pending pool, the practical risk is sequencer visibility / latency; never pre-sign or share calldata. Residual risk accepted at ~$13 profit; minProfit=12 units limits loss to gas.

## Rollback / failure plan

- Helper is all-or-nothing: if Aave flashloan, `depositPair`, `withdrawPair`, `withdrawAll`, `minProfit`, repayment or any transfer fails, the whole attack tx reverts; principal remains in signer wallet, only gas spent (~$0.83–$4.14 at 0.1–0.5 gwei).
- If helper deploys and approvals land but `attack` reverts (e.g., front-run copycat swept the fees), tokens stay in signer; you can retry later only if fees re-accumulate, or reclaim nothing else; approvals are scoped to `a0`/`a1` and helper holds no tokens after revert. Do not reuse a partially swept state — re-run preflight (state guard will abort).
- If exit bridge/swap fails, you still hold USDC+USDT on Linea (~$506 total); retry Across or use Linea native bridge/CCTP for USDC and a DEX swap for USDT.
- Worst-case loss: gas + bridge/swap costs (~$4.2 at 0.5 gwei; ~$8.4 if gas spikes to 1 gwei) plus potential price/slippage on ~$493 principal if DEX exit catastrophically fails (stables ~$1; slippage on deep pools negligible).
