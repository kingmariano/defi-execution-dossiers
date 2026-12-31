# EX-160 — CroVegas — Cronos (legacy Roulette predictable RNG)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:45:39Z (Cronos pinned block 113839789)
**Dossier:** `extractables/executable_now/EX-160-crovegas-roulette-predictable-rng.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy CroVegas Roulette `0x6d52893E273FdF990F891D732Ade3Cc197C58399` still has the
predictable last-bet RNG and permissionless `spinWheel()`. On the fresh fork pin
113839789 the full exploit passes and nets **+15.541209120789085529 CRO** gross
(≈ **$0.5085** at CRO $0.03272), before **~0.769 CRO** of deploy+attack gas at the live
378.75 gwei gas price; net before exit is **14.7722 CRO ≈ $0.4833**. This is below the
$5 GO floor even ignoring exit, and the reverse Symbiosis CRO→ETH quote at ~$0.50
returns HTTP 400 "Amount is too low to cover fees" (realizable ETH value $0). With a
single-use bankroll (after one exploit Roulette retains ~38,533 KITTY, below the
35×2,000=70,000 KITTY minimum needed for another 36× bet), it is not loopable. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** CroVegas legacy Roulette, Cronos EVM chain id **25**.
- **Target:** `0x6d52893E273FdF990F891D732Ade3Cc197C58399`; runtime **9,163 bytes**;
  keccak **0x5adde90403345903bb8cffdcb32e7f6ddf1f75648d9783678ab1c67e734e9b1e** unchanged
  from the dossier at pin 113839789; sha256 of live runtime `822530d79a2dd89e3dff702b34e8d0b698b4ddf7412799c4362f10e7babfc188`.
- **Bug path:** `spinWheel()` is public and settles using
  `keccak256(abi.encodePacked(block.timestamp, block.prevrandao, blockhash(block.number-1), lb.betType, lb.player, lb.number)) % 37`
  where `lb = bets[bets.length-1]` is the attacker's last 0.01 CRO seed bet. No role,
  pause, deadline, or commit-reveal. `betToken` requires `msg.value >= 1 CRO` and forwards
  it to `creator`; main bet max 10,000 KITTY exact-number pays 36× = 360,000 KITTY;
  `cashOut` also requires 1 CRO forwarded to creator. `maxAmountAllowedInTheBank=2 CRO`
  is above the roulette native balance (0.679 CRO), so `takeProfits()` does not fire.
- **Live state at pin 113839789** (raw calls in `evidence/cro_live_reads_pinned.json`):
  `creator()=0x3aAA91749948Ba8aC29aC1EF2D75E0F7E40519Fc`,
  `houseTaxCollector()=0x36F93aa71DEbB8f5932f7c9bD598B03a7153C5D7`,
  `getStatus()` → `numberOfBets=0`, `totalBetValueETH=0`, `nextSpin=1745351181` (past),
  `contractBalanceETH=679188797682279060`, `yourWinningsETH=0`;
  `whitelistedTokens(KITTY)=true`, `minBetToken(KITTY)=2,000e18`,
  `maxBetToken(KITTY)=10,000e18`, `necessaryBalance(KITTY)=0`;
  Roulette KITTY balance **388,533.449968403074119881 KITTY**, native 0.679188797682279060 CRO;
  KITTY decimals 18, symbol KITTY; WCRO symbol WCRO;
  VVS KITTY/WCRO pair `0xdc1ff76d4737b2F54bbF42656FB998650b7A2b00` token0=KITTY token1=WCRO,
  reserves **366,955,103.341402557724659687 KITTY / 18,480.663471073640291686 WCRO**
  (timestamp 1797496645).
- **Fresh fork proof:** `evidence/cro_fork_poc_pin113839789.log` reruns the Foundry exploit
  on deployed code at block 113839789: W computed from live block fields = **2**
  (pinned dossier block had W=25; expected difference from different block fields);
  end CRO **20.541209120789085529** from 5 CRO start; pool KITTY paid 360,000; net
  **15541209120789085529 wei = 15.541209120789085529 CRO**. `evidence/broadcast_dryrun.log`
  additionally proves the self-contained on-chain-W broadcast contract passes on the
  pinned fork (gas 2,030,479 for deploy + attack).
- **Differences:** code, balances, reserves, limits, and `nextRoundTimestamp` are
  identical to the dossier's pinned block 113663269. Only block-dependent seed W and gas
  price changed; dossier profit math is confirmed.

| Item | Dossier claim | Live pin 113839789 | Difference |
|---|---|---|---|
| Runtime code / keccak | 9,163 bytes; 0x5adde904... | Same bytes & hash | None |
| Roulette KITTY | 388,533.449968 KITTY | 388,533.449968403074119881 | None |
| Roulette native | 0.679188797682279 CRO | 0.679188797682279060 | None |
| Pair reserves | 366,955,103.34 / 18,480.6635 | Same to the wei | None |
| Profit | +15.541209120789085529 CRO (~$0.502 at $0.03231) | Same CRO; **$0.5085** gross at $0.03272; **$0.4833** after 0.769 CRO gas | Price/gas only |
| Seed W | W=25 at 113663269 | W=2 at 113839789 | Block fields changed |
| Exit | "~$0.50" | On-chain reverse Symbiosis quote rejects amount as below fees; realizable ETH $0 | New economic finding |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cronos:** Symbiosis API live quote (saved in `evidence/symbiosis_eth_to_cro_quote.json`)
  for 0.002 ETH ($3.084835) → 0.079023205843842300071 CRO ($2.579), route
  Kyber ETH→USDC on Ethereum → Symbiosis USDC→USDC.e → OpenOcean USDC.e→CRO on Cronos;
  cross-chain fee 0.25 USDC (sUSDC) plus ~$0.50 DEX/price-impact round-trip; price impact
  0.22%; estimatedTime field 24 (seconds; docs say 1–5 min). Verified Cronos contracts
  at pin 113839789: metaRouter `0xcE8f24A58D85eD5c5A6824f7be1F8d4711A0eb4C`, gateway
  `0xAdB2d3b711Bb8d8Ea92ff70292c466140432c278`, portal `0xE75C7E85FE6ADd07077467064aD15847E6ba9877`,
  bridge `0x5523985926Aa12BA58DC5Ad00DDca99678D7227E` (all have code). Fallback:
  Crypto.com centralized Bridge/CEX (official Cronos Bridge is IBC POS↔EVM only).
- **Gas token:** CRO is native on Cronos; acquired via the same swap/bridge.
- **Cronos → ETH (profit repatriation):** reverse Symbiosis quote for **15.17 CRO
  ($0.495)** at target pin/time returned **HTTP 400 "Amount is too low to cover fees"**
  (`evidence/cro_bridge_and_exit.json`). The forward quote shows a fixed 0.25 USDC
  cross-chain fee plus swaps, which alone exceeds the gross 14.77 CRO ($0.48) net;
  no economical on-chain exit exists at this size. Official Cronos Bridge supports
  Cronos POS↔Cronos EVM IBC only. CEX fallback requires KYC and minimum withdrawal
  (UNVERIFIED exact tier; likely exceeds profit).
- **Net repatriated value:** $0 on-chain; even ignoring exit, net after gas is $0.483 < $5.

## 3. Private mempool / front-running

- **Cronos EVM:** public transaction pool; no documented Flashbots Protect, MEV Blocker,
  bloXroute, Merkle, Titan or sequencer-private relay for Cronos EVM. Mitigation: submit
  through a trusted/own RPC node, keep execution atomic in one `attack()` call, avoid
  public broadcasting channels, and monitor state. Worst-case copycat risk is a race on
  the same block consuming the Roulette bankroll; because W hashes `address(this)`, a
  copycat cannot reuse the exact calldata unless it deploys the same contract at the same
  nonce/address or submits its own contract (different W, different bet). Do not attempt
  public mempool submission with a reusable predictable tx.

## 4. Flashloan feasibility

Required capital is tiny and all-in capital is **$0.1237** (3.01 CRO fees + 0.769 CRO
gas = 3.779 CRO), 0.025% of the $500 budget. Flashloan is **unnecessary**; exact
hypotheses still tested:

1. **Atomic flashloan of required asset (CRO/KITTY):** canonical Aave V3 Pool
   `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` has no code on Cronos (raw eth_getCode
   `0x` at pin); Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` has no code;
   Uniswap V3 factory `0x1F98431c8aD98523631AE4a59f267346ea31F984` has no code.
   Balancer V2 canonical address `0xBA12222222228d8Ba445958a75a0704d566BF2C8` has only
   1,456 bytes of non-standard code and holds **0 WCRO / 0 KITTY** (cannot lend).
   VVS KITTY/WCRO pair has 18,480.66 WCRO and 366.955M KITTY, supports `swap()` but its
   bytecode lacks Uniswap V2 `uniswapV2Call` selector `0x10d1e85c` and `flash` selector
   `0x5cffe9de` (no standard flash callback); no Cronos-native flash lender verified.
   Even if a 3.01 CRO flash loan were available at 0.3%, fee would be 0.009 CRO
   (~$0.0003), leaving ~$0.483 before gas — still far below $5. **Not feasible on this
   chain as a standard atomic provider; unnecessary.**
2. **Acquisition-only flashloan:** Requires only 1 CRO to buy KITTY plus 2.01 CRO creator
   fees; buying 1 CRO yields 19,795.53 KITTY from live reserves. No feasible lender;
   own capital $0.11 covers it.
3. **LP/receipt/PT token flashloan:** Not applicable — exploit holds KITTY ERC-20 directly;
   no receipt/PT/LP token is needed or held; VVS LP token is unrelated.
4. **Flashloan + collateralized loop:** No Cronos lending market with KITTY/CRO flash
   liquidity verified; looping also impossible because after one cycle Roulette's KITTY
   bankroll falls to ~38,533 KITTY, below the 35×minBetToken = 70,000 KITTY needed for
   another winning 36× bet. One-shot only.
5. **Cross-chain / non-atomic variant:** Not needed; exploit is atomic on Cronos.
- **Verdict:** **unnecessary (capital $0.12 << $500)**; no verified feasible lender for
  the required asset on Cronos; if one existed its fee would not change the sub-$5 NO-GO.

## 5. Minimum capital and loopability

- 1 CRO KITTY purchase + 1 CRO `betToken` creator fee + 0.01 CRO seed + 1 CRO `cashOut`
  creator fee = **3.01 CRO**; deploy+attack gas 2,030,479 × 378.75 gwei = **0.7690 CRO**;
  total **3.7790 CRO = $0.1237**, well within $500 (0.025%).
- **Loopability:** **not loopable** (loops 0/1). After one attack Roulette holds
  ~38,533 KITTY and `necessaryBalance` 0; the largest bet that can be covered is
  floor(38,533/35) ≈ 1,100 KITTY < `minBetToken` 2,000 KITTY, so a second 36× exact
  cycle cannot be placed. Binding constraint is remaining Roulette bankroll / token cap
  (10,000 KITTY per cycle).

## 6. Maximum profit and siblings

- **Live max:** one cycle only, 350,000 KITTY extracted (10,000 own bet returned + 360,000
  payout − 10,000 own stake), sold to VVS for 18.5512 CRO; minus 3.01 CRO fees and AMM
  fees = **15.541209120789085529 CRO gross**; minus 0.769 CRO gas = **14.7722 CRO
  ($0.4833)**; exit to ETH = $0. Cannot repeat; max extractable is $0.48 before exit,
  $0 after exit cost.
- **Siblings (live balances at pin 113839789, `evidence/cro_siblings_live.json`):**

| Target | Chain | Address | Live TVL / balance | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| Legacy Roulette (target) | Cronos | 0x6d52893E273FdF990F891D732Ade3Cc197C58399 | 388,533.45 KITTY ($? ~$0.50 gas value; 0.679 CRO) | $0.48 gross before exit | Exploitable now, single cycle, NO-GO economics; fork-proven |
| Roulette variants 0x24157be2 / 0x9b569cb3 | Cronos | 0x24157be2e4b5da91142c7ed6f1348e702a7ecd84 / 0x9b569cb3178f74981403fc7a2443b08af2e76aae | 0 native / 7,439,926,086,226,478 wei KITTY (~0.0074 KITTY) / 0 | <$0.01 | Empty, not worth attack |
| CoinFlip v2 | Cronos | 0xbd28f3e1bfb443edae31fd4fdf394be2809d59b1 | 0 native, 15,979.77 KITTY (~$0.27?) | ~<$1 claimed 51% tail; ~0.16 CRO? | Secondary weak-RNG; tiny balance; no ETH exit |
| MultiTokenLottery v2 | Cronos | 0xba5b3aa6ed9f5dce991f53a07d446ff1b5b8e589 | 100 CRO + 2,013,219.27 KITTY (~$0.65?) | 0 permissionless (owner-gated random/whitelist per dossier) | Owner-gated; not exploitable by attacker |
| Legacy MultiTokenLottery v1 | Cronos | 0x8bc8bb912b602d45779215ed6df969af8a17df36 | 0 native, 110 KITTY | ~$0.000? | Legacy, tiny; no permissionless draw |
| Legacy CoinFlip v1 | Cronos | 0x3c7f9498bb7bf9cfb64cf31694d950e8ee0ce8a3 | 0 native, 0 KITTY | 0 | Empty |

- **Caps:** remaining Roulette KITTY bankroll (388,533 → 38,533) and `maxBetToken=10,000`;
  all family balances sum to well under $5 realizable value.
- **Duplicate/overlap:** `pocs/INDEX.csv` has only EX-160 for CroVegas (and EX-190 / EX-206
  are unrelated roulette protocols on opBNB/Avalanche). No prior EX-01..EX-83 report targets
  this contract. No duplicate.

## 7. Timing, locks and maturity

- No lock/maturity; `nextRoundTimestamp = 1745351181` is long past, so `spinWheel()` works
  immediately. No gate to wait for; exploit is atomic in one transaction/block. Maturity
  days 0, date "". Best window: any block; risk only from concurrent bets altering the
  last bet (`bets.length` check before submit).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/state change, pause/creator removes whitelist/max limits | L | H | Pinned codehash and live preflight in run.sh; abort on mismatch | Low |
| Market: KITTY/WCRO price or pair liquidity changes | M | L | Pin reserves; quote min; profit only 15.5 CRO at thin pair; use 1 CRO buy; atomic sell | Loss bounded by 3.01 CRO capital (~$0.10) |
| Execution: gas price spike (378.75 gwei at pin; ~0.77 CRO gas) | M | M | Live gas check; abort if gas > profit; still NO-GO | Profit already <$5 |
| MEV/front-run: public Cronos mempool copycat/race consumes bankroll | M | H | Direct/trusted RPC; atomic single tx; W includes attacker address; no public announce | Could lose 3.01 CRO fees + gas (~$0.12) |
| Bridge/exit: Symbiosis rejects 15.17 CRO as below fees; CEX min/KYC | H | H | No bridge broadcast; only exit if already holding CRO; economic blocker (realizable ETH $0) | Whole profit stranded/uneconomic |
| Regulatory/legal: gambling/MEV classification, sanctions | L | M | Permissionless public DeFi read-only analysis; legal review before any real execution | Policy/compliance |
| Counterparty: creator/admin EOA changes rules or drains | L | H | onlyCreator functions; verify live before send; EOA keys unknown | Admin could block but no funds deposited by attacker beyond atomic tx |
| Token behavior: KITTY standard ERC20, no fee/rebase; decimals 18 verified | L | L | balanceOf/decimals/live checks | Low |

- **Worst-case loss:** 3.779 CRO all-in (~$0.1237) if tx lands but KITTY sale price is
  zero plus gas, or if tx reverts only gas ~0.77 CRO (~$0.025). If attacker uses 5 CRO as in
  PoC, ~$0.16 at risk; never exceeds $500.

## 9. Execution package

- Files in `broadcast/`: `src/CroVegasExploit.sol` (atomic on-chain-W exploit),
  `script/EX160Exploit.s.sol` (Forge broadcast script reading `PRIVATE_KEY` from env),
  `test/EX160ForkTest.t.sol` (dry-run fork proof at 113839789), `run.sh` (dry-run default;
  broadcast only with `CONFIRM_BROADCAST=1`), `submit.sh` (guarded wrapper), `foundry.toml`,
  `unsigned_deploy_tx.json`, `attack_calldata.txt`, `README.md`.
- Commands: dry-run `./run.sh`; broadcast `CONFIRM_BROADCAST=1 PRIVATE_KEY=... RPC_URL=... ./run.sh`
  (env names only; key never stored/printed). Manual `cast send <contract> "attack()" --value 3010000000000000000`.
- Preflight aborts if `whitelistedTokens(KITTY)!=true`, `maxBetToken<10000e18`, or
  Roulette KITTY balance `<360,000e18`; `run.sh` checks these live before broadcast.
- Expected output: attack consumes 3.01 CRO (plus gas) and returns ~18.5512 CRO from KITTY
  sale → net +15.5412 CRO gross; Roulette KITTY drops to ~38,533.45.
- Evidence: `evidence/broadcast_dryrun.log` (PASS), `evidence/cro_fork_poc_pin113839789.log`.
- Private mempool: no Cronos private relay; direct trusted RPC, atomic tx.
- Rollback: deployment without attack leaves empty contract; attack revert rolls back all
  state including fee spend (only gas lost). Profit is CRO; no positions/locks to unwind.

## 10. Verdict and reasoning

**NO-GO (category no_go).** The bug is live and fork-proven, but maximum net is
**$0.4833** before exit (after 0.769 CRO gas), below the $5 floor by ~$4.52; all in
assuming ETH treasury exit, Symbiosis cannot bridge ~$0.50 (HTTP 400 "Amount is too low
to cover fees") so realizable value is **$0**. It is single-use (not loopable) and
uses $0.12 capital, so capital is not the blocker; economics are. Would flip only if
KITTY/CRO value rose >10.3× (to make net ≥$5) while bankroll stayed, or if a much larger
same-code Roulette sibling held >360k KITTY at a 36× exact payout without admin gating.
Residual caveats: exact CEX minimum/fee not verified; no CEX exit assumed.

## 11. Evidence index

- `evidence/cro_pin_block_raw.json` — raw block header 113839789 (hash 0x746fb46b…1658e3, ts 1798145139, baseFee 375 gwei, gasLimit 60M).
- `evidence/cro_gas_price_raw.json` — eth_gasPrice 378.75 gwei.
- `evidence/cro_live_reads_pinned.json` — raw eth_call/eth_getBalance reads at pin.
- `evidence/cro_state_summary.json` — decoded state summary.
- `evidence/cro_code_and_provider_reads.json` — runtime bytecode hashes and lender/provider code/balances.
- `evidence/cro_fork_poc_pin113839789.log` — fresh Foundry fork exploit log at block 113839789 (W=2, net 15.541209120789085529 CRO).
- `evidence/cro_siblings_live.json` — live family contract balances and duplicate check.
- `evidence/cro_calculations.json` — all arithmetic and prices.
- `evidence/cro_bridge_and_exit.json` + `evidence/symbiosis_eth_to_cro_quote.json` — live Symbiosis quotes/exit failure.
- `evidence/roulette_source_excerpt.txt`, `evidence/prices.json`, `evidence/broadcast_dryrun.log`, `evidence/UNVERIFIED.md`.
