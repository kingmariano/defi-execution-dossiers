# EX-312 — Lympo — Polygon

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:25:36Z (Polygon block 99,925,600)
**Dossier:** `extractables/conditional/EX-312-lympo-sig-malleability.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed claim contract `0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a` really does accept both
an ECDSA high-s malleated twin and trailing bytes appended after the 96-byte `(v,r,s)` tuple,
while keying `usedSig` on the full `bytes` argument. A fork at fresh block **99,925,600** confirms
that the top historical voucher (7,890 SPORT to `0x611909...`) can be replayed **27×** to drain
**213,030 SPORT**, leaving 518.461256456 SPORT. **However, the signed digest includes
`msg.sender`**: live `eth_call` returns `verify=false` for any caller other than the bound
historical claimant, and all 386 historical claimants are ordinary EOAs or EIP-7702 delegation
accounts with no permissionless call path. No capital, flashloan, oracle, or timing gate is
needed (gas-only ≈ $0.003), but the exploit requires the private key of a historical claimant
we do not hold; **attacker-accessible net now = $0**. Even in the hypothetical claimant-key case,
selling 213,030 SPORT across the only three QuickSwap V2 pools yields only **~$12.38 gross
(~$12.2 net)** after slippage, gas and bridge; the dossier's "net_usd=0" understated this exit
but its "permissionless given one claimant address" framing is wrong.

## 1. Dossier re-derivation against live state

- Protocol/chain: Lympo SPORT claim contract on Polygon (chain id 137).
- Contract `0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a`: runtime **2,731 bytes**, keccak
  `0x2d217d329311ab165416e23c9394589597f4722731913d48e663ed89fdccda0e` — identical at dossier
  block 99,829,900 and fresh block **99,925,600**
  (`0x7543c986e997b5bbc3aae29c213e653fea068ad5fc8df39a7a0115e6519042f0`, ts 1798593936).
  Not a proxy; no upgrade/pause path.
- Bug path (reconstructed from runtime bytecode and re-verified by fork): `verify(token, amount,
  deadline, sig)` hashes `keccak256("\x19Ethereum Signed Message:\n32" ||
  keccak256(abi.encodePacked(msg.sender, token, amount, deadline, address(this))))` and compares
  `ecrecover` to `verifyAddress() = 0x57765e6916408c2ac49ff84a8fb53d8c48738091`. `claim(...)`
  checks `usedSig(sig)` (mapping keyed by keccak of the entire `bytes` argument), calls
  `verify(...)` which does `abi.decode(sig,(uint8,bytes32,bytes32))` (trailing bytes ignored),
  marks `usedSig(sig)=true`, and transfers `token` to `msg.sender`. `deadline` is never compared
  to `block.timestamp`.
- Live reads at block 99,925,600 (`evidence/raw_rpc_polygon_pin.json`):
  - claim SPORT balance = `213548461256456000000000` = **213,548.461256456 SPORT** (unchanged).
  - SPORT totalSupply = 1,250,000,000; claim owner/verifyAddress = `0x57765e...8091`.
  - top voucher base `v=28,r,s`: `usedSig(base)=true`; extended `base||uint256(1)`:
    `usedSig=false`; `verify(SPORT,7890e18,1442397427550,base||1)` from `0x611909...` = **true**;
    from attacker `0x...bEEF` = **false**; same false for the 68 SPORT malleated voucher and for
    any other caller.
  - topic claimant `0x611909...` is an EOA (code `0x`, nonce 98, 25,114 SPORT).
- Fork proof at fresh pin (`evidence/LympoFreshFork.t.sol`, `evidence/fork_lympo_fresh.log`,
  4/4 PASS): top claimant replays 27 times → +213,030 SPORT; claim left 518.461256456 SPORT;
  28th reverts; attacker call reverts `invalid signature`; 68 SPORT high-s malleated twin pays
  the original caller.
- Historical claimants: 386 unique addresses from 455 claim events. Batch `eth_getCode` at pin
  (`evidence/claimant_code_scan.json`): **378 plain EOAs, 8 code-bearing = 23-byte EIP-7702
  delegation designators**:
  - 5 → `0x63c0...e32b` MetaMask `EIP7702StatelessDeleGator` (verified source; execution needs the
    EOA's signed delegation/userOp);
  - 2 → `0x31a1...1ad7` `Forwarder` (verified source: only `receive()` ETH forward, no arbitrary call);
  - 1 → `0x98a6...2d00` unverified 1,302-byte sweeper whose only action forwards token balances to
    fixed address `0x000b300b0eb3d6cd66b53aa6fa557a6cd8c6ce99` (not attacker).
  No contract claimant exposes an unauthenticated path to make `claim()` run with `msg.sender` =
  the claimant.

### Dossier vs live difference table

| Item | Dossier said (block 99,829,900) | Live at 99,925,600 / fork | Difference |
|---|---|---|---|
| Claim contract code | 2,731 B, same hash | 2,731 B, `0x2d217d...0e` | none |
| Claim SPORT balance | 213,548.461256456 | 213,548.461256456 | none |
| Top voucher / caller | 7,890 SPORT to `0x611909...` | same, still usedSig(base)=true | none |
| 27 replay payout | 213,030 SPORT | 213,030 SPORT (+0.0032 gas) | none |
| Caller binding | "attacker must control claimant" (stated) | proven: verify(attacker)=false; 386 claimants no public path | dossier still labels it EXTRACTABLE/conditional |
| SPORT exit | "no DefiLlama price, illiquid, net_usd=0" | 3 QuickSwap V2 pools, ~$412 total TVL, DexScreener price $0.000022; hypothetical exit $12.38 gross | dossier understated exit; our number is higher but unreachable |
| Gate type | "requires control of historical claimant" | requires **private key/authorized signature** of one of 386 claimants or backend signer `0x57765e...`; not permissionless | decisive NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum is the treasury chain. Live Relay quotes (`evidence/bridge/`):

| Route | Quote | Total impact | Time | Fallback |
|---|---|---|---|---|
| ETH → Polygon (gas POL) | 0.001 ETH → **27.905991765 POL** (`relay_eth_to_polygon_small.json`) | −$0.036062 (−2.33%, fixed-cost dominated) | ~seconds | LI.FI/Jumper, Polygon PoS PoS bridge, CEX; acquire POL only |
| ETH → Polygon larger | 0.01 ETH → **284.881228078 POL** | −$0.075252 (−0.49%) | ~seconds | same |
| Polygon → ETH (profit) | 100 POL → **0.003472854770 ETH** (or 300 POL → 0.010459256251 ETH; 30 POL → 0.001032037928 ETH) | −$0.029347 / −$0.014691 / −$0.024804 | ~seconds | Polygon PoS bridge (7-day exit), swap POL→USDC→Relay/CEX |

Gas token is POL (native); gas price at pin 28 gwei; the exploit itself needs no token principal.
Funding gas from ETH costs at least the 0.001 ETH ($1.539) bridge input (≈ $1.51 after impact);
if POL already exists, gas is only ~0.056 POL ($0.003). Fallback CEX withdrawal is slow/KYC and
unnecessary. Hypothetical $12.38 token exit → swap SPORT→POL/TOWER/REVV on QuickSwap, then
POL→ETH via Relay (~0.5–1.5% + fixed). Net after all bridge/gas ≈ **$12.2** — but unreachable
without a claimant key. No approval or token bridge contract is required.

## 3. Private mempool / front-running

Polygon PoS (Bor/Heimdall) has a public validator mempool; there is no canonical permissionless
Flashbots Protect/MEV-Blocker relay for Polygon. Private submission options: Polygon Private
Mempool official endpoint (paid/allowlisted from Polygon dashboard, `PRIVATE_RPC_URL`),
bloXroute Polygon `private_tx` (`https://api.blxrbdn.com/`, Authorization from env `BLXR_AUTH`),
or own Bor node set as `RPC_URL`. Submission command is the guarded `broadcast/submit.sh` (only
after the signer check equals the historical claimant). Copycat analysis: the 4-byte selector and
public historical signatures are already visible on-chain. A searcher can copy the calldata, but
the digest binds `msg.sender`, so a copycat from a different address fails `verify()` (live and
fork proven); a copycat cannot steal value. Only another transaction from the *same* claimant
key competes (nonce race), and the claimant's own replay is a self-payment. Residual risk is
near zero for theft; ordering risk only matters to the claimant.

## 4. Flashloan feasibility

Required working capital = **0 SPORT** (claim pays from the contract); only gas is required:
~0.05588 POL ($0.0030) at 28 gwei for 2.0M gas (`evidence/calculations.json`).

1. **Atomic flashloan of required asset**: not applicable/needed. There is no required token
   principal. Still checked lenders: Aave V3 Polygon Pool `0x794a...814aD` holds **0 SPORT**
   (no reserve), Balancer V2 Vault `0xBA12...2C8` holds **0 SPORT**; Uniswap V3 factory returns
   `0x0` for SPORT/WPOL, SPORT/USDC, SPORT/USDT, SPORT/WETH at all fee tiers; QuickSwap V2
   SPORT/WPOL pair `0x46c7...ad47` holds 6,361,429.9 SPORT but flash-borrowing SPORT cannot help
   (no deposit needed, must repay same tx, and cannot change msg.sender). Native POL gas cannot
   be flashloaned.
2. **Acquisition-only flashloan**: no token or position to acquire; the voucher signature is
   already public calldata; buying SPORT/LP does not make attacker the claimant. N/A.
3. **LP/receipt/PT token flashloan**: QuickSwap LP tokens exist for SPORT/WPOL, SPORT/TOWER,
   SPORT/REVV, but holding or borrowing LP confers no signature standing. N/A.
4. **Flashloan + collateralized loop**: no SPORT lending market (Aave 0 balance, Balancer 0);
   looping cannot bind msg.sender to an existing claimant. N/A.
5. **Cross-chain / non-atomic variant**: same contract at `0xD3d45...` has no code on Ethereum,
   BSC or Base (`eth_getCode = 0x` checked); the signed preimage also includes token address and
   `address(this)`; even a same-address deployment elsewhere would still bind the claimant. Claim
   is atomic single-tx; best funding is gas-only bridge.
6. **Final determination: unnecessary (capital dust) and access impossible.** `flashloan_feasible
   = false`, `flashloan_provider` explains gas-only dust and 0 SPORT lender liquidity,
   `flashloan_fee_usd = 0`.

## 5. Minimum capital and loopability

- All-in minimum capital: **gas-only 0.0559 POL ≈ $0.0030** (1,995,581 gas at 28 gwei; plus a
  little for tx overhead), or **~$1.54** if sourcing POL from ETH via Relay 0.001 ETH → 27.906
  POL (impact −$0.0361) and a roundtrip exit fee. No principal, flashloan fee, token acquisition
  or lock. Well under the **$500 budget**. `min_capital_usd = 1.54` in verdict.json includes the
  verified 0.001 ETH funding quote; on-chain gas-only floor is $0.0030.
- Loopability: **not loopable** (0 loops). The 27 replays are one contiguous drain of the current
  213,548.46 SPORT claim balance in a single transaction (or batched); once 213,030 SPORT is paid,
  only 518.461256456 SPORT (< 7,890 voucher) remains, so a 28th reverts. There is no time/epoch
  accrual, decay, or permissionless gate to manufacture. Cumulative profit for an unprivileged
  actor is 0 at all horizons; for a hypothetical claimant it is ~$12.2 realized once, immediately.

## 6. Maximum profit and siblings

Optimized size = take the full remaining balance: 27 × 7,890 = **213,030 SPORT**. Live exit math
(`evidence/calculations.json`, `evidence/sport_pool_reserves.json`):

| Exit pool (QuickSwap V2) | Reserves | 24h volume (DexScreener) | SPORT in | Token out | USD at live price |
|---|---|---|---:|---:|---:|
| SPORT/WPOL `0x46c753...ad47` | 2,528.765 WPOL / 6,361,429.9 SPORT | $1.33 | 213,030 | 81.7009 WPOL | $4.4265 |
| SPORT/TOWER `0xf84EAb...c2831` | 613,199.88 TOWER / 2,229,160.7 SPORT | $1.48 | 213,030 | 53,342.34 TOWER | $4.2579 |
| SPORT/REVV `0x5005a8...EC49` | 300,112.92 REVV / 894,315.77 SPORT | $0.13 | 213,030 | 57,595.44 REVV | $3.6987 |
| **Total gross** | TVL $273.8 / $99.7 / $38.9 | ~$2.9/day | | | **$12.3832** |

Less gas $0.0030 and bridge ~$0.03–0.15 → ~$12.2 net **only if a claimant key is controlled**.
Attacker-accessible max now = **$0** (verdict `max_profit_usd=0`). Caps: caller-bound signature
(decisive), then thin DEX depth/total pool TVL ~$412 and near-zero volume.

Sibling / duplicate table:

| Target | Chain | Address | TVL / bal | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Same claim bytecode | Polygon | `0xD3d45...E9a` | 213,548 SPORT (~$4.6 spot, ~$12 exit) | $12.38 conditional on claimant key | NO-GO (gate) | fresh pin + fork |
| Claim bytecode on ETH/BSC/Base | ETH/BSC/Base | `0xD3d45...` | code `0x` | 0 | none | `eth_getCode` |
| NftStakingV2 pools (3) | Polygon | `0x696b...a884`, `0x657a...fafe`, `0xe7f9...d5d3` | 84,005.87 / 48,034.57 / 46,941.90 SPORT (dossier-pinned) | 0 unprivileged | verified source, owner/role-gated; not same bug (dossier audit; balances not freshly re-audited) | dossier evidence |
| Old NftStaking pools | Polygon | `0x04be...3b60`, `0xdda4...f462` | 227,540.49 / 272,029.27 SPORT (dossier-pinned) | 0 | expired/owner-gated per dossier (UNVERIFIED fresh) | dossier evidence |
| TokenVesting / SportDistribution | Polygon | `0xf51d...ce89` / `0x...` | 25.84M / 15.54M SPORT (dossier-pinned) | 0 | owner/beneficiary gated | dossier evidence |

Overlap: `pocs/INDEX.csv` has only EX-312 for Lympo; no EX-01…EX-223 report targets Lympo; no
prior campaign duplicate. The claim bytecode cluster `0x2d217d...` has count 1 in the 165-contract
Polygon address set. No shared-family issue with EX-400/401 or EX-371.

## 7. Timing, locks and maturity

No time gate: `claim()` is callable immediately; `deadline` is not enforced on-chain (all
observed deadlines are in the future anyway). Maturity 0 days, no lock. Dated calendar:
T0 = broadcast from bound claimant (one tx, 27-claim loop); T0+~5s = SPORT received by claimant;
T0+minutes = swap to POL/TOWER/REVV on QuickSwap; T0+seconds-minutes = Relay POL→ETH; no
maturity/lock. Shortening/bypassing the caller gate: impossible on-chain; the only bypass is
control/authorization of a historical claimant or the backend `verifyAddress` EOA
`0x57765e...` (owner role). Neither is permissionless.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (claim fixed/upgraded, code change, revert) | L | M | Codehash checked at fresh pin; not a proxy; no upgrade path; preflight checks codehash/verifyAddress/usedSig/balance; fork test passes | low; owner could change verifyAddress only |
| Market (SPORT exit slippage/liquidity, price collapse) | H | H | Only 3 QuickSwap pools ~$412 TVL, volume ~$3/day; compute constant-product slippage (~$12.38 gross for 213k SPORT); would need splitting/market-making | high; realizable value sensitive |
| Execution (RPC timeout/revert/nonce/gas spike) | L | L | Reliable RPC, preflight, gas 2.0M estimate with headroom, single tx loop; revert leaves state unchanged | low |
| MEV/front-running (copycat theft/sandwich) | L | L | Caller-bound signature prevents copycats passing verify; private RPC (Polygon Private Mempool/bloXroute/own node) used for claimant broadcast; exit swaps could be sandwiched | low for claim; exit slippage protected by min-out |
| Bridge (Relay/canonical failure, quote drift, minimum) | L | L | Relay 0.001 ETH→27.906 POL live quote; fallback LI.FI/Polygon PoS bridge/CEX; only needs gas on Polygon; profit asset bridged back via Relay with 30/100/300 POL quotes | low |
| Regulatory/legal (illiquid gaming token, no KYC/allowlist) | L | M | Ordinary token claim/swap; no mixer/sanctions; SPORT not sold as security here; keep records | low-medium |
| Counterparty/admin (deployer EOA owns contracts and backend signer; can rotate verifyAddress/withdraw?) | M | H | Deployer `0x57765e...` is owner+verifyAddress; could change verifyAddress; claim contract holds no owner-withdraw of SPORT visible but owner can setVerifyAddress; no pause; single owner is trust boundary | material if relying on future vouchers; current balance static |
| Key/victim dependence (requires historical claimant private key; not permissionless) | H | H | Cannot be mitigated; 386 EOAs/EIP-7702 accounts; no unauthenticated path; only an authorized claimant/signer action unlocks value | **decisive — NO-GO** |

Worst-case loss: gas ~$0.003 (Polygon), or ~$1.57 if funding via a 0.001 ETH bridge roundtrip;
no principal is at risk and no lock exists. If executed by a claimant, worst realistic case is
less than the $12 gross due to thin exit liquidity and slippage.

## 9. Execution package

Files in `broadcast/`: `README.md`, `foundry.toml`, `run.sh`, `submit.sh`, `tx_unsigned.json`,
`script/LympoReplay.s.sol`. The script has no dependencies; it checks chain id 137, claim
codehash, verifyAddress, usedSig(base), claimant vs attacker `verify()`, previews one local
simulated claim in `DRY_RUN=1`, and only broadcasts with `DRY_RUN=0` + `PRIVATE_KEY` whose
address equals `0x611909...`; any other signer aborts with the NO-GO message. `run.sh` runs all
cast preflights and `forge script ... -vvv` (no `--broadcast`) by default; `submit.sh` requires
`CONFIRM_BROADCAST=YES_BROADCAST_EX312_CONDITIONAL_KEY`. Env names only: `RPC_URL`,
`PRIVATE_KEY`, `CONFIRM_BROADCAST`. Dry-run evidence: `evidence/broadcast_dryrun.log` (preflight
printed claim balance 213,548.461256456, codehash, local simulation success, no broadcast).
Private submission: Polygon Private Mempool `PRIVATE_RPC_URL`/bloXroute `BLXR_AUTH` or own node.
Rollback: each claim reverts atomically; stop after maxIter=27 replays; residual 518.46 SPORT
stays in the claim contract; no approvals/locks to revoke. Never broadcast from an unrelated key
(the script blocks it).

## 10. Verdict and reasoning

**NO-GO (`no_go`)**. Decisive blocking fact: the voucher digest binds `msg.sender`; fresh live
`eth_call` and fork prove the top 7,890 SPORT voucher verifies only for historical claimant
`0x611909...` and returns false for an attacker. All 386 historical claimants are EOAs or
EIP-7702 delegation accounts whose call paths are signature-gated, receive-only, or sweep to a
fixed third-party address; no contract claimant exposes a permissionless claim. The backend
signer `0x57765e...` key/role is also not held by us. There is no permissionless trigger, so this
is a privileged-key/victim-key gate we cannot satisfy; the dossier's "conditional" label is
correct about the gate but it is not executable now.

What would change the verdict: (a) authorized control of any historical claimant private key
(any of 386, ideally the top 7,890 SPORT voucher) or (b) the backend `verifyAddress` key signing
a voucher for an attacker-controlled address. Then a single atomic tx would claim 213,030 SPORT
and net ~$12.2 after gas/bridge (still thin-liquidity/slippage-sensitive). Residual caveat for
the parent: `max_profit_usd` is recorded as 0 for attacker-accessible value, with the
hypothetical claimant-key gross $12.38 and net ~$12.2 documented here.

## 11. Evidence index

- `evidence/raw_rpc_polygon_pin.json` — block header 99,925,600, code+hash, balances, verify/
  usedSig eth_calls (caller-bound true/false), owner/verifyAddress, gas price, top EOA check.
- `evidence/claimant_code_scan.json` — all 386 unique claimants' code at pin; 8 EIP-7702 designators.
- `evidence/dex_pool_lookup.json`, `sport_pool_reserves.json`, `dexscreener_sport.json`,
  `geckoterminal_sport.json`, `geckoterminal_pools.json`, `pol_price.json`, `tower_price.json`,
  `revv_price.json` — live DEX pools, reserves, prices, volume.
- `evidence/flashloan_checks.json` — Aave V3/Balancer/QuickSwap SPORT balances.
- `evidence/LympoFreshFork.t.sol`, `fork_lympo_fresh.log` — 4/4 fork tests at fresh pin.
- `evidence/bridge/*.json` — Relay ETH↔Polygon quotes (0.001/0.01 ETH, 30/100/300 POL).
- `evidence/calculations.json`, `calculations.md`, `state_summary.json` — arithmetic.
- `evidence/broadcast_dryrun.log` — dry-run preflight + local simulated claim (no broadcast).
- UNVERIFIED: sibling Lympo staking/vesting contract fresh balances/audit (dossier-pinned only;
  irrelevant to `0xD3d45...` claim path). No secrets/keys in evidence or broadcast files.
