# EX-329 — Worldle — World Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T03:00:37Z / World Chain block **39631999**
**Dossier:** `extractables/executable_now/EX-329-worldle-permit2-join-mismatch.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`Royale.joinWithPermit` and `Duel.joinWithPermit` delegate to Permit2 SignatureTransfer but then
call `_join` with a **caller-supplied token** and `permit.permitted.amount` while ignoring
`transferDetails.requestedAmount` and `transferDetails.to`. With `requestedAmount=0` a zero-value
permit creates an unbacked game with `resolver=attacker`, and the attacker self-signs `resolve` to
drain the contract's token balance. The bug is **live and fork-proven** at fresh World Chain block
**39631999** (Royale 7 WLD + 156 DLY + 66 airdropped ERC20s; Duel 22 airdropped ERC20s, 0 WLD/0 DLY).
But the total realizable value across **all** 68 held ERC20s is only **$2.15 gross / ~$2.10 net**
(7 WLD ≈ $1.67; ORB ≈ $0.35; ORO ≈ $0.03; UNO manipulated mark capped to $0.018 real USDC; DLY
only a dust pair). This is **below the $5 GO threshold** by ~$2.90, with no time-accruing
permissionless stream. **NO-GO (`no_go`)** on economics; the bug is real and would flip if Royale/
Duel accumulate ≥~21 WLD or ≥$5 of liquid tokens and those deposits are not swept first.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Worldle, World Chain (chain id 480). Deployer
  `0xbdf4dab6e1eb99cfc1472d953a6394495ce22a2d`; 4 target contracts, no factory/other chains.
- **Verified code at fresh pin 39631999** (`evidence/worldchain_live_state_block.json`):
  - Royale `0x03D6ec933E452283a0CaC468F487F327d1baE9ba`: 9,668 B, keccak
    `0xd867251b554680ee0940e0ca5420989e7814ffcd11854890f9728e4d4c0071d1` (matches dossier)
  - Duel `0xDD7F09089ECA6759232c0C088326Dc2cBC04971F`: 10,122 B, keccak
    `0xafa2de75ff78c819c44db9a292ce922fde7b405c6c2aebdc70c3b92130a1384c`
  - Daily `0xae4456BDED0a265dc6EF5832132F2117f18C47BD`: 3,467 B, keccak
    `0x91e7e09368eaef5beb70268e0ab0fdb92015d22b40d420d98efa574f6ba3ec12`
  - DLY `0x10A115DBC188B5217Cf914FDfa1B39104f203868`: 6,997 B, keccak
    `0xd7a47427187a1c4b4db17f78e979da54bcc86867e1d206c230c89bfc34ee334d`
  - WLD `0x2cFc85d8E48F8EAB294be644d9E25C3030863003`: 5,076 B, keccak
    `0xe215bba39e0b049947e83dfe92b9d82a309a720ec21c1cb63b4f56ff6d26a71e`;
    `l1Token() = 0x163f8c2467924be0ae7b5347228cabf260318753`,
    `l2Bridge() = 0x4200000000000000000000000000000000000010`
  - Permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3`: 9,152 B,
    `DOMAIN_SEPARATOR() = 0x7bbefd3f28aeae3614be24b551808c46797d48ce4b30bf73580ba9383c1edcf7`
- **Bug path:** `joinWithPermit` executes `permit2.permitTransferFrom(permit, transferDetails,
  msg.sender, signature)` and then `_join(resolver, token, permit.permitted.amount, capacity)`.
  Permit2 only requires `requestedAmount <= permitted.amount` and does not bind `to` to Royale or
  `permitted.token` to the caller's `token`. `requestedAmount=0` moves 0 tokens (Permit2 permits it;
  fork-proven), while Royale records game `amount = 7e18` and `token = WLD`. With
  `resolver = attacker` and `capacity = 2`, the single player game is the oldest open game for that
  lobby and can be resolved by the attacker's own `resolve` signature. `totalPayout <= amount *
  players = amount` and the contract transfers `amount` of its pooled token to the attacker.
- **Live state at 39631999:**
  - Royale: **7.0 WLD** (`7e18`), **156.0 DLY** (`156e18`), native ETH 0; plus **66 airdropped
    ERC20s** (e.g. 3,000 ORB, 12 ORO, 30 UNO, 3 SATOSHI, 299 KOMA, 797 MY, etc.; see
    `evidence/token_balances_at_pin.json`).
  - Duel: **0 WLD, 0 DLY**, native ETH 0; **22 airdropped ERC20s** (e.g. 248 BEAST, 10 UNO,
    15 CAKE, 5,000 Obol, etc.).
  - Daily: **985,342,565 DLY** (`985342565e18`) + 24 airdrop tokens; native ETH 0. Daily is a
    separate WorldID claim contract; it has no `joinWithPermit`.
  - DLY totalSupply `1,000,000,000e18`; WLD totalSupply `821,624,342.599...e18`; gasPrice
    1,500,000 wei, baseFee 500,000 wei.
- **Reconciliation table:**

| Item | Dossier (pin 39560320) | Live (pin 39631999) | Difference |
|---|---|---|---|
| All 5 target codehashes/sizes | 9668 / 10122 / 3467 / 6997 / 5076 | identical | no upgrade |
| Royale WLD / DLY | 7 WLD / 156 DLY | 7 WLD / 156 DLY | unchanged |
| Duel WLD / DLY | 0 / 0 | 0 / 0 | unchanged for WLD/DLY; **22 airdrops now held** |
| Daily DLY | 985,342,565 | 985,342,565 | unchanged |
| Royale/Duel other ERC20s | not mentioned | **68 unique ERC20s** across Royale+Duel | dossier missed airdrops; gross realizable adds ~$0.48 but still <$5 |
| WLD/USD | $0.238903 | $0.2385 (DexScreener max-liq; pool spot $0.23882; DefiLlama $0.23795) | -0.17% |
| DLY mark / liquidity | $0.00000118, "~$0 pool" | DLY/WLD V2 `0xC526...` holds only 0.0002276 DLY + 1,089,884,798 wei WLD; max WLD out ≈ 1.09e-9 WLD ($2.6e-10) | "price" is dust ratio; **realizable $0** |
| Extractable headline | 7 WLD + 156 DLY ≈ $1.6725 | all 68 tokens gross upper bound **$2.1527**; net **~$2.10** | still far below $5 |
| Duel 0-balance PoC | "Duel holds 0" | Duel holds 22 airdrops incl. 248 BEAST; `test_exploit_duel_drain_BEAST` PASS | same bug live on Duel; value dust |

**Live fork proof** (`evidence/fork_fresh.log`, `evidence/WorldleExploit.t.sol`, World Chain fork
block 39631999): `test_exploit_royale_drain_WLD` PASS (attacker +7e18, Royale 0),
`test_exploit_royale_drain_ORB` PASS (+3000 ORB), `test_exploit_royale_drain_DLY` PASS (+156 DLY),
`test_duel_joinWithPermit_records_unbacked_game` PASS, `test_exploit_duel_drain_BEAST` PASS (+248
BEAST), `test_knownPositive_naive_vault_drained` PASS, negative controls
`test_control_requestedAmount_nonzero_reverts` and `test_control_resolve_overbalance_reverts` PASS.
The bug is live; it is simply not worth ≥$5.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → World Chain:** Across SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`
  (Ethereum origin) live quote `0.01 ETH -> 0.009998721771190047 ETH` on World Chain, total fee
  `0.000001278229909953 ETH` (~$0.0020), fill **~2 s**, `isAmountTooLow=false`, `minDeposit =
  325025677028485` wei (~$0.50). Fallback: canonical OP Stack World Chain bridge (slow; withdrawal
  ~7-day challenge), Relay/LiFi, CEX. Native gas token is **ETH** (WETH predeploy
  `0x4200...0006`).
- **World Chain → ETH treasury:** Direct WLD Across quote returned HTTP 400 (unsupported). Route:
  sell WLD on World Chain Uniswap V3 **0.3%** pool `0xC19BC89ac024426F5A23c5bb8bc91D8017c90684`
  (live 466,023.02 WLD / 30,080.91 USDC.e; spot $0.23882; 1% pool `0x610E...` also 409k WLD /
  80k USDC) to USDC.e `0x79A02482A880bCE3F13e09Da970dC34db4CD24d1`, then Across SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` USDC.e → Ethereum USDC live quote `1.67 USDC.e ->
  1.645585 USDC`, total fee 24,415 raw = 0.024415 USDC (~1.46%), fill **~7 s**, minDeposit 0.50014
  USDC. Then mainnet USDC is USD/can swap to ETH via Uniswap V3 0.05% `0x88e6...5640` or CEX.
  Fallback: canonical WLD bridge `0x4200...0010` (burn WLD, L1 claim after 7-day challenge), or
  keep USDC on World Chain and use another bridge. Gas-token acquisition on World Chain: bridge ETH
  via Across (above) or CEX withdrawal.
- **Net repatriated value:** 7 WLD gross `$1.6695` (7 × $0.2385) → after 0.3% swap `$1.6645`; plus
  non-WLD tokens gross `$0.4832`; after ~1% exit fees `$0.4784`; combined USDC.e `$2.1429`; after
  Across fee ~1.462% → **~$2.1115**; minus ~10 drain tx gas + L1 data fee ~$0.0101 → **~$2.10** net.
  Even if every token were valued at displayed mark without cap, the only outlier (UNO) is not
  real cash: its Uniswap V3 USDC pool `0x3e4f...` holds **0.017828 USDC** against 1,000,790 UNO
  (DexScreener displays $38.56 because of manipulated virtual price), so max cash from 30 UNO is
  **$0.0178**, not $1,157.

## 3. Private mempool / front-running

- **World Chain:** OP Stack L2 with a centralized sequencer; **no public pending-tx mempool** and no
  documented Flashbots/MEV-Blocker/builder private relay. Submit through a trusted RPC/own node
  after dry-run (`RPC_URL` env only; no key-bearing URLs in files); ordering is sequencer
  priority/FIFO. No private mempool relay could be verified; mark private-relay availability
  UNVERIFIED (none documented).
- **Copycat / ordering:** The drain is two calls from the attacker (`joinWithPermit` then `resolve`).
  A copier who sees the first tx could copy it only if they can submit their own game first; but
  `resolver=attacker` and the game is keyed by `(resolver,token,amount,capacity)` plus per-player
  count, and the attacker's own `resolve` signature binds `gameId`. Since there is no public
  pending mempool, using a trusted/private RPC and submitting both txs back-to-back limits exposure.
  Even if a copier front-runs the pooled token drain, the value is only ~$2.10, far below gas/MEV
  economics; no profitable sandwich/copycat incentive. If the first tx lands and `resolve` is
  delayed, the unbacked game is still resolvable later by the attacker (no expiry on resolver
  signature); no loss except gas. A greedy searcher cannot redirect payouts because `winners[i]`
  must be a joined player; only the attacker's address is in `joined[player,gameId]`.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (WLD/DLY/USDC.e):** World Chain Aave V3 Pool
   `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` has **no code** (`eth_getCode = 0x`, 0 bytes).
   Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` exists (1,456 B) but holds
   **0 WLD, 0 DLY, 0 USDC.e** at pin. Uniswap V3 WLD/USDC.e pools can flash-swap in principle:
   0.3% pool `0xC19B...` holds 466,023.019 WLD + 30,080.909 USDC.e; 1% pool `0x610E...` holds
   409,330.949 WLD + 80,348.827 USDC.e. Fee would be 0.3% / 1%, but **no borrowed principal is
   required**: `requestedAmount=0` transfers nothing from the attacker, and the game payout comes
   from Royale's pre-existing balance. Even if one borrowed 7 WLD to post as a nominal stake, the
   exploit does not need it and repayment would be fine technically but fee (>0) only lowers net.
2. **Acquisition-only flashloan:** Not needed and not useful — no token acquisition is required;
   the attacker needs only ~0.000001 ETH of gas. Borrowing adds fee.
3. **LP/receipt/PT token flashloan:** Not applicable — Royale/Duel hold no LP/receipt/PT token
   position; the exploit drains plain ERC20 balances and needs no collateral/receipt.
4. **Flashloan + collateralized loop:** No lending market, no yield/carry; looping adds cost. Not
   applicable.
5. **Cross-chain / non-atomic substitute:** The exploit is a single-chain, single-attacker
   sequence; no cross-chain atomicity required. Gas funding from Ethereum via Across is non-atomic
   but trivial (~$0.50 min deposit, capital remains as gas ETH). No atomic flashloan needed.
6. **Final determination:** **unnecessary** (capital is gas dust: ~$0.001 per tx, ~$0.55 min
   bridge funding from ETH treasury; well under $500), not impossible, not profitable at scale
   because the live payout is ~$2.10 < $5. `flashloan_feasible=false`,
   `flashloan_provider="none needed (Aave V3 absent; Balancer Vault 0 WLD/DLY/USDC; zero-principal exploit)"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** no token principal; one `joinWithPermit` + `resolve` ≈ 434,493 gas at
  1,500,000 wei = 0.0000006517 ETH = **$0.0010**; GasPriceOracle L1 data fee for a 500-byte sample
  = `0x57859be7` = 1,468,373,991 wei = ~$0.0000023. From an Ethereum treasury, Across min deposit
  is 0.0003250257 ETH = **$0.50** (stays as ETH gas balance) plus ~$0.02 L1 bridge gas; if the
  user already has ETH on World Chain, min capital ≈ **$0.01**. All-in **min ≈ $0.55** (or $0.01
  on-chain), far under **$500**.
- **Fits $500?** Yes, trivially. The blocker is not capital; it is that the maximum realizable
  value is only ~$2.10 net.
- **Loopability / binding constraint:** Binding constraint is the **pooled token balance** in
  Royale/Duel (currently 7 WLD + 156 DLY + dust airdrops). Draining is repeatable only after new
  third-party deposits; there is no permissionless way to generate deposits or accrue rewards.
  No epoch/weekly emission here; this is a one-shot state drain, not a time-accruing stream. The
  bst loop is `drain token T -> swap to USDC.e -> Across to L1`; once balances hit zero, stop.
  If a third party deposits later, monitor `balanceOf(Royale/Duel)` and execute atomically; no
  dated maturity exists. At current state cumulative reaches `$2.10` once, never `$5`; if future
  deposits raise liquid value ≥$5, verdict flips to GO (`executable_within_budget` unless >$500).
  Note the secondary `Daily.claimDaily` missing WorldID nullifier/double-signaling check is not
  permissionless (requires a valid WorldID proof; DLY exit dust), so it cannot create a
  permissionless accrual loop.

## 6. Maximum profit and siblings

- **Optimized size:** Drain 7 WLD (max WLD) + 156 DLY (zero exit) + all valuable airdrops (ORB
  3000, ORO 12, UNO 30 capped to its 0.0178 USDC pool, SATOSHI/others pool-cap upper bounds). We
  enumerated **all 68 ERC20s** via `alchemy_getTokenBalances` and verified exact `balanceOf` at pin
  (`evidence/token_balances_at_pin.json`), then checked Uniswap V2 factory `0x5C69...aA6f` and
  Uniswap V3 factory `0x7a50...a25a` for every token against WLD/USDC/WETH plus DexScreener pairs
  (`evidence/factory_pair_scan.json`, `evidence/factory_pool_liquidity_caps.json`,
  `evidence/dexscreener_pair_reserves_pin.json`). Top realizable values:

| Token | Held (Royale+Duel) | Price USD | Realizable cap / USD | Value USD |
|---|---:|---:|---:|---:|
| WLD `0x2cFc...` | 7.0 | $0.2385 | huge pools; spot $0.2388 | **$1.6695** |
| ORB `0xf3f9...` | 3,000 | $0.0001172 | ORB/WLD pool holds 11,207 WLD ($2,684) | **$0.3516** |
| SATOSHI `0x9370...` | 3 | (no price) | factory USDC pool quote cap | $0.0653 (upper bound) |
| ORO `0xcd1e...` | 12 | $0.002432 | ORO/USDC pool 4,906 USDC | **$0.0292** |
| UNO `0x8882...` | 30 | $38.56 (fake) | UNO/USDC V3 holds 0.017828 USDC | **$0.0178** |
| XDoge / KOMA / MY / others | dust | dust | caps | ~$0.0190 |
| DLY `0x10A1...` | 156 | $0.00000118 mark | DLY/WLD V2 holds 1.09e-9 WLD | **$0.0000** |
| **Total gross** | **68 tokens** | | | **$2.1527** |

- **Max at current state:** Gross `$2.1527`; after 0.3% WLD swap + ~1% other-token exit + Across
  ~1.462% + ~$0.010 gas = **~$2.10 net**. (All numbers are upper bounds; any honeypot/transfer-fee
  token would lower it, never raise above $5.)
- **Sibling table:**

| Target | Chain | Address | TVL / balances | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Royale (main) | World Chain | `0x03D6...E9ba` | 7 WLD + 156 DLY + 66 airdrops; native 0 | $2.10 net all tokens | live codehash; fork drain WLD/ORB/DLY PASS |
| Duel (legacy) | World Chain | `0xDD7F...971F` | 0 WLD/DLY + 22 airdrops (248 BEAST, 10 UNO...) | ~$0.066 upper bound (dust) | same bug; fork drain BEAST PASS |
| Daily | World Chain | `0xae44...47BD` | 985,342,565 DLY + 24 airdrops | $0 realizable; claimDaily needs WorldID proof and DLY exit dust | not joinWithPermit path; no permissionless drain |
| WLD/USDC pools | World Chain | `0xC19B...0684`, `0x610E...ba39` | 466k WLD / 30k USDC; 409k WLD / 80k USDC | exit liquidity for drained WLD | live reads; 0.3%/1% fees |
| DLY pairs | World Chain | V2 `0xC526...4F3A`; V3 `0x0212...c890`, `0xa6f1...ee98` | 0.0002276 DLY + 1.09e-9 WLD on V2; V3 dust | $0 | `evidence/dly_pair_state.json`; DexScreener pairs 0 |
| Other deployer contracts | none | deployer `0xbdf4...2a2d` created only 4 contracts | — | $0 | campaign lineage/addresses/worldle.json |
| Other chains | none | World Chain only | — | $0 | campaign second pass |

- **Caps:** Realizable value is capped by the liquid pools (not by virtual DEX prices: UNO's
  $38.56 price is a manipulated USDC-pool mark with only 0.0178 USDC to pay out) and by the finite
  pooled balances (7 WLD). No duplicate report exists: `pocs/INDEX.csv` has only EX-329 for
  Worldle; overlap check against all 416 dossiers and EX-01..EX-223 found no other Worldle/Worldle
  family report. Deployer family (Duel/Daily/DLY) is same campaign but distinct contracts; we
  document Duel's same bug and Daily's non-join path.

## 7. Timing, locks and maturity

- **Gate:** none for the exploit itself — it is permissionless and atomic in code (`joinWithPermit`
  + `resolve`, no role/oracle/victim). The only gate is **economic**: current pooled liquid value
  ~$2.10 < $5. There is no lock, epoch, weekly distribution, or maturity. Duel requires two joined
  players (attacker can use two own EOAs); Royale needs one.
- **Next event / calendar:** No scheduled event. T0: fund gas via Across (~2 s, min 0.000325 ETH),
  approve not needed; T0+2s: execute `joinWithPermit` and `resolve` (gas ~$0.001); T0+3s: swap WLD
  on World Chain Uniswap V3 0.3% pool, then Across USDC.e→Ethereum (~7 s, fee 1.46%); T0+10s: USD
  in treasury (~$2.10). Re-entry condition: monitor Royale/Duel balances; if new deposits push
  liquid balances ≥$5, execute immediately with `broadcast/` (fresh Permit2 nonce). No way to
  shorten a lock; none exists. Not `maturity_gated` because no permissionless accruing stream.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Permit2/join/resolve behavior | L | H | Fork-proven at exact block 39631999; negative controls PASS; deployed codehashes unchanged | Low; use exact contracts/nonce |
| Market: exit liquidity / token honeypots | M | H | Verified on-chain pool reserves; UNO fake price capped to 0.0178 USDC; only depth-checked tokens counted; DLY zero | Airdrop token transfer fee/honeypot could reduce already-dust values |
| Execution: gas/RPC/revert/nonce | L | L | Script preflight (`code size`, balance, unused Permit2 nonce); trusted RPC; dry-run first | Reverts cost ~$0.001; fresh EOA needed (avoid EIP-7702 delegated addresses) |
| MEV/front-running/copycat | L | L | World Chain no public mempool; trusted RPC; tiny value (~$2.10) not MEV-worthy; gameId binds resolver/player | Another searcher could drain first; value tiny |
| Bridge (Across/canonical) | L | L | Across live quote ~2–7 s; canonical 7-day/CEX fallback; USDC.e canonical | Bridge fee ~1.46% on $2.10 = $0.03; no principal at risk |
| Regulatory/legal | L | M | No KYC/allowlist in contracts; pure on-chain game drain | Jurisdiction/sanctions rules on user; small value |
| Counterparty/admin | L | L | No owner/admin in Royale/Duel; immutable contracts; WLD/USDC canonical third-party | No admin pause/upgrade; oracle not used |
| Token behavior: WLD/USDC standard; DLY/airdrops spam | M | L | Only count on-chain liquid exit; DLY excluded; WLD bridgeable canonical | WLD price can fall; still below $5 |

- **Worst-case loss:** gas ~$0.001–0.01 per attempt; if funding from Ethereum treasury, ~$0.50
  min Across deposit remains as ETH gas on World Chain (not lost, but could be stranded if no
  return bridge); no token principal, no lock/collateral at risk. If exploit tx reverts, loss is
  only gas (~$0.001 plus L1 bridge gas ~$0.02). **No scenario loses >~$0.55** unless user bridges a
  much larger gas float; worst-case principal exposure is zero. No profit because net $2.10 < $5.

## 9. Execution package

- `broadcast/README.md` — addresses, env names, exact commands, expected output, abort conditions,
  private-mempool/trusted-RPC note, rollback, cross-chain route.
- `broadcast/script/WorldleDrain.s.sol` — Foundry script: reads `PRIVATE_KEY` env; builds Permit2
  EIP-712 signature with `requestedAmount=0`; calls `joinWithPermit(resolver=attacker, token=WLD,
  capacity=2)`; self-signs resolver digest; calls `resolve`; logs balances and NO-GO note.
- `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/`
  (unlisted); `broadcast/run.sh` (chain/code/balance preflight; dry-run default; optional
  `FORK_BLOCK`); `broadcast/submit.sh` (confirmation gate); `broadcast/unsigned_txs.json`.
- **Commands:** `export RPC_URL=...; export PRIVATE_KEY=...; bash run.sh --dry-run` (or
  `FORK_BLOCK=39631999`). Live dry-run output (`evidence/broadcast_dryrun.log`): preflight
  `chain=480 royale_code_bytes=9668 royale_WLD_wei=7000000000000000000`; simulation shows gameId
  `0x89803d150851c606807d36bae15ca63880d6c9eeb7cdd2be2b9d6c4d4adcfd45`, attacker +7e18 WLD,
  Royale 0, `EX-329_NO_GO: live total realizable value is ~$2.10...`. No broadcast occurred.
- **Private-mempool submission:** World Chain has no documented private relay; use trusted RPC/own
  node; send the two txs back-to-back; if a builder endpoint is available on your node, bundle them.
- **Rollback / exit:** if `joinWithPermit` succeeds but `resolve` fails, the unbacked game stays
  open with `resolver=attacker`; sign and submit `resolve` later (no expiry) or let it be settled by
  no one; no tokens moved (requestedAmount=0), only gas spent, Permit2 nonce consumed. If `resolve`
  succeeds, attacker holds WLD/other tokens; swap on `0xC19B...` and Across USDC.e; no approvals to
  revoke (Permit2 one-time nonce). Never reuse signed permit; use fresh nonce for retry.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The Permit2 amount/token mismatch is real, live, and fork-proven at World Chain
block 39631999: attacker can drain every ERC20 in Royale and Duel with zero principal. But the
**complete live valuation** of all 68 held tokens (including airdrops the dossier did not count) is
only **$2.15 gross / ~$2.10 net**, well below the **$5** GO threshold. 7 WLD accounts for ~$1.67;
DLY is a dust pair with ≤1.09e-9 WLD exit; UNO's $38.56 DEX mark is backed by only 0.0178 USDC;
ORB/ORO add ~$0.38; all remaining tokens are <$0.01. The dossier overstates DLY's realizable value
(it used a $0.00000118 mark that ignores pool reserves) and omits other tokens, but the correction
still leaves net <$5. There is no permissionless time-accruing stream; Daily's 985M DLY requires a
WorldID proof and DLY has no exit. **What would change the verdict:** new deposits into Royale/Duel
taking liquid realizable value ≥$5 (e.g. ~21 WLD at current price, or real USDC/ETH/WLD deposits),
or a real liquid market for DLY/UNO at non-dust depth; then re-run and execute at
`executable_within_budget` with min capital <$500. Until then NO-GO.

## 11. Evidence index

- `evidence/worldchain_live_state_block.json` — fresh pin 39631999 header/hash/time, codehashes,
  Royale/Duel/Daily balances, totalSupply, Permit2 domain, gasPrice.
- `evidence/state_summary.json` — parsed live state + dossier reconciliation.
- `evidence/token_balances_at_pin.json` — exact `balanceOf` at pin for all 68 ERC20s across
  Royale/Duel, plus `all_token_balances_alchemy.json` (Alchemy full token index).
- `evidence/worldchain_exit_liquidity.json`, `dly_pair_state.json`, `uno_token_pair_state.json`,
  `factory_pair_scan.json`, `factory_pool_liquidity_caps.json`,
  `dexscreener_pair_reserves_pin.json`, `dexscreener_worldchain_pairs_full.json`,
  `dexscreener_token_pairs.json` — live exit liquidity, pool reserves, factory scan, UNO fake-price
  cap, DLY dust reserves.
- `evidence/prices_live.json` — DefiLlama/CoinGecko/DexScreener price snapshots.
- `evidence/worldchain_gas_and_native.json` — gasPrice/baseFee, GasPriceOracle l1BaseFee/getL1Fee,
  native balances of contracts (0).
- `evidence/lender_liquidity.json` — Aave V3 World Chain no code, Balancer Vault 0 WLD/DLY/USDC,
  V3 WLD/USDC pool liquidity.
- `evidence/bridge_quotes.json` — Across ETH→World, USDC.e World→Ethereum, WLD unsupported.
- `evidence/WorldleExploit.t.sol`, `evidence/fork_fresh.log` — fresh-fork 8 tests PASS (WLD/ORB/DLY/
  BEAST drains, negative controls, known-positive).
- `evidence/broadcast_dryrun.log` — guarded dry-run output (test key address only; no secrets).
- `evidence/calculations.json`, `evidence/calculations.md` — full token valuation + net arithmetic.
- **UNVERIFIED:** World Chain private-relay availability beyond trusted RPC (none documented);
  unindexed/non-standard token pools for dust airdrops cannot be exhaustively enumerated beyond
  Alchemy token list + DexScreener + Uniswap V2/V3 factory scans; even counting all factory pool
  quote reserves as price*balance caps gives far below $5. No material blocker to the verdict; no
  secrets in any file.
