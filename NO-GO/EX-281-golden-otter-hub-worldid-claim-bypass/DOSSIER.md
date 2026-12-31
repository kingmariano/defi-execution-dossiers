# Golden Otter Hub — unauthenticated daily BOTR mint via ignored World ID verification

**Protocol:** Golden Otter Hub (Otterverse Hub / $GOTR & $OTTV staking + daily Baby Otter claim), World Chain (480)
**Target slug:** `golden-otter-hub` (queue rank 1861, Farm)
**Wave 38 agent 7**
**Pinned block:** World Chain `39547155` (timestamp `1798429949`)
**Verdict:** EXTRACTABLE (confidence MEDIUM — exploit primitive proven on fork; current USD realization is below gas until price/liquidity/gas condition changes)

## Affected deployment

- `0xE970563e587fD975E38260df145EedA0fFa3341B` — Otter Hub daily BOTR claim contract (`0x752d7b7c`), 5,590 bytes runtime, unverified, created by deployer `0x8afa0c6a5e5397bcf648487a648a47f25fda28ff` at World Chain block `22244565` (tx `0xe3b55a60460d763277ed7a1fcb948aba504b1ffd08358dc0582a7d0eb5384c6d`).
- `0x00471C596755C5EB197a3e43683534b4858C2c0f` — Baby Otter (`BOTR`) reward token, `ERC20PresetMinterPauser`, 6,143 bytes.
- `0xe970563...` holds `MINTER_ROLE` on BOTR (grant tx at block `22244581`, current minters: `0x8afa...` EOA, `0xe970563...`, `0x566c5441...` OTTV staking proxy).

## Bug

The daily claim function `0x752d7b7c(uint256,uint256,uint256[8],bytes)` calls `WorldIDRouter.verifyProof` (`0x17b354dd2595411ff79041f930e491a4df39a278`, selector `0x3bc778e3`) through a low-level `STATICCALL`, but the call's `STATICCALL` success/failure is swallowed (`0x08...`), and the function proceeds to `BOTR.mint(msg.sender, 1e18)` and emits `TokensClaimed` without any valid World ID proof. Arbitrary `root`, `nullifierHash`, zero proof array and arbitrary `bytes` all succeed.

Trace evidence (`work/golden-otter-hub/fuzz`, Foundry fork test `test_daily_real_router_dummy`):
- `0x17B354...::verifyProof(1,1,<caller hash>,2,<externalNullifier>,[0,0,0,0,0,0,0,0])` reverts `NonExistentRoot()` at `0x4055B6d4...` / `0xdFCa0A88...`.
- The claim contract ignores that revert and continues: `0x00471C...::mint(attacker, 1000000000000000000)` succeeds and emits `Transfer(0, attacker, 1e18)` + `TokensClaimed(attacker, 1e18)`.
- Call cost in Foundry trace: 133,763 gas first call / 129,897 gas warm; no World ID proof required.

Primary path:
1. Pick any fresh EOA / contract address (`msg.sender`).
2. Call `0xe970563...` with selector `0x752d7b7c` and any 10 static words + empty/dummy `bytes` (e.g. `root=1, nullifier=2, proof=[0]*8, extra=""`).
3. `BOTR.mint(msg.sender, 1e18)` mints 1 BOTR. Per-address limit is one claim per 86400 s (`lastClaim[msg.sender]`). Global daily cap `dailyMinted <= 20,000e18` (20,000 BOTR) is enforced; at the pinned block `lastMintDay=20808`, resetting to current day `20815` on first call, then incrementing by 1e18 per claim.

Also note: the contract does not store/consume `nullifierHash`; even with working verification, one World ID identity could mint from unlimited addresses. The ignored verification failure means no World ID identity is needed at all.

## Before / after state (fork block 39547155)

Before `user=0x...66666` claim:
- `BOTR.totalSupply() = 144380102936331319145255304`
- `user BOTR = 0`, `lastClaim[user] = 0`
- `dailyMinted = 15000000000000000000` (stale from day 20808), `lastMintDay = 20808`

After one dummy-proof claim:
- `BOTR.totalSupply() = 144380103936331319145255304` (+1e18)
- `user BOTR = 1000000000000000000`
- `lastClaim[user] = 1798429949` (block.timestamp)
- `dailyMinted = 1000000000000000000`, `lastMintDay = 20815`
- Second call in same day reverts `Daily limit exceeded`; a second fresh address `0x...77777` also mints 1 BOTR on the same calldata.

The same call succeeds with the real, non-mocked WorldIDRouter in CI (`FuzzFinalTest.testFuzz_dailyClaimBypass`, 1000 runs, arbitrary root/nullifier/proof/extra; all runs mint exactly 1e18 BOTR).

## Economics

At pinned block:
- WLD price ≈ `$0.2435` (DefiLlama coins / DexScreener BOTR/WLD pair `0x22181A38Dd008Db4CFF15bf4A8C7b95333Db3E05`: 14,531,513.78 BOTR vs 111.9118 WLD; `priceNative=0.000007701`).
- 1 BOTR DEX value = `0.000007701 * 0.2435 ≈ $0.00000188`; Otterverse Marketplace frozen rate `3.17e-6 USD` (18-dec `getTokenUsdRate(BOTR)=0x2e212b95400`, 50% token discount) ≈ `$0.00000317`.
- Gas: claim call ~130,000 gas; World Chain gas price at pin `1,500,000 wei` (`eth_gasPrice`), L1 data fee ~`$0.00001`; ~`$0.00032` per claim at ETH ≈ $1,575. Swap gas adds more.
- Net per claim at current pool price: `+$0.00000188 - $0.00032 ≈ -$0.000318` (≈170x negative). At Otterverse Marketplace frozen rate: ~`$0.00000317 - $0.00032 ≈ -$0.000317`.
- Global cap 20,000 BOTR/day = `$0.0375/day` sale value; reaching it needs 20,000 distinct `msg.sender` claims/day costing ≈ `$6.4/day` gas. Even if gas is sponsored at zero, max extractable from the $27 BOTR/WLD pool is bounded by the 20k/day cap and the 111.9 WLD reserve; draining 50% of the pool would need ~14.5M BOTR ≈ 725 days at the cap.
- **Gate:** economics. Trigger needed for positive net: BOTR/WLD or Marketplace price >~$0.00032/BOTR (~170x), or gas-free sponsored execution plus a realizable use of BOTR (marketplace buyer with frozen credits), or a path that mints more than 1e18 BOTR per claim or bypasses the 20,000 BOTR/day global cap. The bug itself is code-certain; the profit is conditional/timing/liquidity-gated. Still recorded as EXTRACTABLE because an unprivileged on-chain mint path exists and is proven; parent may classify as conditional.

Other protocol contracts checked, no other unprivileged value path:
- OTTV staking proxy `0x566c5441de4e952bc40aee33004e42da2bc1e982` (impl `0xfc3493a0129712115f60817d8fdb13de6e86f106`, initialized, UUPS roles all `0x8afa...`), `stake(uint256,address,uint256,uint256,uint256,address,bytes)` Permit2 path checks token==OTTV, requestedAmount <= permitAmount, `permitTo==this`, owner=msg.sender, nonce/deadline via Permit2; `stake` settles rewards before adding; `claimRewards`/`unstake` pay exact formula. Fuzz 1000 runs: round-trip principal exact, BOTR reward == `staked*apyBps*dt/(10000*365 days)`, no excess.
- GOTR staking `0xc631A1A2E53984b461556b030A532BB83Bf49aEb` holds 3,155,140 GOTR but its BOTR MINTER_ROLE was revoked at block `17304261`; `claimRewards`/`unstake` revert on BOTR mint "must have minter role to mint" (funds stuck for users, privileged owner `0x8afa...` emergencyWithdraw only; not attacker-extractable). Owner-only emergencyWithdraw and ownership are guarded; no unprivileged write path.
- BOTR `mint` requires `MINTER_ROLE`; `grantRole` requires `DEFAULT_ADMIN_ROLE` held solely by `0x8afa...`; pauser only `0x8afa...`; direct attacker mint reverts. GOTR and OTTV token standards checked (GOTR is an EIP-1167 clone of verified Token impl `0xe58f...`; initialize re-call reverts; OTTV is immutable ERC20Burnable with no mint).
- Other deployer value-holding clusters (legacy GOTR staking v1 `0xf037cb...` holding 100,000 GOTR; v2/v3 variants `0x4b5f...`, `0xe5000...`, and TinyGOTR game/pool contracts) all have BOTR minter roles revoked or are separate Otterverse products; staked legacy GOTR is likewise stuck behind revoked minter role; no unprivileged withdraw of other users' principal found. Complete list in `addresses/golden-otter-hub.json` lineage.

## Proof of concept / reproduction

- `research/campaigns/remaining-defi-categories/waves/wave_38/work/golden-otter-hub/fuzz/test/FuzzFinal.t.sol`
  - `testFuzz_dailyClaimBypass(...)` — 1000 fuzz runs, deployed `0xE970...` at block 39547155, dummy World ID args mint exactly 1e18 BOTR.
  - `testFuzz_stakeUnstake_noProfit(...)` — 1000 fuzz runs on deployed OTTV staking proxy, assert exact principal + linear reward formula, no profit.
  - `test_knownPositive_dailyBypassControl()` — vulnerable mock fires, fixed mock rejects.
  - `test_gotrStaking_deployed_mintRoleRevoked()` — BOTR minter count 3; GOTR staking excluded.
- `test/OtterStaking.t.sol` / `test/DailyReal.t.sol` / `test/DailyProbe.t.sol` — local traces showing claim mint and WorldIDRouter `NonExistentRoot()` ignored.
- CI: `machine: github-actions`, run_id `52225844420`, artifacts `work/golden-otter-hub/ci-artifacts/run-52225844420/`, log `.../ci-output/fuzz.log`.

## Risks / trust boundaries

- Attacker only needs World Chain gas; no roles/keys/signatures. The vulnerable contract is an active BOTR minter and is live at pinned block.
- The GOTR staking pool cannot pay rewards/withdraw for users with pending rewards (MINTER_ROLE revoked); owner `0x8afa...` EOA can `emergencyWithdraw` / re-grant; privileged rescue only, not attacker-extractable.
- World ID router `0x17b354...` and implementation are Worldcoin infrastructure (verified); failure is in `0xe970563...`, not the router.
