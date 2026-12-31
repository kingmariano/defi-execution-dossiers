# EX-237 — Superswap Ink DEX Aggregator — Ink

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:11:31Z (Ink block 65094680)
**Dossier:** `extractables/executable_now/EX-237-superswap-ink-legacy-portal-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Two legacy SuperSwapPortal bugs were real: unauthenticated `handleV3AcrossMessage` WETH sweep
on `0x8763...`/`0x8af18...` and empty-`originData` `sendSwapRequest` spending portal ETH into
an Across deposit on `0x51d3...`. At fresh Ink block **65094680** the dossier's primary value
is **gone**: `0x8763` WETH balance is **0** (drained at block 64914940 by tx
`0x474fb869...` via Multicall3; `0x8af18` was already drained at 64914522; `0x839072` also
went to 0 after the dossier pin). The only remaining live extractable value is `0x51d3`'s
native ETH **69,858,300,865,675 wei = 0.0000698583 ETH ≈ $0.1071** (at live Chainlink
ETH/USD $1,532.958), turned into an Across SpokePool deposit claim on Base — and the Across
API rejects that amount as `AMOUNT_TOO_LOW` for both Ethereum and Base destinations. Gross
remaining cap is **$0.1071**, 46.7× below the $5 GO floor; expected net after Ink gas and
minimal repatriation is ~**$0.091**. `0x6b2d`'s 0.001999 WETH (~$3.06) is a proven negative
control (handler never transfers WETH); `0xC8e4`'s 0.000001998 ETH is owner-only. No loop or
stream. **NO-GO — primary drained, remaining value dust.**

## 1. Dossier re-derivation against live state

- **Protocol / chain:** SuperSwap Ink DEX aggregator on Ink (chain id `57073`, OP Stack L2).
  Legacy portals: `0x8763Be3Fb81DBA2e6773Ca7447d94AdB23161E6e` (runtime 10,632 B; sha256
  `0x9dfb2124...e902`; keccak `0xa5af922e...9149`), `0x51d3f0ecd9fd194eB3cF3aB177241AfEcE4d5494`
  (runtime 11,576 B; keccak `0x07191294...ef7a`, selector `0x541eaae3` 4-arg
  `sendSwapRequest(address,uint256,bytes,tuple)`), `0x8aF18b5B4d31D2479d5dB70CbEa34c788BdBC505`
  (10,313 B), `0x6B2D07A679eCCE149917Aa48a8B378c6FB2fA0ba` (7,062 B), `0x839072F2...9E4`
  (5,643 B), `0xC8e4f0F2...863f` (12,103 B). Across SpokePool on Ink:
  `0xeF684C38F94F48775959ECf2012D7E864ffb9dd4`; WETH `0x4200000000000000000000000000000000000006`.
- **Fresh pin:** Ink block **65094680**, hash
  `0xadeaa17dba64d23309c587ba433e3162d0c379257b2309462cdd638ca701f3da`, timestamp
  `1798593091` (2026-12-30T01:11:31Z), base fee `983,655` wei; `eth_gasPrice` = `2,109,244` wei.
  Dossier pin was 64914560 (2026-12-27T23:09:31Z).
- **Bug 1 — unauthenticated `handleV3AcrossMessage`:** `0x8763`/`0x8af18` legacy portal
  parses packed `WETH || recipient` and calls `IERC20(WETH).safeTransfer(recipient, amount)`
  with no `msg.sender == spokePoolAddress` check. Fresh fork at the dossier pin (64914560)
  proves the drain works (`999,681,582,479,183` wei WETH); at fresh pin (65094680) the
  balance is **0** and replay reverts. Raw state: WETH balance at block 64914560 =
  `999681582479183`, at 64914939 = `999681582479183`, at 64914940 = **0**. Drain tx:
  `0x474fb8692671f082c628449213ac45c36e544c33185e60fc406522b6daf8e249` from
  `0xd96aa3fd76a0ead56303594de6cceac96c035b9f` to Multicall3
  `0xca11bde05977b3631167028862be2a173976ca11` (status 1; third batched call targets `0x8763`
  with selector `0x3a5be8cb` and amount `0x38d34819cb74f`; WETH Transfer log from `0x8763` to
  the caller for `999,681,582,479,183`). `0x8af18` drain tx
  `0x963e865b71bcbb673cb85d11b96ad43b5a4bc53fead98c965a808eef717d6109` at block 64914522
  (WETH Transfer log `999,685,837,086,943`).
- **Bug 2 — empty-`originData` `sendSwapRequest`:** at fresh pin `0x51d3` still holds
  `69,858,300,865,675` wei native ETH. Fresh fork test calls
  `sendSwapRequest(address(0), 0, "", data)` with `msg.value=0`; portal spends its own ETH
  into Across SpokePool `deposit`, portal balance → 0, SpokePool WETH balance increases by
  exactly `69,858,300,865,675` wei (logs: SpokePool WETH before `19384576016617216195`,
  after `19384645874918081870`). `handleV3AcrossMessage` on `0x51d3` (and `0x839072`,
  `0xC8e4`) has `require(msg.sender == spokePoolAddress)` so the WETH/ETH sweep is not open
  there.
- **Other live balances:** `0x6B2D...` holds `1,999,474,424,265,647` wei WETH but fresh fork
  confirms `handleV3AcrossMessage` pays the caller 0 and leaves WETH unchanged (handler has
  no WETH transfer; forwards native ETH only, contract has 0 ETH). `0xC8e4...` holds
  `1,998,345,352,106` wei ETH, owner-only/auth. `0x839072` WETH is 0 now (was
  `369,340,324,318,649` at dossier pin). All 54 creator-deployed contracts were scanned
  (`evidence/live_holdings_54.json`): 12 have nonzero holdings, of which 10 have 1 wei WETH
  dust, leaving only the above.
- **Dossier difference table (full JSON in `evidence/dossier_vs_live.json`):**

| Item | Dossier | Live at block 65094680 | Reconciliation |
|---|---|---|---|
| `0x8763` WETH | 999,681,582,479,183 wei (~$1.58) | **0** | drained at block 64914940 tx `0x474fb869...`; primary claim false now |
| `0x8af18` WETH | 999,685,837,086,943 pre-drain block 64914521; drained 64914522 | 0 | matches dossier history |
| `0x51d3` native ETH | 69,858,300,865,675 (~$0.11) | 69,858,300,865,675 (~$0.1071) | unchanged; ETH price fell from ~$1,582 to $1,532.96 |
| `0x839072` WETH | 369,340,324,318,649 (~$0.58) at 64914560 | **0** | moved out after dossier pin; not extractable |
| `0x6b2d` WETH | 1,999,474,424,265,647 non-drainable control | same; fork proves attacker gain 0 | unchanged |
| net USD | primary ~$1.58 + secondary ~$0.11 ≈ $1.69 | primary $0; secondary gross $0.1071, expected net ~$0.091, max upper bound $0.1071 | dossier overstated current accessible value ~16×; both below $5 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ink (funding / gas):** Across V3 SpokePool, Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Ink SpokePool
  `0xeF684C38F94F48775959ECf2012D7E864ffb9dd4`. Live API quote (2026-12-30 ~03:20Z) for
  `0.001 ETH`: total relay fee `488,442,601,513` wei (~$0.00075), output
  `999,511,557,398,487` wei, ~2 s; min deposit `323,283,526,118,076` wei (~$0.495); ETH is
  Ink native gas, so this funds both gas and any call value. Fallback: official Ink OP Stack
  bridge/Portal (7-day challenge; exact portal address lookup UNVERIFIED) or CEX ETH
  withdrawal (KYC/fee).
- **Ink → Ethereum (repatriation):** Across V3 SpokePool Ink → Ethereum. Live quote for
  `0.0005 ETH`: fee `8,353,308,562,259` wei (~$0.0128), output `491,646,691,437,741` wei.
  **The live extractable amount `69,858,300,865,675` wei is rejected**:
  `{"type":"AcrossApiError","code":"AMOUNT_TOO_LOW","status":400,"message":"Sent amount is too low relative to fees"}`.
  Destination Base for the `0x51d3` deposit claim is also rejected (`AMOUNT_TOO_LOW`).
  Fallback: official OP Stack withdrawal (L1 prove/finalize ~200k gas at 0.045 gwei mainnet
  base fee plus L2 gas ≈ $0.015; 7-day delay), hold on Base/Ink, or CEX (fixed fee > $0.107).
- **Destination of live path:** `0x51d3` calls Ink SpokePool `deposit` with
  `destinationChainId=8453`, `inputToken=outputToken=WETH`, `depositor=recipient=attacker`,
  `inputAmount=outputAmount=69,858,300,865,675`. No relayer fill is quoted; the attacker gets
  only an Across deposit claim (face 0.0000698583 WETH on Base) and would need self-fill/refund
  or a relayer, with fixed costs approaching the face value. Gross cap remains $0.1071.
- **Net value after all costs:** gross $0.10709 − Ink gas $0.00036 − minimal repatriation
  estimate $0.0147 − inbound Across fee ~$0.00075 ≈ **$0.091**; even ignoring every bridge
  cost the ceiling is $0.1071, still 46.7× below $5.

## 3. Private mempool / front-running

Ink is an OP Stack L2 with a centralized sequencer and no public pending-transaction mempool;
there is no documented Flashbots Protect / MEV Blocker endpoint for Ink. Submit via the Ink
RPC (`https://rpc-qnd.inkonchain.com`, `https://rpc-gel.inkonchain.com`) or your own node;
no private relay exists/needed. The 0x51d3 call is a single atomic transaction; a copycat can
call the same public function first, but the prize is $0.107 dust and worst-case loss is only
Ink gas (~$0.00036). Do not expose keys; no approval/allowance is involved.

## 4. Flashloan feasibility

Details in `evidence/flashloan.json`.

1. **Atomic flashloan of required asset:** required principal is **0 wei** — the portal spends
   its own 69,858,300,865,675 wei ETH. Caller sends `msg.value=0` and only pays Ink gas
   (~111,978 gas × 2,109,244 wei = 0.00000023618 ETH = $0.000362). No Ink Aave/Balancer lender
   was verified; even if one existed, a flashloan of 0 principal cannot help and flash
   callback gas would exceed the gas cost. **Unnecessary / not applicable.**
2. **Acquisition-only flashloan:** no token/position acquisition; direct calldata call.
3. **LP / receipt / PT token flashloan:** no LP, receipt, or PT token involved.
4. **Flashloan + collateralized loop:** no loop or collateral; single call moves the portal
   balance into an Across deposit claim.
5. **Cross-chain / non-atomic substitute:** exploit itself is atomic on Ink; only claim
   realization is cross-chain and uneconomic at this size.
6. **Final determination:** **unnecessary** — zero principal, only $0.00036 Ink gas.
   `flashloan_feasible=false`, `flashloan_provider` records none/unnecessary, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain caller needs only Ink gas ~$0.000362. From the
  Ethereum treasury, the Across inbound minimum ticket is `323,283,526,118,076` wei
  (~$0.4955) plus ~$0.007 L1 deposit gas → **~$0.503**; the ticket is mostly returned, so
  minimum wallet capital is ~$0.50 (if already holding Ink ETH, ~$0.0004). Fits $500.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). `0x51d3` balance becomes
  0 after one call; no epoch/reward/stream/accrual exists. `0x8763` is already 0; `0x6b2d` is
  non-drainable; `0xC8e4` is owner-only. Nothing repeats or compounds.

## 6. Maximum profit and siblings

- **Target cap:** the only live extractable amount is 69,858,300,865,675 wei ETH; at live
  Chainlink ETH/USD $1,532.95800914 (Base feed at pin) that is **$0.10709** gross;
  expected net after costs ~$0.091. There is no size optimization — balance is fixed dust.
- **Siblings (`evidence/siblings.json`):**
  - Ink `0x8763`: 0 WETH (drained block 64914940); `0x8af18`: 0; `0x839072`: 0 WETH now;
  - Ink `0x6b2d`: 1,999,474,424,265,647 wei WETH (~$3.06) but fresh fork proves handler pays
    caller 0; even if hypothetically drainable, 0.001999 WETH + 0.0000698 ETH ≈ $3.17 < $5;
  - Ink `0xC8e4`: 1,998,345,352,106 wei native ETH (~$0.003), authenticated/owner-only;
  - All 54 Ink creator contracts scanned; remaining 12 nonzero holdings are 1 wei WETH each;
  - Known SuperSwap deployments on Ethereum, Optimism, Arbitrum, Base and BSC (routers v2,
    portal v2, portal_b, v1 routers, helper) all hold **0 native ETH / 0-1 wei WETH**; no
    cross-chain legacy value found;
  - Current v2 Ink portal `0x92E8...` has 0 ETH/WETH; its empty-originData/inputAmount=0
    behavior cannot extract value (no balance, no token pull, msg.value=0).
  - Total accessible live value ≤ **$0.107**.
- **Duplicate/overlap check:** grep of all 416 rows in `pocs/INDEX.csv` and all prior
  EX-01..EX-223 reports found only the current EX-237 dossier referencing SuperSwap / these
  addresses; no other report duplicates this target. Related batch overlap candidates
  (EX-400/401 vs EX-51; EX-371 vs EX-150) are unrelated.

## 7. Timing, locks and maturity

No lock, epoch, oracle, keeper or privileged trigger. The 0x51d3 path is permissionless and
immediate (single call; `quoteTimestamp`/`fillDeadline` set from `block.timestamp` at call).
`0x8763` path is dead (balance 0). No >24h lock; maturity_days=0, maturity_date="". Dated
calendar: T0 2026-12-30T01:11Z fresh pin → call possible next Ink block (if desired, no
profit) → deposit exists on Base; no profitable exit/maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: portal code changed/upgraded | L | L | Preflight codehash `0xa5af...`/`0x0719...`; fresh fork executes deployed bytecode | Low |
| Market: ETH price move | L | L | $0.107 gross at $1,532.96; even doubling price <$0.22 << $5 | None material |
| Exit liquidity/realization: Across rejects tiny amount, no relayer | H | H | Verified live `AMOUNT_TOO_LOW` for destination 1 and Base; fallback official bridge/CEX fixed fees ≥ value; gross cap already <$5 | High but decisive NO-GO |
| Primary already drained / copycat | H | H | `0x8763` balance 0 verified at fresh pin and drain tx decoded; 0x51d3 atomic; worst-case gas $0.00036 | High |
| Execution: gas/nonce/RPC/key failure | L | L | Ink gas ~$0.00036; dry-run default; key only from env; chain-id preflight | Low |
| MEV/front-running | L | L | Ink no public mempool; single atomic call; dust value | Low |
| Bridge/funding: Across min ticket $0.50, failure/delay | M | L | Live quote minDeposit 323,283,526,118,076 wei; fallback official 7-day bridge/CEX; not profitable regardless | Medium |
| Regulatory/legal | L | L | Permissionless public DeFi call, no KYC/mixing | Low |
| Counterparty/admin: portal owner/SpokePool | L | L | No owner role needed for 0x51d3; owner cannot alter SpokePool behaviour except upgrade; balance/state preflight | Low |
| Token behavior: WETH wrap on deposit | L | L | Standard OP WETH; fresh fork shows SpokePool WETH delta equals portal ETH | Low |
| **Worst-case loss including gas/bridge** | L | L | Call reverts or succeeds for <$0.11 gross; lost gas ~$0.00036; optional bridge ticket ~$0.50 returned minus ~$0.002 fee; no principal/lock | Low |

## 9. Execution package

- `broadcast/script/EX237Drain.s.sol` — Foundry script; reads `PRIVATE_KEY`/`RPC_URL` from
  env; `DRY_RUN` default true; `ATTACK_PATH=51d3` default live path, `8763` historical path;
  broadcast requires `CONFIRM_BROADCAST=YES_DRAIN_EX237` and
  `ACKNOWLEDGE_NO_GO=YES_ACCEPT_SUB5_DUST` and uses `vm.startBroadcast(pk)/stopBroadcast()`.
- `broadcast/run.sh` — chain-id/codehash/balance preflights; dry-run default; broadcast
  requires confirmations; prints NO-GO warning.
- `broadcast/submit.sh` — publishes an already-signed raw tx from env; never signs; requires
  confirmations.
- `broadcast/unsigned_tx.json` — signed-ready template for `0x51d3` (placeholder attacker
  `0x...bEEF`, pinned timestamps/amount must be refreshed) and historical `0x8763` template
  (now reverts/zero).
- `broadcast/test/EX237FreshPin.t.sol` — 5 fork tests covering fresh 0x8763 drained, fresh
  0x51d3 deposit, 0x6b2d negative control, historical dossier-pin 0x8763, pre-drain 0x8af18.
- `broadcast/README.md` — exact commands, env names, addresses, explorer links, expected
  output, abort conditions, private-mempool and bridge/rollback guidance.

Copy-paste dry-run:
```bash
cd broadcast
RPC_URL="https://rpc-qnd.inkonchain.com" ./run.sh --dry-run
# expected: PORTAL_8763_WETH_wei=0; PORTAL_51D3_ETH_wei=69858300865675;
# 0x51d3 native ETH 69858300865675 -> 0; SpokePool WETH +69858300865675; NO-GO dust.
```
Broadcast (NOT recommended, NO-GO dust):
```bash
export PRIVATE_KEY="<your-key>"
export RPC_URL="https://rpc-qnd.inkonchain.com"
export CONFIRM_BROADCAST="YES_DRAIN_EX237"
export ACKNOWLEDGE_NO_GO="YES_ACCEPT_SUB5_DUST"
./run.sh --broadcast
```
Rollback: call is atomic; if it reverts only Ink gas (~$0.00036) is lost; no approvals or
principal; `0x8763` cannot be broadcast now (zero balance). Do not bridge $0.50 to chase $0.11.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers: (1) primary value at `0x8763` is already
zero — drained at Ink block 64914940 by tx `0x474fb869...`, 380 blocks after the dossier pin;
(2) the only remaining live path `0x51d3` yields at most 69,858,300,865,675 wei ETH =
**$0.10709** gross (expected net ~$0.091), 46.7× below the $5 floor, and Across rejects the
amount as `AMOUNT_TOO_LOW` for both Base and Ethereum destinations; (3) `0x6b2d`'s ~$3.06
WETH is a fork-proven non-drainable negative control and even if included would total <$5;
(4) no loop/maturity/stream exists. Confidence HIGH because live state, deployed code,
fresh/historical fork tests, primary drain tx and live bridge rejections are all verified.
What would flip: a legacy portal receives >~0.0033 ETH (~$5) of exploitable value (e.g., a
new legacy deployment or a refill of an authless handler) OR Across/another bridge starts
accepting the tiny claim at near-zero cost with a real exit; `0x8763`-style unauthenticated
portal refilled above ~$5.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw Ink RPC calls at block 65094680 (block header, WETH/ETH
  balances, SpokePool balance, gas price, code hashes/sizes/selectors).
- `evidence/live_holdings_54.json` — ETH/WETH balance scan of all 54 creator contracts.
- `evidence/portal_8763_runtime.hex`, `evidence/portal_51d3_runtime.hex` — raw bytecode.
- `evidence/drain_history.json` — raw block/tx/receipt/Transfer logs for `0x8763` drain
  block 64914940 (tx `0x474fb869...` via Multicall3) and `0x8af18` drain block 64914522;
  WETH balance by block proving 0 at fresh pin.
- `evidence/fork_test.log` — 5/5 PASS fresh/historical/negative-control fork tests.
- `evidence/dossier_vs_live.json` — dossier reconciliation.
- `evidence/calculations.json` — gross, Ink gas, repatriation estimate, net, caps.
- `evidence/flashloan.json` — all flashloan hypotheses (zero principal; unnecessary).
- `evidence/siblings.json` — 54 Ink contracts + cross-chain deployment scan.
- `evidence/bridge_quotes.json` — raw Across quotes (ETH→Ink 0.001 ETH; Ink→ETH 0.0005/0.001
  ETH; rejected 69,858,300,865,675 wei to ETH and Base), code presence, ETH price feed.
- `evidence/broadcast_dryrun.log` — `./run.sh --dry-run` output at pin (no broadcast).

**UNVERIFIED blockers:** official Ink OP Stack withdrawal portal address was not fetched live
(fallback route only; not decisive because gross <$0.11 and Across live quote rejects it);
Across API quotes are time-sensitive. No sign/broadcast/transfer was performed.
