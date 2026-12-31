# WINR Protocol — WINREscrow `emergencyWithdraw` stale-root / multi-epoch replay (EXTRACTABLE)

- **Protocol:** WINR Protocol (DefiLlama `winr-protocol`; queue rank 2539; category Prediction Market; primary track `prediction-launchpad`; wave 51 agent 21)
- **Chain:** Arbitrum One (chainId 42161), pinned block **537569847** (`0x9b9c3cb90e5dc40b119d95557efad09654e267917f24029be725add6c7196e7c`, timestamp 1798497550)
- **Severity:** High (direct theft of user escrow funds; permissionless; bounded by live escrow balance)
- **Verdict:** `EXTRACTABLE` (confidence `HIGH`)
- **Relation to prior wave:** This is the same deployed WINREscrow/implementation and same root cause already reported as JustBet EX-311 (wave 42, agent 4). This wave-51 target independently re-discovered, re-verified at a fresh block, and re-ran the fork PoC in CI. Parent should deduplicate/assign EX IDs accordingly.

## Addresses verified at pinned block 537569847

| Contract | Address | Role / snapshot |
|---|---|---|
| WINREscrow proxy (ERC1967Proxy) | `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` | Player WINR custody; holds **31,858,911.025898689390015967 WINR** at pin; EIP-1967 impl slot = `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`; owner `0xD4b702B51F531B50db1cDDfe85270619FE46a571` (EOA), adminWallet same, settler `0x308a0F4Fd17a4c4d4C0f57796F5E73F1Ce50bFA` (EOA); currentEpoch **62820**; paused = false; timelockDelay = 86400s; 21 of 40 sampled roots `62781..62818` non-zero |
| WINREscrow implementation | `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe` | Verified source; code size 9,611; keccak `0x119e01b57db4a5359797e096d50dac25dd8a1826a32d522d022bc88e9bc2d366`; creator `0xda977393...` tx `0x96ee5fc98a6d39ca3bf84644d7b6db0c0f076e9b40b6d834d96b64654462ce79` block 464512596; vulnerable `emergencyWithdraw` |
| WINRBankroll | `0x5eD22F7693fea5A0B45dB31771aa94E941b6df8a` | Holds **445,876,694.026710835232366469 WINR** at pin = `principalPool` 445,039,991.820034053424172476e18 + `totalPendingDepositWinr` 836,702.206676781808193993e18 (exact); escrow link `0xD75a...`; owner `0xD4b7...` |
| WINR token | `0xD77B108d4f6cefaa0Cae9506A934e825BEccA46E` | 18-decimal ERC20; totalSupply = MAX_SUPPLY = **852,358,221.421757935917209189e18**; MINTER_ROLE-gated; balance mapping slot 0 |
| USDBankroll / USDEscrow | `0xda629884ECb2525dc2326CfcbfbEa9D2A34A41D3` / `0xFA08f38FEC2a9037bcdA2043B92d8f585031aD38` | 15,231.489742 USDC / 4,944.453397 USDC; USDEscrow impl `0x7aa3dd...` is a hardened fork documenting/fixing this exact WINREscrow flaw (latest `snapshotEpoch`, cumulative `emergencyClaimed`, 3-day exit delay) |
| OFT adapter / lockbox | `0x9e1841e9db897eab8b0c0a5cdaee73f1d90c3ac6` | 2,505,418.154946 WINR locked; unverified source, standard OFT selectors (wave 42 review) |
| Legacy staking/LP value clusters | `0x248D...`, `0x7fBA...`, `0x373E...`, `0xD833...`, `0xc056...` | 26.65M WINR + 197.75k WINR staking; 1,068.91 USDC legacy vault; 3.72 USDC liquidity manager; 25.70 USDC; no equal-or-higher unprivileged path found |
| Deployer lineage | `0xda977393363d166e9e0441bc2e2d02bc1b53f38f` | 72 CREATEs (block 435464227..506489336), 58 runtime code-hash clusters, 10 value-holding contracts; no new creations since wave 42 check; WINR token separate deployer `0xd7ec70a5...` (tx `0x23fbbd...` block 67057671) |

Full address list, lineage and code-hash clusters: `addresses/winr-protocol.json`; working evidence under `research/campaigns/remaining-defi-categories/waves/wave_51/work/winr-protocol/recon/` (`state_pin.json`, `deployer_lineage_pin.json`, `deployer_txlist_537569847.json`).

## Bug

`WINREscrow.emergencyWithdraw(amount, epoch, proof)` (implementation verified source, 0.8.28) is callable by any address holding a valid Merkle proof for a snapshot leaf and accepts **any** historical epoch `<= currentEpoch`:

```solidity
function emergencyWithdraw(uint256 amount, uint256 epoch, bytes32[] calldata proof) external nonReentrant {
    if (amount == 0) revert ZeroAmount();
    if (epoch > currentEpoch) revert InvalidEpoch();

    bytes32 root = merkleRoots[epoch];
    if (root == bytes32(0)) revert NoMerkleRoot();
    if (emergencyWithdrawn[msg.sender][epoch]) revert AlreadyWithdrawn();   // only per (user, epoch)

    bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))));
    if (!MerkleProof.verify(proof, root, leaf)) revert InvalidProof();

    emergencyWithdrawn[msg.sender][epoch] = true;
    winr.safeTransfer(msg.sender, amount);
    emit EmergencyWithdrawal(msg.sender, amount, epoch);
}
```

`settle(merkleRoot, toBankroll, toAdmin, recipients, amounts)` is `onlySettler` and increments `currentEpoch`, storing a snapshot root committing user balances as `keccak256(bytes.concat(keccak256(abi.encode(user, balance, epoch))))`. The contract has:

- no latest-snapshot restriction (`epoch == currentEpoch` not enforced);
- no cumulative claim mapping (`emergencyWithdrawn[user][epoch]` only, so the same balance `B` can be claimed for every epoch whose root contains the user);
- no expiry/invalidation of old roots after a user withdraws or loses balance in a later settled epoch;
- no `whenNotPaused` on `emergencyWithdraw` (pausing the escrow would not stop it);
- a 24h `timelockDelay` on owner upgrades (`scheduleUpgrade`/`executeUpgrade`), so the owner cannot fix instantly.

The protocol's own hardened USDEscrow implementation `0x7aa3...` documents the flaw explicitly: an older root may show a balance the user has since withdrawn or lost and the WINR escrow pays it; claims must be cumulative per user (`emergencyClaimed`) and restricted to latest `snapshotEpoch` with an exit delay.

## Trigger path

1. Attacker obtains WINR and calls public `WINREscrow.deposit(B)` (or already has escrow balance). Normal user flow.
2. Routine settler `settle()` posts per-epoch Merkle roots. At pin `currentEpoch=62820`; 21 of 40 recent epochs have nonzero roots (e.g. 62781, 62782, 62788, 62795..62802, 62806..62818).
3. Attacker obtains valid Merkle proof(s) for leaf `(attacker, B, epoch)` via advertised JustBet/WINR emergency-withdrawal flow (FAQ/Terms; see wave 42 dossier) or from the standard leaf encoding.
4. Attacker calls `emergencyWithdraw(B, e1, proof1)` and `emergencyWithdraw(B, e2, proof2)` for distinct epochs (e.g. two snapshots containing the balance). Per `(user,epoch)` flags are distinct, so both succeed; each transfers `B` WINR. Alternatively, after a normal `settle` withdrawal pays `B`, the old proof for `e1` still pays `B` again.
5. Repeat across all available nonzero epochs while `emergencyWithdrawn[msg.sender][epoch]` is false; drain bounded by escrow balance 31,858,911.03 WINR (or larger if players deposit before claim).

No privileged role is used after root posting; the settler only performs its routine snapshot (`settle`), simulated via `vm.prank(settler)` in the PoC with a single-leaf root, not as an attack step.

## Before / after state (pinned block 537569847, CI fork PoC)

| | Before | After PoC (`B = 1,000,000 WINR`, 2 epochs) |
|---|---|---|
| WINREscrow WINR balance | 31,858,911.025898689390015967 WINR | +1M deposit then -2M claims = **-1,000,000 WINR net** (31,857,911.0258...) |
| Attacker WINR balance | 0 after deposit (funded 1M for deposit) | **2,000,000 WINR** (net **+1,000,000 WINR** profit) |
| `emergencyWithdrawn[attacker][e1/e2]` | false | both true |
| `currentEpoch` | 62820 | +2 after two root-post settles |
| USDBankroll / USDEscrow | 15,231.49 / 4,944.45 USDC | unaffected (hardened USDEscrow) |

Second PoC `test_poc_staleRootAfterNormalWithdrawal`: deposit 500,000 WINR; post root `e1`; settler `settle` pays normal withdrawal 500,000 to attacker; old `emergencyWithdraw(500,000, e1, [])` pays another 500,000 → 1,000,000 received for 500,000 deposit.

Fuzz `testFuzz_multiEpochClaims(k, amtSeed)` picks `k=2..10`, `amt=1..1,000,000 WINR`; posts roots for consecutive epochs and claims `k * amt` via deployed code. CI run `52403845542` (GitHub Actions, fork block 537569847) passes 5/5 tests with 1,000 fuzz runs.

## Economics

- WINR price at snapshot: **$0.0006621953/WINR** (DefiLlama `coins.llama.fi/prices/current/arbitrum:0xD77B...`, timestamp 1798488475; consistent with protocol TVL $316,354.28 = 477,735,605.05 core WINR * price).
- PoC B = 1,000,000 WINR (~$662.20). Two claims pay 2,000,000 WINR (~$1,324.39), net **+1,000,000 WINR (~$662.20)** minus Arbitrum gas (<$0.05) and one epoch (~5 min) lockup. No flash loan required.
- Max extraction at pin: escrow holds **31,858,911.025898689390015967 WINR ≈ $21,096.82**. A stale-root-after-normal-withdrawal sequence with `B` close to escrow balance drains pre-existing escrow funds; multi-epoch replay with smaller `B` compounds `k*B` bounded by escrow. Further player deposits increase available funds.
- Constraints: attacker needs a valid proof for their own leaf `(msg.sender, B, epoch)`; USDEscrow fixes the WINR flaw; owner upgrade requires 24h timelock; pause does not stop `emergencyWithdraw`.

## PoC path and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_51/work/winr-protocol/fuzz/test/WINREmergencyReplay.t.sol`
- Config: `.../work/winr-protocol/fuzz/foundry.toml` (solc 0.8.28), `rpc_proxy.py` multi-endpoint Arbitrum cache.
- CI run: `bash ci/ci_heavy.sh --wave 51 --slug winr-protocol --job fuzz --timeout 30 --command '... forge test --fork-url http://127.0.0.1:9545 --fork-block-number 537569847 --fuzz-runs 1000 -vv'`
  - run id **52403845542** — `https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52403845542`
  - artifacts: `research/campaigns/remaining-defi-categories/waves/wave_51/work/winr-protocol/ci-artifacts/run-52403845542/`
  - log: `.../run-52403845542/audit-ci-w51-winr-protocol-fuzz/ci-run-fuzz.log`
  - result: 5/5 PASS — `testFuzz_multiEpochClaims` 1000 runs; `test_poc_doubleClaimAcrossEpochs`; `test_poc_staleRootAfterNormalWithdrawal`; `test_negativeControl_sameEpochReplayBlocked`; `test_negativeControl_wrongProofRejected`.
- Local metadata: `.../work/winr-protocol/ci-artifacts/run-fuzz-1798498691-1122113-10590.json` (run_id 52403845542, conclusion success).

## Other components reviewed (no equal-or-higher unprivileged path)

- **WINRBankroll / USDBankroll:** `vaultBalance == principalPool + totalPendingDepositWinr` exact; share exchange rate uses `principalPool`; donation-resistant; `receiveProfit`/`coverLoss` onlyEscrow; deposits/withdrawals epoch-deferred with one pending request per user; claimWithdraw floors dust to remaining LPs. No unprivileged share inflation found.
- **USDEscrow (`0xFA08...`, impl `0x7aa3...`):** hardened fork with latest `snapshotEpoch`, cumulative `emergencyClaimed`, 3-day exit delay; not replicating the WINR flaw.
- **WINR token:** fixed supply at MAX_SUPPLY; MINTER_ROLE-gated mint; standard OZ ERC20/Burnable; no public mint/owner/pause/upgrade.
- **OFT lockbox (`0x9e1841...`):** 2,505,418.15 WINR locked; source unverified, standard LayerZero OFT selectors per wave 42; no public sweep selector found.
- **Legacy staking/LP (`0x248D...`, `0x7fBA...`, `0x373E...`, `0xD833...`, `0xc056...`):** residual value reconciled in lineage; earlier review found no unprivileged drain; sources of staking/OFT unverified and recorded as residual risk, not claimed as safe.
- **Off-chain settler trust:** game outcomes and Merkle roots are produced by an off-chain backend and posted by settler EOA `0x308a...`; this is a disclosed hybrid trust boundary, but the extraction uses only unprivileged historical-root replay of the resulting roots.

## Remediation

1. Upgrade `WINREscrow` proxy immediately to the `USDEscrow` hardening: restrict emergency withdrawal to latest snapshot epoch only, track cumulative `emergencyClaimed[user]` so claims cannot exceed proven latest balance across epochs, add silence-delay gate, and scale leaf units for token decimals. Owner timelock is 24h; schedule immediately.
2. Reconcile/disable stale-era proofs on upgrade; cumulative claimed mapping blocks repeats. Consider sweeping escrow or freezing new deposits; note `emergencyWithdraw` is not gated by pause.
3. Add invariant tests: `sum claimed[user] <= latestSnapshotBalance(user)`; `emergencyWithdraw` reverts for `epoch != snapshotEpoch`; stale proof after normal withdrawal reverts.
4. Audit/verify legacy staking/OFT contracts or migrate residual value; monitor for any new roots/proofs used at scale.

## PoC caveats / risks

- PoC uses `vm.prank(settler)` only to simulate routine per-epoch root posting with single-leaf trees; root posting is an expected trusted off-chain action, not the exploit. The exploit calls are unprivileged `emergencyWithdraw`.
- Proofs bound to attacker's own address; not transferable, but any escrow user can repeat claim for every epoch they appear in, and stale proofs remain valid indefinitely.
- This dossier duplicates wave 42 JustBet EX-311 root cause/contract; parent should assign/deduplicate EX ID and evidence accordingly.
