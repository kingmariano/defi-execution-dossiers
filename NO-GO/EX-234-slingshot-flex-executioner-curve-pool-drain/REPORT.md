# EX-234 — Slingshot (SlingshotFlex) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:14:44Z (Arbitrum block 537905263, hash `0x1c1b926761f7d6e707cf470a95c60a80559170853824e046d7f6981cda0b68be`)
**Dossier:** `extractables/executable_now/EX-234-slingshot-flex-executioner-curve-pool-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The permissionless SlingshotFlex Curve-module path is real and live at the fresh pin: registered
module `0x8571…A975` lets an attacker approve an attacker-controlled "Curve pool" from the
Executioner's delegatecall context and pull its **91,328 raw fUSDC (0.091328 fUSDC)**. Fork-proven
at Arbitrum block `537905263`: 8/8 tests pass, attacker receives 91,328 fUSDC, core admin balances
are unchanged. **But the economic finding is NO-GO:** the dossier's gross $0.0820 used a CoinGecko
$0.898297 mark; the only real exit at pin is the Uniswap V3 fUSDC/USDC 0.05% pool, paying
**23,399 raw USDC = $0.023395**; Fluid `erc20Out` redemption **reverts
`NotEnoughAvailableUserBalance`** (LP Aave aUSDC balance only 182 raw). Measured gas (623,265
deploy + 313,186 attack internal, plus exit swap) costs **$0.03872**, so **net now = −$0.015323**.
Even the zero-gas gross ceiling $0.0234 is 213× below the $5 floor; no broadcast/sign/transfer was
performed.

## 1. Dossier re-derivation against live state

- **Chain/addresses verified at fresh pin:** Arbitrum One chain id `42161`, block `537905263`
  (`0x200fc86f`, L1 `block.number` 26,739,772, ts `1798593284`). Dossier pin was `537282665`
  (2 days earlier); fresh pin is 622,598 blocks later and state is unchanged.
- **Contracts / code hashes (raw code in `evidence/arbitrum_live_state_raw.json`):**
  - Core `0xAA135b6EB5943B6EB9a6C0d2b4d9184454159670`: 7,326 B, keccak
    `0x05c5599649521bfe7511106c67d257af604005cd21cc491c3ad5a353fc2eff28`; `executioner()`
    = `0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0`, `approvalHandler()` =
    `0x846f737CC05f2fB104c03DcA71E1228351001c42`, `moduleRegistry()` =
    `0x493248DBe86CF948EE3842E976e53Ca89caAb158`, `wrappedNativeToken()` = WETH
    `0x82aF…bAb1`.
  - Executioner `0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0`: **4,107 B** (dossier said 4,108 B
    — 1-byte difference), keccak `0x72e40ac860f3450cff92f516daf596b11b28eb855a0e99313bfde29361a3102a`.
  - Registered Curve module `0x8571eb9b18201dFA3e48fFc5c37B61b52f63A975`: 2,089 B, keccak
    `0xe6196cf0bdccb3a5fbe28f8decd352fc2ede57133c3cf638d6391eaab523fcbc`; registry
    `isModule(module)` = `true`, `registry.slingshot()` = core.
  - Token `0x4CFA50B7Ce747e2D61724fcAc57f24B748FF2b2A`: `name()` = "Fluid USDC", `symbol()` =
    "fUSDC", `decimals()` = 6, `underlyingToken()` = native USDC `0xaf88…5831`; BeaconProxy
    implementation `0xe81a2aca954366a7b6bcf134150c88f397253432` (beacon `0x90AE…Bbf0`).
- **Live state read:** `FUSDC.balanceOf(0x3C6A…) = 91,328` (`0x164c0`); Executioner native 0,
  WETH 0, USDC 0, USDC.e 0, DAI 0. Old Executioner `0x6385…C6FD` has 851 raw fUSDC + 1,555 raw
  USDC.e. Old core `0x5543550d65813c1Fa76242227CbBA0A28a297771` has 0.0281 ETH + 13 DAI (both
  protected). No executioner allowance to module (`allowance(exec,module)=0` before attack).
- **Bug path (deployed code / fork-proven):** `executeTrades(fromToken,toToken,fromAmount,trades,
  finalAmountMin,recipient,feeInInput,feeAmount)` is permissionless and accepts arbitrary
  `moduleAddress` in the registry. The Curve module `swap(curvePool,iToken,jToken,i,j,dx,tradeAll,
  underlyingTokens)` reads `IERC20(iToken).balanceOf(address(this))` in the Executioner's
  delegatecall context (=91,328), calls `approveIfBelow(attackerPool, 91,328)`, then calls
  `curvePool.exchange(...)` on the attacker contract. The fake pool does
  `FUSDC.transferFrom(Executioner, beneficiary, 91,328)` and sends 1 wei WETH to the Executioner;
  core measures its `toToken=WETH` delta (1 wei) and satisfies `finalAmountMin=1`, then sends the
  1 wei WETH to recipient. FUSDC is already gone. Negative control with an unregistered module
  reverts; admin-rescue negative controls revert on all five cores.
- **Dossier vs live difference table:**

| Item | Dossier (block 537282665) | Live (block 537905263) | Difference / reconciliation |
|---|---|---|---|
| Executioner fUSDC | 91,328 raw | **91,328 raw** | unchanged |
| Core / module live | core 7,326 B, module registered | identical + module 2,089 B keccak verified | unchanged |
| Executioner code size | 4,108 B | **4,107 B** | 1-byte dossier typo/size; keccak live verified |
| ETH/USD | $1,607.96 | **$1,534.0076** (Chainlink 153,400,756,130 / 1e8) | −4.6% |
| fUSDC valuation | $0.898297 CoinGecko → $0.08203 gross | **DEX exit 23,399 raw USDC = $0.023395**; Dexscreener pairs = 0 | **dossier overstated gross 3.5×**; CoinGecko NAV not redeemable |
| Fluid redemption | not tested | `erc20Out` reverts `NotEnoughAvailableUserBalance` (0x47bc4b2c) for 91,328 & probes 10k–32,734 | Fluid LP has 182 raw aUSDC + 32,552 raw idle USDC; Aave withdraw capacity < request |
| Gas | 936,430 gas @0.02 gwei = $0.0301, net +$0.0519 | deploy 623,265 + attack 313,186 internal; all-in tx gas est. 1,015,959 = **$0.03133**; with exit swap 1,255,450 = **$0.03872** | Dossier omitted tx intrinsic/calldata and exit swap; live net **−$0.01532** |
| Dossier price source | CoinGecko $0.898297 | CoinGecko still returns $0.898297, but no DEX pairs; only exit pays $0.2562/fUSDC | use real exit liquidity, not oracle/NAV mark |

Deployed selector lists for core/executioner/module/registry/handler are in
`evidence/bytecode_selectors.txt`; full raw RPC calls are in
`evidence/arbitrum_live_state_raw.json`.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum (funding / gas token):** Across SpokePool live quote (`evidence/bridge_quotes_live.json`):
  0.00092 ETH → **0.000915464129097888 ETH**, total relay fee **0.000004535870902112 ETH (~$0.00696)**,
  ~2 s, `minDeposit 0.000323951692323640 ETH` (~$0.4969), L1 spoke `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`
  → Arbitrum spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`. LI.FI gasZip alternative live quote for
  0.00092 ETH: output 0.000917155533209166 ETH, fixed fee $0.0036 + SEND gas $0.0155, ~3 s. Canonical
  Arbitrum One Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (ETH deposit ~10–15 min, L1 gas)
  is the fallback. Arbitrum ETH is the gas token; no swap needed.
- **Arbitrum → ETH (repatriation):** Across live quote 0.001 ETH → **0.000991123721754911 ETH**,
  total relay fee **0.000008876278245089 ETH (~$0.01362)**, ~6 s, same spokes reversed, `minDeposit
  0.000323951692323640 ETH (~$0.497)`. LI.FI gasZip 0.001 ETH → 0.000996273005675112 ETH, $0.0039 fee +
  $0.0040 gas, ~9 s. The ~$0.0234 gross exit is ~0.0000152 ETH, **below Across minDeposit**; bridging
  requires topping up >$0.49 to move <$0.024. Canonical Arbitrum withdrawal requires 7-day challenge +
  L1 claim gas; CEX withdraw min/KYC > value.
- **Fallbacks:** canonical bridge, another fast bridge (Stargate/Hop/Relay), or CEX. All fixed costs
  exceed the entire $0.0234 gross. **Net repatriated value after all bridge/swap costs: negative**;
  dust can only be realized locally (and even local net is negative after gas).
- **Gas-token acquisition:** Bridge ETH directly to Arbitrum (gives native ETH), or swap USDC/WETH on
  Arbitrum Uniswap V3; the exploit needs only 1 wei ETH `value` plus ~0.000021 ETH gas.

## 3. Private mempool / front-running

- **EVM private route:** Arbitrum One is a centralized FCFS sequencer with **no public pending-tx
  mempool**; there is no documented Flashbots Protect / MEV Blocker endpoint for Arbitrum. Submit the
  signed raw transaction directly to a private/own Arbitrum RPC or the sequencer endpoint
  (`https://arb1.arbitrum.io/rpc` or a private provider) rather than a shared public RPC; no bundle
  relay is required because there is no public mempool to sandwich.
- **Copycat analysis:** balance is public and the call is permissionless; any searcher that sees the
  tx or monitors the Executioner can replicate it first and take the 91,328 fUSDC. The attack is one
  atomic call; front-running just consumes the dust. Worst-case loss is gas (~$0.031) plus 1 wei; no
  principal or third-party approval is at risk.

## 4. Flashloan feasibility

All six hypotheses tested with live reads at block `537905263` (`evidence/arbitrum_exit_and_lenders_raw.json`):

1. **Atomic flashloan of required asset (WETH):** Not needed but feasible on-chain. Aave V3 Pool
   `0x794a61358D6845594F94dc1DB02A252b5b4814aD` reserve aToken (aWETH)
   `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8` holds **14,746.8374768208 WETH**;
   `FLASHLOAN_PREMIUM_TOTAL() = 5` bps; Balancer V2 Vault `0xBA12…B2C8` holds **106.28801445776257 WETH**
   at 0 fee. Required borrow is **1 wei WETH** (fee 0–1 wei; repay 1–2 wei). Adding flashloan call +
   callback costs more gas than the 1 wei it supplies and cannot finance gas; the exploit already
   needs only 1 wei and self-mints its fromToken.
2. **Acquisition-only flashloan:** Not applicable — there is no token to acquire; attacker deploys a
   minimal ERC-20 (`fromToken`, self-minted 1 atomic unit) and the malicious Curve pool in one
   contract. Borrowing fUSDC or USDC does not help and adds repayment/fee.
3. **LP/receipt/PT token flashloan:** fUSDC itself is a Fluid BeaconProxy receipt token, but you cannot
   flashloan it to drain the Executioner's balance; there is no LP token needed. fUSDC liquidity on
   lending venues is irrelevant because the attack drains executioner-held fUSDC, not pool liquidity.
4. **Flashloan + collateralized loop:** Not applicable — one-shot 0.091328 fUSDC, no collateral or
   looping market; gross $0.0234 cannot service any loan fee/collateral.
5. **Cross-chain / non-atomic variant:** Not applicable — exploit is atomic within one Arbitrum tx;
   cross-chain is only relevant for funding/repatriation and is uneconomic (above).
6. **Final determination: `unnecessary` (capital is dust).** Required principal = 1 wei ETH; all-in
   local operating capital ~0.0000252 ETH ($0.0387) at live gas; flashloan fee $0; no atomic lender
   improves economics. `flashloan_feasible=false`, provider="unnecessary ..." in `verdict.json`.

## 5. Minimum capital and loopability

- **Principal:** 1 wei ETH (wrapped to 1 wei WETH in the exploit).
- **Gas:** fork-measured deploy 623,265 + attack 313,186 internal; plus deploy tx calldata 2,356 B
  (~37,444 gas), 2×21,000 intrinsic, attack calldata 4 B (64 gas) = **1,015,959 gas** to drain
  = **$0.03133**. Exit approve+swap (46,000 approve + 167,819 swap internal + 21,000 intrinsic +
  ~4,096 calldata = 239,491 gas) = **$0.007386**. All-in local gas **$0.03872**.
- **Min capital vs $500:** local Arbitrum min capital **$0.0387** (fits $500 with huge margin); from
  ETH L1 treasury, Across minDeposit $0.4969 + L1 send gas ≈ **$0.53** (still <$500). Token
  acquisition $0; flashloan fee $0; no lock.
- **Loopability:** **false, loops=0.** One-shot stranded balance; after sweep Executioner fUSDC = 0
  and no repeatable reward/epoch/stream exists. Binding constraint: gross value $0.0234 < gas
  $0.0387 already; no cumulative loop can scale it.

## 6. Maximum profit and siblings

- **Optimized size:** fixed 91,328 raw fUSDC; cannot upsize. Best exit is Uni V3 fee-500 pool
  `0x6d6e11ee57b784ab0b0e5738ad142016d0ac083a` → **23,399 raw USDC** ($0.023395). Fee-100 pool
  → 1,758 raw; fee-3000 pool → 13 raw; Fluid `erc20Out` reverts. **Max extractable gross upper
  bound = $0.023395** (even at zero gas; 213× below $5). Measured net after all local gas =
  **−$0.015323**; maximum net profit at current state is ≤ $0 (do not execute).
- **Sibling table (fresh live reads in `evidence/siblings_live_reads.json` and
  `evidence/core_admin_negative_controls.json`):**

| Target | Chain | Address | Live TVL / balance | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| SlingshotFlex new Executioner | Arbitrum 42161 | `0x3C6A…F69E0` | 91,328 raw fUSDC | $0.0234 gross; −$0.0153 net | **primary, fork-proven** at 537905263 |
| Legacy V2 Executioner | Arbitrum 42161 | `0x6385…C6FD` | 851 raw fUSDC + 1,555 raw USDC.e | ~$0.0023 | dust; separate deploy/tx gas > value |
| Polygon Executioner | Polygon 137 | `0x706c2354737533b99c406d684c15db75d6ebcaf9` | 0.238513 POL native + 166 raw USDT | ~$0.0129 + $0.000166 | ERC20 path not shown; native access unproven; dust (<$5) |
| Base Executioner | Base 8453 | `0x7659452f8bf66282e3d5d064726318fc9bc5a695` | 149 raw USDC | $0.000149 | dust; tx gas > value |
| Base core | Base 8453 | `0xe6338277bc9fde3e3993c5984753dd5a2a79fee1` | **0.120791 ETH (~$185.94)** | $0 | **PROTECTED**: `rescueTokens` eth_call from attacker reverts `Adminable: not a SLINGSHOT_ADMIN_ROLE`; `hasRole(DEFAULT_ADMIN,attacker)=false` |
| Polygon/BSC/Optimism/Arbitrum cores | multi | see evidence | 30.61 POL / 0.0145 BNB / 0.0209 ETH / 0 | $0 | same `SLINGSHOT_ADMIN_ROLE` revert at fresh pins (5 chains tested) |
| Optimism/BSC/Ethereum Executioners | multi | 0xd8b7…/0xf90f…/0x78f2… | 0 native, 0 USDC/WETH checked | $0 | zero/dust |
- **Caps:** real exit liquidity caps above; bridge fixed costs exceed gross; admin balances protected.
- **Duplicates/overlap:** `pocs/INDEX.csv` has only EX-234 for Slingshot; no other EX-01…EX-223
  report or EX-224…EX-416 dossier targets Slingshot or these addresses (grep over all 416 INDEX rows,
  all reports and extractables returned only EX-234 + its own package). No sibling duplicate GO.

## 7. Timing, locks and maturity

- **No gate:** permissionless call immediately; no oracle/epoch/keeper/victim/role. Only preflight is
  that Executioner fUSDC > 0 (currently 91,328 at pin).
- **Locks/maturity:** none. `maturity_days=0`, `maturity_date=""`; `loopable=false`, `loops=0`.
- **Dated calendar:** T0 (2026-12-30T01:14:44Z pin) preflight + sign offline → same block/next block
  deploy + attack (atomic per tx; contract deploy then call) → approved/swap fUSDC→USDC on Arbitrum
  (~seconds) → hold USDC on Arbitrum (repatriation uneconomic). No future maturity date exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Slingshot core/module upgraded, paused, module unregistered, or call path reverts | L | H | run.sh verifies 3 codehashes and live fUSDC balance; fork test 8/8 PASS; abort on mismatch | If upgraded between preflight and broadcast, tx reverts; gas only (~$0.031) |
| Market: fUSDC depeg/liquidity/exit fails; CoinGecko mark not realizable | H | M | Live fork-proven exit 23,399 USDC via fee-500 pool; Fluid erc20Out negative control; gross $0.0234 far below $5 | Price impact/one-sided V3 range; if exit changes, even lower; NO-GO regardless |
| Execution: gas spike, RPC failure, wrong chain/nonce/key handling | M | L | chain-id + codehash + balance preflight; dry-run default; explicit confirmations; key only from env | Higher gas makes net more negative; max loss gas (~$0.03–0.05) |
| MEV/front-running: copycat sweeps Executioner fUSDC first | M | M | Arbitrum no public mempool; private/own-node submission; atomic tx; dust value not worth priority race | Searcher takes dust; loss gas only |
| Bridge/repatriation: Across/LI.FI min deposit $0.497 + L1 gas; canonical 7-day withdrawal | H | M | Live Across/LI.FI quotes; do not bridge; keep USDC on Arbitrum if ever swept | Repatriation negative; NET below $0 |
| Regulatory/legal: token classification, sanctions, CEX KYC | L | L | Permissionless self-custody; no KYC path; tiny notional; not legal advice | No material exposure |
| Counterparty/token behavior: fUSDC BeaconProxy admin/blacklist/emergency mode; WETH standard | L | M | Underlying USDC canonical; fUSDC pro-rata balance read; admin rescue impossible for attacker; tiny amount | Beacon upgrade could alter token, but dex exit tested live; worst-case loss gas |

**Worst-case loss:** gas for deploy + attack (~$0.0313) plus exit attempt (~$0.0074) = **~$0.039**
plus 1 wei; no principal, no bridge funds, no approvals to third parties. If user bridges $0.50 min
to fund, bridge round-trip fees (~$0.02+) plus gas could lose ~$0.06 total vs gross $0.023.

## 9. Execution package

- **Files:** `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`,
  `script/EX234Drain.s.sol`, `test/EX234LiveState.t.sol`, `unsigned_tx.json`;
  vendored unlisted `broadcast/lib/forge-std/`.
- **Commands (from `broadcast/`):**
  - Dry-run (no key): `RPC_URL="https://arb1.arbitrum.io/rpc" RECIPIENT="0xYourAddress" ./run.sh --dry-run`
  - Fork proof: `RPC_URL="<archive-arb-rpc>" forge test --fork-url "$RPC_URL" --fork-block-number 537905263 -vv`
  - Broadcast (NOT RECOMMENDED): export `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX234`,
    `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_NEGATIVE_NET`, then `./submit.sh`.
- **Preflight/abort:** chain id !=42161; codehash mismatch for core/executioner/module; live
  `FUSDC.balanceOf(exec)==0`; missing/wrong confirmation env or broadcast RPC chain mismatch.
- **Simulation/fork evidence:** `evidence/fork_test_fresh.log` (8 PASS), `evidence/broadcast_dryrun.log`
  (`Script ran successfully`, 91,328 live balance). Raw state: `arbitrum_live_state_raw.json`,
  `arbitrum_exit_and_lenders_raw.json`, `arbitrum_fusdc_liquidity_raw.json`.
- **Private-mempool submission:** direct raw tx to Arbitrum sequencer via private/own RPC; no
  public-mempool bundle; see §3.
- **Rollback/exit plan:** attack is atomic; if first deploy succeeds and attack fails, contract is
  harmless; retry only if Executioner fUSDC still >0. After drain, sell fUSDC via Uni V3 fee-500
  pool; **do not** use Fluid `erc20Out` (reverts). If slippage/minOut fails, hold 91,328 fUSDC
  (illiquid); keep USDC on Arbitrum.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blocker: at fresh Arbitrum pin `537905263`, the total
realizable exit value of the only non-dust asset (91,328 raw fUSDC) is **$0.023395** via Uniswap V3
fee-500, and all-in gas is **$0.03872**, giving **net −$0.015323**; even the gross ceiling is 213×
below the $5 GO minimum (shortfall >$4.97). Flashloan is unnecessary (1 wei capital); no loopable
stream exists; repatriation minimum ($0.497 Across + L1 gas) exceeds gross by >20×.
**What would change the verdict:** (a) an exit venue paying ≥$5 for the 91,328 raw fUSDC (requires
~$54.75/fUSDC, impossible for a $1-pegged token unless a new airdrop/claim is attached), or (b) a
material new token balance ≥$5 (net of gas) sent to the Executioner/other Slingshot executor — then
re-run this package for that token; admin-held core ETH (~$186 on Base) remains unreachable
(`SLINGSHOT_ADMIN_ROLE` revert verified on 5 chains).

## 11. Evidence index

- `evidence/arbitrum_live_state_raw.json` — pinned block header/hash/ts, code bytes/hashes,
  core/module/registry/FUSDC/old-executor reads, Chainlink ETH/USD & USDC/USD, Aave reserve data.
- `evidence/arbitrum_exit_and_lenders_raw.json` — fUSDC underlying/LP, Fluid aUSDC/LP balances,
  Uniswap V3 pools fUSDC/USDC at all fee tiers, Aave WETH/aWETH liquidity, Balancer Vault WETH,
  flashloan premium, native balances.
- `evidence/arbitrum_fusdc_liquidity_raw.json` — V3 pool balances/liquidity/slot0 and Fluid LP
  liquidity evidence.
- `evidence/fork_test_fresh.log` — 8/8 PASS fork tests at block 537905263 (deploy 623,265; attack
  313,186; exits fee 100/500/3000; Fluid redeem negative control; partial probes; unregistered module).
- `evidence/fork_probe_exits.log` — fee-500 probe and Fluid partial-redeem probe log.
- `evidence/broadcast_dryrun.log` — dry-run script log.
- `evidence/siblings_live_reads.json` — Polygon/Base/Optimism/BSC/Ethereum executor & core balances.
- `evidence/core_admin_negative_controls.json` — `rescueTokens` revert + `hasRole=false` on 5 cores.
- `evidence/bridge_quotes_live.json` — Across & LI.FI live ETH↔Arbitrum quotes.
- `evidence/gas_and_prices_pinned.json` — gas price/baseFee and Chainlink prices.
- `evidence/calculations.json` — complete arithmetic, flashloan hypotheses, dossier corrections.
- `evidence/bytecode_selectors.txt` — selector tables for core/executioner/module/registry/handler.
- `evidence/UNVERIFIED.md` — unverified items and why none flips the verdict.
