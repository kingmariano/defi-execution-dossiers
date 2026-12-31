# Fliperino — fake-token `0x90062da5` bet pays FLIP from V2 inventory and accrues E124 ETHW rewards

- **Protocol:** Fliperino (DefiLlama `Luck Games`, track `nft-gaming`, queue/audit rank 1329, wave 27, agent 15)
- **Chain:** EthereumPoW (chain id 10001), single chain, live
- **Pinned block / timestamp:** `25718747` / `1798079137` (`timestamp % 10 == 7`)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/fliperino/fuzz/test/FliperinoLocal.t.sol`
- **Evidence:** `waves/wave_27/work/fliperino/evidence/forge_test.log` (8 tests PASS: 7 exploit tests + invariant 51,200 calls, 2,000 fuzz runs); `evidence/code_{V1,V2,E124,FLIP}.hex`, `evidence/codehashes.json`, `evidence/state.json`
- **Address set / lineage:** `addresses/fliperino.json`

## Addresses (EthereumPoW, verified against exact runtime bytecode)

Current generation (also the current DefiLlama adapter address `0x877929...`):

| Role | Address | Runtime codehash | State at pin 25718747 |
|---|---|---|---|
| **V2 game (vulnerable)** | `0x877929914e9854066FC4f1d4B1db2f8b029FeB79` | `0xc1e5df9422483f708906938899363c9f26ea744e317056bbacec41d00782fc2c` (9,833 B) | 0.869718453011683693 ETHW; holds **852,915.0846872788615753 FLIP raw**; owner `0x0Fbb...`; manager `0xAed4...`; feeCollector `0x0Fbb...`; rewarder E124; FLIP token `0x82C0...`; minBet=10 wei, maxBet=10 ETHW, betFee=10/1000, rewarderFee=10/1000, referral=10/1000, slot15=100, slot16=1, slot8=1,000,000 FLIP |
| **Rewarder (E124)** | `0xE124E2f50CdCcccEe8Ec30eF9408Ab6638cB1F9c` | `0x4219a88613736c8e5645935b6c994c048e60ffefc34ca4762771884db3eb479c` (3,704 B) | **6.208506241807689830 ETHW** reward pool; totalIssued=147084915312721138424700 raw; reward period 86400; reward fee 2000/10000 (80% paid) |
| **FLIP token** | `0x82C0280AE03417c1dFa685a798c9Db193C922F7c` | `0x6e2fd6ae160953b0801873e13e513123290dec8fc3fbd53ac75f7fabf183bb6d` (4,667 B) | totalSupply 1,000,000 FLIP (18 dec); transferFee=10 per 10000 (0.1%); owner/manager `0x0Fbb...`/`0xAed4...`; rewarder E124 |

Other deployments by the same deployer `0xAed4A197fcB6ea399836a2C07477bA733a621AEd` (16 code-bearing contracts, 13 code-hash clusters; full lineage in `addresses/fliperino.json`): V1 game `0x1A25ee44ab9874C6652D35b26271937F43043F93` (DefiLlama adapter commit `f96e058`), V0 games `0x4c8d...`/`0x8a61...` (residual 0.001 ETHW in `0x4c8d`), older FLIP tokens `0x2864...`/`0x622c...`/`0x402c...`, older rewarders/games (`0x9985`, `0x2857`, `0x164e`, `0xeb38`, `0x47bc`, `0x88b9`, `0xda77`) with tiny residual ETHW. No factory/contract-created children; all 16 were direct CREATEs at deployer nonces `[0,1,71,102,103,104,108,109,110,114,123,142,143,144,145,146]`; creation tx `0x63055a0c...` block 15665328 for V2, `0x90235417...` block 15665324 for E124, `0x1168f70a...` block 15665317 for FLIP. No public source repo, audit, or verified explorer source was found for ETHW (`ethwscan.com` is now a parked third-party site; OKLink 403; Sourcify unsupported chain 10001); bytecode was decompiled with Heimdall 0.9.2 and Panoramix and executed directly.

## Bug / root cause

V2 game exposes **two** wager functions, with a state layout matching panic-discovered selectors:

1. `bet(address _ref)` (`0x0474a68e`, payable) — native ETHW coin-flip: `tx.origin == msg.sender`, `value >= 10 wei` and `<= 10 ETHW`; pays 1% to feeCollector `0x0Fbb`, 1% to rewarder E124; win condition is **`block.timestamp % 10`** — observed win residues `{1,3,5,7}`, loss residues `{0,2,4,6,8,9}`; on win pays `2*value` to caller, emits `BetSettled`, pays referral 1% if `_ref != 0 && _ref != caller`, increments `stor3[caller]` (win streak; 5 => `stor2=1`, 10 => `stor1=1`); and gives `100 * msg.value` raw FLIP (1 FLIP per 0.01 ETHW) plus rewarder notification.
2. **`0x90062da5(address _token, uint256 _amount, address _ref)` — arbitrary-token bet.** It only checks `tx.origin == msg.sender`, `_amount >= 10` and `_amount <= 100e18` (100 tokens at 18 dec). It does **not** whitelist the bet token, verify the token is a real/valued asset, or require the caller to have any token balance (it trusts the token's own `transferFrom` return value). Flow:
   - `IERC20(_token).transferFrom(caller, V2, _amount)` (mock returns true with no transfer)
   - `IERC20(_token).transfer(feeCollector, 10*_amount/1000)` and `transfer(rewarderAddress, 10*_amount/1000)` (mock returns true; no value moves)
   - if `block.timestamp % 10` branch (all 10 residues observed) / blacklist-free:
     - reads `IERC20(_token).balanceOf(V2)`.
     - if **`2 * _amount > balanceOf(V2, _token)`** (always true for a token V2 holds 0 of), calls E124 `getTotalIssued()`; if `V2.slot8 (1,000,000e18) >= getTotalIssued()` (currently 147,084.9e18), executes **`FLIP.transfer(caller, slot16 * _amount)`** — slot16 = 1 — i.e. pays the caller `_amount` raw **FLIP from V2's own 852,915 FLIP inventory**, regardless of the timestamp/outcome, then calls E124 `0x99320b70(amount)` (increments totalIssued by same amount) and if caller's FLIP balance >0 calls `E124.updateReward(caller)`.
     - only if `2*_amount <= balanceOf(V2, _token)` would it pay `2*_amount` of the bet token instead.
   - On **losing native residues `{0,2,4,6,8,9}`** the FLIP fallback path also triggers `E124.updateReward(caller)`: `rewards[caller] = (10000-2000)*FLIP_balance*100000*E124_ETH/totalIssued/100000/10000 = 0.8*FLIP_balance*E124_ETH/totalIssued`. For `FLIP_balance = 99.9e18` and `E124_ETH = 6.2085e18` this is **3,196,800,000,000,000 wei = 0.0031968 ETHW** (rewardPerToken floor = 4). `E124.claimReward()` is public and pays `rewards[msg.sender]` via a 2300-gas transfer.

Thus a worthless attacker-deployed ERC20 whose `transfer`/`transferFrom` return true and whose `balanceOf(V2)` is 0 makes V2 pay **100 FLIP per call** (attacker nets 99.9 after 0.1% FLIP fee) for zero token value. Because the FLIP payout branch is not gated by a winning timestamp, the attacker need not predict RNG at all. At losing-residue timestamps (60% of blocks) the same call also accrues a **claimable 0.0031968 ETHW** reward from E124's 6.2085 ETHW tank; fresh addresses bypass the once-per-`rewardTime` (86400 s) update lock and the win-streak flags (`stor1/stor2/stor3`) only apply to the native branch.

## Path (deployed bytecode, pinned block 25718747)

1. Attacker deploys `MockToken` (functions `transferFrom(address,address,uint256) returns(bool) {return true;}`, `transfer(address,uint256) returns(bool) {return true;}`, `balanceOf(address) returns(uint256) {return 0;}`) — no protocol role/approval needed.
2. At pinned block timestamp `1798079137` (`%10 == 7`) or any losing-residue timestamp (`%10 ∈ {0,2,4,6,8,9}` for the ETH reward leg), a fresh EOA calls `V2.call(abi.encodeWithSelector(0x90062da5, address(mock), 100e18, address(0)))` (no msg.value).
3. V2 executes `mock.transferFrom` (true, nothing moved), `mock.transfer` to feeCollector and E124 (both true, nothing moved), `mock.balanceOf(V2)==0`, `E124.getTotalIssued()` (147,084,915,312,721,138,424,700 ≤ V2.slot8 1,000,000e18), then `FLIP.transfer(caller, 100e18)`: FLIP charges 0.1% (`10*(100e18/10000)=0.1e18` to feeCollector `0x0Fbb`), caller receives **99.9e18 raw FLIP**, V2's FLIP balance drops by 100e18; `E124.0x99320b70(100e18)` raises totalIssued to 147,184,915,312,721,138,424,700.
4. On losing residues (`block.timestamp %10 ∈ {0,2,4,6,8,9}`), V2 then calls `E124.updateReward(caller)`; `rewards[caller] = 3,196,800,000,000,000 wei`. Attacker calls `E124.claimReward()` and receives `3,196,800,000,000,000 wei` ETHW. (Tested at all six losing residues.)
5. Repeat with fresh EOA addresses (addresses cheap). Each call changes `V2.FLIP -= amount`, `E124.totalIssued += amount`; the invariant `V2.FLIP + totalIssued == 1,000,000e18` holds across every call, so V2's entire `852,915.084687` FLIP inventory is drainable (~8,529 calls), while the E124 ETH tank (`6.2085062418 ETHW`) is claimable by the accrued reward mappings (`sum rewards` capped by E124 balance).

## Before / after state (single call, pinned block 25718747, timestamp %10 = 7)

| State | Before | After 1 fake-token call (`amount=100e18`) |
|---|---:|---:|
| Attacker FLIP raw | 0 | **+99,900,000,000,000,000,000** (`99.9 FLIP`; FLIP fee 0.1e18 to `0x0Fbb`) |
| V2 FLIP raw | 852,915,084,687,278,861,575,300 | **−100,000,000,000,000,000,000** (`852,815.0846872788615753`) |
| E124.totalIssued raw | 147,084,915,312,721,138,424,700 | **+100,000,000,000,000,000,000** |
| V2_FLIP + totalIssued raw | 1,000,000,000,000,000,000,000,000 | **1,000,000,000,000,000,000,000,000** (conserved) |
| V2 native ETHW | 869,718,453,011,683,693 wei | unchanged (token path no msg.value) |
| E124 native ETHW | 6,208,506,241,807,689,830 wei | unchanged until claim; after losing-residue call + `claimReward`: **−3,196,800,000,000,000 wei** paid to attacker |
| Attacker ETHW | 0 | **+3,196,800,000,000,000 wei** (`0.0031968 ETHW`) on losing-residue claim |

`test_repeatFakeTokenBets_drainV2FLIP`: 100 calls at pinned state → attacker +**9,990 FLIP** (99.9×100), V2 −10,000 FLIP, totalIssued +10,000 FLIP, all calls succeed. `testFuzz_fakeTokenBetPaysFLIP` (2,000 runs over amount 10..100e18 and residues 0..9) verified `payout = amount − 10*(amount/10000)` for every sample; `test_fakeTokenBetPaysFLIP_allTenResidues` verified all 10 residues pay FLIP; `test_fakeTokenBet_losingResidue_claimsETHWReward` verified **0.0031968 ETHW claimable and claimed** at every losing residue (0,2,4,6,8,9). Invariant: 256 runs × depth 200 = **51,200 calls, 0 reverts**, asserting `V2.FLIP + E124.totalIssued == 1,000,000e18`, V2 FLIP only falls, E124 ETH unchanged by token bets, attacker payout exactly `amount − 10*(amount/10000)`.

## Economics (pinned-block values)

- **ETHW price** implied by DefiLlama current Fliperino TVL `0.11232 USD` / V2 native balance `0.869718453 ETHW` = **~$0.12915/ETHW**. (CoinGecko/DefiLlama coin lookup for ETHW empty; this is the adapter valuation.)
- **Gas:** ETHW `eth_gasPrice` at pin = **4.23404736 gwei**. Measured gas per profitable cycle (V2 `0x90062da5` with FLIP fallback + E124 `updateReward` + E124 `claimReward`) = **251,235 gas** (test loop gas 1,507,408 / 6) → **1,063,740,888,489,600 wei = 0.0010637408884896 ETHW** per cycle. One-time `MockToken` deployment gas ~100k (~0.00042 ETHW).
- **Strategy A (claim immediately every call, fresh address, losing residue):** each call reward starts at 0.0031968 ETHW and decays as totalIssued grows; at `N=1,000`: gross 2.1069 ETHW, gas 1.0637 ETHW, **net +1.0427 ETHW**. At `N=1,500`: gross 2.6686, gas 1.5956, **net +1.0726 ETHW**. (Diminishes after ~1,300 because each claim reduces E124 balance.)
- **Strategy B (update rewards on fresh addresses while leaving E124 balance untouched, then claim all):** each `updateReward` uses the full 6.2085 ETHW pool, so gross rewards sum to `0.8*99.9*6.2085*ln((147084.9+100N)/147084.9)` `≈ 4.9618*ln(...)`; claims drain E124 until its balance is exhausted. At `N=3,193`: gross **5.7248126987 ETHW**, gas 3.396509 ETHW, **net +2.328288 ETHW**. At `N=4,000`: gross capped at 6.208506 ETHW, gas 4.254964 ETHW, net +1.953543 ETHW. Best observed net ≈ **+2.328 ETHW (~$0.30 at $0.12915/ETHW)** at N=3,193; `V2` FLIP inventory also drained (~319,300 FLIP at N=3,193; full 852,915 FLIP at 8,529 calls).
- **Per-call positive pre-gas payoff:** `99.9 FLIP` (attacker) + `0.0031968 ETHW` (claimable on losing residue) for **0 value** paid by attacker; gas 0.00106 ETHW, so **net positive on every losing-residue call**, and FLIP payout alone is positive-value/zero-cost on winning residues too. No flash loan, capital, role, allowlist, slippage, oracle or bridge needed. Trigger: any unprivileged EOA at a losing-residue block timestamp; FLIP leg works at every timestamp.
- **Secondary (promoted into EXTRACTABLE, timing-gated):** native `bet(address)` pays 2x ETHW plus 1 FLIP per 0.01 ETHW on `block.timestamp % 10 ∈ {1,3,5,7}` (observed by pinned-block fork/trace and local test). A player who predicts/influences the next block timestamp (miner-selectable, ~13s PoW cadence) can win at will; at a winning timestamp a 0.01 ETHW bet yields +0.01 ETHW net +0.999 FLIP; V2 holds 0.869718 ETHW. This is a weak-RNG secondary, not required for the main extraction.

## Why this is unprivileged

`0x90062da5` is external, has no role/owner/signature/whitelist gate, requires only `tx.origin == msg.sender` (ordinary EOA), and its only bounds (`10 <= amount <= 100e18`) are satisfied by attacker-chosen `amount=100e18`. The attacker token is a normal contract they deploy; no manager/owner key (`0xAed4...` / `0x0Fbb...`) is touched. `E124.claimReward()` is also public and pays `rewards[msg.sender]`; `E124.updateReward` is called by V2 itself during the bet. No privileged action is needed. Win-streak `stor1/stor2/stor3` flags and `rewardTime` cooldown are bypassed with fresh addresses (unlimited EOAs).

## Verification / PoC

- `forge test --offline -vv` in `waves/wave_27/work/fliperino/fuzz/` → **8 tests passed**:
  - `test_pinState` (bytecode keccak assertions, V2/E124/FLIP state)
  - `test_fakeTokenBetPaysFLIP_atPin`
  - `test_fakeTokenBetPaysFLIP_allTenResidues`
  - `test_fakeTokenBet_losingResidue_claimsETHWReward`
  - `test_repeatFakeTokenBets_drainV2FLIP` (100 calls → 9,990 FLIP)
  - `test_nativeBet_timestampWinAndLoss`
  - `testFuzz_fakeTokenBetPaysFLIP` (2,000 runs)
  - `invariant_flipSupplyConservedAndAttackerPaid` (256 runs × 200 depth = 51,200 calls, 0 reverts)
- Harness reconstructs the pinned block locally with exact on-chain runtime bytecode (`vm.etch`, keccak asserted) and pinned storage/native balances (`vm.store`/`vm.deal`; see `evidence/state.json`). Runtime hashes: V2 `0xc1e5df94...`, E124 `0x4219a886...`, FLIP `0x6e2fd6ae...`, V1 `0xc86b93cd...`. A fork test variant also ran while block 25718747 state was cached and confirmed the same values; the local etch harness makes the PoC reproducible after public ETHW RPC state pruning (public endpoints: only `https://mainnet.ethereumpow.org` works; it rate-limits/1015-bans on bulk historical fork calls; `ethw.drpc.org` 404, publicnode/ankr/others unavailable; chain id 10001).

## Risks / limits / notes

- No verified public source/audit was available on ETHW; bytecode was decompiled by Heimdall 0.9.2 and Panoramix and verified against exact keccak hashes stored in the repo. The `0x90062da5` selector could not be resolved by 4byte (no public signature); its behavior is proven by trace/execution.
- FLIP token itself has no known external market; its value is realized via the E124 ETHW reward pool and via draining V2's FLIP inventory (claim rights on E124). Net USD estimate uses the DefiLlama-implied ETHW $0.12915; actual realizable USD depends on ETHW/FLIP liquidity.
- Reward claim ordering: `updateReward` overwrites `rewards[account]` rather than adding, and uses current `E124.balance / totalIssued`; this allows total mappings to exceed the remaining pool if updates happen before claims (attacker claims until balance exhausted). Mitigation/fix: whitelist/validate bet tokens (or require a known-value token and actual received balance delta), never pay FLIP based on `2*amount > tokenBalance` fallback without checking token/value, and accrue rewards on actual received value/use per-account cumulative reward debt.
- Old generations (`0x4c8d...` 0.001 ETHW; `0x2857...` 0.00098 ETHW; `0x9985...` 0.00001 ETHW; `0x164e...` 0.00006 ETHW) remain deployed with no token custody/approvals in the primary flow; the live current V2/E124 pair holds the material value. Full lineage and all 16 deployments are in `addresses/fliperino.json`.
