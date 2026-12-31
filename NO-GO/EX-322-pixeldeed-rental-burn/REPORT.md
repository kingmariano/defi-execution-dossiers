# EX-322 — PixelDeed — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:46:08Z / Robinhood Chain block 149470150 (`0xcc5da6b7bd85846e35256ec90fe7d5f0f7da2960a91a623388b265083bcf2cca`)
**Dossier:** `extractables/conditional/EX-322-pixeldeed-rental-burn.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The bug is real and still live** at fresh pin 149470150: `PixeldeedNFT.burnForMerge` (owner-only) lacks the active-rental check present in `MergeController.merge/split`. An owner can list a token, receive rent paid upfront by a renter, burn the token, and re-mint the same cells from a fresh address in PublicPhase. Fork test at the fresh pin PASS 5/5; codehashes byte-identical to dossier.
- **But the expected net now is $0 and extractable protocol value is $0.** The "profit" is the renter's voluntary `msg.value`; at the fresh pin there have been **0 `Rented` events ever** (full scan blocks 48,028,163–149,470,150), 10 distinct active rental listings all with `rentalOf=(0,0)`, and all four PixelDeed contracts hold **0 ETH**. There is no protocol pool and no way for the owner to force a third party to call `rent()`.
- **Self-rental is a net loss:** paying 0.01 ETH returns 0.00975 ETH and burns 0.00025 ETH protocol fee ($0.3859) plus gas (fork-verified). No loop exists because every cycle requires a new paying victim and a fresh re-minter address.
- The dossier's nominal 0.01 ETH example would yield **0.00975 ETH = $15.05** at live ETH $1,543.68 (dossier used $1,536 → $14.98) *only if a victim voluntarily pays*. That is a victim-dependent theft of a renter, not an extractable protocol opportunity; **NO-GO**.
- Live discrepancies: dossier said 14 active rental listings — live is **10 distinct active** (14 `ListedForRent` events, 1 cancelled token 44, duplicate/relist events for 44/337); dossier said 43 active marketplace listings — live is **37 distinct active** (50 Listed / 3 cancelled / 3 sold, relists overwrite); 0 `Rented` confirmed.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** PixelDeed, Robinhood Chain (chain id 4663), four immutable contracts created by deployer `0x99eAA018Ca518D79be021C62A9919DC0c1013C29` at blocks 48028161–48028163:
  - `PixeldeedNFT` `0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810` — runtime **15,389 B**, codehash `0x96a216e532f86ef6abdcfb324cc205fcbefe5f7e29f68185c08d49d6c8930571` (unchanged).
  - `Marketplace` `0xfCb0Db509dBBF995F692f7B84Ab8423542270DeF` — 4,790 B, `0x323bc2bfbddf7bcaaadd99d25f2449b7a95c7d60e1ce7591c3bd791ae92c607e`.
  - `MergeController` `0xDa22790487177788F2e221618415bb91fCcA69c3` — 5,873 B, `0x6fdccf88a8ef7b706d554f422b858b5e16690737b4a2ced388ab43dbc4467b9e`.
  - `RentalManager` `0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7` — 5,641 B, `0xcfd788fd4b255653a89e4ca4b2f9c06e7b1f7f75ec6a09d8f00584db98b766db`.
  - Treasury `0x56e6c7A1Ed5b9Be41785C89e1ccC2297D470eeF8`; deployer `0x99eAA018…` (both EOAs; protocol contracts all 0 ETH).
- **Exact bug path in deployed code:** `RentalManager.rent(tokenId, numDays)` is payable, requires an active listing owned by the caller at list time, no unexpired rental, `msg.value >= pricePerDayWei * numDays`; pays 97.5% to `nft.ownerOf(tokenId)` immediately and 2.5% to treasury, stores `rentalOf[tokenId]=(renter, expiresAt)` — no escrow/refund/cancel path. `PixeldeedNFT.burnForMerge(tokenId)` only checks `ownerOf(tokenId)==msg.sender` then `_burnAndFree` (free bitmap rectangle, `_burn`, delete position/metadata) and **never checks `RentalManager.userOf(tokenId)` nor clears `rentalOf`**. By contrast `MergeController.merge/split` call `_requireNotRented(tokenId)` via its wired `rentalManager`. A contract owner can even burn atomically inside the `owner.call{value:ownerProceeds}` payment callback during `rent()`. After burn, freed cells can be re-minted free by a fresh address in PublicPhase (`mintPublic`, `publicClaimed` one-shot per address); `nextTokenId` becomes 1632. `editAdAsRenter` still succeeds after burn (writes deleted metadata).
- **Live state at 149470150:** `currentPhase=4` (PublicPhase), `nextTokenId=1631`, `adminPhaseCellsMinted=1000`, all **10,000/10,000** grid cells occupied, `paused=false` on NFT/Marketplace/MergeController/RentalManager; `MergeController.rentalManager=0xF26B…603f7`; roles: `DEFAULT_ADMIN_ROLE` only deployer, `ADMIN_MINTER_ROLE` only deployer, `MERGE_CONTROLLER_ROLE` only MergeController, `RENTAL_MANAGER_ROLE` only RentalManager, `MODERATOR_ROLE` none of checked; token 1 owner `0x3E661ac2…aF90d`, position (40,40,20,20); all four protocol contracts native ETH = **0**.
- **Event scan (full deployment block 48,028,163 → pin 149,470,150, 10M-block chunks):** `Rented` = **0**; `ListedForRent` = 14; `RentalListingCancelled` = 1 (token 44 at block 64298893) → **10 distinct active rental listings** (47, 57, 88, 246, 303, 337, 507, 607, 1501, 1548), each `listingOf.active=true`, `ownerOf` set, `rentalOf=(0,0)`. Marketplace: `Listed`=50, `ListingCancelled`=3, `Sold`=3 → **37 distinct active listings**; cheapest buyable = 0.001 ETH (tokens 530/784, owner==seller); token 1142 at 0.001 ETH is stale (listing seller != current owner, so `buy` would revert).
- **Still reachable?** The owner-side burn path is reachable (fork test `test_bug_still_live_rent_burn_remint` PASS), but the **profit path is not**: no renter has ever paid and no rent can be forced. Fork test `test_no_third_party_can_be_forced_to_rent` confirms `rent()` with zero value reverts and `userOf` stays 0; `test_self_rental_is_net_loss` confirms self-rent loses 0.00025 ETH.
- **Dossier vs live differences:**

| Claim | Dossier (pin 148286422) | Live fresh (pin 149470150) | Reconciliation |
|---|---|---|---|
| Code hashes/sizes | 4 contracts hashes listed | identical all 4 | unchanged |
| `currentPhase`/`nextTokenId`/cells | 4 / 1631 / 10,000 | same | unchanged |
| `Rented` events | 0 | **0** (full range scan) | confirmed |
| Active rental listings | "14 active" (list included duplicate token 44×3, 337×2) | **10 distinct active** (14 ListedForRent events, 1 cancel for token 44; relists overwrite) | Dossier counted event rows/duplicates, not distinct active listings; no impact |
| Active marketplace listings | 43 active | **37 distinct active** (50 Listed, 3 cancelled, 3 sold; relists overwrite; 1 stale owner mismatch) | Dossier count overstates; no impact |
| Nominal rent economics | 0.01 ETH → 0.00975 ETH ≈ $14.98 at ~$1,536/ETH | 0.00975 ETH = **$15.05** at live $1,543.68 | Matches arithmetic; but requires a victim who does not exist |
| Extractable now | conditional on renter; evidence tier "fork-executed" | **$0 now**; 0 Rented ever; 0 protocol ETH | NO-GO blocker (victim) |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes in `evidence/bridge_quotes.json` (Across V4, collected 2026-12-30T02:55:57Z, quoteTimestamp 1798599179).

- **ETH → Robinhood Chain (4663):** Across V4 L1 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood spoke `0xD29C85F15DF544bA632C9E25829fd29d767d7978` (225 B proxy code on 4663). Native ETH; 0.01 ETH quote → fee `5,294,872,664,491 wei` (0.000005294 ETH ≈ **$0.00817**), output `9,994,705,127,335,509 wei`, fill **~2 s**, minDeposit `325,095,415,504,450 wei`, `isAmountTooLow=false`. L1 deposit tx gas at observed 83,697,424 wei (0.0837 gwei) ≈ **$0.02** (conservative 150k gas). Gas token on Robinhood Chain is native ETH.
- **Fallback funding:** Arbitrum canonical bridge (Robinhood Chain is Arbitrum Nitro; docs `/chain/bridging`, `/chain/cross-chain-messaging`): Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3` (both code-verified on Ethereum, 2,202 B); deposit ~10 min; withdrawal ~7-day challenge via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, Rollup `0x23A19d23e89166adedbDcB432518AB01e4272D94` (5,173 B). Relay/LiFi/0x/CEX also supported. Canonical withdrawal is slow/7-day; Across is fast (~6 s).
- **Robinhood Chain → ETH:** Across V4 4663→1 local spoke `0xD29C85F1…7978` → L1 `0x5c7BCd6E…35C5`; native ETH; 0.01 ETH quote fee `21,570,147,742,325 wei` (0.00002157 ETH ≈ **$0.03330**), output `9,978,429,852,257,675 wei`, fill **~6 s**, minDeposit 0.000325 ETH. Fallback: `ArbSys` precompile `0x0000000000000000000000000000000000000064` `sendTxToL1` + 7-day wait + Outbox claim on Ethereum (L1 gas).
- **Gas-token acquisition:** bridge native ETH via Across (above) or canonical bridge; no WETH at `0x4200…0006` on this chain (`eth_getCode='0x'`); native ETH is gas.
- **Net repatriated value:** if a victim ever paid the 0.01 ETH example, nominal attacker proceeds 0.00975 ETH − gas ~$0.009 − bridge in/out ~$0.041 − L1 gas ~$0.02 = ~$14.98. **At current state no victim payment exists, so net realized value = $0.** The bridge does not change the NO-GO.

## 3. Private mempool / front-running

- **Robinhood Chain (Arbitrum Nitro):** no public pending-transaction mempool documented; transactions submit to the centralized sequencer via official RPC `https://rpc.mainnet.chain.robinhood.com` (chain 4663). No Flashbots Protect / bloXroute / Merkle / Titan private endpoint was verified for this chain; state clearly no third-party private relay verified. Mitigation if it ever mattered: single atomic tx per action, direct official endpoint, do not use third-party broadcasters.
- **Copycat analysis:** nothing profitable to copy in the current state — protocol contracts hold 0 ETH; rent is paid by the renter directly to the token owner inside `rent()`, and only the NFT owner can call `burnForMerge`. A searcher cannot steal a renter's payment because it is transferred to the owner in the same tx; it cannot burn another owner's token. Worst-case MEV loss = $0 (only gas).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Required asset is a PixelDeed ERC-721 (ownership) + native ETH gas; the protocol holds **0 ETH** to borrow/steal. Live provider search at pin 149470150: canonical Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` has **no code**; Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` no code; Euler `0x27182842E098f60e3D576794A5bFFb0777E025d3` no code; `0xBA1222…F2C8` has 2,110 B code but is **not** the Base Balancer Vault (Base vault `0xf73f7f7f…c16dc`, 24,512 B) and its `getAuthorizer()/getProtocolFeesCollector()` calls fail; WETH predeploy `0x4200…0006` has no code. No ERC-721 flashloan/lending market found. Even if an NFT could be flash-borrowed, the only revenue is a third-party renter's `msg.value` in a **separate later transaction**; repayment in the same tx is impossible. Self-rent returns 0.975× price, losing 2.5% before gas — cannot repay principal+fee. **Impossible / not applicable.**
2. **Acquisition-only flashloan:** Not viable for same reason: repayment must come from a victim who must voluntarily pay in another tx; self-rent is negative NPV.
3. **LP/receipt/PT token flashloan:** Not applicable — ERC-721 has no LP/receipt/PT token or AMM pool; no lending.
4. **Flashloan + collateralized loop:** Not applicable — no lender/loop/yield; protocol holds 0 ETH.
5. **Cross-chain / non-atomic variant:** Exploit is inherently **non-atomic**: attacker must own token and wait for third-party `rent()` in a separate tx (victim-controlled). Best non-atomic funding is simply buying the cheapest active listing (0.001 ETH ≈ $1.54) with own capital; expected return is $0 absent a victim, so negative after gas.
- **Final determination: impossible/not applicable — profit is non-atomic victim payment, no protocol pool, no usable lender.** `flashloan_feasible=false`, `flashloan_fee_usd=0`; details in `evidence/flashloan.json`.

## 5. Minimum capital and loopability

- **Minimum capital:** capital is not the blocker. To attempt the path: acquire a token via cheapest buyable active listing **0.001 ETH = $1.5437** (tokens 530/784, verified owner==seller, active at pin) + gas for list/burn/remint (~300k gas × 20,006,000 wei = 0.000006 ETH ≈ $0.0093) ≈ **$1.553**; bridge round-trip ~$0.06. If the attacker already owns a token, only gas (~$0.01) is needed. At the dossier example rent price 0.01 ETH, renter pays $15.44. All << $500.
- **Loopability: not loopable.** Binding constraint = absence of a paying renter. Each cycle needs a **new third-party victim** to call `rent()`; after burn/re-mint the old tokenId is burned and re-minted cells get a new tokenId; the fresh minter address cannot be reused (`publicClaimed`). Self-rental decay: each self-rent loses 2.5% fee (0.00025 ETH = $0.3859 on 0.01 ETH) + gas, so cumulative profit curve is strictly negative. With no victim, cumulative profit = **$0 for all time**; never reaches $5. `loops=0`; `maturity_days=0`.

## 6. Maximum profit and siblings

- **Maximum extractable at current state = $0.** No protocol funds (all four contracts 0 ETH balances); 0 `Rented` events ever; no active rental; no way to trigger a third-party payment. Nominal victim example (if a victim voluntarily paid 0.01 ETH) = 0.00975 ETH = $15.05 gross to owner; this is not extractable now and depends on a victim who does not exist. No size optimisation possible; supply of renters is zero. `expected_profit_now_usd=0`, `max_profit_usd=0`.
- **Sibling table (live at pin 149470150; `evidence/siblings.json`):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| PixeldeedNFT | Robinhood 4663 | `0x36211456…C810` | 0 ETH; all cells occupied | $0 | bug live (`burnForMerge` no rental guard), owner-only; fork PASS |
| RentalManager | Robinhood 4663 | `0xF26Be69a…03f7` | 0 ETH; 10 active listings | $0 | stores rentalOf, pays owner upfront, no refund; no protocol funds |
| Marketplace | Robinhood 4663 | `0xfCb0Db50…0DeF` | 0 ETH; 37 active listings | $0 | no same bug; fees/royalty split checked |
| MergeController | Robinhood 4663 | `0xDa227904…69c3` | 0 ETH | $0 | `_requireNotRented` present in merge/split (fixed sibling) |

- Single deployer `0x99eAA018…` created exactly these 4 immutable contracts; no factory; DefiLlama dummy TVL 0; website chain 4663 only; no other-chain deployment found. Duplicate/overlap: `pocs/INDEX.csv` (416 dossiers) has only EX-322 for PixelDeed; no EX-01…EX-223 report or other extractable references PixelDeed/addresses; no overlap with EX-400/401 or EX-371. `evidence/duplicates_check.json`.

## 7. Timing, locks and maturity

- **Exact gate:** a third-party renter must call `RentalManager.rent{value: price}(tokenId, days)` on a token the attacker owns/listed. This is a **victim action**, not a permissionless trigger/oracle/epoch/keeper. At pin: **0 Rented events ever**, 10 active listings with zero rentals.
- Next gate: unknown and unschedulable; depends on external user demand. Cannot be manufactured: `rent` requires the renter to send ETH; owner cannot pull ETH from a third party; self-rent is negative.
- **Locks >24h:** none on attacker (if token owned); if buying a listing, capital is sunk in an NFT with no yield. No maturity date exists (no time-accruing stream). `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** no deterministic calendar. Hypothetical only: T0 own token + list → wait for unknown victim rent tx → same/next block burn `burnForMerge` → fresh address `mintPublic` same cells → Across to Ethereum (~6 s). Without a victim, never progresses.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Victim/counterparty: requires a third-party renter to voluntarily pay; 0 Rented ever | H (no victim) | H (profit $0) | Do not execute; classify NO-GO; monitor `Rented` events only if a real renter appears | Decisive blocker |
| Smart contract: missing rental guard lets owner orphan paid rental | H (bug exists) | H (to renter) | Not a protocol-value bug; protocol contracts hold 0 ETH; would require fix `_requireNotRented` in burnForMerge | Harm is to renter; legal/fraud exposure |
| Market: attacker buys listing 0.001 ETH ($1.54) and never gets renter | H | M | Avoid acquiring; if already owned, gas-only downside (~$0.01) | Capital sunk |
| Execution: gas/nonce/RPC failure on Robinhood Chain | L | L | Preflight codehash/owner/listings; dry-run; use official RPC | Low; gas $0.000006 per tx |
| MEV/front-running: copycat front-runs `rent`/burn | L | L | No public mempool documented; only owner can burn; renter pays owner atomically; no protocol pot | $0 |
| Bridge: Across/canonical bridge issue on 4663 | L | L | Across live quote if ever needed; canonical Arbitrum fallback 7-day; no funds currently | Low |
| Regulatory/legal: fraudulent deprivation of paid-for rental service / consumer harm | H (if executed) | H | Do not execute; NO-GO; disclose/fix | High legal/reputational risk |
| Counterparty/admin: admin pauses contracts / changes wiring | L | L | Core NFT/Merge/Rental immutable; pause checked false; no admin role for attacker; irrelevant to NO-GO | Low |
| Token behavior: ERC-721 standard; re-mint requires fresh address (one-shot `publicClaimed`) | M | L | Fork test shows fresh address succeeds (new id 1632); must fund fresh address gas | Low |

- **Worst-case loss:** if attempting to own a token via listing, 0.001 ETH + gas + bridge round-trip ≈ **$1.61** sunk (token remains but illiquid/no renter); if already owning a token, only gas ~$0.01–$0.05. If executed against a renter, legal/reputational exposure and potential liability for the renter's 0.01 ETH ($15.44) loss; no protocol loss.

## 9. Execution package

- Files:
  - `broadcast/README.md` — NO-GO explanation, addresses, commands, abort conditions, private sequencing, rollback, funding/exit.
  - `broadcast/run.sh` — dry-run default (dummy key 1, no `PRIVATE_KEY`); `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env.
  - `broadcast/submit.sh` — dry-run default; for broadcast enforces chain 4663, sender owns token, and for `ACTION=burn` enforces `RentalManager.userOf(tokenId) != 0` (paid victim rental).
  - `broadcast/script/PixelDeedRentalBurn.s.sol` — Foundry script with `vm.startBroadcast`, codehash/owner/rental preflight; returns with NO-GO blocker when sender is not owner; ACTION=list or burn.
  - `broadcast/unsigned_txs.json` — 4 tx templates (list, victim rent [annotated non-attacker], burn, fresh mintPublic), chain 4663, placeholder senders.
  - `broadcast/foundry.toml` (via_ir=true), `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted vendored lib).
- Commands:
  ```bash
  cd execution-campaign/reports/EX-322-pixeldeed-rental-burn/broadcast
  export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
  ./run.sh                      # dry-run: no PRIVATE_KEY needed; prints NO-GO blocker
  # NOT RECOMMENDED (NO-GO):
  # CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ACTION=list TOKEN_ID=1 ./submit.sh --broadcast
  # CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ACTION=burn TOKEN_ID=1 ./submit.sh --broadcast
  ```
- Expected dry-run output: chain 4663; ownerOf token 1 `0x3E66…f90d`; `userOf(1)=0x0`; `NO-GO BLOCKER: sender is not token owner. Cannot force a victim to rent; no protocol funds.`; `Script ran successfully.` No transactions.
- Simulation/fork evidence: `evidence/broadcast_dryrun.log`, `evidence/PixelDeedFork.t.sol`, `evidence/pixeldeed_fork_test.log` (5/5 PASS at 149470150).
- Private-mempool submission: use official Robinhood RPC directly (no public mempool documented; no verified private relay). If script used with `--broadcast`, set `RPC_URL` to direct sequencer endpoint.
- Rollback/exit: after `burnForMerge` the old token is irreversibly burned; cells are freed and can be re-minted only by a fresh address via `mintPublic`; rental record is orphaned and RentalManager holds 0 ETH (no refund). No approvals to revoke. **NO-GO: package is audit-reproducibility only; do not broadcast.**

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. **Victim-dependent:** the only gain is a renter's upfront `msg.value`; 0 `Rented` events ever across the full deployment-to-pin log scan (48,028,163–149,470,150); 10 active rental listings all `rentalOf=(0,0)`; all four protocol contracts hold 0 ETH. There is no protocol pool and no way to force `rent()`.
  2. **Self-rental is a loss:** attacker pays 0.01 ETH, receives 0.00975 ETH, pays 0.00025 ETH ($0.3859) protocol fee + gas — fork-verified.
  3. **No flashloan/non-atomic substitute:** no verified lenders on Robinhood Chain (Aave/Morpho/Euler no code; 0xBA12 not Base Balancer Vault; no WETH predeploy); profit arrives only in a separate victim tx, so atomic repayment impossible.
  4. **Capital economics if attempted:** ~$1.55 to buy a token + gas/bridge; expected return $0; no loop, no time-accruing stream, maturity none.
- **What would change the verdict:** a real third party actually calling `rent()` on a token the attacker owns (an active paid rental with confirmed `msg.value`), turning it into theft of that renter's payment (still not protocol value; likely still not appropriate to execute due legal/fraud risk). Even then, maximum is the victim's paid rent, not protocol funds.
- Expected net now **$0**; max **$0**; min capital **$1.553** (hypothetical token acquisition; gas-only if already owned); loops 0; maturity 0 days.

## 11. Evidence index

- `evidence/rpc_state.json` — fresh pin 149470150 header/hash/ts/baseFee, codehash/size/ETH balances of 4 contracts + EOAs, phase/roles/grid/token1 state, role hashes, full `Rented`/`ListedForRent`/`RentalListingCancelled` event scan counts/decoded logs, 10 active rental listings with on-chain `listingOf`/`rentalOf`/`ownerOf`.
- `evidence/marketplace_events.json` — full Listed/Cancelled/Sold event scan (50/3/3), 37 distinct active listings, min buyable 0.001 ETH, stale listing check.
- `evidence/PixelDeedFork.t.sol` / `evidence/pixeldeed_fork_test.log` — fresh fork 5/5 PASS at 149470150 (bug proof, self-rent loss, no forced rent, guard contrast, pin state).
- `evidence/calculations.json` / `evidence/calculations.md` — nominal victim vs realizable-$0 arithmetic, self-rent loss, min capital, bridge costs.
- `evidence/flashloan.json` — all 5 hypotheses with live lender code checks; `evidence/siblings.json`, `evidence/duplicates_check.json`, `evidence/timing.md`.
- `evidence/source/` — verified sources `PixeldeedNFT.sol`, `RentalManager.sol`, `MergeController.sol`, `Marketplace.sol`, `CellRegistry.sol`; `evidence/source_notes.md`.
- `evidence/bridge_quotes.json`, `evidence/bridge_notes.md` — live Across V4 1↔4663 quotes and canonical Arbitrum fallback addresses (code-verified).
- `evidence/broadcast_dryrun.log` — guarded Foundry dry-run output.
- `evidence/unverified.md` — UNVERIFIED: future victim behaviour (unknowable; 0 to date), exhaustive 105-tx deployer re-crawl (recon lineage + live 4-contract verification), no native Robinhood ETH oracle (Base Chainlink reference), no verified private relay on 4663. None changes NO-GO.
