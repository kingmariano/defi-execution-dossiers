# EX-52 — Bunni v1 (`BunniHub` v1.0.1) — Ethereum / Arbitrum / Optimism / Polygon

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:41:47Z / Ethereum block **26682715**
**Dossier:** `extractables/conditional/EX-52-bunni-v1-first-depositor.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The first-depositor donation / share-inflation bug is real in the deployed BunniHub
v1.0.1 (`0xb5087F95...d57fE4`, runtime 22,781 B, keccak
`0xdbdf3c2c...749c7e` identical on Ethereum/Arbitrum/Optimism/Polygon). `_mintShares`
only requires `shares > MIN_INITIAL_SHARES = 1e9` for the first deposit; `withdraw`
can burn all but 1 share; permissionless `pool.mint` donation to BunniHub's
Uniswap V3 position inflates `existingLiquidity`; a later victim deposit rounds to
1 share. At the live Ethereum pin **26682715** a fork reproduces the deterministic
simulated-victim PoC: victim deposits 10 USDC + 0.0067637 WETH (~$20) and receives
1 share; attacker takes 2,499,998 raw USDC + 1,690,935,254,377,575 wei WETH =
**$4.99964** gross (already <$5 before gas/swap at live prices).

**NO-GO:** **no victim deposit exists and the trigger cannot be manufactured
permissionlessly.** No Deposit/Withdraw/Compound/NewBunni/SetProtocolFee/
PayProtocolFee events occurred from dossier pin 26679894 through live pin 26682715;
all 85 active Ethereum BunniToken supplies match the dossier exactly; the only
zero-supply owed-fee token has supply 0 with 1 wei position/owed (no value).
Official Bunni UI multicall + Zap `sharesMin` mitigate the ordinary path; direct
hub/integrator orderflow is not present. Expected profit now is **$0**; max
extractable now is **$0**. Min conditional all-in capital ≈**$12.15** (seed ~$2.00
+ donation ~$10.00 + gas ~$0.15), under $500, but the victim gate is decisive and
even a $20 victim yields <$5 gross. Complete guarded broadcast package included.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chains, pinned blocks, code
| Item | Value |
|---|---|
| Primary chain | Ethereum mainnet, chain id **1** |
| Live pin | block **26682715**, hash `0x86d8df6ca97e5196bb8936e16c9b457eded832ca0cdb576c182ec152fec34e92`, ts `1797903707` = **2026-12-22T01:41:47Z**, gasLimit 60,000,000, baseFee 64,695,388 wei |
| Dossier pin | Ethereum **26679894** (ARB 535408668, OP 161135497, POL 99442831) |
| BunniHub v1.0.1 | `0xb5087F95643A9a4069471A28d32C569D9bd57fE4`, runtime **22,781 B**, keccak `0xdbdf3c2cae70d920fdc1bfc5a216666531effacc69dbf986cc7097bbf9749c7e`; identical at Ethereum pin 26679894 and live 26682715 and at live current blocks on Arbitrum (535528101), Optimism (161152467), Polygon (99465457) |
| BunniLens / BunniMigrator | `0xB73F303472C4fD4FF3B9f59ce0F9b13E47fbfD19` / `0xdf841e93c94cE3b777271FE5E130bf54Ae63C2c9` (same CREATE3 addresses) |
| Owner Safe (2-of-3) | `0x9a8FEe232DCF73060Af348a1B62Cdb0a19852d13`; threshold **2**; owners `0x5f35...364e`, `0xAfD5...A0A0`, `0x1bfD...A71f`; modules **0** |
| Protocol fee | **100,000,000,000,000,000 wei = 0.1e18** at both 26679894 and 26682715 (dossier `state_pinned.json` says 0.05e18 — discrepancy documented below) |
| Pinned pool | Uniswap V3 USDC/WETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (token0 USDC 6, token1 WETH 18); key ticks `-887200,887200`; fresh `getBunniToken(key)==address(0)` at pin |
| Explorer | https://etherscan.io/address/0xb5087F95643A9a4069471A28d32C569D9bd57fE4 |

Source copied from verified artifact in `evidence/source/BunniHub.sol` +
`BunniToken.sol`; code hashes for all 4 chains in `evidence/code_hashes.json`;
pinned headers in `evidence/block_headers.json`.

### 1.2 Bug path in deployed code
In `BunniHub.sol` (`evidence/source/BunniHub.sol`):
- `deployBunniToken(BunniKey key)` is public (CREATE3 salt = `keccak256(abi.encode(key))`);
  anyone can create a fresh BunniToken for any Uniswap V3 pool/ticks.
- `_mintShares` at lines 423–449:
  ```solidity
  if (existingShareSupply == 0) {
      shares = addedLiquidity;
      require(shares > MIN_INITIAL_SHARES, "SMOL");   // MIN_INITIAL_SHARES = 1e9
  } else {
      shares = FullMath.mulDiv(existingShareSupply, addedLiquidity, existingLiquidity);
      require(shares != 0, "0");
  }
  ```
- `withdraw()` (lines 122–190) burns `params.shares` and `removedLiquidity =
  floor(existingLiquidity * shares / currentTotalSupply)` with **no minimum
  remaining share supply**. Thus attacker seeds >1e9 liquidity, withdraws
  `shares-1` leaving `totalSupply=1` and **position liquidity=1**, then directly
  calls `pool.mint(recipient=BunniHub, tickLower, tickUpper, D, data)` (permissionless
  Uniswap V3 position key) to donate `D` liquidity without minting shares.
- Victim `deposit` computes `shares = floor(1 * V / (D+1))`. Choose `D ≈ V/2` so
  victim gets **1 share** (floor), total supply becomes 2; attacker withdraws its
  1 share and takes `floor((D+1+V)/2) ≈ 0.75V` liquidity, netting ≈`0.25V` at
  victim's expense. All calls are unprivileged.
- Known issue acknowledged in Bunni README; official Bunni website combines
  create+first deposit in one multicall and Bunni Zap uses `sharesMin`; direct
  hub/integrator callers remain exposed.

### 1.3 Live state reads at pin 26682715
Raw RPC and decoded values in `evidence/raw_rpc.json`, `evidence/live_state.json`,
`evidence/events_since_pin.json`:
- `owner() = 0x9a8F...2d13`; `protocolFee() = 1e17`; Safe threshold 2, owners
  3 same, `getModulesPaginated` returns empty (0 modules).
- `NewBunni/Deposit/Withdraw/Compound/SetProtocolFee/PayProtocolFee` logs from block
  26679894 to 26682715: **all 0** (BLOCKPI eth_getLogs in 1,000-block chunks;
  topic signatures from IBunniHub.sol).
- All **85** active Ethereum BunniToken `totalSupply()` values at 26682715 match
  the dossier snapshot exactly (0 changed). Zero-supply owed-fee token
  `0x9DcD...9F62` `totalSupply()==0`, pool `0x56d6...fa48` position liquidity 1 wei
  and tokensOwed0/1 = 1 wei (dossier snapshot; no value).
- Fresh key `getBunniToken(USDC/WETH 500, -887200, 887200) == 0x0` (fork `test_pin_state`).

### 1.4 Fork verification at pinned block 26682715 (`evidence/fork_verify.log`)
5/5 tests pass:
- `test_pin_state`: chain 1, hub size 22,781, owner Safe, protocolFee 1e17, pool
  token0=USDC/token1=WETH/fee=500, fresh key unused, active token supply 56, owed
  zero token supply 0, timestamp 1797903707.
- `test_poc_firstDepositorInflation_live`: fresh token; seed deposit 1e6 raw USDC +
  1e15 raw WETH → `addedLiquidity=26,007,193,269`; withdraw shares-1 leaves
  `totalSupply=1`, position liquidity 1. Simulated victim deposit 10e6 USDC +
  10e15 WETH desired → `victim addedLiquidity=260,071,932,695`, donation
  D=130,035,966,347, victim minted **1 share**, `totalSupply=2`. Attacker withdraws
  1 share: removed liquidity 195,053,949,521; **attacker USDC delta 2,499,998 raw
  (+2.499998 USDC), WETH delta 1,690,935,254,377,575 wei
  (+0.001690935254377575 WETH)**; victim USDC loss 10,000,000 raw, WETH loss
  6,763,741,017,588,331 wei.
- `test_negative_control_no_donation`: no donation → victim receives
  260,071,932,695 shares (proportional), attacker deltas **−1 wei USDC / −1 wei
  WETH** (no capture).
- `test_negative_control_minInitialShares_reverts`: dust deposit (1 wei/1 wei)
  reverts (MIN_INITIAL_SHARES protects dust first deposit).
- `test_zero_supply_owed_token_no_value`: owed token supply 0, pool address
  matches, no material value.

### 1.5 Difference table: dossier vs live
| Claim / item | Dossier | Live pin 26682715 | Difference |
|---|---|---|---|
| Hub bytecode | 22,781 B, solc 0.8.15, hash `0xdbdf...c7e` | same bytes/hash on ETH/ARB/OP/POL; ETH pin 26679894 also same | unchanged |
| Owner Safe | 2-of-3, 3 owners, no modules | identical threshold/owners/0 modules | unchanged |
| `protocolFee` | evidence `state_pinned.json` = 50,000,000,000,000,000 (0.05e18) | **100,000,000,000,000,000 (0.1e18)** at both 26679894 and 26682715 | dossier evidence JSON stale/wrong at its own pin; dossier markdown did not state value; no SetProtocolFee event 26679894..26682715; does not affect deposit/withdraw bug |
| Active ETH tokens | 85 tokens snapshot | all 85 `totalSupply` identical; 0 events since pin | unchanged |
| Fork deterministic attack | victim shares=1; attacker +2,499,999 USDC +0.00169285 WETH; ~$5.0033 gross | victim shares=1; attacker **2,499,998 USDC +0.001690935 WETH = $4.99964 gross** | tiny pool/price drift; still <$5 even before gas/swap |
| Victim / trigger | conditional: needs future victim deposit; UI multicall/sharesMin mitigates | 0 events; no victim; no armed token; cannot manufacture permissionlessly | unchanged; NO-GO |
| Owed zero-supply token | 1 wei liquidity, owed0/1=1 | supply 0, unchanged | no value |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ethereum:** none needed — Ethereum mainnet (chain id 1) **is** the ETH
  treasury chain; gas token is native ETH. Minimum capital is for seed/donation
  tokens, not bridge.
- **Token acquisition (USDC + WETH):** buy USDC/WETH on Uniswap V3 USDC/WETH 0.05%
  pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (live pool balances
  ≈8,451,977.68 USDC / WETH balance from evidence) or transfer/CEX; fees 0.05% +
  L1 gas. At pin pool slot0/liquidity captured in `evidence/exit_liquidity.json`.
- **Ethereum → ETH:** no bridge; profit is raw USDC + WETH from attacker's
  `withdraw(1)`. Swap USDC→WETH and WETH→ETH via the same 0.05% pool (≈0.05% fee +
  gas), or hold USDC/WETH. For the $20 simulated victim: $4.99964 gross − ~$0.0025
  swap fee = **~$4.997 net before gas**, still below $5. Fallback: hold USDC/WETH
  or CEX deposit.
- **Net repatriated value:** at current live state **$0** (no victim). Conditional
  deterministic $20 victim net ≈$4.94 after gas/swap; needs larger victim to clear
  $5. No bridge delay/counterparty risk on base case.

## 3. Private mempool / front-running

- **Ethereum mainnet:** use **Flashbots Protect** `REDACTED`
  (default in `submit.sh`), alternatively **MEV Blocker**
  `https://rpc.mevblocker.io`, bloXroute, Merkle or Titan. Exact command:
  `STAGE=arm ... CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh`
  which runs `forge script script/BunniFirstDepositor.s.sol:BunniFirstDepositorScript
  --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv`; or direct
  `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`. Never submit arming
  tx to public mempool.
- **Copycat/front-run analysis:** `arm` is 3+ txs (deploy executor, approvals,
  arm) that reveal a fresh token with totalSupply=1 and donated liquidity; a
  searcher seeing the public mempool could copy the seed or front-run the first
  victim deposit. Official UI uses atomic multicall `deployBunniToken`+`deposit`
  and Zap `sharesMin`, so a victim using the official app cannot be sandwiched /
  rounded; only direct hub/integrator deposits not using `sharesMin` are exposed.
  For a known victim tx, private bundle around victim + harvest could capture, but
  bundle inclusion isn't guaranteed; no victim orderflow exists at pin.

## 4. Flashloan feasibility

- **Atomic flashloan of seed/donation (USDC+WETH): impossible for this attack.**
  The donation D must remain in BunniHub's Uniswap V3 position across a **separate
  victim deposit transaction**; an atomic flashloan must be repaid in the same tx
  and cannot span victim orderflow. Attacker cannot trigger the victim deposit
  permissionlessly, and even in a bundle each tx is separate (flashloan cannot
  cross txs).
- **Acquisition-only flashloan:** unnecessary — capital is ~$12.15 all-in (seed
  ~$2 + donation ~$10 + gas ~$0.15), under $500; no gain from borrowing dust across
  a victim wait. Aave/Balancer USDC/WETH flash fee would add 0.05%/0% but cannot
  solve victim gate. **Verdict: impossible (non-atomic across victim tx), capital
  dust.**
- **LP/receipt token flashloan:** BunniToken shares are ERC20 but the vulnerable
  path is first deposit into a fresh token; no market to borrow a new token;
  existing LP tokens have nonzero supply and are not first-depositor vulnerable.
- **Collateralized loop:** no lending market for fresh Bunni LP tokens; cannot
  manufacture victim; not applicable.
- **Best non-atomic funding:** own USDC+WETH (e.g., 1 USDC + 0.000676 WETH seed,
  5 USDC + 0.003382 WETH donation for a $20 victim), held in a helper until victim
  arrives. Verdict: `flashloan_feasible=false`, provider `""`, fee `$0`.

## 5. Minimum capital and loopability

- **All-in conditional minimum at pin:**
  - seed: 1 USDC + ~0.000676374 WETH ≈ **$1.00 + $1.00 = $2.00**; seed principal is
    mostly recovered after `withdraw(shares-1)` (leaves 1 share = 1 liquidity);
  - donation D=130,035,966,347 (liquidity half victim) requires ≈5 USDC + 0.003382
    WETH ≈ **$10.00**; locked while armed but recoverable by withdrawing the sole
    1 share if no victim appears (totalSupply=1 removes all position liquidity,
    minus rounding/gas);
  - gas ~5 txs (approve/deploy/deposit/withdraw/mint, plus harvest) at ~65 Mwei
    base fee ≈ **$0.15** (estimates; not fork-measured per tx).
  - **Total ≈$12.15**, fits $500 comfortably; for a $500 budget max victim deposit
    ≈$900 → conditional profit ≈$225 gross only if a victim appears. No maturity
    lock if abort; victim-gated.
- **Loopability:** **not loopable.** One attacker cycle requires a fresh token and
  a new victim deposit; after harvest totalSupply=1 victim share remains and
  attacker share 0; cannot repeat without another victim/token. loops=0. If no
  victim, attacker unwinds by withdrawing 1 share; only gas/rounding lost, but
  speculative arming locks donation and has no expected profit.

## 6. Maximum profit and siblings

- **Optimized size at current state:** no victim exists → **expected profit now
  $0 / max extractable now $0**. Conditional on a victim deposit, profit is
  ~25% of victim deposit (subject to `D≈V/2` and rounding); deterministic $20
  victim yields **$4.99964 gross** (attacker USDC delta 2,499,998 raw =
  $2.499998; WETH delta 1,690,935,254,377,575 wei × $1478.4885 = $2.499638;
  total $4.999636) before gas/swap; it is just below $5 and needs a victim
  >~$20 deposit to clear $5. With $500 capital max victim ~$900 → ~$225 gross,
  but only if a direct/integrator victim appears; capped by real victim orderflow
  and liquidity in USDC/WETH pool (deep).
- **Sibling table** (`evidence/live_state.json`, `code_hashes.json`; dossier
  token enumeration 403 BunniTokens):
  | Target | Chain | Address | TVL/liquidity | Estimated extractable (now) | Status | Evidence |
  |---|---|---|---|---:|---|---|
  | BunniHub v1.0.1 | ETH/ARB/OP/POL | `0xb5087F95643A9a4069471A28d32C569D9bd57fE4` | 85 ETH active tokens, ~$23k ETH TVL per dossier | $0 (victim gate) | live vulnerable code, no victim | `code_hashes.json` |
  | Fresh USDC/WETH token | Ethereum | key pool `0x88e6...5640`, ticks -887200..887200 | pool deep (~$8.45M USDC side) | $0 now; $4.9996 on simulated $20 victim | fork-proven conditional; no victim | `fork_verify.log` |
  | Existing active BunniTokens (85 ETH, 140 all chains) | ETH/ARB/OP/POL | see dossier `active_bunni_tokens.json` | ~$26.7k total dossier TVL | $0 | all supplies unchanged at 26682715; min active supply 56 wei; no first-depositor path | `live_state.json` |
  | Existing zero-supply tokens (160 ETH / 263 all chains) | ETH/ARB/OP/POL | e.g. `0x9DcD...9F62` | only 1 wei liquidity, owed0/1=1 wei on one token | $0 | no material value; no events since pin | `live_state.json` |
  | Legacy Bunni hubs v1.0.0/v1.0.2 | 4 chains | `0xa048...4Ea52`, `0x2938...c60D` | 0 NewBunni events/value per dossier | $0 | dormant, not vulnerable active family | dossier |
  | Other EX first-depositor dossiers (EX-12 ICHI, EX-29 Infinite Trading, EX-07 Chamber, EX-74 Firebird) | various | distinct contracts | — | — | no duplicate/overlap; different protocols/addresses; same bug class only | grep `extractables/` |
  | **Cap on total:** victim existence/orderflow (decisive), official UI multicall+Zap sharesMin, no permissionless trigger; liquidity deep but irrelevant without victim. | | | | | | |
- **Arithmetic:** attacker gain = 0.75V − 0.5V = 0.25V; deterministic fork V inputs 10 USDC + 0.0067637 WETH (~$20) → +2.499998 USDC +0.001690935 WETH = $4.99964 gross. Victim loss ~$19.9986 in deposit value vs remaining share worth ~$15.00.

## 7. Timing, locks and maturity

- **Gate:** requires a third-party `BunniHub.deposit` on a key whose BunniToken
  has `totalSupply==1` after attacker seeds/donates. Cannot be triggered
  permissionlessly; no keeper/oracle/epoch gate, but victim orderflow is external.
  Official website multicall deploys+deposits atomically; Zap enforces `sharesMin`;
  direct/integrator deposits are the only theoretical victims. No victim observed
  at pin; next event unknowable.
- **Locks >24h:** none inherently; donation is locked only while armed until a
  victim arrives or attacker unwinds by withdrawing its sole 1 share (recovers
  donated liquidity minus rounding/gas). No maturity date/epoch; no secondary
  market to shorten. Do not arm without a known victim.
- **Dated calendar:** T0 now (2026-12-22T01:41Z) → no victim; do not arm →
  expected profit $0. Hypothetical: T0 arm (deploy/seed/withdraw/donate) → T1
  victim deposit (unknown, external) → T1/same block harvest/withdraw 1 share →
  swap USDC/WETH→ETH same day (no bridge/maturity). If no victim: unwind anytime
  by withdraw(1) before further harm. Gate cannot be manufactured and wait is
  uneconomic.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner Safe upgrade/change/fee, no pause function, state already seeded | M | H | Preflight codehash `0xdbdf...c7e`, owner Safe, protocolFee, fresh key getBunniToken==0, totalSupply==0; fork tests | Owner 2/3 Safe can alter protocolFee / future behavior; target v1.0.1 immutable code (no upgrade proxy), but fee change |
| Market: ETH/USDC price drift changes seed/donation ratio and USD profit | M | L | Fork quote at pin; recompute donation from live slot0 `V/2`; small $ size | Profit still <$5 on $20 victim; larger victim scales |
| Execution: gas spike, RPC failure, nonce/ordering, failed mint callback, key handling | M | M | Helper handles callback; guarded run.sh; chainid/codehash/state checks; no keys in files; dry-run fork | Tx revert loses gas; callback/mint needs token balance; key handling user responsibility |
| MEV/front-running: copycat seeds same key; victim tx sandwich / UI aborts; public mempool reveals arm | H | H | Flashbots Protect/MEV Blocker private submission; official UI multicall+sharesMin blocks natural UI victims; arm only around known victim | Copycat can beat first deposit; victim flow scarce; no private mempool can manufacture victim |
| Bridge/repatriation: none on Ethereum base case; same-chain swap only | L | L | No bridge; USDC/WETH→WETH/ETH on Uniswap V3 0.05% pool; fallback hold/CEX | 0.05% fee + gas; no bridge risk |
| Regulatory/legal: exploit vs victim deposit, securities/stablecoin characterization, sanctions/jurisdiction | L | H | NO-GO read-only; no broadcast; user legal review if victim ever appears | Exploiting a victim's deposit may carry legal/ethical risk; not legal advice |
| Counterparty: victim never acts; official UI/integrator awareness; Safe owners/off-chain | H | H | Do not arm; abort/unwind; monitor deposit events | Victim gate decisive; donation lock/gas if armed; Safe could patch docs/UI |
| Token behavior: USDC blacklist/fee, WETH unwrap, Uniswap V3 position fee accounting | L | M | Actual fork tests with USDC/WETH; tiny amounts; min amount checks on withdraw | USDC can blacklist; negligible size |

- **Worst-case loss:** gas if arm reverts (~$0.15) + any donation dust/rounding if
  unwind; if armed and unable to unwind/unexpected state, up to ~$12.15 working
  capital (seed+donation) at risk; no principal-scale loss if abort promptly.
  Upside conditional $20 victim only $4.9996 gross; needs larger victim for $5 net.

## 9. Execution package

- **Files:** `broadcast/README.md`, `foundry.toml`, `src/BunniFirstDepositorExecutor.sol`,
  `script/BunniFirstDepositor.s.sol`, `test/BunniFork.t.sol`, `run.sh`, `submit.sh`,
  `unsigned_tx.json`.
- **Commands:** `export RPC_URL="<Ethereum archive RPC>"`; `./run.sh --dry-run`
  (preflight + 5 fork tests); broadcast gated by `PRIVATE_KEY`,
  `STAGE=arm|harvest`, params `FUND_USDC/FUND_WETH/SEED_USDC/SEED_WETH/DONATION_LIQUIDITY`
  (arm) or `EXECUTOR` (harvest), `CONFIRM_BROADCAST=YES`,
  `CONFIRM_NO_GO_OVERRIDE=YES` + interactive `BROADCAST`; `./submit.sh` same with
  `PRIVATE_RPC_URL` default Flashbots Protect.
- **Preflight/expected/abort:** chain id 1, head age ≤600s, hub codehash/size,
  owner Safe, protocolFee 1e17, fresh key unused for arm, token totalSupply 0,
  addedLiquidity >1e9, shares >1, after withdraw totalSupply==1 and executor holds 1
  share; harvest requires shares>0. Expected dry-run: preflight prints chain_id=1,
  codehash OK, owner, protocolFee 1e17, Safe threshold 2; 5/5 tests pass; deterministic
  victim shares=1, attacker USDC delta 2,499,998 raw, WETH delta
  1,690,935,254,377,575 wei; no-donation negative control deltas -1/-1 wei; dust
  deposit reverts. Abort on any code/owner/pool/state change, existing token
  supply, missing params, or no observed victim (do not arm speculatively).
- **Simulation/fork evidence:** `evidence/fork_verify.log`, `evidence/dry_run.log`,
  `evidence/negative_controls.log`, `evidence/calculations.json`.
- **Private-mempool submission:** `submit.sh` default
  `PRIVATE_RPC_URL=REDACTED` (alt MEV Blocker/bloXroute/Merkle/Titan);
  exact forge command with `--rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation`.
- **Rollback/exit plan:** if arm reverts, no token/position changed; only gas lost.
  If arm succeeds and no victim, call `harvest`/withdraw the executor's sole 1 share
  to recover seed+donation liquidity; `arm` sweeps leftover funding back to owner.
  If a victim deposit lands, harvest promptly (withdraw 1 share); if harvest fails,
  re-check state/shares and do not blindly retry; never leave armed capital.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blockers:
1. **Victim deposit gate cannot be manufactured permissionlessly.** Live state at
   block 26682715 has zero Bunni events since dossier pin 26679894; all 85 active
   ETH supplies unchanged; zero-supply owed token has no material value;
   `deployBunniToken`/seed/donate alone pay nothing without a later victim deposit.
   Official Bunni UI multicall + Zap `sharesMin` mitigate the normal path.
2. **Current expected profit now = $0, max extractable now = $0.** Deterministic
   fork with a simulated $20 victim yields only **$4.99964 gross** (2,499,998 raw
   USDC + 0.001690935254377575 WETH) — below $5 before gas/swap; needs victim
   >~$20 and a deliverable direct/integrator victim. Min conditional capital
   ~$12.15 (<$500) does not cure the gate.
3. **Dossier state discrepancy:** `protocolFee` is 0.1e18 on-chain at both dossier
   pin and live pin, not 0.05e18 as in `state_pinned.json`; does not affect the
   deposit/withdraw bug but evidence must be corrected.
- **What would change the verdict:** an observed live victim deposit (or credible
  non-atomic integrator orderflow using BunniHub.deposit without sharesMin) into a
  freshly seeded totalSupply=1 token with victim deposit >~$20–$25, plus ability to
  front-run/land arm+donate around it; or a protocol change removing UI mitigation
  and evidence of direct deposits. None exists now.
- **Residual caveats:** Polygon historical archive/token state not re-scanned
  (latest hub codehash matches); official UI/Zap source not re-fetched live
  (`UNVERIFIED`); exact historical block of protocolFee change from stale dossier
  evidence unknown; cross-chain active token supplies not re-read this pass (hub
  bytecode verified on all 4 chains).

## 11. Evidence index

- `evidence/block_headers.json` — Ethereum pinned block 26682715 header (hash,
  timestamp, gasLimit 60M, baseFee) + live Arbitrum/Optimism/Polygon latest headers.
- `evidence/code_hashes.json` — BunniHub runtime size/hash at Ethereum pin, dossier
  pin 26679894, and same CREATE3 address on ARB/OP/POL latest.
- `evidence/raw_rpc.json` — raw `eth_getCode`, `eth_call` owner/protocolFee/Safe
  threshold/owners/modules, logs counts, notes.
- `evidence/live_state.json` — hub owner/protocolFee, Safe details, 85 active ETH
  token supplies match, owed zero-supply token, event counts, fresh key note,
  protocolFee discrepancy.
- `evidence/events_since_pin.json` — zero logs per BunniHub topic from 26679894 to
  26682715.
- `evidence/prices.json` — DefiLlama ETH $1478.48854725, USDC $0.999844 timestamp
  1797902719.
- `evidence/calculations.json` — fork PnL, victim loss, min capital, budget scaling,
  current state $0, protocolFee discrepancy.
- `evidence/exit_liquidity.json` — Uniswap V3 USDC/WETH 0.05% pool slot0/liquidity/
  balances; same-chain funding/exit, no bridge.
- `evidence/fork_verify.log` — 5/5 forge tests at block 26682715 (pin state,
  deterministic exploit, 2 negative controls, owed token).
- `evidence/negative_controls.log` — separate negative-control run (2 tests).
- `evidence/dry_run.log` — run.sh --dry-run preflight + fork output.
- `evidence/unverified.json` — UNVERIFIED blockers: live victim orderflow, official
  UI/Zap behavior, Polygon cross-chain state, historical protocolFee change block,
  legacy hub state.
- `evidence/source/BunniHub.sol`, `BunniToken.sol` — verified source.
- **UNVERIFIED summary:** (a) future/actual victim depositor or integrator
  orderflow (decisive blocker); (b) official UI/Zap `sharesMin` live code re-check;
  (c) Polygon token enumeration/historical archive; (d) protocolFee change history
  (live value verified 1e17 at both pins); (e) legacy hub value states not
  re-scanned this pass.
