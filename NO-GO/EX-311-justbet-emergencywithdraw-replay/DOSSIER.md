# JustBet — WINREscrow `emergencyWithdraw` stale-root / multi-epoch replay (EXTRACTABLE)

- **Protocol:** JustBet (WINR Protocol AI casino / creator casino; DefiLlama `justbet`, category `Luck Games`, queue rank 2056, primary track `nft-gaming`, wave 42 agent 4)
- **Chain:** Arbitrum One (chainId 42161), pinned block **537399000**
- **Severity:** High (direct theft of user escrow funds; permissionless; up to live escrow balance)
- **Verdict:** `EXTRACTABLE` (confidence `HIGH`)

## Addresses

| Contract | Address | Role / evidence |
|---|---|---|
| WINREscrow proxy (ERC1967Proxy) | `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` | Custody of JustBet WINR player balances; holds **31,442,506.251880715411456744 WINR** at block 537399000; owner `0xD4b702B51F531B50db1cDDfe85270619FE46a571` (EOA), settler `0x308a0f4Fd17a4c4d4c0f57796F5eD73F1Ce50bFA` (EOA), adminWallet same owner, currentEpoch **62662**, paused=false; verified source |
| WINREscrow implementation | `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe` | EIP-1967 impl slot verified; **vulnerable** `emergencyWithdraw` implementation (code size 9,611 B, keccak `0x119e01b57db4a5359797e096d50dac25dd8a1826a32d522d022bc88e9bc2d366`; Etherscan verified source v0.8.28; creator `0xda9773...` tx `0x96ee5fc98a6d39...` block 464512596) |
| WINRBankroll | `0x5eD22F7693fea5A0B45dB31771aa94E941b6df8a` | Share vault backing games; holds 446,290,098.800728809e18 WINR = `principalPool` 445,453,396.594052027e18 + `totalPendingDepositWinr` 836,702.206676781e18; escrow = WINREscrow proxy; solid share accounting (see below) |
| WINR token | `0xD77B108d4f6cefaa0Cae9506A934e825BEccA46E` | 18-decimal ERC20, totalSupply = MAX_SUPPLY = 852,358,221.421757936e18; MINTER_ROLE-gated mint; balance mapping slot 0 verified |
| USDEscrow / USDBankroll (fixed parallel system) | `0xFA08f38FEC2a9037bcdA2043B92d8f585031aD38` / `0xda629884ECb2525dc2326CfcbfbEa9D2A34A41D3` | USDC escrow 4,946.202626 USDC / bankroll 16,724.870511 USDC; USDEscrow impl `0x7aa3...` is a **hardened fork** that explicitly documents and fixes the WINR escrow flaw (below) |

## Bug

`WINREscrow.emergencyWithdraw(amount, epoch, proof)` is callable by anyone with a valid Merkle proof at **any** historical epoch `<= currentEpoch`:

```solidity
// WINREscrow.sol (implementation 0x3a343b..., verified source)
function emergencyWithdraw(uint256 amount, uint256 epoch, bytes32[] calldata proof) external nonReentrant {
    if (amount == 0) revert ZeroAmount();
    if (epoch > currentEpoch) revert InvalidEpoch();

    bytes32 root = merkleRoots[epoch];
    if (root == bytes32(0)) revert NoMerkleRoot();
    if (emergencyWithdrawn[msg.sender][epoch]) revert AlreadyWithdrawn();   // <-- only per (user, epoch)

    bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))));
    if (!MerkleProof.verify(proof, root, leaf)) revert InvalidProof();

    emergencyWithdrawn[msg.sender][epoch] = true;
    winr.safeTransfer(msg.sender, amount);
    emit EmergencyWithdrawal(msg.sender, amount, epoch);
}
```

`settle(...)` (onlySettler) increments `currentEpoch`, sets `merkleRoots[epoch] = merkleRoot`, and pays recipients. Every snapshot root commits a leaf `keccak256(bytes.concat(keccak256(abi.encode(user, balance, epoch))))`; a user with balance `B` in epoch `e` has a valid proof for `(user, B, e)`. The contract:

- accepts **any** `epoch <= currentEpoch`, not only the latest snapshot;
- tracks claims only per `(user, epoch)` (`emergencyWithdrawn[user][epoch]`) with **no cumulative claim accounting** and **no emergency-exit delay**;
- never re-checks the user's current ledger balance or whether the balance was already withdrawn/lost in a later epoch.

Therefore a single balance `B` can be claimed once for every epoch in which the user's address appears in a non-zero root, and an old proof remains valid after the user has withdrawn or lost their balance. The protocol's own hardened **USDEscrow** implementation (impl `0x7aa3...`, deployed Sep 2026) states this explicitly in its NatSpec:

> "Fork of the live `WINREscrow` implementation (0x3A34…9DFE)… Only the latest snapshot (`snapshotEpoch`) is provable. **An older root may show a balance the user has since withdrawn or lost, and the WINR escrow pays it.** … Claims are cumulative per user (`emergencyClaimed`), never per epoch: a user's emergency withdrawals can never exceed the leaf balance they prove, however many roots show it. … The exit is closed while the settler is live and opens `EMERGENCY_EXIT_DELAY` after the last settle."

WINREscrow was **not** upgraded with those fixes: proxy impl slot at blocked pinned state is still `0x3a343b...`, and `emergencyWithdrawn` remains per-(user, epoch).

## Trigger path

1. **Attacker becomes an escrow user with balance `B`:** call public `WINREscrow.deposit(B)` (or `depositFor(attacker,B)`) with `B` WINR. Escrow holds the funds; the off-chain JustBet ledger credits `B` (normal user flow).
2. **Routine snapshots:** the settler posts a Merkle root every epoch (~5 minutes; `currentEpoch=62662` at pin; 14 of the last 28 sampled epochs `62635..62662` have non-zero roots, e.g. `62648..62653`, `62655`, `62656`, `62658`, `62659`). The attacker appears in snapshot roots with `B` after the next settle.
3. **Obtain proof(s):** emergency withdrawal by Merkle proof is an advertised JustBet feature (FAQ: "emergency withdrawals via Merkle proof remain available if the platform goes offline"; Terms §5: "you can perform an emergency withdrawal directly on-chain using a Merkle proof"). The leaf is `(user, B, epoch)`; the proof is the standard sorted-pair Merkle path against `merkleRoots[epoch]`.
4. **Unprivileged repeat claims:** call
   `emergencyWithdraw(B, e1, proof1)` and `emergencyWithdraw(B, e2, proof2)` for two different epochs `e1 != e2` in which the leaf exists. Each call passes `AlreadyWithdrawn` because the guard is keyed by `(user, epoch)`, and each transfers `B` WINR from escrow. Alternatively, a single old proof from epoch `e1` remains valid after the user has withdrawn or lost the balance in a later epoch: a normal `settle` withdrawal pays `B`, then `emergencyWithdraw(B, e1, proof_e1)` pays `B` again.
5. **No privileged role required** for any step after root posting; the settler only performs its normal routine `settle` (the PoC impersonates the settler only to simulate that routine root posting with a single-leaf tree, not as an attack step).

## Before / after state (pinned block 537399000, PoC)

| | Before attack | After PoC (`B = 1,000,000 WINR`, 2 epochs) |
|---|---|---|
| WINREscrow WINR balance | 31,442,506.251880715411456744 WINR | 31,443,506.251880715... (after deposit) → **31,442,506.251880715... - 1,000,000 WINR** net drained (PoC fork starts from 31,442,506.251880715; deposit +1M then two claims −2M = net −1M) |
| Attacker WINR balance | 0 after deposit (funded with 1M for deposit) | **2,000,000 WINR** (net **+1,000,000 WINR** = profit) |
| `emergencyWithdrawn[attacker][e1]` | false | true |
| `emergencyWithdrawn[attacker][e2]` | false | true |
| `currentEpoch` | 62662 | +2 (two root/snapshot settles in PoC) |
| USDBankroll/USDEscrow | unaffected (hardened USDEscrow uses `snapshotEpoch` + cumulative `emergencyClaimed` + 3-day delay) | unaffected |

Second PoC (`test_poc_staleRootAfterNormalWithdrawal`): deposit `B=500,000 WINR`, post root `e1` with leaf `(attacker, B, e1)`, `settle(..., recipients=[attacker], amounts=[B])` pays normal withdrawal `B`, then old proof `e1` calls `emergencyWithdraw(B, e1, [])` → attacker receives **2B = 1,000,000 WINR** against `B=500,000` deposited.

Fuzz test `testFuzz_multiEpochClaims(k,amt)` exercises `k=2..10` epochs and `amt=1..1,000,000 WINR`; every run claims `k * amt WINR` from the live deployed bytecode.

## Economics

- **WINR price at snapshot:** DefiLlama `vault-meta` latestTvlUsd `303,843.7618168029` / latestTvlWinr `445,453,396.594052` = **~$0.0006821/WINR**.
- **PoC economics:** deposit `B=1,000,000 WINR` (~$682.10); two claims pay `2,000,000 WINR` (~$1,364.20); **net profit +1,000,000 WINR (~$682.10)** minus Arbitrum gas (well under $0.05 for 2 `emergencyWithdraw` calls) and capital lockup of one epoch (~5 min). No flash loan required.
- **Max extraction:** escrow holds **31,442,506.251880715 WINR ≈ $21,446.93** at pin. A stale-root-after-normal-withdrawal attack with one proof and `B ≈ escrow balance` drains the escrow's pre-existing 31.44M WINR (deposit B, normal withdraw B, stale emergency claim B = net −escrow balance). Multi-epoch replay with smaller `B` compounds: `k` roots with balance `B` pay `k*B`; escrow balance bounds the loss. Escrow balance can be increased by future player deposits; attacker front-runs them. USDEscrow's USDC is not affected by this bug.
- **Gas / operational constraints:** `emergencyWithdraw` has no `whenNotPaused`; pausing the escrow does not stop it. Patching the proxy requires `scheduleUpgrade` then 24h timelock then `upgradeToAndCall` (owner EOA `0xD4b7...`), or an implementation fix; normal `settle` cannot claw back paid WINR. The attacker's proof is bound to their own address, so the proof is not transferable, but threat is permissionless among escrow users and stale proofs remain valid indefinitely.

## PoC path and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_42/work/justbet/fuzz/test/JustBetEmergencyReplay.t.sol`
- Config: `.../work/justbet/fuzz/foundry.toml` (solc 0.8.28)
- Log: `.../work/justbet/evidence/fuzz_1000.log`
- Command (pinned live Arbitrum state; uses `arb1.arbitrum.io/rpc` because publicnode refuses archive block):
  ```
  forge test --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 537399000 --fuzz-runs 1000 -vv
  ```
- Result: 5/5 tests PASS (1,000 fuzz runs):
  - `test_poc_doubleClaimAcrossEpochs` PASS (1,000,000 WINR deposited → 2,000,000 WINR claimed via two epochs)
  - `test_poc_staleRootAfterNormalWithdrawal` PASS (500,000 deposited → normal settle 500,000 + stale emergency 500,000)
  - `test_poc_sameEpochReplayBlocked` PASS (same epoch replay reverts; confirms only epoch-uniqueness guard)
  - `test_negativeControl_wrongProofRejected` PASS (bad sibling proof reverts)
  - `testFuzz_multiEpochClaims(uint256,uint256)` PASS (1000 fuzz runs; k=2..10 claims = k*amount)
- CI attempt: `bash ci/ci_heavy.sh --wave 42 --slug justbet --job fuzz --timeout 45 --command 'cd fuzz && mkdir -p ci-output && forge test --fork-url "$ARBITRUM_RPC" --fork-block-number 537399000 --fuzz-runs 1000 -vv | tee ci-output/fuzz.log'` dispatched GitHub Actions run **52266304847** (`artsbykriss/web3-audit-defi-categories-snapshot` repo `actions/runs/52266304847`, branch `ci-w42-justbet-fuzz-...`); job did not start: GitHub annotation **"The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings"**. Also `ARBITRUM_RPC` in CI is `arbitrum-one-rpc.publicnode.com`, which rejects archive block 537399000 with `Archive requests require a personal token`; local fallback used `arb1.arbitrum.io/rpc` and `flock` guard. CI artifacts/state JSON saved under `work/justbet/ci-artifacts/run-fuzz-*.json`; failure evidence `work/justbet/recon/ci_failure.txt`.

## Other components reviewed (no equal-or-higher bug found)

- **WINRBankroll / USDBankroll:** shared vault accounting reconciles exactly to token balance (`vaultBalance == principalPool + totalPendingDepositWinr`; exchangeRate uses `principalPool`, resistant to direct donation); deposits/withdrawals are epoch-deferred with one pending request per user; `claimWithdraw` floors output and leaves dust to remaining LPs; `receiveProfit`/`coverLoss` onlyEscrow; seed one-time; no unprivileged path found.
- **USDEscrow (`0xFA08...`, impl `0x7aa3...`):** contains the fixes (latest `snapshotEpoch`, cumulative `emergencyClaimed`, 3-day `EMERGENCY_EXIT_DELAY`, partial claims) and 0-dust/6dp leaf scale; no active replication of the WINR flaw.
- **Legacy LiquidityManagerV3 / BankrollVaultV2 / jUSDC (`0xD833...`, `0x373E...`, `0x0f76...`):** verified source; epoch-deferred request/process/claim, permissionless processing with bounded 1% max fee, reentrancy guards, vault-only mint/burn and one-time setVault; no unprivileged extraction found; holds 1,068.91 USDC + 3.72 USDC (small legacy float).
- **WINR token:** mint onlyRole(MINTER_ROLE), MAX_SUPPLY enforced; burn only caller's own balance; supply already at max; no unprivileged mint.
- **Legacy WINRStakingV2/V4 (`0x248D...`, `0x7fBA...`) and unverified OFT adapter (`0x9e1841...`):** value-holding deployer-family clusters (26.65M WINR / 197.75k WINR staking; 2.505M WINR OFT lockbox); sources unverified on Etherscan; selectors show standard stake/unstake/claimRewards epoch staking and LayerZero OFT adapter functions, no public sweep/withdraw selector; recorded in address_discovery/lineage for separate verification. Legacy USDEscrow proxy `0x4685...` holds 0 USDC/WINR.
- **Off-chain game/settler trust:** JustBet game outcomes and Merkle roots are produced by the off-chain backend and settler EOA `0x308a...`; `settle` is onlySettler, and the backend is trusted for balances/roots. This is a disclosed hybrid trust boundary; the on-chain bug is that historical roots remain unprivilegedly claimable forever.

## Remediation

1. Upgrade `WINREscrow` proxy immediately to the `USDEscrow` hardening (restrict `emergencyWithdraw` to the latest `snapshotEpoch` only, track cumulative `emergencyClaimed[user]`, open emergency exit only after a silence delay/heartbeat, and scale leaf units for token decimals). Because `emergencyWithdraw` ignores pause and is live, the owner must schedule the UUPS upgrade without delay; `scheduleUpgrade` + 24h timelock is the only on-chain path, so expedite and monitor.
2. On upgrade, reconcile/disable stale proofs for all historical roots; a cumulative `emergencyClaimed` mapping prevents repeat claims across epochs. Until upgrade, consider sweeping/settling escrow to a fresh escrow or pausing normal flows (emergencyWithdraw remains callable regardless).
3. Add invariant tests: `sum emergencyClaimed[user] <= latestSnapshotBalance(user)` and `emergencyWithdraw` reverts for any epoch != snapshotEpoch; test stale proof after normal withdrawal.
4. Recover/migrate legacy untrusted staking/OFT sources to verified/spell-checked implementations; audit them separately.

## Risks / non-findings

- PoC sets Merkle roots via `vm.prank(settler)` to simulate the routine per-epoch snapshot; this is not a claimed permission bypass. The exploit itself is the unprivileged `emergencyWithdraw`; it requires a valid proof for the attacker's own leaf, which the advertised emergency-withdrawal feature supplies (Terms/FAQ) and the backend snapshot tree binds to `(user, balance, epoch)`.
- Provider/staking legacy contracts are unverified and hold value but no direct unprivileged drain was identified; scope note recorded in address set.
- No other EXTRACTABLE path found in audited bankroll, escrow (fixed USD), token, or legacy LP contracts.
