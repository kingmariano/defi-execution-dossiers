# EX-373 — Rainbow Token Launchpad — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:45:30Z / Base block **77095776** (hash `0xbce0b290cc1960953808a89bf61013568928129188b0c6e4c8720644eaa9eebc`)
**Dossier:** `extractables/conditional/EX-373-rainbow-token-launchpad-creatorfrontrun.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The deployed Base `RainbowSuperTokenFactory` `0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229` (19,991
  bytes, codehash `0x27d7da3e3bb7aa7bc2e6b86adfcaa8c6517b1cbbf40e6f3bb7ecd7f69f6e0a8b`, owner Safe
  `0xe4aEb…6e65`) still lacks `creator == msg.sender` in `launchRainbowSuperToken`; a fresh fork at
  block 77095776 confirms an attacker using a victim's params becomes `tokenFeeConfig[token].creator`
  and the victim's duplicate launch reverts. Code is live and unpatched.
- **But it is not extractable now:** the only value is a 50% share of *future* LP fees on a token the
  victim was about to launch. The attack requires an observable **pending victim launch**; the latest
  `RainbowSuperTokenCreated` on Base is block **36783927** (`2025-10-13T12:06:41Z`), **442.7 days
  (14.5 months)** before pin, with no launches on checked sibling chains since Sep–Oct 2025. Base
  has a centralized sequencer and **no public pending-tx mempool**.
- **Expected net now: $0. Max: $0. Min capital: $0.** Existing token fee claims are creator/owner-only
  (fork: `claimCreatorFees` and `claimProtocolFees` from attacker revert); latest token's unclaimed
  creator fee is 49,849,999,999 wei WETH (~4.98e-8 WETH, <$0.001); factory WETH balance
  0.3772615 WETH is not attacker-sweepable. PoC's 0.01 WETH came from a synthetic attacker-funded 2 ETH
  swap; self-generated volume pays 1% pool fee and recovers only 50% (net loss).
- **Verdict: NO-GO `no_go`.** Decisive blockers: victim-owned pending launch cannot be manufactured
  or observed in a public mempool; launchpad dormant 14.5 months; no at-rest pot reachable; no
  loopable stream.

## 1. Dossier re-derivation against live state

**Live factory state at pin 77095776** (`evidence/live_state_block_77095776.json`, raw calls):
`owner()=0xe4aeb08ccef4b9740289d752f3677c59d7536e65`, Safe `getThreshold()=1`, owners 3 EOA
(`0x819F…E702`, `0x449d…D894a`, `0xF835…46d3`), `POOL_FEE()=10000`, `TICK_SPACING()=200`,
`WETH()=defaultPairToken()=0x4200…0006`, `swapRouter()=0x2626…e481`,
`nonfungiblePositionManager()=0x03a520…34f1`, `uniswapV3Factory()=0x3312…FDfD`,
`overTheRainbowPot()=owner`, `WETH.balanceOf(factory)=377261526983912417 wei`,
`sample token 0x0d12…d59f totalSupply=1e27` and `tokenFeeConfig(0x0d12…) = (5000,500,50,50,false,WETH,0x223477…)`.

**Exact bug in deployed code:** `launchRainbowSuperToken(name,symbol,merkleroot,supply,initialTick,salt,creator)`
uses caller-supplied `creator` in `keccak256(abi.encode(creator,salt,...))` and CREATE2 salt
`keccak256(abi.encode(creator,salt))`, mints `creatorAmount` to `creator`, but stores
`tokenFeeConfig[address(newToken)].creator = msg.sender`. `launchFromOtherChain` has
`if (msg.sender != creator) revert Unauthorized();`; `launchRainbowSuperToken` does not. `collectFees`
is permissionless and credits 50% (`creatorLPFeeBps=5000`) to `creatorUnclaimedFees[tokenId]`;
`claimCreatorFees` checks `msg.sender == tokenFeeConfig[token].creator`.

**Fresh fork evidence (block 77095776, `evidence/fork_RainbowFresh_block_77095776.log`):**
- `test_frontrun_bug_live_fresh` PASS: victim `0xB0B`, params `"Hijack Test"/"HIJ"`, supply `1e27`,
  initialTick `-160000`, salt `bytes32(6)`, predicted token `0x12943242Ae4B75C9117e7739f230aD4B512B9e63`.
  Attacker `0xA11CE` front-runs; `tokenFeeConfig(token).creator=attacker`; victim receives
  `10,000,000,000,000,000,000,000,000` wei (1% creator allocation), attacker gets 0 tokens; victim's
  re-launch reverts; synthetic trader swaps 2 ETH WETH → token; `collectFees` then
  `claimCreatorFees` pays attacker `9,999,999,999,999,999 wei` WETH (`0.01 WETH`, token fee 0).
- `test_existing_token_claim_forbidden` PASS: latest launch token `0x3Af92c97F9B25F1092CFb6D4479Fd79D7879D02A`
  (`creator=0x5237f36AAcf2a0cB0D47c47b2933B9D029B4b141`, tokenId `4048765`) — attacker
  `claimCreatorFees` and `claimProtocolFees` both revert.

**Dossier vs live difference table:**

| Item | Dossier (pin 76495655) | Fresh live (pin 77095776) | Difference |
|---|---:|---:|---|
| Factory code size / codehash | 19,991 / `0x27d7da3e…f6e0a8b` | 19,991 / `0x27d7da3e…f6e0a8b` | unchanged (also 19,991 bytes at BSC, Berachain, Zora, Unichain, Ink, Optimism, Arbitrum) |
| Owner Safe / threshold / owners | Safe `0xe4ae…6e65`, 1/3 | same Safe, `getThreshold()=1`, 3 owners | unchanged |
| `POOL_FEE` / `TICK_SPACING` / `creatorLPFeeBps` | 10000 / 200 / 5000 | 10000 / 200 / 5000 | unchanged |
| Factory WETH balance | `377261526983912417` wei | `377261526983912417` wei | exact match |
| Launch activity | "1000 unique tokens blocks 27771557–27917656 (first page capped)" + "active usage" | First 1000 tokens blocks 27771557–27917656; **latest launch block 36783927 = 2025-10-13T12:06:41Z**, 442.7 days before pin | dossier capped first page; missed that factory has been dormant 14.5 months |
| PoC profit | `9999999999999999` wei WETH after synthetic 2 ETH trade | reproduced exactly (`9999999999999999` wei) | bug live; 0.01 WETH is synthetic volume, not live value |
| `defaultFeeConfig` live getter | feeToken WETH per source | live returns `(5000,500,50,50,false,0x0,0x0)`; token configs store `feeToken=WETH` | minor ABI/state nuance; no impact |
| Existing token 0x3af9… | not in dossier | creator `0x5237…`, unclaimed creator fee token1 `49,849,999,999` wei, protocol `49,850,000,000` wei | no attacker-claimable value; claims revert |
| Latest 3rd-party factory | Liquid Protocol `0x04F1…7760` excluded | unchanged; separate team's factory, not this target | no overlap |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across native ETH quote 0.001 ETH → `0.000998008218642615 ETH`, total fee
  `0.000001991781357385 ETH` (0.199%, ~$0.003), ~2s, minDeposit `0.000318317247701749 ETH`, SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (`evidence/activity_and_quotes.json`). Fallbacks: Relay
  or LiFi (~seconds; earlier Relay 0.002 → `0.001985206445047636 ETH`), canonical OP Superchain bridge
  (~minutes), CEX; Base gas token is native ETH.
- **Base → ETH:** Across native ETH 0.01 ETH → `0.009878568739584767 ETH`, fee
  `0.000121431260415233 ETH` (1.21%), ~6s, minDeposit `0.000468214430595275 ETH`; fallbacks Relay/
  LiFi, canonical 7-day OP withdrawal, CEX or hold ETH on Base.
- **Net repatriated value:** **$0** — there is no at-rest token/ETH proceeds to sell or bridge.
  Because expected profit is zero, no bridge or funding transaction should be sent for this dossier
  (cost would be pure loss). Gas-token acquisition is covered above only if the operator later attempts
  a live reproduction.

## 3. Private mempool / front-running

- Base is an OP Stack L2 with Base's centralized sequencer: **no public Ethereum-style pending-tx
  mempool**. Pending launch calldata is not broadcast broadly; direct front-running requires orderflow
  visibility (e.g. a launch API / wallet / RPC that leaks pending calldata, or social pre-announcement)
  and winning sequencer ordering. No verified public Flashbots Protect/MEV Blocker endpoint for Base
  was confirmed; a private RPC or own node would be the only mitigation if a victim existed.
- **Copycat/front-run analysis:** any observer who sees the victim's `launchRainbowSuperToken`
  calldata (`name,symbol,merkleroot,supply,initialTick,salt,creator`) can copy it with
  `creator=victim` from their own address, becoming fee creator while the victim's tx reverts on the
  CREATE2 collision. The attacker gains no immediate tokens/funds, only the right to claim 50% of
  future LP fees after permissionless `collectFees`. Competitors race for the same fee entitlement.
  A copycat does not take existing attacker funds; worst-case loss is gas (~$0.02–$0.05 on Base).
- With no victim pending tx and no launches for 14.5 months, there is nothing to observe/front-run.

## 4. Flashloan feasibility

Every hypothesis was tested; all are non-applicable/unnecessary because the required principal is $0:

1. **Atomic flashloan of required asset:** `launchRainbowSuperToken` is nonpayable and mints the
   token's entire initial LP (`lpSupply = supply - creator - protocol - airdrop`) from supply; it holds
   no ETH/token and requires no caller capital. Required asset/principal = **$0**. Flashloan is not
   needed; no token acquisition is required. Base has WETH/USDC lenders (Aave V3/Balancer/Uniswap V3),
   but borrowing any token cannot create a victim launch or external trading volume.
2. **Acquisition-only flashloan:** no position/token to acquire; not applicable. Attacker's initial
   token balance after front-run is 0 (creator allocation goes to victim); revenue requires later
   third-party volume.
3. **LP/receipt/PT token flashloan:** no receipt or PT token exists. The factory's Uniswap V3 LP
   position is an NFT recorded in `tokenPositionIds[token]`, held by the factory itself, not by the
   attacker or a lender; it is not a borrowable/flashloanable receipt and cannot shortcut fee accrual.
4. **Flashloan + collateralized loop:** not applicable; no collateral/debt loop exists or helps.
5. **Cross-chain / non-atomic variant:** same factory bytecode is at the same address on multiple
   chains (Ethereum, Optimism, Arbitrum, Polygon, Base, BSC, Ink, Unichain, Zora, Berachain; verified
   19,991 bytes where RPC succeeded; Avalanche/Blast UNVERIFIED due RPC errors). Latest launch events
   found: Ethereum Oct 10 2025, Base Oct 13 2025, Optimism/Arbitrum/Polygon/Ink Sep 30 2025, Unichain
   Aug 14 2025 — all dormant, no victim/stream. Cross-chain cannot manufacture a victim; atomic flash
   loan cannot span a victim's future transaction.
6. **Final determination: NOT APPLICABLE / unnecessary** (zero principal; no atomic lender can solve
   the victim gate). `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** $0 principal; only gas if one chose to send a tx: a factory launch tx
  was ~4.56M–46.9M test gas (PoC total includes token creation/exactInputSingle/collect/claim; a
  front-run launch itself ≈5–6M gas). At Base baseFee 0.005 gwei (pin) plus L1 data fee, a launch is
  < $0.05. $0 is required for the NO-GO path; fits $500 but yields no positive economics.
- **Loopability: false.** No permissionless stream: no launches for 14.5 months, and each attack needs
  a new victim launch. Self-generating volume is economically negative: on a 2 ETH buy, the 1% pool
  fee is 0.02 ETH, attacker gets 50% (0.01 ETH) and pays 0.01 ETH to protocol plus price impact/tax
  and sell-side fee to unwind; looping self-trades only transfers ~50% of fees to protocol/owner and
  burns gas. There is no epoch/weekly/vesting accrual without a victim token launch and third-party
  volume. `loops=0`, `maturity_days=0`, no maturity date.

## 6. Maximum profit and siblings

- **Optimized current extractable = $0.** At-rest check: latest token unclaimed creator fees
  `49,849,999,999 wei WETH` (`4.98e-8 WETH`, ~$0.000078) and protocol `49,850,000,000 wei` are locked
  to creator `0x5237…` / owner; factory WETH `0.377261526983912417 WETH` (~$592 at $1569.84) is
  creator/protocol claimable only (fork: attacker claims revert; no sweep/withdraw function). Sample
  token `0x0d12…` creator `0x223477…`; no `tokenFeeConfig` overwrite path because CREATE2 collision
  reverts any re-launch with an existing token's params.
- **Sibling table:**

| Target | Chain | Address | TVL / activity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| RainbowSuperTokenFactory (Base) | Base 8453 | `0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229` | WETH bal `0.3772615`; latest launch block 36783927 (2025-10-13); 442.7d dormant | $0 now; conditional 0.01 WETH per 2 ETH external volume | LIVE code, NO victim | live_state + fork log |
| Same factory — Ethereum | Ethereum 1 | same | 19,991 bytes; latest launch block 23543684 (2025-10-10) | $0 | dormant | Blockscout topic query |
| Same factory — Optimism / Arbitrum / Polygon / Ink | 10 / 42161 / 137 / 57073 | same | latest launches 2025-09-30 / 2025-09-30 / 2025-09-30 / 2025-09-30 | $0 | dormant | Blockscout topic query |
| Same factory — Unichain / Zora / BSC / Berachain | 130 / 7777777 / 56 / 80094 | same | Unichain latest launch 2025-08-14; BSC/Berachain/Zora code 19,991 bytes (events not fully paginated) | $0 | dormant / no victim | RPC code + Blockscout |
| Same factory — Avalanche / Blast | 43114 / 81457 | same | UNVERIFIED (RPC 429 / DNS fail), sibling pattern dormant | UNVERIFIED; likely $0 | code claimed in dossier | dossier only |
| Liquid Protocol factory | Base | `0x04F1a284168743759BE6554f607a10CEBdB77760` | separate team's factory (DefiLlama adapter) | excluded — not this code/target | not affected | dossier + DefiLlama |
| Rainbow Swap (EX-230) | TON | unrelated wallet | separate protocol | n/a | no overlap | EX-230 report |

- Capped by: absence of victim/pending calldata, no public mempool, 14.6-month dormancy, no at-rest
  attacker-claimable fees, and 50% protocol fee split + gas if self-generated. Overlap: 416 `pocs/INDEX.csv`
  has only EX-373 for Rainbow Token Launchpad/0x48033c4a; EX-230 is TON Rainbow Swap (different
  address/chain/bug), no duplicate; Liquid Protocol factory is not targeted.

## 7. Timing, locks and maturity

- **Gate:** victim submits `launchRainbowSuperToken` with chosen `creator`/`salt`/params and attacker
  observes it before inclusion. This cannot be manufactured permissionlessly; Base's sequencer does
  not expose public pending txs. There is no epoch/oracle/keeper/reward gate to wait for.
- **Live timing:** latest launch event 2025-10-13; 442.7 days (14.5 months) without a launch; no
  upcoming scheduled event. No lock >24h/maturity date; `maturity_days=0`. A dated execution calendar
  does not exist for a NO-GO; if a victim ever appears, the only window is same-block/before victim tx
  plus later `collectFees` and `claimCreatorFees` after volume accrues. Waiting yields zero expected
  value given dormancy and no orderflow visibility.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: factory upgraded/paused/fixed | L | M | Bytecode/codehash/owner/params preflight each run; fork test shows bug live at pin | L |
| Market: no external trading volume after hijack; synthetic volume loses 50% fees | H | H | Do not broadcast without real victim/volume; PoC uses synthetic trader only | H |
| Execution: gas/RPC failure, wrong chain, revert | L | L | Dry-run default, chain/codehash preflight, atomic launch; gas cost <$0.05 | L |
| MEV/front-running: copycat copies victim calldata and lands first | H (if victim existed) | H | Requires private orderflow/own RPC; atomic tx; no public mempool on Base | H |
| Bridge: victimless/no profit; bridge unnecessary | L | L | Do not bridge for NO-GO; fallbacks Across/Relay/canonical if ever needed | L |
| Regulatory/legal: tokens/launchpad, securities/AML | L | M | No transaction; ordinary permissionless contracts; compliance review if ever used | L |
| Counterparty/admin: owner Safe 1-of-3 can change fee config/bans; factory dormant | M | M | Owner powers cannot create attacker claim; preflight owner/config; residual owner-controlled | M |
| Token behavior: victim token illiquid/fee-on-transfer/rugged | H | M | Only external volume counts; no token inventory held by attacker; no capital at risk | H |

**Worst-case loss:** if an operator ignored NO-GO and sent a front-run launch, loss is gas only
(<$0.05 on Base at pin gas price) plus opportunity cost; no principal, no token purchase required.
If the operator self-generates volume to realize fees, worst-case loss includes 50% protocol fee,
DEX price impact, token tax, and gas — potentially >$5 per attempted 2 ETH round-trip. No bridge loss
is rational because expected payout is $0.

## 9. Execution package

Files in `broadcast/`:
- `script/RainbowFrontrun.s.sol` — live preflight (chain 8453, factory codehash/owner/POOL_FEE/
  TICK_SPACING/WETH balance) + default dry-run NO-GO log; explicit armed branch only with
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX373_NO_GO`, `PRIVATE_KEY`, and explicit `VICTIM_*` params.
- `foundry.toml`, `run.sh`, `submit.sh`, `tx_unsigned.json` (illustrative fork dummy front-run,
  unsigned, not a live victim), `README.md`.
Exact commands (names only; no keys in files):
```bash
cd execution-campaign/reports/EX-373-rainbow-token-launchpad-creatorfrontrun/broadcast
export RPC_URL="https://base-rpc.publicnode.com"  # or trusted/private RPC
bash run.sh   # dry-run preflight; sends nothing; expected NO-GO + DRY_RUN OK
```
Expected dry-run output: `Preflight OK: chain=8453 factory=0x4803…4229 size=19991 codehash=0x27d7…6e0a8b owner=0xe4aEb…6e65 POOL_FEE=10000 TICK=200`;
`PREFLIGHT_VERDICT: NO-GO - requires victim pending launch; latest launch event 2025-10-13; no public Base mempool.`;
`DRY_RUN OK: NO transaction broadcast. No victim params supplied; NO-GO stands.`
Abort conditions: wrong chain; size != 19991 or codehash mismatch; owner/POOL_FEE/TICK_SPACING/
defaultPairToken changed; armed branch missing confirmation/key/victim params.
Private-mempool submission: Base sequencer direct/trusted RPC (no public pending mempool; no verified
Flashbots endpoint). Rollback/exit: dry-run sends nothing; if an armed launch succeeds it is one
atomic factory call and holds no ETH/tokens for attacker; fees are pull-based later; if it reverts,
only gas is lost. Do not broadcast as an income path.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers: (1) attack requires a victim's pending launch params
and cannot be manufactured permissionlessly; latest Base launch event is `2025-10-13` (block 36783927),
442.7 days before pin, and sibling chains show no launches since Sep–Oct 2025; (2) Base has no public
pending mempool, so front-running an unannounced victim is not reachable; (3) even with a victim, the
prize is only 50% of future LP fees — the 0.01 WETH PoC fee is from a synthetic attacker-funded 2 ETH
trade and self-generated volume is net negative after protocol share/slippage/gas; (4) existing tokens'
fee claims are creator/owner-only (fork reverts for attacker) with negligible unclaimed balances and no
CREATE2 overwrite path. Expected net now $0, max $0, min capital $0. **What would flip the verdict:**
an observable pending victim `launchRainbowSuperToken` transaction with known params and credible
external trading volume above ~$10 creator share before the victim tx lands (or a new bug enabling
claim of existing factory/creator fees). Residual caveats for parent: Avalanche/Blast sibling launch
activity UNVERIFIED due RPC failures; Base private orderflow visibility is external to EVM state.

## 11. Evidence index

- `evidence/live_state_block_77095776.json` — pinned Base block header/hash/time, code hashes/sizes,
  factory state, sample/latest token configs, unclaimed fees, Safe owners/threshold, raw calls (pin
  block 77095776 hash `0xbce0b290…9eebc`, 2026-12-30T05:45:30Z).
- `evidence/fork_RainbowFresh_block_77095776.log` — fresh fork tests: bug live (front-run captures
  fee config, synthetic 0.01 WETH creator fee, victim rerun reverts), existing token claim denied.
- `evidence/fork_RainbowFresh.t.sol` — test source.
- `evidence/activity_and_quotes.json` — Blockscout activity summary (latest launch Base/other chains,
  latest fee claims, first-page 1000 events) and live Across funding/repatriation quotes + Base
  Chainlink ETH/USD (`1,569.8423` at block 77096853).
- `evidence/calculations.json` / `calculations.md` — exact at-rest numbers, PoC amounts, dormancy days,
  bridge quotes, verdict reasoning.
- `evidence/broadcast_dryrun.log` — `run.sh` dry-run output (`NO-GO`, no tx sent).
- **UNVERIFIED:** Avalanche and Blast contract/latest-launch activity (RPC 429 / DNS failure; dossier
  claims Sourcify match there); exact total launch count beyond first 1,000 Blockscout rows; Base
  private orderflow/mempool absence is structural (no public pending endpoint) rather than a proof
  no third party never submits a pending tx.
