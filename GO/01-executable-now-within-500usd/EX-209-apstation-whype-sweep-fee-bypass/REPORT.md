# EX-209 — ApStation legacy router WHYPE sweep — HyperEVM

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:46:33Z / block 54786042
**Dossier:** `extractables/executable_now/EX-209-apstation-whype-sweep-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

ApStation's legacy router `0x909e24e764869839e0cA8328925562a6B8C742FC` exposes an unguarded
`curveSwapCallback` selector `0xe413f48d(address,address,address,uint256,uint256)` that transfers
any ERC-20 held by the contract to `msg.sender`. At the fresh pin block **54786042**
(2026-12-24T20:46:33Z) it still holds exactly **1 WHYPE = 1e18 raw** while `paused()` is false;
a fresh fork call sweeps 1e18 WHYPE to an arbitrary caller and zeroes the contract balance. Live
value is **≈ $68.49–$68.75**; after the $0.0003 sweep/unwrap gas and the live Relay/LI.FI exit
quote (1 HYPE → 0.044238303493660733 ETH ≈ **$68.14**), expected net now is **≈ $68.05 all-in
from an empty Ethereum treasury** (including the 0.001 ETH gas-funding bridge and L1 gas) or
**≈ $68.13** with HYPE gas pre-funded. Minimum capital is **≈ $1.58** (well under $500). One
atomic permissionless transaction; race/MEV is the main residual risk. **GO /
executable_within_budget.**

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** ApStation on HyperEVM (chain ID 999). Legacy router
  `0x909e24e764869839e0cA8328925562a6B8C742FC`; code size **3,768 bytes**, code hash
  `0x682b7241699d2d404508fdbe5724939b7a24ae711a91aa5d540ef48fdec9a775` (matches dossier and
  wave-29 lineage). Current proxy `0x4f4b84b42059E8CaabB211Aa8F02A9cab53A6c4e` implementation
  `0xBba484b900b1E602d7a26981DfEb2996ffDF91CE` (7,587 bytes, hash
  `0xa6dce09e0e0f60ada761e3a626926fd56fe1537d49dbb6ce1801d62f9d12f4c6`), admin
  `0x79a49A6EDC7888632ED61B72A70D1Ce1CCa25e9c`, paused=false. WHYPE
  `0x5555555555555555555555555555555555555555`.
- **Bug path in deployed code:** call legacy with calldata
  `0xe413f48d` ++ `abi.encode(address(0),address(0),WHYPE,1_000_000_000_000_000_000,0)`.
  The function ignores caller/auth context, takes token at arg3 and amount at arg4, and calls
  `WHYPE.transfer(msg.sender, amount)`. `token=address(0)` reverts with custom error `0xfb7f5079`
  (negative control); real `WHYPE` with sufficient balance returns `0x`.
- **Live state read (block 54786042, hash `0x19e20b32c0fd25f153b81dc318cc64958005ed460bd5c71f4c89e2253882fef4`,
  timestamp 1798145193 = 2026-12-24T20:46:33Z):**
  - `WHYPE.balanceOf(0x909e...42FC)` = `1000000000000000000` raw (**1e18**).
  - `legacy.paused()` = false; legacy native balance = 0; `legacy.owner()` reverts (no owner);
    legacy has no proxy/upgrade.
  - `eth_call` from arbitrary `0x1111...1111` with the sweep calldata returns `0x` (success).
  - Fresh fork test (`evidence/fork_test.log`) PASS: attacker WHYPE delta `+1e18`, legacy balance
    becomes `0`; negative-control `token=0` reverts `0xfb7f5079`.
  - `eth_estimateGas` from arbitrary address = `0x96f6` = **38,646 gas**; gas price at pin =
    `0x5f5e100` = 100,000,000 wei (0.1 gwei) → **0.0000038646 HYPE** ≈ $0.00027.
- **Still vulnerable?** Yes: immutable legacy contract holds WHYPE, no pause/guard, exact
  selector still present, and the live call succeeds.

### Difference table (dossier vs live)

| Claim | Dossier | Live at block 54786042 | Reconciliation |
|---|---:|---:|---|
| Pinned block | 54,728,800 | 54,786,042 | ~57k blocks later; state unchanged |
| Legacy code size/hash | 3,768 B / 0x682b...a775 | 3,768 B / 0x682b...a775 | exact match |
| WHYPE held by 0x909e | 1e18 | 1e18 | unchanged; still unswept |
| WHYPE price | $69.094 (DefiLlama ts 1798090919) | $68.486 (DefiLlama), $68.863 (HyperCore best bid), $68.75 (LI.FI) | price moved ~-0.9% since dossier |
| Gas | 38,646 gas, ~$0.000267 | 38,646 gas at 0.1 gwei = $0.000266 | exact match |
| Gross value | $69.094 | 68.495179 USDC via HyperSwap fee-3000 quote ≈ **$68.48**; direct exit quote $68.1358 | dossier valued at earlier HYPE price; no exit costs |
| Other legacy routers | dust only | 0xd90a... and 0xEDD6... each hold 1 wei WHYPE; others 0 WHYPE/native | 1 wei WHYPE each (~$0.00000000000000007); negligible |
| Current proxy | 0.01 native HYPE + ~$0.0066 ERC20 dust; native not sweepable | proxy native = 0.01 HYPE (1e16 wei); WHYPE=0; `e413` token=0 reverts 0xfb7f5079 | native confirmed non-sweepable; dust tokens not re-enumerated |
| Net | $69.09 after gas, before exit | **$68.05 all-in from ETH treasury / $68.13 with gas pre-funded** | dossier omitted exit bridge fee (~$0.41) and gas-funding costs |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → HyperEVM:** live LI.FI/Relay quote (`evidence/lifi_quotes.json`): **0.001 ETH →
  0.021907930742781215 HYPE** on HyperEVM, ~2 s, from $1.5402 to $1.5062, fees $0.0278 (LI.FI
  fixed $0.0039 + relayer gas $0.0008 + relayer service $0.0231), Ethereum L1 gas ~$0.0401
  (131,581 gas). Fallback: Stargate/deBridge/Jumper or CEX withdrawal of HYPE to HyperEVM;
  alternatively Hyperliquid Bridge2 on Arbitrum `0x2df1c51e09aecf9cacb7bc98cb1742757f163df7`
  (min 5 USDC, $1 withdrawal/3-5 min) → HyperCore → HyperEVM via system address `0x2222...2222`
  for HYPE (or USDC system address), then HyperSwap USDC→HYPE. Gas token acquisition is covered
  by the 0.001 ETH → HYPE bridge (0.0219 HYPE arrives, sweep+unwrap spends only ~0.000007 HYPE).
- **HyperEVM → ETH:** after the sweep, unwrap WHYPE with `withdraw(uint256)` on
  `0x5555...5555` to native HYPE (gas ~35k HYPE ≈ $0.00024). Live LI.FI/Relay quote: **1 HYPE →
  0.044238303493660733 ETH** on Ethereum, ~5 s, min 0.044017111976192430 ETH, fees $0.4098
  (LI.FI $0.1719 + relayer gas $0.0090 + relayer service $0.2289), source gas $0.0014. With the
  gas-funding leftover included, 1.0219146 HYPE → 0.045209481851583609 ETH ($69.6316). Fallbacks:
  (a) HyperSwap V3 SwapRouter02 `0x6D99e7f6747AF2cDbB5164b6DD50e40D4fDe1e77`, fee-3000 pool
  `0xe712D505572b3f84C1B4deB99E1BeAb9dd0E23c9` (WHYPE/USDC): QuoterV2 `0x03A918...5C7C` returns
  **68,495,179 raw USDC = 68.495179 USDC** for 1 WHYPE at pin (pool reserves ~6,124 WHYPE /
  ~437,040 USDC), then CCTP V2 TokenMessengerV2 `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`
  (HyperEVM domain 19 → Arbitrum domain 3, native USDC `0xb883...630f` → `0xaf88...e5831`,
  ~18 min, LI.FI L1 quote 68,245,732 raw → 68,075,118 raw USDC fee $0.17); (b) HyperCore spot sell
  against live HYPE/USDC book (best bid 68.863, depth 19.6 HYPE at top bid) then withdraw via
  Bridge2 $1/3-5 min; (c) CEX withdrawal (confirm HyperEVM support).
- **Net repatriated value:** all-in from an empty Ethereum treasury: exit $69.6316 − entry cash
  $1.5402 − entry L1 gas $0.0401 − exploit gas $0.00027 − unwrap gas $0.00024 − exit source gas
  $0.0014 = **$68.0494**. With HYPE gas pre-funded: $68.1358 − $0.0003 − $0.00024 − $0.0014 =
  **$68.1339**.

## 3. Private mempool / front-running

HyperEVM has no documented Flashbots Protect, MEV Blocker, bloXroute, Merkle, Titan, or other
private EVM relay; transactions are submitted directly to the Hyperliquid sequencer via
`RPC_URL` (`https://rpc.hyperliquid.xyz/evm` in README), which orders by arrival. There is no
public mempool in the Ethereum sense, but the sweep is permissionless and visible after
submission, so a copycat can race the same call. Mitigation: single atomic full-balance sweep,
no pre-announcement, fresh direct RPC connection, adequate priority fee, preflight
`WHYPE.balanceOf(legacy) == 1e18` immediately before submission. Worst-case if front-run is gas
loss (~$0.00027) and loss of the WHYPE opportunity; funds already spent on gas bridge remain
recoverable.

## 4. Flashloan feasibility

Required principal is **zero**: the call spends WHYPE already held by the target contract and
pays it directly to `msg.sender`. Tested hypotheses:

1. **Atomic flashloan of required asset:** exact required amount = **0 WHYPE**; any nonzero loan
   is unnecessary and adds fee. Verified live lender: HyperLend Pool
   `0x00A89d7a5A02160f20150EbEA7a2b5E4879A1A8b` (Aave V3 fork), `FLASHLOAN_PREMIUM_TOTAL()` =
   `4` (4 bps = 0.04%) at pin; WHYPE available liquidity in hToken
   `0x0D745EAA9E70bb8B6e2a0317f85F1d536616bD34` = `327049895560742422761233` raw
   (327,049.9 WHYPE), pool contract direct balance 0. If one borrowed 1 WHYPE, fee =
   `0.0004 WHYPE` ≈ **$0.0275**, repayment **1.0004 WHYPE**; net profit would fall by $0.0275
   with zero benefit. Actual cost without flashloan is just gas $0.00027.
2. **Acquisition-only flashloan:** not applicable — no token acquisition; WHYPE is swept directly
   from `0x909e...`, not bought. (If exiting to ETH, the exit is a swap/bridge of received WHYPE;
   no upfront purchase.)
3. **LP/receipt/PT token flashloan:** not applicable — no LP position, receipt token, or PT is
   required or held by the legacy router.
4. **Flashloan + collateralized loop:** no loop; target holds 1 WHYPE once; no collateral or
   repeatable emission.
5. **Cross-chain / non-atomic variant:** not needed; exploit is one atomic HyperEVM transaction
   at any block; only funding/repatriation is cross-chain (§2).
6. **Final determination: unnecessary (capital is dust/zero principal).** Required principal = 0;
   only ~0.0000038646 HYPE ($0.00027) gas at pin; flashloans cannot pay gas and any fee reduces
   the net. This is an "unnecessary" determination backed by live provider liquidity/fee reads
   and exact repayment math, not an assumption.

## 5. Minimum capital and loopability

- **All-in minimum capital:** from an empty Ethereum treasury, **$1.5803** (0.001 ETH bridge
  amount $1.5402 + Ethereum L1 gas $0.0401) to fund HyperEVM HYPE; the leftover gas HYPE is swept
  back in the exit bridge. If HYPE gas is already present on HyperEVM, minimum capital is
  **$0.00027** (38,646 gas × 0.1 gwei = 3.8646e-6 HYPE). Both far below the $500 budget.
- **Fits $500?** Yes, with ~$498 headroom.
- **Loopability:** false. After one sweep the legacy router's WHYPE balance is 0; no regeneration.
  Other legacy holders have at most 1 wei WHYPE (0xd90a... and 0xEDD6...), and the proxy's 0.01
  native HYPE is not sweepable via `e413` (`token=0` reverts 0xfb7f5079). Binding constraint is
  one-time target balance, not capital.

## 6. Maximum profit and siblings

- **Optimized size / max extractable:** fixed 1 WHYPE balance; no size optimization possible.
  Gross live value $68.48–$68.75; max net with pre-funded gas **$68.1339** (Relay exit;
  HyperSwap+USDC path gives 68.495179 USDC ≈ $68.48 before CCTP bridge/gas). All-in from an empty
  treasury **$68.0494**.
- **Siblings table (`evidence/siblings_live.json` at pin):**

| Target | Chain | Address | WHYPE / native at pin | Extractable | Status / evidence |
|---|---|---|---:|---|---|
| Legacy ApStation router (PRIMARY) | HyperEVM | `0x909e24e764869839e0cA8328925562a6B8C742FC` | 1e18 WHYPE / 0 native | **$68.05–$68.13 net** | LIVE, e413 call succeeds, fork PASS |
| Current ApStation proxy | HyperEVM | `0x4f4b84b42059E8CaabB211Aa8F02A9cab53A6c4e` | 0 WHYPE / 0.01 native HYPE | 0 (native not sweepable; dust ~$0.0066 unverified) | e413 token=0 reverts 0xfb7f5079 |
| Legacy holder | HyperEVM | `0x0af8f00A6d9b2AE68025Ec8E10370919440629DE` | 0 WHYPE / 0 native | dust only | negligible |
| Legacy holder | HyperEVM | `0x16c0Baa8a2aA77fab8d0aeCe9B6947EE1b74B943` | 0 WHYPE / 0 native | ~$0.00054 dust | negligible |
| Legacy holder | HyperEVM | `0xd90a101a59D019dF2C8533EB889A20be6E49dAEc` | 1 wei WHYPE / 0 native | ~0 | 1 wei |
| Legacy holder | HyperEVM | `0xEDD66e33454c4E52DCDA21C8A107f4db07d36240` | 1 wei WHYPE / 0 native | ~0 | 1 wei |
| Legacy holder | HyperEVM | `0x6bb33723D185e8366F61D6FB9b6c11A861d1F34C` | 0 WHYPE / 0 native | dust only | negligible |
| Legacy holder | HyperEVM | `0x52bFBc812151c3EcB0cE307C1E78ff17d33d5803` | 0 WHYPE / 0 native | dust | WGC 0.01 no pair |

- **Duplicate/overlap check:** `evidence/duplicate_overlap_check.txt`; no other EX dossier or
  prior execution report targets EX-209/ApStation or `0x909e...`/`0x4f4b...`; only
  `pocs/INDEX.csv` and wave-29 results reference it. No overlap with EX-208/AKKA.
- **What caps total:** one-time 1 WHYPE balance; other contracts hold only dust / unsweepable
  native.

## 7. Timing, locks and maturity

No gate, epoch, oracle, keeper, or maturity. The call is permissionless and atomic now; target
has held the WHYPE since block 3,686,943 and through current block 54,786,042. Best window: now,
before any copycat. Maturity days = 0. Calendar: T0 preflight (chain 999 + balance 1e18) → T0
single sweep tx → T0 unwrap WHYPE to HYPE → T0+~2 s Relay exit to Ethereum ETH; fallback
HyperSwap + CCTP (~18 min) or HyperCore withdraw (~3-5 min). No lock >24 h.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy balance/behavior changed | L | H | Preflight `WHYPE.balanceOf(legacy)==1e18`, paused=false, eth_call; script aborts if changed | If already swept, tx reverts, gas-only loss |
| Smart contract: native proxy 0.01 HYPE wrongly counted | L | L | Excluded; token=0 reverts 0xfb7f5079; only 1 WHYPE counted | None |
| Market: HYPE price drop/slippage | M | M | 1 WHYPE is tiny vs HyperSwap pool (~6,124 WHYPE; quote 68.495 USDC) and Relay quote minOut 0.044017 ETH; sell immediately | Price could drop before exit; still far above $5 unless >93% crash |
| Execution: gas/RPC failure | L | L | 38,646 gas at 0.1 gwei = $0.00027; retry/alternate public RPC; adequate gas limit | Tiny gas loss |
| MEV/front-running/copycat race | M | H | Single atomic full-balance sweep; direct sequencer RPC; no pre-announcement; fresh nonce/priority fee; check balance immediately before | Another sweeper could win; loss = gas + opportunity |
| Bridge: Relay/LI.FI counterparty/delay | L | M | Quote minOut 0.044017 ETH; fallback HyperSwap→USDC→CCTP or HyperCore Bridge2 | Bridge delay/loss limited to 1 HYPE; fallback available |
| Bridge: HyperEVM no private relay/sequencer ordering | M | M | Submit directly to sequencer; atomic; monitor | Cannot eliminate sequencer ordering risk |
| Regulatory/legal/sanctions | L | L | Permissionless contract call; no KYC; comply with local law | Minimal |
| Counterparty/admin: legacy has no admin; proxy admin EOA only upgrades proxy not legacy | L | L | Legacy immutable; proxy upgrade cannot alter legacy code | None for legacy |

**Worst-case loss:** gas only ~$0.00027 if the sweep reverts/races; if the user also funds gas via
the 0.001 ETH bridge and the sweep is lost, ~$1.58 remains recoverable as ETH/HYPE on HyperEVM
minus ~$0.01–$0.05 bridge fees (not lost principal). No protocol lock.

## 9. Execution package

- `broadcast/Sweep.s.sol`: Foundry script with env-only `PRIVATE_KEY`/`RPC_URL`; checks chain 999
  and legacy balance exactly 1e18, calls `0xe413f48d(0,0,WHYPE,1e18,0)`, verifies recipient got
  1e18 and legacy balance is 0. Uses `vm.startBroadcast(pk)` for broadcast; `SIM_SENDER` for
  dry-run.
- `broadcast/unsigned_tx.json`: unsigned raw tx template (chainId 999, to legacy, data 0xe413f48d...,
  gas 38,646, gasPrice 100,000,000 wei, value 0; no signature).
- `broadcast/run.sh` + `broadcast/submit.sh`: dry-run default; broadcast requires
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env; never prints key.
- Exact commands:
  ```bash
  cd broadcast
  RPC_URL="https://rpc.hyperliquid.xyz/evm" ./run.sh --dry-run
  CONFIRM_BROADCAST=YES RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast
  ```
- Preflight: `cast chain-id` = 999; `cast call 0x5555... "balanceOf(address)(uint256)" 0x909e...`
  = `1000000000000000000`; `cast call 0x909e... "paused()(bool)"` = false; eth_call returns `0x`.
- Expected output: legacy router WHYPE 0; caller WHYPE +1e18.
- Abort: wrong chain, balance != 1e18, paused true, eth_call revert, or recipient balance not
  increased after call.
- Simulation evidence: `evidence/fork_test.log` (3 PASS, fresh pin 54786042),
  `evidence/broadcast_dryrun.log` (Foundry dry-run SIMULATION COMPLETE, not broadcast).
- Private-mempool submission: no private relay on HyperEVM; submit directly to sequencer RPC
  (single tx). See §3.
- Rollback/exit: single atomic call; if it reverts, no WHYPE moved, retry if needed. If it lands,
  unwrap WHYPE (`withdraw(1e18)`), then exit via Relay/LI.FI native HYPE→ETH (~5 s) or HyperSwap
  WHYPE→USDC + CCTP/ HyperCore Bridge2 fallback. No second-leg dependency for the sweep itself.

## 10. Verdict and reasoning

**GO (category `executable_within_budget`, confidence HIGH).** The legacy router still holds
1e18 WHYPE and the unguarded selector sweeps it atomically to any caller, proven by fresh
`eth_call` and Foundry fork at block 54786042. Live exit quote yields 0.044238303493660733 ETH
($68.1358); after exploit/unwrap/exit gas the pre-funded-gas net is **$68.13**, and after funding
gas from an empty Ethereum treasury via 0.001 ETH→HYPE the all-in net is **$68.05**. Minimum
capital ≈ **$1.58** (≤$500), one loop, no maturity, no flashloan needed (zero principal). Main
risk is front-running/race (mitigated by atomic direct-to-sequencer submission); fallback exits
verified on-chain. Residual caveat: HyperEVM has no private mempool, and the optional proxy dust
not re-enumerated is not counted in profit.

## 11. Evidence index

- `evidence/raw_live_state.json` — block header, code, code hashes, WHYPE balance, paused,
  eth_call success/failure, native balances, estimateGas at pin 54786042.
- `evidence/live_calldata_estimate.json` — exact sweep calldata, estimateGas 0x96f6 = 38,646,
  gas price 0x5f5e100 = 100,000,000 wei.
- `evidence/fork_test.log` + `evidence/fork_test_source.sol` — 3 PASS fork tests: sweep 1e18
  WHYPE, token=0 revert 0xfb7f5079, proxy/legacy native check; call gas 41,177.
- `evidence/broadcast_dryrun.log` — Foundry script dry-run (no broadcast).
- `evidence/calculations.json` — gross, gas, unwrap estimate, HyperSwap quote, LI.FI entry/exit
  and all-in arithmetic.
- `evidence/hyperswap_exit_quote.json` — QuoterV2/Factory/pool quotes at pin 54786042 (fee 3000
  output 68,495,179 raw USDC; pool balances).
- `evidence/lifi_quotes.json` — live LI.FI/Relay quotes for Ethereum→HyperEVM and HyperEVM→ETH,
  plus USDC polymer quote.
- `evidence/hypercore_hype_l2book.json` — live HyperCore HYPE/USDC orderbook (best bid 68.863).
- `evidence/flashloan_lender_hyperevm.json` — HyperLend Pool, FLASHLOAN_PREMIUM_TOTAL=4 bps,
  hToken WHYPE liquidity 327,049.9 WHYPE.
- `evidence/siblings_live.json` — WHYPE/native balances of all named legacy/proxy holders at pin.
- `evidence/dexscreener_whype.json` — WHYPE DEX pair/liquidity reference.
- `evidence/duplicate_overlap_check.txt` — no overlap with other EX dossiers/prior reports.
- **UNVERIFIED:** current proxy's ~$0.0066 ERC-20 dust (from dossier; only WHYPE/native re-read
  at pin; not counted in profit); unwrap gas 35,000 is a standard estimate (not fork-measured;
  impact < $0.0003); public HyperEVM sequencer has no documented private relay.
