# EX-244 broadcast package — VooiStaking pending-withdrawal solvency (Ethereum mainnet)

**Verdict: GO — category `maturity_gated`** · fresh state pin **Ethereum block 26,740,323** (`0xaac6d838…`, `2026-12-30T03:05:35Z`) · dossier pin 26,725,018.
Core bug: `VooiStaking._checkRewardBuffer()` checks `VOOI.balanceOf(this) >= totalSupply()+amount`, omitting pending withdrawal liabilities `W = 257,780.992743 VOOI`. `exit()` compounds accrued reward and withdraws all VS; 7-day cooldown then `claimWithdraw()` pays VOOI.

- Target (proxy): `0xC02aCddce5A54E47615c2B908707d79eCd188373` (impl `0x3fd73dbf09575e8b19d81079d342a7e3af50a905`, codehash `0x1d411561…`)
- VOOI token: `0xb31561F0e2aaC72406103b1926356D756F07A481`
- State at pin: `B=4,105,209.205465732315250943`, `S=3,843,008.699956174515007218`, `W=257,780.992743388471671561`, `B-S=262,200.505509557800243725`, true surplus `B-S-W=4,419.512766169328572164 VOOI`; `APR=2000`, `rewardBuffer=0`, `cooldownPeriod=604800`, `paused=false`, owner `0xa33B473770aFf999Dd661F819F0D5AF101482cA0`.
- Plan evaluated in `../REPORT.md` / `../evidence/calculations.json`: acquire `Q=59,822.306873029302354793 VOOI` with 300 USDT on BSC, bridge BSC→Ethereum via CCIP, stake, accrue **110 days**, `exit()`, wait **7 days**, `claimWithdraw()` → `63,428.034958098886896771 VOOI` (`reward=3,605.728085069584541978 VOOI`), bridge Ethereum→BSC via CCIP, sell to USDT, Relay back to ETH.
- **Expected net at maturity ~$6.33** (all-in costs incl. Relay/CCIP/gas/DEX slippage; ETH=$1547.55, BNB=$456.80, VOOI pool-fit $0.0049555 at 2026-12-30T03:10Z), **min capital ~$305.51**, under the $500 budget. Earliest cumulative net ≥$5 at ~101.57d accrual + 7d cooldown = **2027-04-17T17:46Z** if entered 2026-12-30T04:00Z; recommended plan calls `exit()` at +110d (**2027-04-19T04:00Z** if staked 2026-12-30T04:00Z) and matures at `claimWithdraw()` at +117d (**2027-04-26T04:00Z**).

## Files

| File | Purpose |
|---|---|
| `run.sh` | Guarded preflight + dry-run/broadcast wrapper for Ethereum stages (`stake`, `exit`, `claim`, `bridge`). Default dry-run; broadcast needs `--broadcast` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244`. |
| `submit.sh` | Broadcast-only wrapper requiring confirmation + `PRIVATE_RPC_URL`/`BROADCAST_RPC_URL`. |
| `script/StakeVooi.s.sol` | Approve exact VOOI and `stake(AMOUNT_VOOI)` on Ethereum. |
| `script/ExitVooi.s.sol` | `exit()` → compounds accrued reward and creates 7-day withdrawal request. |
| `script/ClaimVooi.s.sol` | `claimWithdraw()` after the cooldown. |
| `script/BridgeVooiToBsc.s.sol` | Approve CCIP router and send VOOI Ethereum→BSC (pays fee in ETH). |
| `script/BscBridgeVooiToEth.s.sol` | BSC→Ethereum CCIP acquisition bridge (approve BSC router, burn VOOI, pays fee in BNB). |
| `unsigned_txs.json` | Unsigned transaction templates (no signatures/keys) for stake/exit/claim/approve. |
| `foundry.toml`, `lib/forge-std/` | Foundry config; vendored forge-std (unlisted). |

## Environment variables (names only; never write values to files)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | all stages | Ethereum mainnet RPC (env only; never put key-bearing URLs in files). |
| `RPC_URL_BSC` | BSC bridge/acquire | BSC RPC (chain id 56). |
| `PRIVATE_KEY` | all script stages | Wallet key, read from env inside Foundry; never echoed or stored. |
| `AMOUNT_VOOI` | optional stake | Default `59822306873029302354793` (plan stake). |
| `BRIDGE_AMOUNT` | optional bridge | Defaults to full sender VOOI balance. |
| `SIM_RPC_URL` | optional dry-run | Point dry-run at a local anvil fork instead of mainnet. |
| `PRIVATE_RPC_URL` / `BROADCAST_RPC_URL` | broadcast | Private/relay RPC (Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`). |
| `CONFIRM_BROADCAST` | broadcast | Must equal `YES_I_UNDERSTAND_EX244` (plus `--broadcast`). |

## Exact commands — full sequence

All commands run from this `broadcast/` directory. Export secrets in your shell; never paste keys into commands.

```bash
# ---- BSC acquisition leg (outside Foundry; use Relay + KyberSwap) ----
# 0. Fund BSC with ETH->USDT via Relay: 0.197 ETH -> ~303.84 USDT (live quote 2026-12-30T03:10Z; ~1s)
#    Relay quote endpoint: https://api.relay.link/quote ; originChainId=1, destinationChainId=56,
#    originCurrency=0x000...000 (ETH), destinationCurrency=0x55d398326f99059fF775485246999027B3197955 (USDT BSC).
#    Submit the returned deposit transaction from your own wallet (Relay contract handles message).
# 1. On BSC swap 300 USDT -> VOOI (expect ~59,822.31 VOOI at live quote; PancakeSwap Infinity CLMM
#    VOOI/USDT pool id 0x7fd7046e1ca2641300b7cd799fe678ba9751e55de55a3a9600a730a4616541a2,
#    KyberSwap aggregator bsc route: tokenIn USDT, tokenOut VOOI 0x876cEcb73c9ED1B1526F8e35C6a5a51a31BCF341).
#    Also swap 2.5 USDT -> ~0.00548675 BNB for CCIP fee + BSC gas.
#    (Kyber route endpoint: https://aggregator-api.kyberswap.com/bsc/api/v1/routes then /route/build; set recipient to your address.)
# 2. Bridge acquired VOOI BSC -> Ethereum (CCIP; fee ~0.00349309 BNB = ~$1.60 expected; receiver = Ethereum pool):
RPC_URL_BSC="<BSC_RPC>" PRIVATE_KEY="<env-only>" \
  forge script script/BscBridgeVooiToEth.s.sol:BscBridgeVooiToEth --rpc-url "$RPC_URL_BSC" -vv
#    LIVE (explicit confirmation):
RPC_URL_BSC="<BSC_RPC>" PRIVATE_KEY="<env-only>" \
  forge script script/BscBridgeVooiToEth.s.sol:BscBridgeVooiToEth --rpc-url "$RPC_URL_BSC" --broadcast -vvv

# ---- Ethereum stage: stake ----
export RPC_URL="<Ethereum mainnet RPC>"
export PRIVATE_KEY="<env-only>"
./run.sh stake                                   # DRY-RUN preflight + simulation
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244 PRIVATE_RPC_URL="REDACTED" \
  ./run.sh stake --broadcast                     # guarded live broadcast (private route)

# ---- After 110 days of accrual (recommended; exit 2027-04-19T04:00Z if staked 2026-12-30T04:00Z) ----
./run.sh exit                                    # DRY-RUN: preflight VS balance + simulate exit()
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244 PRIVATE_RPC_URL="REDACTED" \
  ./run.sh exit --broadcast

# ---- After 7-day cooldown (claim 2027-04-26T04:00Z; earliest $5 threshold claim 2027-04-17T17:46Z) ----
./run.sh claim                                   # preflight aborts if cooldown not elapsed
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244 PRIVATE_RPC_URL="REDACTED" \
  ./run.sh claim --broadcast

# ---- Bridge claimed VOOI Ethereum -> BSC (CCIP fee 0.000344817548 ETH = ~$0.53 at pin) ----
./run.sh bridge                                  # DRY-RUN getFee + ccipSend simulation
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244 PRIVATE_RPC_URL="REDACTED" \
  ./run.sh bridge --broadcast

# ---- BSC exit leg (outside Foundry) ----
# 3. Sell VOOI (expect ~63,428 VOOI -> ~310.42 USDT at live quote) on BSC KyberSwap/PancakeSwap Infinity.
#    Swap residual BNB (~0.00196 BNB) -> ~0.90 USDT.
# 4. Relay USDT BSC -> ETH Ethereum: quote 311.78 USDT -> ~0.20094 ETH (fee ~$0.97; ~3s);
#    Expected final USDT before Relay out ~312.66 USDT (sell 310.42 + leftover 1.34 + residual BNB ~0.90).
#    Submit Relay quote deposit/approve steps for originChainId=56, destinationChainId=1, USDT->ETH.
```

Preflight common checks (all stages): chain id 1; staking code present; EIP-1967 implementation `0x3fd73dbf…`; owner `0xa33B4737…`; staking token VOOI; `paused=false`. Stage checks: stake requires `APR=2000`, `rewardBuffer=0`, `cooldown=604800`, sender VOOI ≥ amount; exit requires VS balance >0; claim requires request amount >0 and `block.timestamp >= availableTimestamp`; bridge requires VOOI balance >0 and sender ETH ≥ CCIP fee.

## Expected output / evidence

- Dry-run evidence: `../evidence/broadcast_dryrun.log` (local anvil fork; stake/exit/claim/bridge simulations plus pre-cooldown abort; no real broadcast).
- Fork proof: `../evidence/fork_live_test.log` — reward = **3,605.728085069584541978 VOOI** for 59,822.306873029302354793 VOOI staked 110 days; claim = **63,428.034958098886896771 VOOI**; post-claim true surplus 813.78 VOOI remains solvent.
- Explorer links: staking `https://etherscan.io/address/0xC02aCddce5A54E47615c2B908707d79eCd188373`, VOOI `https://etherscan.io/token/0xb31561F0e2aaC72406103b1926356D756F07A481`, CCIP router `https://etherscan.io/address/0x80226fc0Ee2b096224EeAc085Bb9a8cba1146f7D`, BSC VOOI `https://bscscan.com/token/0x876cEcb73c9ED1B1526F8e35C6a5a51a31BCF341`.

## Abort conditions

Abort/don't broadcast if: wrong chain id; impl slot / owner / stakingToken / pausing / APR / rewardBuffer / cooldown changed from pinned values; sender VOOI or VS balance insufficient; claim cooldown not elapsed; CCIP fee/ETH balance insufficient or CCIP pool token balance below bridged amount; sender VOOI price/exit quote moved beyond tolerance (requote before each leg); contract paused by owner; staking `totalSupply`/`VOOI balance` changed such that true surplus `B-S-W <= planned reward`. **Never broadcast to public mempool on Ethereum mainnet**; use Flashbots Protect/MEV Blocker or a private builder RPC.

## Private mempool / ordering

- Ethereum mainnet: use **Flashbots Protect RPC** (`REDACTED`) or **MEV Blocker** (`https://rpc.mevblocker.io`) as `PRIVATE_RPC_URL`; `./submit.sh stake` (and later `exit`, `claim`, `bridge`) sends via that endpoint. The exploit txs are not atomic copyable: `stake` is just a normal stake (copycat can only stake their own VOOI); `exit`/`claim` are bound to the caller's `msg.sender` request (a copycat cannot claim your request); reward accrual is time-based and not stealable by front-running.
- BSC: no canonical Flashbots relay; use a private/own BSC RPC or bloXroute/48Club private TX endpoint (`PRIVATE_RPC_URL`); route swaps have no victim approvals and only spend your own tokens; use tight slippage and split if needed. CCIP message execution is permissionless after on-chain send; a copycat cannot redirect your message (receiver is fixed in your message).
- Worst-case ordering risk is not theft of your stake (withdrawRequests keyed by `msg.sender`); it is owner pause/upgrade during the lock and VOOI price/liquidity deterioration.

## Rollback / exit plan

- Each Ethereum stage is a single transaction: if it reverts, state is unchanged except gas. If `stake` lands, the only exit is `exit()` + 7d + `claimWithdraw()`; if owner pauses, exit/claim revert until unpause — funds remain in the contract, and `recoverERC20` blocks the staking token, so an owner cannot sweep principal (but can pause indefinitely/upgrade via ProxyAdmin `0xaa853b…`, key risk).
- If `exit()` lands, the withdrawal request is recorded for your address; it cannot be transferred. Retry `claimWithdraw()` after cooldown; do not call `cancelWithdraw()` (re-mints VS and removes the request).
- If CCIP bridge send fails, VOOI remains in your Ethereum wallet; retry with fresh `getFee` or sell on Ethereum DEX (thin, poor slippage; prefer retry). If BSC→ETH bridge is delayed, CCIP message can be manually executed on Ethereum via CCIP Explorer; VOOI is not lost.
- Exit thresholds: if VOOI price drops >~2% from entry, the 110-day plan's expected $6.33 net becomes negative; consider exiting/claiming earlier only after break-even day ~69.9 (still requires 7d cooldown); capital at risk is ~$305 principal, worst-case loss if VOOI→0 is ~$305 + ~$10 costs, mitigated by checking live exit quotes and owner state before staking.
