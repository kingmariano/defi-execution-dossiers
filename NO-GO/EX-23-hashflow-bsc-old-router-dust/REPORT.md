# EX-23 — Hashflow — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:45:15Z / BSC block `140739112` (hash `0xcc800521…d2d911`; latest recheck block `140741150`)
**Dossier:** `extractables/executable_now/EX-23-hashflow-bsc-old-router-dust.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live: three residual BUSD/USDT approvals to the immutable
  deprecated Hashflow V0 router `0x375E05F6…B071` were re-read unchanged at BSC block
  `140739112`; a fresh fork test drains them with a helper contract and no role/capital.
- Gross is **$0.100274** (`0.078559730484853209 BUSD` + `0.021812066293846564 USDT` at
  fresh CoinGecko prices BUSD $0.998949 / USDT $0.999286), **on-chain net after gas is
  $0.0854** (measured gas) / **$0.0837** (conservative gas). This matches the dossier's
  ~$0.085 net.
- **NO-GO** under the campaign rule: `profit < $5`, no loop, and the cross-chain
  round-trip cannot economically repatriate $0.10 — live deBridge quotes cost ~$0.489
  round-trip (ETH→BSC 1 USDC → 0.717391; BSC→ETH 1 USDC → 0.793850), and a 0.1
  USDT/BUSD BSC→ETH quote is rejected as below taker operating cost. All-in treasury net
  is about **-$0.455**.
- All-in minimum on-chain capital is only gas (~$0.0165); the blocker is economics and
  repatriation, not reachability.

## 1. Dossier re-derivation against live state

### Protocol, chain, contract and code

- Protocol: Hashflow deprecated V0 router family (not the active V2 Router/Factory/Pool).
- Chain: BNB Smart Chain, chain id `56`, BSC block `140739112` = `0x8638228`
  (`2026-12-22T00:45:15Z`), rechecked at latest block `140741150`.
- Vulnerable contract: `0x375E05F6e12028e933ce598Ad1BEd7f1194aB071`.
  - Runtime bytes = **12,580** (`cast code` length 25,163 hex chars).
  - Runtime code hash = `0xd9d407ddf87ae49e0d15c57a670819c37c08ecfa9f6e50607fcf0cfed088d9a6`
    (unchanged from dossier; `evidence/bsc_live_reads.json`).
  - Native BNB balance = `0` (no value sitting in router; the drain is of ERC-20
    allowances).
- Same immutable bytecode is live at Ethereum `0x79cdFd7Bc46D577b95ed92bcdc8abAba1844Af0c`,
  Arbitrum `0x36c543B8bb76b330ecB66A13c1C1377f889f1919`, Avalanche
  `0x43B4bf8758CAE65E6b8242D2669E0E5E20Ff693A`, Polygon
  `0xACfaAa9Da11e66a8Cc8AF8E3D844673968FFf63f` (all four re-read at fresh blocks;
  `evidence/siblings.json`).

### Bug path in deployed bytecode/behavior

The old router selector `0x0031b016` accepts a custom `0x200`-byte payload. On call it:

1. executes `token.transferFrom(victim, recipient, amount)` spending the victim's
   existing `victim → router` allowance (the payload's `recipient` is attacker-chosen);
2. calls `recipient.tradeLz(...)` (`0x2068dd30`).

A direct EOA call reverts at step 2 because the EOA has no callback code (fresh negative
control, `evidence/fresh_bsc_negative.log`: direct EOA call `success=false`, victim
balance untouched). An unprivileged helper contract whose `fallback()` returns a 32-byte
non-zero word accepts the callback, receives the tokens, and can be swept by the deployer.
No owner/signature/whitelist/protocol role is checked.

### Live state read (pinned block 140739112)

Raw `eth_call` results in `evidence/bsc_live_reads.json`:

| Victim | Token | Balance (wei) | Allowance to router (wei) | Status |
|---|---|---:|---:|---|
| `0xCaA6FC52ef7B8Ad621823c4188c676974AfeC5CB` | BUSD `0xe9e7CEA3…Dd56` | `78,459,730,484,853,209` | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,320,680,582,642,973,642,743` | unchanged |
| `0xC670D73B27537F2aa8Ad823D413A7BA7E8015C38` | USDT `0x55d39832…7955` | `21,812,066,293,846,564` | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,376,236,596,245,108,935,260` | unchanged |
| `0x061F7BFeA41bF6c4Db938f090Be9354901C704FD` | BUSD `0xe9e7CEA3…Dd56` | `100,000,000,000,000` | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,210,346,492,241,254,408,879` | unchanged |

Fresh fork replay at block `140739112` (`evidence/fresh_bsc_drain.log`,
`evidence/BscDrainFork.t.sol`):

```
[PASS] test_drainBscFundedAllowancesViaHelper() (gas: 753436)
  victim BUSD_1 before 78459730484853209
  victim USDT before 21812066293846564
  victim BUSD_2 before 100000000000000
  total gas deploy+3 drains+2 sweeps 674778
  BUSD drained 78559730484853209
  USDT drained 21812066293846564
```

The built `broadcast/` Foundry script was also dry-run on a fresh fork through
`submit.sh` (`evidence/submit_dryrun.log`) and drained the same exact amounts.

### Is the bug still present / reachable / upgraded or guarded?

Yes. The router bytecode is unchanged (immutable, no proxy/admin), all three balances
and allowances are live at the pin and at latest recheck `140741150`, and no pause/guard
exists on selector `0x0031b016`. The only liveness risk is a victim revoking/transferring
their balance before inclusion. The old router is deprecated but still callable.

### Difference table — dossier vs fresh live state

| Item | Dossier claim | Fresh observation | Difference |
|---|---|---|---|
| Router code hash / size | `0xd9d407…d9a6`, 12,580 bytes | same at BSC block `140739112` and 4 sibling chains | none |
| Pinned state | BSC `140643990`, recheck `140644433` | fresh BSC `140739112`, recheck `140741150` | state unchanged; same three balances/allowances |
| Gross USD | $0.09991392 at BUSD $0.99432 / USDT $0.999465 / BNB $438.60 | **$0.10027366** at BUSD $0.998949 / USDT $0.999286 / BNB $440.70 | +$0.00036 (price only) |
| Gas | 674,778 gas, $0.014798 | 674,778 execution gas; conservative 753,436 | gas same; net **$0.08540** measured / **$0.08367** conservative |
| On-chain net | $0.085116 | **$0.08540** | +$0.00028 |
| Bridge/repatriation | Not priced; dossier labels dust but still `EXTRACTABLE` | Round-trip bridge alone ~**$0.489**; 0.1 USDT/BUSD bridge quote rejected; all-in treasury net ~**-$0.455** | dossier omitted treasury bridge cost; decisive for NO-GO |
| Approval scan | Partial BSC scan `16,748,904..40,034,773`; later blocks not enumerated | Later range `40,034,773..140,741,150` **not enumerable** with available public RPCs (archive/global-log restrictions); the three known approvals verified live | additional residual approvals `UNVERIFIED`; does not change verdict for known $0.085, but max could be higher if many unseen funded approvals exist |
| Profit rule | Classified `EXTRACTABLE` despite ~$0.085 | Campaign rule: profit < $5 → **NO-GO** | classification changed to `no_go` |
| PoC harness | `wave_7/work/hashflow/fuzz/test/BscDrain.t.sol` | fresh copy + negative control at `140739112` | reproducible |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → BSC (gas token BNB + optional USDC):**

- Route: **deBridge DLN** (Ethereum chain 1 → BSC chain 56), asset USDC
  (`0xA0b8…eB48` → BSC USDC `0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d`) then swap a
  small slice to BNB on PancakeSwap, or bridge native BNB. Exact live quote
  (`evidence/bridge_quotes.json`): **1.000000 USDC ETH → 0.717391 BSC USDC**, i.e.
  **$0.2826 fee**, `approximateFulfillmentDelay = 3` seconds. A 5 USDC quote gives
  4.713196 USDC (**$0.2868 fee**).
- Fallbacks: CEX withdrawal to BSC (KYC; BNB withdrawal network fee/minimum typically
  ≥$0.10–$1, still larger than profit), Stargate V2/cBridge BSC (if liquidity), or an
  already-funded BSC hot wallet (then only $0.0165 gas is needed).
- Gas token acquisition priced in: BNB gas at 0.05 gwei for ~720k gas =
  `0.000036 BNB` = **$0.0159**; small swap/bridge overhead dominates.

**BSC → ETH (profit repatriation):**

- Route: swap BUSD/USDT → USDC on PancakeSwap (BSC gas ~$0.02–0.05 + small pool fee)
  then bridge USDC BSC→Ethereum via **deBridge DLN**. Exact live quote:
  **1.000000 USDC BSC → 0.793850 ETH USDC** (**$0.2062 fee**, delay 12 s).
- Direct BUSD/USDT BSC→ETH quote for `0.1` tokens returned
  `"Given amount of input asset is too small to cover operational costs of Takers"` —
  the profit itself is below the bridge's minimum economic size.
- Fallbacks: another bridge (Stargate/cBridge/Symbiosis/Wormhole if supported) or CEX
  deposit (minimum/withdrawal fee > $0.10 and KYC). None improves a $0.10 gross.

**Net repatriated value:** gross $0.100274 − on-chain gas $0.0159 − round-trip bridge
fees ~$0.489 − BSC swap/ETH gas ~$0.05 ≈ **-$0.455**. The profit asset cannot be
repatriated economically from the ETH treasury; this alone is a NO-GO/heavy discount.

## 3. Private mempool / front-running

- BSC has a public mempool. The exploit transaction contains the victim addresses,
  token addresses and `0x0031b016` payload; a searcher who sees it pending can substitute
  their own helper recipient and outbid gas, stealing the same approvals. Because the
  call is permissionless and atomic, copycat stealing is technically possible.
- **Recommended private route:** **bloXroute BSC private transactions / Protect** or the
  **48Club** BSC validator private endpoint, configured via `PRIVATE_RPC_URL` in
  `broadcast/submit.sh`; submission command:
  `PRIVATE_RPC_URL="<BSC_PRIVATE_RPC_URL>" RPC_URL="<BSC_RPC_URL>" PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES ./submit.sh --broadcast`.
  `forge script` uses that endpoint for `--broadcast`; no public mempool propagation.
- Copycat/front-run analysis: a searcher would need to observe the pending tx (private
  route prevents that), read three victim/token pairs, and deploy/route a callback helper
  in time. Expected value ~$0.085 means rational MEV competition is negligible, but the
  risk is not zero; private submission is still specified. At current gas 0.05 gwei and
  value 1e-9 BNB, a failed/revoked approval loses only ~$0.016 gas.

## 4. Flashloan feasibility

- **Unnecessary (capital is dust/none).** Required principal = 0; only BNB gas
  (~$0.0165) and a tiny helper deployment are needed. There is no asset to flash borrow.
- Atomic flash loan hypothesis: no lender needed; if one were used, fee > $0 and the
  attack cannot improve on zero principal. BSC lenders (Venus, PancakeSwap V3, Uniswap V3
  BSC, DODO) are irrelevant; exact fee math: any fee > $0 makes a $0.085 gross smaller.
- Acquisition-only flash loan: unnecessary; no token acquisition is required.
- LP/receipt/PT token flash loan: not applicable; no LP/receipt token is involved.
- Collateralized loop: not applicable; no collateral, no loop, no recurring profit.
- Non-atomic substitute: none needed. The only recurring vector would be new approvals
  to the old router, which are not controlled by the attacker.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal `$0`, gas `~$0.0159` on BSC (plus helper
  deployment intrinsic gas; measured total 674,778 execution gas, conservative 753,436
  including test overhead; at 0.05 gwei = `0.00003374–0.00003767 BNB` = `$0.01487–$0.01660`).
  From the ETH treasury, a one-way bridge/CEX/gas-token setup floor is ~$0.50–$1.00, so
  practical all-in capital is ~**$1.02** if starting from ETH; on-chain floor **$0.0166**.
- **Fits $500?** Yes trivially (only gas), but the **on-chain net $0.085** is far below
  the $5 threshold, and treasury all-in net is negative (~-$0.455).
- **Loopability:** **not loopable.** Each victim approval is one-time; after the three
  transfers the balances are zero and approvals remain infinite but worthless. There is
  no profit per loop, no compounding, no decay curve; stop condition is immediately after
  the three drains. The only theoretical extension is discovering additional unseen
  approvals (see §6); that requires an archive log scan not possible with current RPCs.

## 6. Maximum profit and siblings

- **Live-liquidity-capped max:** the three verified live approvals yield exactly
  78,559,730,484,853,209 wei BUSD + 21,812,066,293,846,564 wei USDT. There is no pool
  or liquidity constraint because these are direct `transferFrom` allowances against
  victim balances, not AMM swaps. Gross $0.100274; on-chain net $0.08540 (measured gas)
  / $0.08367 (conservative gas); all-in treasury net ~-$0.455. No larger withdrawal is
  possible from the three verified victims.
- **Unverified additional residual approvals:** the dossier scanned only BSC blocks
  `16,748,904..40,034,773` (57,753 Approval logs; 991 token-owner pairs; 335 nonzero).
  Blocks `40,034,773..140,741,150` were **not enumerated** in this pass: publicnode
  rejects archive/global `eth_getLogs`, Etherscan V2 free tier does not cover BSC,
  NodeReal quota is exhausted, and DRPC/1RPC cap ranges at 100/50 blocks. Therefore the
  existence of additional funded approvals is **UNVERIFIED**. For context, the router
  was deprecated after the public June-2023 exploit (block ~29M) and the later scan
  window is mostly post-deprecation, so such approvals are expected to be rare/zero;
  any unseen dust would need ~1,500 average-size approvals to cross $5.
- **Sibling table (same immutable bytecode, all five chains):**

| Target | Chain | Address | TVL/live residual | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Hashflow V0 router | BSC (56) | `0x375E05F6…B071` | 3 live approvals; 0.07856 BUSD + 0.02181 USDT | **$0.100 gross / $0.085 on-chain net** | verified live, fork-drained | `bsc_live_reads.json`, `fresh_bsc_drain.log` |
| Hashflow V0 router | Ethereum (1) | `0x79cdFd7B…Af0c` | native balance 0; approvals not enumerated | UNVERIFIED (historical June-2023 exploit drained/revoked) | codehash identical | `siblings.json` |
| Hashflow V0 router | Arbitrum (42161) | `0x36c543B8…1919` | native balance 0; approvals not enumerated | UNVERIFIED | codehash identical | `siblings.json` |
| Hashflow V0 router | Avalanche (43114) | `0x43B4bf87…693A` | native balance 0; approvals not enumerated | UNVERIFIED | codehash identical | `siblings.json` |
| Hashflow V0 router | Polygon (137) | `0xACfaAa9D…f63f` | native balance 0; approvals not enumerated | UNVERIFIED | codehash identical | `siblings.json` |

- **Duplicate/overlap check:** grep of `extractables/` and `execution-campaign/` finds
  only EX-23 mentioning Hashflow or these addresses. No other EX dossier/report overlaps.
- **What caps total:** known victim balances ($0.100 gross), bridge/taker minimum
  (~$0.2–$0.5 one-way minimum economic size), and the campaign $5 profit rule.

## 7. Timing, locks and maturity

- **No time lock, epoch, oracle, keeper or victim action** is required. The path is
  permissionless and atomic per victim; the only timing condition is acting before a
  victim revokes/transfers (state has been static across dossier pin `140643990` and
  fresh recheck `140741150`).
- **Best execution window:** any BSC block while gas ≤0.25 gwei and the three balances
  remain; current gas 0.05 gwei. There is no future gate to wait for.
- **Maturity:** none (`0` days). No dated calendar beyond immediate execution:
  T0 = deploy helper + 3 drains + 2 sweeps (2–6 BSC txs, <10 s), then bridge/swap out
  (blocked economically). No way to shorten/ bypass anything because there is no lock.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router works, helper callback | L | L | Verified bytecode hash + fork drain + negative control | L |
| Smart contract: victim revokes/transfers before inclusion | L | H (loss of dust) | Preflight allowance/balance checks; private submission; act immediately | L |
| Market: BUSD/USDT/BNB price move | L | L | Profit only $0.10; no capital at risk beyond gas | L |
| Execution: gas spike >0.3 gwei | M | M (turns net negative) | `submit.sh` aborts above 0.25 gwei; use private endpoint | L |
| Execution: RPC error/nonce/key handling | L | L | Dry-run, chain check, no key in files; single-key env | L |
| MEV/front-running: copycat substitutes recipient | L | M (steals ~$0.085) | bloXroute BSC Protect / 48Club private endpoint; negligible value | L |
| Bridge: ETH↔BSC fees/minimums | **H** | **H** (kills all profit) | Quote before; fallback CEX/other bridge; not economically viable at $0.10 | **H** |
| Regulatory/legal: token/approval dust, sanctions | L | L | Permissionless on-chain call; no KYC; no securities sale | L |
| Counterparty: deprecated router, immutable | L | L | Code immutable; no admin; no dependency | L |

- **Worst-case loss including gas/bridge:** on-chain failed/revoked attempt loses only
  gas ~**$0.016**; if funding from ETH treasury and attempting a $0.1 repatriation, bridge
  and swap costs ~**$0.50–$1.00** are lost/stranded, so worst-case treasury loss
  ≈ **$0.5–$1.0** (plus gas), with no upside <$0.1. Token/approval risk capped by zero
  principal.

## 9. Execution package

- Files:
  - `broadcast/README.md` — exact commands, env names, addresses, expected output, abort
    conditions, explorer/bridge/private-mempool route.
  - `broadcast/submit.sh` — chain-id check (56), router codehash check, balance/allowance
    preflight, gas-price ceiling, dry-run default, `CONFIRM_BROADCAST=YES` +
    `ACKNOWLEDGE_DUST_NO_GO=YES` broadcast gate.
  - `broadcast/script/Drain.s.sol` — Foundry script; dry-run uses prank on fork;
    broadcast uses `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))` with chain/codehash/
    allowance assertions.
  - `broadcast/foundry.toml`, `broadcast/unsigned_tx.json` (unsigned helper creation
    bytecode + call templates), vendored `broadcast/lib/forge-std/` (not listed in
    `verdict.json`).
- Exact commands: see `broadcast/README.md`; dry-run:
  `RPC_URL="<BSC_RPC_URL>" ./submit.sh`; broadcast guarded by
  `CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES ./submit.sh --broadcast`.
  Env names only: `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `ATTACKER_ADDRESS`,
  `CONFIRM_BROADCAST`, `ACKNOWLEDGE_DUST_NO_GO`.
- Preflight/expected/abort: as README §Expected output / §Abort conditions. Dry-run
  evidence `evidence/submit_dryrun.log` (ran successfully on fork; no tx sent).
- Private-mempool command: set `PRIVATE_RPC_URL` to bloXroute BSC Protect / 48Club
  endpoint and use `./submit.sh --broadcast`.
- Rollback: deployment/helper failure leaves no tokens moved; if helper holds drained
  tokens, call `sweep` immediately (helper has no auth; anyone can sweep if left funded).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

Decisive facts at pinned BSC block `140739112`:

1. The bug is live and reproducible (fresh fork drain: `78,559,730,484,853,209` wei BUSD
   + `21,812,066,293,846,564` wei USDT; gross **$0.100274**, on-chain net **$0.0854**).
2. Profit is **$0.085**, far below the campaign's **$5** threshold, and the path is
   one-shot/non-loopable (no recurring income, no principal).
3. The profit asset cannot be repatriated economically: deBridge round-trip quote costs
   **~$0.489** and rejects a 0.1 USDT/BUSD exit as below taker operating cost; all-in
   ETH-treasury net is **~-$0.455**.
4. **What would flip it:** an archive log enumeration finding many additional funded
   approvals to this router across BSC (or another chain) such that total on-chain net
   exceeds $5 (or >$0.5 if a single bridge exit is amortized across a batch); or a
   sponsor/CEX accepting sub-$0.5 transfers at zero cost. Absent that, no rational
   execution from the ETH treasury.

Parent caveats: `UNVERIFIED` later-block approval scan (public RPC limits); `UNVERIFIED`
other-chain approvals; the three known victims are exactly verified live at block
`140739112`.

## 11. Evidence index

- `evidence/bsc_live_reads.json` — raw BSC RPC: block `140739112` header, chain id 56,
  gas price, router code/balance, raw `eth_call` balanceOf/allowance at block
  `140739112`, recheck at `140741150`.
- `evidence/fresh_bsc_drain.log` — fresh Foundry fork test PASS at block `140739112`
  (`BscDrainTest`, gas 753,436 test / 674,778 measured, exact drained amounts).
- `evidence/fresh_bsc_negative.log` — negative control: direct EOA tuple call reverts
  (`directEOA call success false`), victim unchanged.
- `evidence/BscDrainFork.t.sol`, `evidence/NegativeControl.t.sol` — harness sources.
- `evidence/submit_dryrun.log` — `broadcast/submit.sh` dry-run fork simulation output.
- `evidence/economics.json` — exact fresh price/gas/gross/net/bridge arithmetic.
- `evidence/bridge_quotes.json` — raw deBridge DLN quotes (ETH→BSC / BSC→ETH;
  0.1 USDT/BUSD rejection; delays/fees).
- `evidence/siblings.json` — five-chain identical code hashes/blocks/native balances and
  UNVERIFIED approval-scan status.
- **UNVERIFIED blockers:** (a) BSC Approval logs `40,034,773..140,741,150` not
  enumerated — public RPCs reject archive/global log queries, Etherscan V2 free BSC
  unsupported, NodeReal quota exhausted, DRPC cap 100 blocks; (b) other four chains'
  residual approvals not enumerated for the same RPC reason; (c) all three listed
  approvals verified live at pin/recheck.
