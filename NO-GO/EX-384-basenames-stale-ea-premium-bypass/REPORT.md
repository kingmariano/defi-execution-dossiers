# EX-384 — Basenames — Base

**Verdict:** NO-GO · **Category:** no_go · **Confidence:** MEDIUM
**State checked at:** 2026-12-30T07:08:22Z / Base block 77120635 (`0x88f325a3f5f5a250bf997a097de3e84118e1c2b353d7aaf13ed611761d283825`)
**Dossier:** `extractables/conditional/EX-384-basenames-stale-ea-premium-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The stale controller bug is live:** at Base block 77120635, `BaseRegistrar` still has `controllers(EARegistrarController)=true`; `EARegistrarController` (`0xd3e677...`) still uses the zero-premium `ExponentialPremiumPriceOracle` `0x46114792...` (`startPremium=0`, `endValue=0`), while the active `UpgradeableRegistrarController` (`0xa7d260...`) uses the new oracle (`startPremium=100e18`, 50% decay/day). Live available name **`cliche`** (expired, past 90-day grace by 5,667 s) has URC quote **95.556378720998221588 ETH (~$150.1k)** vs EA `discountedRegisterPrice("cliche",365d)=0`.
- **But it is proof-gated and cannot be triggered permissionlessly:** EA exposes **only** `discountedRegister`; its sole active discount (`0xf5f55d...`, 0.001 ETH) uses `CBIdDiscountValidator` `0x6E89...` with current root `0x6e991f...`, requiring `MerkleProofLib.verify(proof, root, keccak256(abi.encodePacked(msg.sender)))`. The historical proof from block 18473572 validates **false** at the fresh pin (fork-tested); there is no on-chain way to obtain or forge a proof for the attacker's leaf, and one use per address only. Without a pre-Aug-2024 cb.id / Coinbase eligibility credential, the only callable path reverts `InvalidDiscount`.
- **No realizable cash exit:** the result is a Basenames ERC-721 name, not ETH. OpenSea snapshot: floor ~0.00001 ETH (~$0.016), 24h volume $0.02, 3.46M supply, 1,262 listed; no observable bid for `cliche`. The ~95.56 ETH avoided premium is not cash; realizable value ≈ $0-$0.02.
- **Minimum capital / loopability:** gas only (~$0.000002 at Base 0.006 gwei; set $0.01 package-level dust) — no token flashloan needed; single use per address, not loopable. **Verdict NO-GO**; flipping requires a current-root Merkle proof for the executing address plus a real buyer/bid for a premium-window name above gas.

## 1. Dossier re-derivation against live state

- **Corrected address:** dossier text wrote `BaseRegistrar` as `0x03c4738Ee98aE44591e1A4F3CaB6641d95DD9a` (38 hex chars, invalid); the deployed address in the dossier's own PoC/artifacts and on Base is **`0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a`** (40 hex chars, code size 8,447, keccak `0x1f879417fc3c65a3111bf79ef584f6a2ea353d175526f3bcb29645cc69d11592`).
- **Contracts and code hashes at pin 77120635** (`evidence/live_state_pinned.json`):
  - `BaseRegistrar` correct address above; `controllers(EA)=true`, `controllers(URC)=true`, `controllers(legacy 0x4cCb...)=false`; owner `0xF7F5D243b7D96452b113858494e98871166B8B83`.
  - `EARegistrarController` `0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA` (size 9,930, keccak `0xa2a3ec3c4f1e48ebe43dd3262ff6c460abe5d82a5afbebb93f43563c981be989`); `prices() = 0x46114792Cc08Baf79006f25Ec9eE23AC64e119ca`; `getActiveDiscounts()` length 1: `(true, 0x6E89d99643DB1223697C77A9F8B2Cb07E898e743, 0xf5f55dcafd77c74cf5ff621cd6531daacd008302c7462bf9e7cda1cf2df6ed42, 1e15)`.
  - Old oracle `0x46114792...`: `startPremium=0`, `endValue=0`, price5Letter `31,680,878`/s, price3Letter `3,168,087,814`/s. New oracle `0x508CFE43...`: `startPremium=100,000,000,000,000,000,000`, `endValue=47,683,715,820,312`.
  - `CBIdDiscountValidator` `0x6E89...` (size 1,440, keccak `0x44a6cc7766642dcd216fbf671a82de60254a76994dc356326d6cf3759f3ddb3c`): `root()=0x6e991f8bf610d9b4bf3f711184fb8fd32c459b2fdbf4a4b7082ff1c9d1771685`, owner `0xF7F5...`. Source: `isValidDiscountRegistration(claimer, validationData)` decodes `abi.encode(bytes32[] proof)` and returns `MerkleProofLib.verify(proof, root, keccak256(abi.encodePacked(claimer)))`.
- **Live available name evidence:** `cliche`: `nameExpires=1790832835`; `isAvailable=true`; at pin timestamp 1798614502, grace ended 1798608835 (90d=7,776,000), elapsed 5,667 s (~0.066 d) into the new oracle's 21-day 50%-per-day decay window. `EA.registerPrice("cliche",365d)=999,088,168,608,000 wei` (no premium), `EA.discountedRegisterPrice=0`; `URC.registerPrice("cliche",365d)=95,556,378,720,998,221,588 wei` (~$150,150 at ETH $1,570.9989). A wordlist scan (`evidence/premium_window_scan.json`) found 249 common 4-6 letter words currently available inside the premium window; `cliche` is directly verified at pin.
- **Proof gate live test:** `CBIdDiscountValidator.isValidDiscountRegistration(HIST_CLAIMER, EA_VALIDATION_DATA)` returns **false** at pin (historical proof from block 18473572 no longer matches current root). `forge test` (`evidence/fork_tests_ex384.log`): `test_live_current_state_blocks_proof` PASS — attacker call with old proof reverts; `test_historical_proof_path` PASS at historical fork block 18,473,571 (warp to `jesse` expiry+grace+1; old proof valid there, EA price 0, registration succeeds). This confirms the code path is real but only executable for an address with a valid current-root proof.
- **EA has no normal register function:** source `EARegistrarController.sol` exposes only `discountedRegister`; there is no `register()`/`renew()` bypassing proof. `discountedRegister` requires `validator.isValidDiscountRegistration(msg.sender, validationData)`, sets `discountedRegistrants[msg.sender]=true` after success (one use per address). `getActiveDiscounts` has only the CBId discount; no weaker validator active.
- **Difference table (dossier vs live):**

| Item | Dossier said | Live at fresh pin 77120635 | Difference / correction |
|---|---|---|---|
| BaseRegistrar address | `0x03c4738Ee98aE44591e1A4F3CaB6641d95DD9a` | correct is `0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a` | dossier text typo (missing `A4`); PoC/artifacts used correct address |
| Pin / state | block 76700000, historical 18473571 | block 77120635, timestamp 2026-12-30T07:08:22Z | state unchanged: EA controller true, old oracle, discount active, root 0x6e991f... |
| Example name quote | `jesse` at warp 2,518,736,050 (2049), quote 100,000,149,153,989,630,288 wei | `jesse` is registered until 2,510,960,049 (`isAvailable=false`); live premium name `cliche` quote 95,556,378,720,998,221,588 wei | dossier's current-state quote was a future warp, not live; live available premium-window name verified |
| CBId proof | historical proof valid historically, invalid current; off-chain gate | historical proof returns false; fork test confirms attacker with old proof reverts; current root nonzero | confirmed; no current-root proof obtainable on-chain |
| Exit value | "resale/use value ≥ avoided premium; not a direct protocol ETH transfer"; ~$155.9k avoided premium | no observable bid; OpenSea floor 0.00001 ETH, 24h volume $0.02, 3.46M supply; namesonbase 5% fee | avoided premium is not cash; realizable ~$0-0.02 → NO-GO |
| Dossier confidence | LOW | persistent bug but proof/exit blocked | verdict NO-GO, confidence MEDIUM (on-chain gate verified; market snapshot less granular) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Gas token:** Base native gas token is **ETH** (L2); no separate gas-token acquisition/swap needed. Base gas price at pin `6,000,000 wei` (0.006 gwei); a `discountedRegister` ~250k gas costs ~0.0000015 ETH (~$0.0024).
- **ETH -> Base:** canonical **Base L1StandardBridge** on Ethereum `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (proxy) -> L2StandardBridge `0x4200000000000000000000000000000000000010`; deposit ETH (e.g., 0.001 ETH), fee = L1 gas only (~$0.01-0.5 depending on gas), time ~1-3 min; minimum ~dust. Fallback: **Across** SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bC64C` (<1 min, small relayer fee), or **Coinbase CEX** ETH on Base (KYC).
- **Base -> ETH:** canonical withdrawal via L2StandardBridge `0x4200...0010` has a **7-day challenge period**; fast route is Across/Stargate (~minutes, small fee) or Coinbase CEX Base ETH withdrawal. For the $0-0.02 name outcome, bridging back to Ethereum would cost more than the asset; `repatriation` is economically meaningless at this size.
- **Net repatriated value:** $0 (or ≤ ~$0.016 if a generic name sells on OpenSea, before gas/bridge; no specific `cliche` bid found).

## 3. Private mempool / front-running

- **Base EVM:** use a private builder relay — **Merkle** (`https://base.merkle.io`) or **bloXroute Base Protect** — via `PRIVATE_RPC_URL` in `broadcast/run.sh`/`submit.sh`; command `PRIVATE_RPC_URL="$PRIVATE_RPC_URL" BASE_RPC_URL="$BASE_RPC_URL" ... bash submit.sh`. Base is an OP Stack chain with a sequencer; there is no fully public Ethereum-style mempool, but sequencer ordering can still allow back-running/front-running of a premium name registration.
- **Copycat analysis:** if an eligible address submits `discountedRegister` for a valuable premium-window name, a watcher with another eligible address/proof could copy the registration for the same name before inclusion (or after seeing the pending tx) if public; the name is first-come-first-served and per-address discount does not reserve the name. Use private RPC/bundle and act quickly. With no proof, there is nothing profitable to protect.
- **NO-GO mitigation:** package default is dry-run; `submit.sh` requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES`, `PRIVATE_KEY`, `MERKLE_PROOF`; keys read from env only.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** n/a — path requires **no token principal**: for 5+ letter names, EA `discountedRegisterPrice` is 0 wei (base 0.000999088 ETH − 0.001 ETH discount = 0); 3-4 letter names require 0.0989/0.03? ETH, but the blocker is a Merkle proof, not capital. No flashloan can manufacture a Merkle proof or a leaf in the current root.
2. **Acquisition-only flashloan:** not needed; gas is dust. If a 3-letter name required 0.0989 ETH, a Base flashloan (Aave V3/Balancer on Base) could supply it but is irrelevant because the proof gate prevents the call; no lender or fee need be used.
3. **LP/receipt/PT token flashloan:** n/a — no LP/receipt/PT token is involved; registration mints an ERC-721 directly.
4. **Flashloan + collateralized loop:** n/a — one registration per address; no loop/repeatable stream; proof is one-time per eligible address and non-transferable without the address key.
5. **Cross-chain/non-atomic variant:** n/a — eligibility is off-chain identity/merkle proof; cannot be bridged or flash-borrowed. The only cross-chain element is ETH for gas on Base (already native).
6. **Final determination:** **unnecessary for capital (gas-only) / impossible for the actual gate** — flashloan cannot supply eligibility proof; exact capital is ~$0.000002 gas; `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum:** Base gas ~250,000 gas × 6,000,000 wei = 0.0000015 ETH ≈ **$0.0024**; registration price for 5+ letter names = 0; for 3-letter name 0.0989 ETH (~$155) if proof existed. Package-level minimum set **$0.01** (dust) and far under $500. No token/asset purchase, no bridge needed for an attempt (Base ETH gas only). Shortfall: none; capital is not the constraint.
- **Loopability:** **not loopable**, loops=0. `discountedRegistrants[msg.sender]` becomes true after one discount; `getActiveDiscounts` only has the 0.001 ETH CBId discount; each eligible address gets one registration; no repeatable stream, no epoch/reward, no profit compounding. Binding constraint: Merkle eligibility per address + one-time use; stop after one registration (and no cash exit).
- **Minimum capital verdict:** $0.01 dust attempt (reverts without proof); not economically meaningful; NO-GO.

## 6. Maximum profit and siblings

- **Optimized live max:** **$0 realizable** (cash). Notional avoided protocol premium at live pin is **95.556378720998221588 ETH ≈ $150,150** for `cliche`; theoretical max at 1 second after grace is 99.999150065821022288 ETH minus endValue (old oracle charges 0). This is an avoided registration fee, not a transfer or cash; resale market floor is 0.00001 ETH (~$0.016) and no bid for `cliche` observed; max realizable after marketplace fees/gas ≈ $0.00-0.02, far below $5. Also requires a valid current-root proof (unavailable).
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| EARegistrarController stale oracle (primary) | Base | `0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA` / old oracle `0x46114792Cc08Baf79006f25Ec9eE23AC64e119ca` | live discount 0.001 ETH, CBId root 0x6e991f...; 249 common premium-window names; cliche URC quote 95.56 ETH | **$0 realizable** (notional 95.56 ETH avoided fee; proof-gated; no exit) | NO-GO: proof unavailable + no cash exit | `evidence/live_state_pinned.json`, `calculations.json`, `fork_tests_ex384.log` |
| UpgradeableRegistrarController (active comparison) | Base | `0xa7d2607c6BD39Ae9521e514026CBB078405Ab322` / new oracle `0x508CFE43aa84b8048cB6d39037cE0dc96d8aDc75` | active production; 7 active discounts; new oracle charges premium up to 100 ETH | $0 | not vulnerable to zero-premium bypass; same proof system | `live_state_pinned.json` |
| Legacy controller | Base | `0x4cCb0BB02FCABA27e82a56646E81d8c5bC4119a5` | `controllers(legacy)=false`; URC stored legacy slot points to legacy, not EA | $0 | removed; only cross-controller one-time 0.001 ETH discount gap (requires proofs) | dossier secondary; live read |
| CBIdDiscountValidator / other validators | Base | `0x6E89d99643DB1223697C77A9F8B2Cb07E898e743` etc. | root-only Merkle validator; other validators (Coupon/Signature/ERC1155/Attestation) not active on EA | $0 | cannot forge; owner-gated root | source/Sourcify; `eligibility_and_market.json` |
| BaseRegistrar / ENS registry | Base/Ethereum | `0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a` / `0xB94704422c2a1E396835A571837Aa5AE53285a95` | core registry; no unprivileged takeover | $0 | no separate path | fork tests; dossier row1 tests |
| Other chains (ENS/L1) | Ethereum | ENS registry/resolver | not this stale oracle/controller | $0 | no duplicate sibling | dossier scope |

- **Overlap/duplicate check:** all 416 `pocs/INDEX.csv` rows searched; only EX-384 mentions Basenames (row 385). No other execution-campaign report references Basenames/EA/CBId validator outside EX-384. No duplicate GO. Known overlap candidates in brief (EX-400/401 vs EX-51, EX-371 vs EX-150) are unrelated.
- **Cap:** eligibility (off-chain proof per address) + one registration per address + no secondary bid liquidity; avoided fee cannot be converted to cash.

## 7. Timing, locks and maturity

- **Gate:** (a) an available name currently in the 21-day post-grace premium window (live `cliche` at 5,667 s elapsed; premium decays 50% per day; after 21 days falls to endValue/normal ~0.000999 ETH) and (b) a valid Merkle proof for the exact `msg.sender` against current root `0x6e991f...`.
- **Manufacturability:** neither gate is permissionlessly manufacturable by an unprivileged actor: the root is owner-only (`setRoot` onlyOwner, no event), the tree leaf is `keccak256(abi.encodePacked(address))`; you cannot insert your address; available names can be registered by anyone, so the premium-window name can disappear at any time. No epoch/keeper/oracle trigger; no time lock >24h.
- **Dated calendar:** N/A for NO-GO. If a valid proof were supplied at T0: T0 preflight (controllers/oracle/discount/root/isAvailable/price); T0+minutes submit `discountedRegister` (gas ~$0.002); T0+minutes own name NFT; exit listing on namesonbase/OpenSea (5% fee), expected proceeds ~$0-0.02 and uncertain/unbounded time for a buyer; Base->ETH bridge only if a buyer pays enough to cover fee.
- **Locks:** none; name expires annually (registration 1 year at 5+ letters; `jesse` expiry far future shows long durations possible).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Eligibility proof unavailable/not held (current root 0x6e991f...; historical proof false; cannot forge leaf; one use per address) | H | H | Only execute if you independently hold valid current-root proof for exact msg.sender; preflight reverts otherwise | H — decisive blocker |
| Smart contract admin: owner `0xF7F5...` can remove EA controller, change price oracle, deactivate discount, rotate root | M | H | Preflight `controllers(EA)`, `prices()==old oracle`, discount active/validator/root; act only if still live | M |
| Market/exit: name NFT floor 0.00001 ETH, 24h volume $0.02, 3.46M supply, no bid for cliche | H | H | Treat avoided premium as $0 cash; do not buy at premium; NO-GO | H |
| Market/timing: premium decays 50%/day; available names get registered; cliche quote moved 98.06 -> 95.56 ETH in ~1h | H | M | Monitor isAvailable/quote; still not cash | M |
| MEV/front-run: copycat registers same premium name from public mempool/sequencer ordering | M | M | Merkle/bloXroute Base private RPC; single tx; act quickly | M |
| Execution/gas: Base gas price spike; tx reverts with InvalidDiscount (gas only ~$0.002) | L | L | Preflight proof validation call; use min gas; abort if proof invalid | L |
| Bridge/repatriation: ETH on Base needs 7-day canonical withdrawal or fast bridge fee; exceeds asset value | M | L | No need to bridge for NO-GO; if sold, use Across/CEX and net fees | L |
| Regulatory/legal: cb.id/Coinbase verification is identity-gated (KYC); using another person's proof unauthorized | L | H | Only own eligible credential; do not use third-party proof/address | L |
| Token behavior: name expiry/renewal; ERC-721 transfer no liquidity; marketplace fee 5% | M | L | None; NO-GO | L |
| Counterparty/oracle: new oracle premium math/timestamp; old oracle frozen at 0 could be changed by owner only | L | M | Preflight oracle addresses/params; owner action could fix or worsen | L |

- **Worst-case loss including gas/bridge:** if attempted without proof, tx reverts, loss ~$0.002 gas (plus negligible Base deposit if starting from Ethereum: bridging ~0.001 ETH costs L1 gas ~$0.01-0.5). If proof supplied and name acquired, cost is gas (and 0.0989 ETH for 3-letter) with illiquid NFT; worst-case ~$155 + gas for a 3-letter name that cannot be sold; for 5+ letter ~$0.002 gas, illiquid name worth ~$0-0.02.

## 9. Execution package

- `broadcast/README.md` — full NO-GO explanation, addresses, commands, env names, preflight/abort, private RPC route, rollback, explorer links.
- `broadcast/run.sh` — default `dry-run` (build + read-only preflight; no signing); `simulate` runs `forge script` with `--sender`; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES`, `PRIVATE_KEY`, nonempty `MERKLE_PROOF`.
- `broadcast/submit.sh` — additionally requires `ACKNOWLEDGE_NO_GO=YES`, `MERKLE_PROOF`, `PRIVATE_KEY`; never prints keys; execs `run.sh --broadcast`.
- `broadcast/script/DiscountedRegister.s.sol` — preflight validates `controllers(EA)`, old oracle, active discount/validator, `isAvailable(name)`, `isValidDiscountRegistration(attacker, proof)`, `price==0`; then calls `EA.discountedRegister{value:0}(request, KEY, proof)`. It intentionally reverts today because no valid proof exists.
- `broadcast/unsigned_tx.json` — unsigned skeleton for chain 8453, `to` EA, `name=cliche`, empty proof (will revert), exact key/value/quote.
- **Exact commands:** `BASE_RPC_URL=... bash broadcast/run.sh dry-run` (no key); `ATTACKER_ADDRESS=... NAME=cliche MERKLE_PROOF=0x... bash broadcast/run.sh simulate` only with a real proof; broadcast blocked by explicit env gates.
- **Simulation/fork evidence:** `evidence/fork_tests_ex384.log` (2/2 PASS: live state blocks old proof; historical block 18473571 proof executes); `evidence/Ex384_fork_test.sol`.
- **Private-mempool submission:** `PRIVATE_RPC_URL=https://base.merkle.io ... bash broadcast/submit.sh` (or bloXroute Base Protect); only relevant if proof actually exists.
- **Rollback/exit:** if tx reverts (expected without proof), only Base gas lost; if tx lands, you hold ERC-721 name with no protocol redemption; sell/transfer via marketplace (namesonbase 5% fee / OpenSea) or keep as identity; no funds left in contracts.

## 10. Verdict and reasoning

- **NO-GO · no_go.** Decisive verified blockers: (1) **eligibility proof gate** — EA only has `discountedRegister`; CBIdDiscountValidator requires a Merkle proof over `keccak256(abi.encodePacked(msg.sender))` at current root `0x6e991f...`; the dossier's historical proof validates false at fresh pin 77120635 (tested in fork), no proof for a controlled address exists on-chain, cannot forge/insert leaf, one use per address; (2) **no realizable cash exit** — output is a name NFT with OpenSea floor 0.00001 ETH, 24h volume $0.02, no bid for `cliche`; the 95.56 ETH avoided premium is not cash and realizable value ≈$0-$0.02 << $5. Either blocker alone is decisive; together they make this a clear NO-GO.
- **What would change the verdict:** provide a valid **current-root Merkle proof** for an attacker-controlled address (cb.id acquired pre-2024-08-09 or Coinbase verification/other eligible leaf) **and** an observable buyer/bid > gas+listing for a premium-window name. Then the one-time zero-premium registration could be executed (category `triggerable_conditional`/`executable_within_budget`, expected realizable = bid − gas/marketplace fee, still limited to one name per address and premium decay).
- **Residual caveats for parent:** `BaseRegistrar` address in dossier text is typo'd (use corrected address); live premium example is `cliche` at pin 77120635, quote 95.556 ETH, not dossier's 2049 `jesse` warp; market floor/volume from OpenSea/web snapshot (API key unavailable) — primary market data is not API-verified; admin owner `0xF7F5...` can fix by removing EA/updating oracle; confidence MEDIUM.

## 11. Evidence index

- `evidence/live_state_pinned.json` — raw Base JSON-RPC at block 77120635 (`0x88f325a3...`, 2026-12-30T07:08:22Z, gas price 6,000,000 wei): controllers, owners, oracles, discount details, roots, `cliche`/`jesse` expiry/availability, EA/URC prices, historical proof validation result, code sizes/keccak hashes.
- `evidence/fork_tests_ex384.log` + `evidence/Ex384_fork_test.sol` — fresh forge tests at Base latest: live state blocks historical proof; historical fork block 18,473,571 proof path succeeds.
- `evidence/calculations.json` — pin, decomposition of cliche quote (95.556378720998221588 ETH), premium decay math, gas, market floor/volume, dossier errors.
- `evidence/premium_window_scan.json` — Multicall3 scan of 52,981 4-6 letter dictionary names: 249 in premium window; example `cliche` verified at pin.
- `evidence/eligibility_and_market.json` — validator source/root/leaf, active discount details, proof blocker, OpenSea/namesonbase market exit evidence and caveat.
- **UNVERIFIED blockers:** (1) current-root Merkle proof availability/eligibility for the operator's address (off-chain credential not verifiable here; no proof in hand; historical proof invalid); (2) exact live marketplace bid/offer for `cliche` (OpenSea API returned UNAUTHORIZED; snapshot from web search used; namesonbase offers not machine-readable); (3) current Base head after pin (state checked at pin; pinned state still live per fork test).
