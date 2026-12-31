# Revoluzion — `RevoluzionRDS` lottery exposes predictable, publicly-callable RNG; anyone can kick expired rounds and claim the full rollover

**Detection:** verified on a BSC mainnet fork at block **142,231,916** (`https://bsc-dataseed.binance.org`, chain id 56; snapshot 2026-12-29)
**Protocol:** Revoluzion (DefiLlama `Services`, services-tools track; queue/audit rank 3110; Twitter `RevoluzionEco`)
**Primary contracts (BSC mainnet, chain id 56):**
- **RDS BUSD:** `0xD4D1966740Dce06C0d1ca5C542e134BFB14062c8` — `RevoluzionRDS` (solc 0.8.19, verified source, 18,980 B), balance **12.017873679796658107 BUSD** at block 142,231,916; `lotteryToken()` = BUSD `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56`; `randomGenerator()` = `0x43dA1e5efb255e6323Ba2C17F57304A434d25071`.
- **RNG BUSD:** `0x43dA1e5efb255e6323Ba2C17F57304A434d25071` — `RandomNumberGenerator` (deployed by RDS BUSD in its constructor; source part of verified RDS source, 3,117 B), `keyHash()` = `0x1909f7d3020a2dbdcce0b3fe7fb6df3be5261950f463f6831d859a7ea367f05f`.
- **RDS USDT (same bug):** `0x2e1C15023B53B2e9C3d22ee7f3AB4Fa33a10d369` — `RevoluzionRDS` (solc 0.8.25, verified source, 23,191 B), balance **4.757405400000000001 USDT** at block 142,231,916; `lotteryToken()` = USDT `0x55d398326f99059fF775485246999027B3197955`; `randomGenerator()` = `0x35133F6cC40c9A0eEA87DA2B170b10C5E7e919ff`.
- **RNG USDT (same bug):** `0x35133F6cC40c9A0eEA87DA2B170b10C5E7e919ff` — `RandomNumberGenerator` (deployed by RDS USDT), `keyHash()` = `0xb8e5ee154332fbef1fc309ba324eecdfe4df42100d3d589b548a799f7b263481`.
- **Deployer/owner of both RDS+RNG:** `0x57b230D64e41dbF808b5b253e3366C47FBeb9cae` (Revoluzion deployer/owner, EIP-7702 delegated EOA, nonce 1197; `owner()` of both RDS and both RNG; `operatorAddress()` of RDS BUSD = this owner; treasury/injector = `0x9C48405D8E4D107C9DC033993d18D60F67380ca1`).
- Both contracts were created directly by `0x57b230...` at nonces 899 (BUSD RDS) and 985 (USDT RDS) in the verified CREATE lineage; both RNG contracts were created in the RDS constructors (`new RandomNumberGenerator(...)`).

## Bug

`RevoluzionRDS` is a PancakeSwap-lottery-style 6-bracket raffle. Its "randomness" is neither external nor secret. The target-authored `RandomNumberGenerator` implements:

```solidity
// RevoluzionRDS.sol, RandomNumberGenerator (verified source, BSC)
function getRandomNumber(uint256 theSeed) external {           // NOTE: no access control
    latestRequestId = keccak256(abi.encodePacked(keyHash, theSeed));
    randomResult = uint32(
        0.001 gwei + (uint256(latestRequestId) % 0.001 gwei)   // 1,000,000 + hash % 1,000,000
    );
    latestLotteryId = ILottery(lottery).viewCurrentLotteryId();
}
```

`keyHash` is a public state variable. `_closeLottery(idLottery)` calls
`randomGenerator.getRandomNumber(uint256(keccak256(abi.encodePacked(idLottery, currentTicketId))))`.
Every input to the drawn number is therefore public and knowable before the lottery closes:
- `idLottery` = current lottery id,
- `currentTicketId` = next ticket counter after the last ticket bought in the round,
- `keyHash` = public `keyHash()` getter.

`userInitiateLotteryFinalize(uint256 idLottery)` is callable by **anyone**. For an expired `Open` lottery it atomically:
1. `_closeLottery(idLottery)` — sets `firstTicketIdNextLottery = currentTicketId`, status `Close`, and calls `randomGenerator.getRandomNumber(keccak256(idLottery,currentTicketId))`;
2. `_drawFinalNumberAndMakeLotteryClaimable(idLottery, true)` — reads `randomGenerator.viewRandomResult()` as `finalNumber`, computes per-bracket rewards (`tokenPerBracket[0..5]`), sets status `Claimable`, and with `autoInjection=true` rolls unrewarded bracket amounts into `pendingInjectionNextLottery`;
3. `_startLottery(...)` — increments `currentLotteryId`, opens the next round with `amountCollectedInToken = pendingInjectionNextLottery` and `endTime = block.timestamp + lotteryDuration` (`86,400` s = 1 day).

Because the next round's `finalNumber` depends only on `keyHash`, `nextLotteryId`, and `currentTicketId` at close, an attacker can precompute it, buy one ticket per bracket (6 tickets) with the matching suffixes, trigger the permissionless close/draw with `userInitiateLotteryFinalize`, and claim every bracket. The 10% treasury fee and any third-party winners are the only outflows; all unrewarded rollover from the abandoned round is captured by the attacker.

The same deterministic `RandomNumberGenerator` and public `userInitiateLotteryFinalize` exist in both deployed RDS instances (BUSD and USDT). Both current rounds are abandoned `Open` rounds whose end times are in 2025 (`RDS BUSD` round 9: start 1744470698, end 1744557098, 3 tickets, amountCollected 11.572160274921458101 BUSD; `RDS USDT` round 4: start 1745952806, end 1746039206, 0 tickets, amountCollected 4.7574054 USDT).

## Attack path (permissionless; 2 RDS rounds, 1-day wait)

1. **Kick off BUSD round 10.** Call `RDS_BUSD.userInitiateLotteryFinalize(9)` from any EOA. Since round 9 is `Open` and ended, this draws deterministic `finalNumber = 1,598,257`, sends 10% treasury fee (1.157216027492145810 BUSD) to treasury, and opens round 10 with `amountCollectedInToken = 10.414944247429312287 BUSD` (`pendingInjectionNextLottery`).
2. **Predict round 10.** Compute:
   `seed = keccak256(abi.encodePacked(uint256(10), uint256(17 + 6))) = keccak256(10,23)`
   `requestId = keccak256(abi.encodePacked(keyHash_BUSD, seed))`
   `finalNumber = 1,000,000 + (uint256(requestId) % 1,000,000) = 1,215,116`.
3. **Buy six bracket-covering tickets.** Approve BUSD and call `buyTickets(10, [six uint32 numbers])` with one number per bracket:
   - ticket j=0: last 1 digit = `6` (and 2nd digit != `1`)
   - ticket j=1: last 2 digits = `16` (3rd digit != `5`)
   - ticket j=2: last 3 digits = `116` (4th digit != `2`)
   - ticket j=3: last 4 digits = `5116` (5th digit != `1`)
   - ticket j=4: last 5 digits = `15116` (6th digit != `2`)
   - ticket j=5: exact `1,215,116`
   Exact numbers used by the PoC are generated from the final number by `_buildTickets` in the harness; cost at `discountDivisor=500` = **5.94 BUSD** (6 × 1 BUSD × 0.99). After the call `currentTicketId = 23`.
4. **Wait `endTime` (86,400 s) and finalize round 10.** At/after `endTime`, call `userInitiateLotteryFinalize(10)`. This draws `finalNumber = 1,215,116`, sets round 10 `Claimable`, takes 10% treasury fee, and opens round 11.
5. **Claim all six brackets.** Call `claimTickets(10, [17,18,19,20,21,22], [0,1,2,3,4,5])`. Each ticket matches exactly its intended bracket and no higher bracket; each bracket has 1 winner. `claimTickets` pays `payout = 14.719449822686381056 BUSD` in one transfer.
6. **Repeat on USDT RDS.** `userInitiateLotteryFinalize(4)` opens round 5 (round 4 `treasuryFee=100` = 1%; rollover = 4.7574054 × 0.99 = 4.709831346 USDT; final `1,222,698` for `currentTicketId=57` after 6 tickets), buy 6 tickets at 0.1 USDT each (0.597 USDT with discount; collected becomes 5.306831346 USDT), wait `endTime`, finalize round 5, claim all 6 brackets (payout = 5.306831346 × 0.99 = 5.25376303254 USDT).

The PoC uses an EOA (`address(0xBEEF)`) and `vm.prank(attacker, attacker)` so the `notContract` (`msg.sender == tx.origin`) checks in `buyTickets`/`claimTickets` are exercised exactly as in a real EOA transaction. The only test-only change is funding the attacker with BUSD/USDT via `vm.store` of the token balance mapping slot (slot 1, verified on-chain).

## Before / after state (pinned BSC block 142,231,916)

| Contract | Before | After attack | Attacker delta |
|---|---:|---:|---:|
| `RDS BUSD 0xD4D1…62c8` | 12.017873679796658107 BUSD | 0.445713404875200011 BUSD (old-round residual) | — |
| `RNG BUSD 0x43dA…5071` | `randomResult=1,171,120`, `latestLotteryId=8` | `randomResult=1,215,116`, `latestLotteryId=10` | — |
| Attacker EOA (BUSD) | 100.000000000000000000 BUSD test balance | 108.779449822686381056 BUSD | **+8.779449822686381056 BUSD** |
| `RDS USDT 0x2e1C…d369` | 4.757405400000000001 USDT | 0.000000000000000001 USDT (1 wei rounding residual) | — |
| `RNG USDT 0x3513…19ff` | `latestLotteryId=3`, `randomResult=1,525,106` | `latestLotteryId=5`, `randomResult=1,222,698` | — |
| Attacker EOA (USDT) | 100.000000000000000000 USDT test balance | 104.656763032540000001 USDT | **+4.656763032540000001 USDT** |

Exact PoC log (block 142,231,916):

```
forkBlock 142231916
forkTimestamp 1798572555
poolBefore 12017873679796658107
round10Collected 10414944247429312287
predictedFinal 1215116
ticketCost 5940000000000000000
payout 14719449822686381056
netProfit 8779449822686381056
poolAfter 445713404875200011
USDT poolBefore 4757405400000000001
USDT startTicketId 51
USDT ticketCost 597000000000000000
USDT payout 5253763032540000000
USDT netProfit 4656763032540000001
```

Other protocol balances at snapshot: `RVZ` token `0x7D89…16aCa` holds 0.213941590910872301 BNB + 51,182.293858327 RVZ; `DividendDistributor` old `0x2325…dEb5` holds 407.768131234446811349 BUSD; `DiamondDistributor` old `0xA72a…fFa77` holds 0.340103398449431927 BUSD. The primary finding above drains the two RDS lottery pools; it does not depend on any owner/operator key.

## Economics

- **BUSD leg:** net **+8.779449822686381056 BUSD** × $0.997250 = **$8.7553** (DefiLlama coins price `coingecko:binance-usd` at timestamp 1798572173).
- **USDT leg:** net **+4.656763032540000001 USDT** × $0.99894 = **$4.6520** (`coingecko:tether`, timestamp 1798572760).
- **Combined gross net:** **13.436212855226381057 USD-units = $13.4073** at snapshot.
- **Gas:** BSC `eth_gasPrice` at snapshot = `50,000,000 wei` (0.05 gwei); BNB = **$456.610903** (`coingecko:binancecoin`). The full BUSD exploit test consumed ~2.95M gas (including test overhead); conservatively 3,000,000 gas at 0.05 gwei = `0.00015 BNB` = **$0.0685** per leg; two legs < **$0.14**. Net after gas and even a 10× gas spike remains strongly positive (**> $13.0**).
- **Capital / gates:** requires **5.94 BUSD** + **0.597 USDT** ticket capital and a **1-day (86,400 s)** wait because `_startLottery` sets `endTime = block.timestamp + lotteryDuration`. No privilege, oracle, flash loan, bridging, or off-chain actor is needed. Because the final number includes `currentTicketId` at close, the attacker must ensure no other ticket is bought after its six tickets (last-buyer ordering); both rounds have been dormant since April 2025 (BUSD 3 tickets in round 9, USDT 0 tickets in round 4), and a private/last-block transaction removes residual race risk. This is a public on-chain timing/ordering gate, not a privileged gate.
- **Solvency / conservation:** attacker payout equals the 90% non-treasury share of `amountCollectedInToken` from the rolled-over round plus attacker's own ticket purchase less rounding; the 10% treasury fee is paid as coded; `poolAfter` shows the BUSD contract retains only the pre-existing 0.4457134048752 BUSD old-round residual.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_63/work/revoluzion/fuzz/test/RevoluzionRdsAudit.t.sol`
- Config: `.../work/revoluzion/fuzz/foundry.toml` (`solc 0.8.26`, `via_ir=true`, `fuzz.runs=1000`).
- Run: `cd .../work/revoluzion/fuzz && BSC_RPC=https://bsc-dataseed.binance.org forge test --match-contract RevoluzionRdsAudit -vv`
- Result at snapshot block 142,231,916: **3/3 PASS**
  - `test_exploit_BUSD_RDS` — PASS; drains BUSD RDS, net +8.779449822686381056 BUSD.
  - `test_exploit_USDT_RDS_same_bug` — PASS; drains USDT RDS, net +4.656763032540000001 USDT.
  - `testFuzz_ticketConstructionAlwaysValid` — PASS, 1,000 fuzz runs: every generated final number yields six distinct in-range tickets matching exactly their bracket.
- Log: `.../work/revoluzion/evidence/local-fuzz.log`.
- CI: attempted via `ci/ci_heavy.sh --wave 63 --slug revoluzion --job poc`; GitHub Actions run `52596816177` returned `startup_failure` with no job/artifacts (same repo-wide startup_failure observed for other agents), so the short (<60 s) local fork PoC above is the evidence; exact state/CI state file saved at `.../work/revoluzion/ci-artifacts/run-poc-1798572570-3224907-11130.json`.

## Risks, limitations and side findings

- **Scope:** This dossier's primary bug is in the `RevoluzionRDS` / `RandomNumberGenerator` contracts, which are part of the documented Revoluzion smart-contract set (`RevoluzionToken/RevoluzionToken/Smart Contracts.md`, `RevoluzionDocumentation/revoluzion-payment-services`, website `revoluzion.app` config `raffle: 0xD4D1...`).
- **Secondary defect (not included in the $13.4 headline):** `DiamondDistributor` at `0xA72a15369Fe9840a20c40F18b1695eF168fFFa77` declares `function manualAddHolders(address[] memory addresses) external` with **no `onlyOwner` modifier** (verified source line ~697; contrast `DiamondDistributor` at new `0x3b9a...` has no such function). `claimDiamond()` calls `distributeDiamond(msg.sender)` and `getUnpaidEarnings()` returns `getCumulativeDiamonds()` without subtracting prior `holderClaims`/`totalRealised`, so an attacker who first adds itself via `manualAddHolders` can claim repeatedly; contract holds 0.340103398449431927 BUSD. Economics are marginal (~$0.34 gross before gas) and it is left out of the headline finding; see `classes.md`/`result.json` notes.
- **Other contracts examined:** `Revoluzion` token (owner `0x57b2...`, fee max 15%, `takeFee/swapBack` standard; owner/authorized only) holds 0.2139 BNB + 51k RVZ; `DividendDistributor` old/new (owner-only deposits, onlyToken setShare/process, proper `totalExcluded` accounting) holds 407.77 BUSD (unclaimed shareholder dividends, not attacker-extractable without a share); `Airdrop`/`TokenCreationTracker`/`PaymentReceiver` owner-gated (public `createTokenItem` registry write only, no value transfer); `RevoluzionMigrator`/`StakingReaderExtension` hold 0 native and only 100e-9 RVZ dust; 108 direct CREATE token contracts from owner `0x57b2...` (client tokens created by the token-creation service) enumerated in lineage with 0 target custody relevance; Apocalypse/Luzion documented ecosystem contracts are separate owner families (Apocalypse owner `0x5a8d...`, Luzion deployer `0x354e...`) recorded in `discovery_summary.json`.
- **RNG root cause/fix:** replace `RandomNumberGenerator.getRandomNumber` with a commit-reveal or Chainlink VRF-style oracle where the result is not computable from public state before finalization; make `getRandomNumber` only callable by the lottery; and remove reliance on a single close-transaction seed. Also add `onlyOwner` to `DiamondDistributor.manualAddHolders` and track per-cycle `totalRealised` in `claimDiamond`.
- **Ordering risk:** if any third party buys a ticket after the attacker's six purchases but before `endTime`, `currentTicketId` changes and the predicted final changes; attacker must own the last ticket before close (or re-buy matching the new `currentTicketId`). On the pinned dormant rounds no competing tickets exist; retry with last-block/private ordering if the round is live.
- **No mainnet transaction was sent**; all state changes occurred on a read-only mainnet fork.
