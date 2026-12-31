# EX-212 — Blazpay DEX Aggregator — Base / Linea / Arbitrum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:15:11Z (Base pin 74764681; latest recheck 2026-12-24T20:45:41Z Base 74773830)
**Dossier:** `extractables/executable_now/EX-212-blazpay-dex-aggregator-relayer-dca-drains.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy unsigned `BlazpayRelayer` V0 arbitrary-call bug is still live on Base: `executeMetaTransactionSwap` lets any caller make the relayer call `token.transfer(attacker, balance)` and drain its 4 priced tokens (USDbC, DAI, WETH, BSHIB). A fresh fork at Base block 74764681 drains exactly those balances and swaps them via Uniswap V3 to **4,976,721 raw native USDC = $4.9757** (live USDC $0.9998). Base drain+swap gas is ~$0.0110; after Across Base→Ethereum fee **$0.0320** and gas-token funding (~$0.025) the all-in net to the ETH treasury is **$4.91** — below the $5 threshold.

The dossier's second drain (Arbitrum `DCAInvestmentV2` DepositOnly phantom refund, claimed ~$4.65) is **gone**: at fresh pin 536385433 all five tokens are 0, and mainnet transactions show public attacker `0xa954...` created positions 1–5 on 2026-12-24 ~13:53 UTC and immediately called `removePosition(1..5)` draining the ~$4.65. The bug remains in code for future deposits, but current extractable value is $0. Linea's active V0 sibling holds only 54,507 raw USDC ($0.0545), drains on fork, but gas ~$0.0138 and no economical bridge (Across `LOW_BRIDGE_LIQUIDITY`; minima exceed gross) → treasury value $0.

**NO-GO — `no_go`:** all-in ETH-treasury net **$4.91** (< $5); Base-only local net **$4.965** (also < $5). Even combined local pre-funded-gas value including Linea is only $5.005, not bridge-compliant, and Linea cannot be repatriated. Min capital consumed is ~$0.068 (fits $500), no lock, one-shot, not loopable.

## 1. Dossier re-derivation against live state

### 1.1 Code, addresses, pins

| Item | Dossier pin / claim | Live at fresh pin | Status |
|---|---|---|---|
| Base old V0 proxy | `0x10c112A6032dC97ec8854457FA3961D29dB2045A` (170 B) | same 170 B, proxy codehash `0xee8a1059...`; EIP-1967 impl slot = `0x61afa4d0...` | unchanged |
| Base impl | `0x61afa4d0ff8aaaa1139351795ded57c67bc036ad`, dossier says 5,973 B | **5,966 runtime bytes**, keccak codehash `0x1694db3ec60a9c8b4f0ac8c0752d07d7694d4b4443c0dafe5db0a2adde06c4b0` | dossier byte-count off by 7; code same/deployed verified |
| Base owner / pause | owner `0x5935...`, paused=false | owner `0x5935745431D1385ae1a9CE2644fb5f5d1f140459`, `paused=false`, `enableFees=false`, `inPercentFee=0`, `feeAmount=0` | live |
| Linea old V0 proxy/impl | `0x10c1...` / `0x6ce8ed27...` | proxy 170 B same slot; impl 5,966 B codehash `0xb9e6f1d9...`; owner same; `paused=false` | live |
| Arbitrum DCA proxy/impl | `0x998D4f9A...` / `0x930A2b7F...` (13,781 B) | same proxy/impl, codehash `0x38503bb1...`, owner `0x5935...`, `paused=false` | code live, balances 0 |
| Pins | Base 74515463 (06:24Z); Arbitrum 536198448 (06:01Z) | Base 74764681 hash `0x3883036e...3175b` (20:15:11Z); Arbitrum 536385433 hash `0xbbcd4e6d...0bd0` (20:15:10Z); Linea 32983272 hash `0xc086bf4f...152e3` (20:14:57Z) | fresh state |

### 1.2 Bug path in deployed code (verified source)

Etherscan-verified `BlazpayRelayer` source at Base impl `0x61afa...` (full file in `evidence/deployed_BlazpayRelayer.sol`, excerpt in `evidence/source_excerpts.txt`) shows:

```solidity
function executeMetaTransactionSwap(MetaTransaction memory _metaTx) public payable whenNotPaused() nonReentrant {
    bytes32 txHash = getTypedMessageHash(_metaTx); // keccak of user/target/keccak(data) only; no signature, no msg.sender bind
    require(!executedTransactions[txHash], "...");
    if (_metaTx.isNative == false) {
        IERC20(_metaTx.token).transferFrom(msg.sender, address(this), _metaTx.amount);
        IERC20(_metaTx.token).approve(_metaTx.spender, _metaTx.amount);
        if (inPercentFee != 0 && enableFees) IERC20(_metaTx.token).transferFrom(msg.sender, address(this), ...);
    }
    (bool success, bytes memory returnData) = _metaTx.targetContract.call{value: !enableFees ? _metaTx.nativeValue : msg.value - fee}(_metaTx.data);
    require(success, ...);
    executedTransactions[txHash] = true;
}
```

No signature/nonce/role/allowlist authenticates the caller; `_metaTx.user` is only hashed. With `msg.sender = attacker`, `amount = 0`, `token = targetToken`, `isNative = false`, `spender = attacker`, the relayer performs `transferFrom(attacker, relayer, 0)` (succeeds for 0) and then makes an arbitrary call as itself: `token.transfer(attacker, token.balanceOf(relayer))`. `_whenNotPaused` is the only gate and is `false`. `enableFees=false` so fee branch skipped.

Arbitrum `DCAInvestmentV2` verified source (13,781 B, full file `evidence/deployed_BlazpayDcaV2.sol`) confirms `CreatePositionDepositOnly` only checks `allowance(msg.sender, this) >= amount + feeDepositOnly` and saves a `DepositOnly` position without transferring tokens; `removePosition` computes `returnAmount = amount * (frequency - processed) / frequency` and does `IERC20(fromToken).transfer(msg.sender, returnAmount)` without limiting to actual deposits. The bug is still in code, but there are no vault balances now.

### 1.3 Live state reads (raw hex in `evidence/raw_rpc_reads.json`; decimals in `evidence/calculations.json`)

- Base old relayer balances at 74764681 (unchanged at 74773830): USDbC `2,823,172` raw; DAI `1,704,985,051,328,794,766`; WETH `289,000,000,000,000`; BSHIB `5,511,389,513,056,188,086,058`; native 0; owner/paused as above.
- Linea old relayer USDC `54,507` raw (6d); owner/paused unchanged; native 0.
- Arbitrum DCA: USDC/USDT0/W/BOOP/ARB balances all `0`; native `1,022,048,974,649,932` wei (0.001022 ETH, not reachable by ERC-20 branch). Owner `0x5935...`, paused=false, impl unchanged.
- Base extra tokens: SWOL 200e18 (UniV3 1% WETH/SWOL pool has 0.01697 WETH vs 1.807e27 SWOL ⇒ ~$0.000003 for 200 SWOL), ACHIVX 100 (no pool), spam 1-unit tokens unpriced. Stale TOSHI approval: user `0xA5132E21898d16afEabE6DA9FE98373bA5eCD585` balance `24.426815574122854344` TOSHI, allowance `6.106704e18` to old relayer, price ~$0.0000684 → max $0.00042. Negligible.
- Other active legacy V0 proxies have 0 native and 0 tested canonical balances: Optimism (block 161272587), Polygon zkEVM (33391890), Metis (23591924), Mantle (105006820), Scroll (37158823), Avalanche (104005857), Fantom (124503983). BSC V0 paused=true (native 0, WBNB 0.002617), Arbitrum V0 paused=true, Polygon POLYV0 paused=true (native 15.9211511 POL + WPOL 3.644086 — not extractable while paused).

### 1.4 Difference table: dossier claim vs live observation

| Item | Dossier said (pins Base 74515463 / Arb 536198448) | Live observation (Base 74764681 / Arb 536385433 / Linea 32983272) | Difference |
|---|---|---|---|
| Base old relayer balances | USDbC 2,823,172; DAI 1,704,985,051,328,794,766; WETH 289,000,000,000,000; BSHIB 5,511,389,513,056,188,086,058 | identical at fresh pin and latest recheck | no change |
| Base gross USD | ~$4.983177 | fork exit 4,976,721 raw USDC × $0.99979965 = **$4.975724**; mark-to-market ~$4.9807 | exit fees/slippage/different price snapshot; net lower |
| Base bytecode size | 5,973 B | **5,966 B** runtime, codehash `0x1694db3e...` | dossier size error (7 B), code hash/deployed behavior unchanged |
| Arbitrum DCA balances | USDC 1,307,789; USDT0 3,138,403; W 33,524,328,923,411,905,782; BOOP 100e18; ARB 1,008,371,850,000,000 (~$4.6517 gross) | **all 0** at 536385433 and recheck 536391672; public txs `0x0f78...` etc at blocks 536301541..650 drained to `0xa954...`; create txs at 536301533..645 | **dossier stale: public drain already happened 2026-12-24 ~13:53Z; value now $0** |
| DCA code/pause | v2.1 impl, paused=false, fee 0 | impl/proxy/slot same, owner same, paused=false; balances 0 | code bug persists only for future deposits; no current value |
| Linea V0 | holds 0.054507 USDC, not fork-tested | USDC 54,507 raw; owner/paused unchanged; fresh fork drain PASS (callGas 135,552); local net $0.0407; no economical bridge | fork-confirmed; treasury value $0 |
| Combined net | ~$9.54 (both chains) | all-in ETH-treasury **$4.91** (Base only; DCA $0; Linea $0 treasury) | **-$4.63; dossier wrong due to DCA drain + bridge/all-in costs** |
| Other chains | Base/Linea active; BSC/Arb/Polygon paused; others 0 | verified paused states and fresh balances on 7 active chains; Fantom/Avax token list scanned 0 | consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live Across API quotes saved in `evidence/bridge_quotes.json`.

- **ETH → Base (gas token):** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; asset ETH/WETH; live quote for 0.001 ETH: fee `1,976,151,764,489` wei (`0.000001976 ETH ≈ $0.00304`), output `0.000998023848235511` ETH; `minDeposit=325,194,791,680,216` wei (`0.000325 ETH ≈ $0.50`, accepted at min only if enough for fees, excess arrives as Base ETH and is recoverable); estimated fill 2 s; `isAmountTooLow=false`. Switch to `TARGET_CHAIN=linea` requires a Linea gas bridge (not economic for $0.0545). Fallbacks: Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH` (L1 gas + several minutes), Coinbase ETH withdrawal on Base (KYC/withdrawal fee), Relay/LI.FI.
- **Base → ETH (repatriation):** drained tokens → Uniswap V3 SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481` → native Base USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` exact fork output **4,976,721 raw** → Across Base SpokePool `0x09aea4...` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, asset USDC (`0x8335...` → `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`). Live quote at 4,976,721 raw: fee **31,966 raw = $0.031966 (0.642%)**, output **4,944,755 raw**, fill ~7 s, minDeposit 500,116 raw. Fallbacks: CCTP v2 native USDC burn/mint (Ethereum destination gas ~$0.017, fee UNVERIFIED), Coinbase Base USDC deposit → Ethereum withdrawal (KYC/min), Stargate/LI.FI.
- **All-in net repatriated:** 4,976,721 raw × $0.9998 = $4.975724 − Base gas $0.010993 (L2 1,186,977 gas × 6,001,504 wei = $0.0109725 + L1 fee 13,193,282,063 wei = $0.0000203) = $4.964731; after Across fee output $4.943764 = $4.932772; minus ETH→Base funding fee $0.003044, estimated Ethereum funding-deposit gas (~120k × 0.1136 gwei = $0.021003) and Base USDC deposit gas (~120k × 6,001,504 wei = $0.001109) = **$4.907615 ≈ $4.91**. If the user already holds Base ETH and ignores funding gas, net is $4.933; still < $5. Linea 54,507 raw USDC: Across returns `LOW_BRIDGE_LIQUIDITY`; minimum/fee > gross → treasury $0.

## 3. Private mempool / front-running

- **Base (EVM):** OP-stack L2 with a centralized Coinbase sequencer and **no public p2p mempool**; transactions sent to the sequencer RPC (`https://mainnet.base.org`) or an own node are ordered FIFO; there is no permissionless Flashbots Protect / MEV Blocker / Titan / Merkle builder relay on Base at this pin. Private route if available: bloXroute Cloud API `base_private_tx` (Authorization header / prepaid subscription) or your own sequencer-forwarding RPC; otherwise direct-to-sequencer submission is the private-ish path. Linea and Arbitrum use centralized sequencers with no public mempool; use own/private RPC.
- **Copycat analysis:** calldata is public if leaked; any observer can call `executeMetaTransactionSwap` with `user=their address`, same target token, `data=transfer(theirAddress,balance)` and steal the sweep before inclusion (the `executedTransactions` hash includes `_metaTx.user`, so each attacker gets a distinct hash). Mitigation: batch all 4 Base sweeps into one atomic transaction (or use a contract wrapper) and/or submit privately; after tokens land in your EOA they are safe (no allowance/contract control). Worst-case front-run loss = gas spent (~$0.011 Base), no principal.
- **Submission command:** `RPC_URL=<Base private/own RPC> PRIVATE_RPC_URL=<private RPC> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast` (the script reads `PRIVATE_KEY` from env; no key on CLI). Never submit to a public third-party RPC you do not trust without bundling, and never use a public Ethereum mempool for the bridge funding tx if avoidable (different chain; Ethereum tx cost small).

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset:** **unnecessary**. The sweep requires **0 token principal** — only the relayer's own balances are moved and `transferFrom(attacker,relayer,0)` succeeds with no allowance; the only capital is gas (~0.00000713 ETH ≈ $0.011 Base; ~0.000008986 ETH ≈ $0.0138 Linea). Provider checks at pin (raw in `evidence/flashloan_liquidity.json`): Base Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`, premium `5` (5 bps), USDC aToken `0x4e65fE4DbA92790696d040ac24Aa414708F5c0AB` holds 24,161,468.91 USDC, USDbC aToken holds 54,090.13 USDbC, WETH aToken holds 18,701.35 WETH; Base Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds 52,026.23 USDC / 1,296.74 USDbC / 1,232.34 DAI / 21.35 WETH at 0 fee; Arbitrum Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` premium 5 bps, USDC aToken holds 19,888,858.40 USDC, USDT0 9,675,133.31, ARB 17,173,802.64; Arbitrum Balancer holds 6,899.97 USDC / 67,983.10 USDT0 at 0 fee. Borrowing e.g. $4.98 USDC from Aave would cost 0.05% = $0.00249 and must be repaid — strictly value-destructive; Balancer 0 fee still adds calls/gas but no benefit since no asset is needed.
- **2) Acquisition-only flashloan:** not applicable — no token needs to be acquired; the target balances are already inside the relayer.
- **3) LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token participates in the path; profit tokens are plain ERC-20s drained and swapped to USDC.
- **4) Flashloan + collateralized loop:** not applicable — no collateral/debt position or loop; one-shot fixed balances; after drain relayer balances 0.
- **5) Cross-chain / non-atomic variant:** path is atomic on Base (four independent transactions, no lock/time gate; can batch). Arbitrum DCA sibling was non-atomic create+remove but same block sequence, now drained. Linea same single-tx path. No non-atomic lock.
- **Final determination: unnecessary (capital is dust: 0 token principal; ~$0.011 Base gas / ~$0.014 Linea gas).** Feasible lenders exist and were read live, but a flashloan only adds fee/repayment complexity and cannot increase the drained balance.

## 5. Minimum capital and loopability

- **All-in minimum capital:** no token principal; Base gas 1,186,977 gas × 6,001,504 wei = 0.000007124 ETH + L1 data fee 0.0000000132 ETH = **$0.01099**; ETH→Base funding fee **$0.00304**; Across USDC fee **$0.0320**; estimated Ethereum funding tx gas **$0.0210**; Base USDC bridge tx gas **$0.0011**; total consumed **$0.0681** (`min_capital_usd` 0.068). If the user already holds Base ETH, consumed cost is ~$0.044. Working float for the minimum Across ETH deposit is 0.000325 ETH (~$0.50, arrives as Base ETH and remains recoverable). This fits the **$500 budget** with >7,000× headroom, but profit is below threshold.
- **Loopability:** **not loopable (loops = 0)**. Binding constraint is the fixed relayer balance; after one sweep each of the 4 tokens is 0 and `executedTransactions` marks each call hash; no repeat until someone sends new tokens. Profit per pass = $4.91 all-in; cumulative = $4.91; decay = 100% after pass; stop condition = relayer balances 0. Linea is one-shot $0.0545 gross/$0.0407 local, no bridge; DCA sibling has 0 and can only be re-armed by future user deposits (monitor only, not current value).

## 6. Maximum profit and siblings

- **Optimized size / current-state cap:** fixed by balances. Base fork exact swaps: USDbC→USDC 2,822,181 + DAI→USDC 1,702,226 + WETH→USDC 442,030 + BSHIB→USDC 10,284 = **4,976,721 raw USDC** = $4.975724. Mark-to-market of drained balances at DeFiLlama prices (USDbC $0.999797, DAI $1.000092, WETH $1541.41, BSHIB $0.0000018624) = $4.9807; fork DEX exit loses $0.0039 in pool fees/slippage. Alternate fee tiers/route changes <$0.003. After Base gas $0.010993 and Across fee 31,966 raw ($0.0320) and funding costs $0.0252: **max all-in net = $4.9076 ≈ $4.91**; Base local net $4.9647; Linea local net $0.0407 trapped (Across `LOW_BRIDGE_LIQUIDITY`); TOSHI allowance $0.00042, SWOL ~$0.000003. Theoretical combined local on-chain (pre-funded gas, ignoring bridge) = $5.0054, only $0.005 over $5 and not ETH-treasury compliant.
- **Caps:** relayer balances (Base), not DEX liquidity (pools deep); bridge/exit fees and ETH gas funding push net below $5.

| Sibling target | Chain | Address | TVL / balance | Est. extractable net | Status / evidence |
|---|---|---|---|---|---|
| Base legacy BlazpayRelayer V0 | Base | `0x10c112...` / proxy impl `0x61afa...` | 4 priced tokens $4.98 gross | $4.91 all-in to ETH treasury | **Live & fork-proven**; source bug present; `evidence/fork_tests.log` |
| Linea legacy V0 | Linea | `0x10c112...` / impl `0x6ce8...` | 54,507 raw USDC ($0.0545) | $0 treasury (local $0.0407 trapped) | Live, fork-proven; bridge too expensive; `evidence/fork_tests.log` |
| Arbitrum DCAInvestmentV2 | Arbitrum | `0x998D4f9A...` / impl `0x930A2b7F...` | 0 tokens, 0.001022 ETH (not reachable) | $0 | **Publicly drained** via removePosition 1..5 txs at 536301541..650; `evidence/dca_public_exploit.json` |
| Polygon old POLYV0 | Polygon | `0xdddd393a...` / impl `0x194faf...` | native 15.9211511 POL + WPOL 3.644086 (paused=true) | $0 | paused; `paused()`=1; cannot call |
| BSC old V0 / Arbitrum old V0 | BSC/Arbitrum | `0x10c112...` | WBNB 0.002617 (BSC), 0 tokens (Arb), both paused=true | $0 | paused; fresh reads |
| Active V0 proxies Optimism/Polygon zkEVM/Metis/Mantle/Scroll/Avalanche/Fantom | 7 chains | `0x10c112...` | native 0, tested canonical tokens 0 | $0 | fresh scan; owner `0x5935...`, paused=false |
| Current v2/v2.1 relayer family (24 chains), V1 signer family (4 chains), Autopilot vaults, BLAZ token | multi | dossier addresses table | owner/executor balances, EIP-712 signature gate | $0 | sourced/negative review; no unprivileged path found |
| Duplicate/overlap check | all 223 | `pocs/INDEX.csv`, `execution-campaign/reports/` | only EX-212 matches Blazpay/addresses | — | no overlap with EX-01..EX-223 or prior reports |

## 7. Timing, locks and maturity

- **Gate:** none for the Base sweep — permissionless single tx per token immediately; no oracle/epoch/victim/keeper/role. `paused=false`, `enableFees=false`. Using a single bundled tx or 4 txs is fine.
- **Locks:** none (>24h or any). `maturity_days=0`; high-value tokens already in relayer; one-shot.
- **Dated calendar (UTC):** T0 = 2026-12-24T20:45Z (latest verify, Base 74773830 / Linea 32983463, balances unchanged) → within ~1–5 min submit Base sweeps privately/atomically → approve/swap to USDC (same block or next, ~5 s) → Across USDC Base→Ethereum (~7 s fill) → funds on Ethereum; no maturity/exit queue. Linea sweep optional (separate chain) but value stuck; do not bridge. DCA sibling already drained 13:53Z; no scheduled deposits.
- **How to be first:** no victim action; risk is competing copycats seeing calldata. Use atomic/private submission; the next observer cannot undo an already-landed transfer.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: relayer upgraded/paused/fees enabled between preflight and tx | L | M | Preflight verifies block.chainid, code, EIP-1967 impl slot, owner, paused=false, enableFees=false; simulates at latest; abort on mismatch | Small timing window; tx reverts gas only (~$0.011) |
| Smart contract: `executedTransactions` hash already used or relayer partially drained | M | L | Script skips zero balances and asserts exact deltas; abort if all zero; dynamic balance read before transfer | If prior tx used same user/hash with same data? New attacker address + fresh data yields unique hash; zero balance handled |
| Market/liquidity exit: DEX slippage/fees, price move, BSHIB illiquidity | L | L | Fork-proven Uniswap V3 routes with deep pools; exact output 4,976,721 USDC; amountOutMinimum in execution; BSHIB pool only $10.7k but order $0.01 | <$0.004 slippage/fee; price move of ETH/USDC on $4.98 <$0.01 |
| Execution: gas spike / L1 data fee / RPC failure / nonce | L | L | Base gas price 6.0 gwei wei-scale (0.006 gwei), total cost $0.011; retry safe; 4 txs can be replaced/bundled | Slight gas overspend; no principal |
| MEV/front-run/copycat sees calldata and drains relayer first | M | M | Batch all 4 sweeps in 1 tx or private/own-node/sequencer RPC; copycat still needs separate tx; worst case gas only | Lost opportunity (~$4.98 gross) if front-run; no principal loss |
| Bridge: Across quote changes, fill delay, contract risk, ETH funding min | M | M | Live quote fee $0.032; min deposit 0.000325 ETH; fallback CCTP/Coinbase/Stargate; small amount; only deposit after sweep | Fee may vary $0.03-0.056; could push net lower; no fund loss if bridge fails (deposit reverts) |
| Regulatory/legal: token/MEV/exploit legal risk, sanctions, KYC on CEX fallback | M | M | Self-custody, lawful venue/jurisdiction, no CEX needed on primary path; not legal advice | Regulatory change could chill execution; exploit is public unprivileged bug |
| Counterparty/admin: owner upgrader can pause/upgrade/withdraw anytime; Safe/Relay dependencies | L | M | Preflight checks; transact promptly; Base V0 owner `0x5935...`; no off-chain signer needed | Owner could sweep/pause before tx; gas-only loss |
| Token behavior: rebasing/blacklist/fee-on-transfer token; BSHIB token quirks | L | L | Only verified standard tokens; script asserts exact delta; fork proves transfer; zero-value spam ignored | None for listed tokens |
| Worst-case loss (gas/fees; no principal): Base 4 tx gas/l1 ~$0.011 + failed bridge attempts + funding fee ~$0.003; if bridging across, up to $0.50 float delayed | M | L | Small bounded amounts, confirmations, fallbacks; never use flashloan/leverage | Max realized loss ~$0.07 gas/fees; opportunity lost if front-run |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/script/DrainBase.s.sol`, `broadcast/script/DrainLinea.s.sol`, `broadcast/test/Ex212Fork.t.sol`; vendored `broadcast/lib/forge-std/` (unlisted).
- **Env vars (names only):** `RPC_URL` (Base or Linea per `TARGET_CHAIN`), `TARGET_CHAIN=base|linea`, optional `PRIVATE_KEY` (required for broadcast only; read by script from env), optional `PRIVATE_RPC_URL`, optional `ATTACKER_ADDRESS`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212`.
- **Commands (copy-pasteable):**
  ```bash
  cd execution-campaign/reports/EX-212-blazpay-dex-aggregator-relayer-dca-drains/broadcast
  ./run.sh                                        # dry-run, no key/no broadcast
  forge test --match-path test/Ex212Fork.t.sol -vv # fork proof: 3/3 pass at pins
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast
  ```
- **Preflight checks:** chain id, relayer code, EIP-1967 impl == expected, owner, paused=false, enableFees=false; prints balances; aborts if all zero. Script asserts chain id, impl, paused, enableFees, delta, relayer emptied.
- **Expected output:** dry-run `DRY-RUN complete`, 4 tokens `attacker_delta` = balance, relayer after 0; see `evidence/dryrun_base.log`; fork log `evidence/fork_tests.log` (3 passed; Base total USDC out 4,976,721).
- **Private-mempool submission command:** `PRIVATE_RPC_URL=<own/private Base RPC> RPC_URL=<Base read RPC> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast` (Base sequencer; no public p2p mempool; never expose key on CLI).
- **Rollback/exit plan:** if a sweep fails, remaining tokens stay in relayer (retry); if front-run, abort and lose only gas. After sweep, approve SwapRouter02, swap with quote-derived minimum; if swap fails tokens remain in your EOA; retry via alternate pool. Then bridge via Across; if bridge fails, retry or use CCTP/CEX fallback.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive numbers: Base fork exit $4.9757 gross; Base gas $0.0110; Across fee $0.0320; ETH funding fee $0.0030 + estimated Ethereum/Base funding gas $0.0221 → all-in ETH-treasury **$4.91** (< $5). Locally on Base net $4.9647 (< $5). Linea only $0.0545 gross, unrepatriable; Arbitrum DCA sibling $0 (publicly drained).
- **What would change the verdict:** Base relayer receives ≥$0.10 more value, or a cheaper/repatriable path makes all-in net ≥$5, or Arbitrum DCA receives new token deposits and a fresh exploit is timed before others. Combined local pre-funded-gas $5.005 is borderline and non-treasury; if the user already has gas on both chains and accepts holding USDC locally (not ETH treasury), net local is ~$5.006 — but WAVE2 mandates bridge/funding cost accounting and Linea cannot be bridged economically, so verdict remains NO-GO.
- **Residual caveats:** exact Ethereum deposit gas for Across funding is an estimate (120k @0.1136 gwei = $0.021); even setting it to 0 leaves $4.930 < $5. Dossier bytecode-size error (5,973 vs 5,966) and stale Arbitrum DCA value; historical fork at old pins unavailable on public archives (current-pin fork + mainnet tx receipts used).

## 11. Evidence index

- `evidence/raw_rpc_reads.json` — raw eth_getBlockByNumber/code/storage/balance/owner/paused reads at Base 74764681, Linea 32983272, Arbitrum 536385433.
- `evidence/pins.json` — fresh pins, dossier pins, latest recheck.
- `evidence/fork_tests.log` — Foundry fork test PASS (Base drain+exit 4,976,721 USDC; Linea 54,507; Arb DCA zero negative control).
- `evidence/dryrun_base.log`, `evidence/dryrun_linea.log` — guarded dry-run script logs (no signing/broadcast).
- `evidence/calculations.json`, `evidence/calculations.md` — exact gas/L1/bridge/DEX arithmetic.
- `evidence/bridge_quotes.json` — live Across quotes (Base USDC→ETH, ETH→Base, Linea failure).
- `evidence/token_prices.json` — DeFiLlama prices/timestamps.
- `evidence/flashloan_liquidity.json` — Aave V3 Base/Arbitrum and Balancer Vault live liquidity/fee reads.
- `evidence/dca_public_exploit.json` — 5 create tx + 5 remove tx receipts + DCA logs proving public drain.
- `evidence/siblings_scan.json` — sibling/chain scans and duplicate check.
- `evidence/deployed_BlazpayRelayer.sol`, `evidence/deployed_BlazpayDcaV2.sol`, `evidence/source_excerpts.txt` — verified source code.
- `evidence/negative_controls.txt`, `evidence/unverified.json` — negative controls & UNVERIFIED items.
- **UNVERIFIED:** historical fork at dossier pin on Arbitrum/Linea public archive unavailable (missing trie node) — current-pin fork + mainnet tx receipts used; Ethereum deposit gas estimate for funding bridge (~$0.021) not signed-simulated; outcome robust.
