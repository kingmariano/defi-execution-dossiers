# DXdao — Gnosis DXD Guild (`SnapshotERC20Guild`) permissionless governance takeover drains native treasury

- **Campaign / target:** remaining-defi-categories · wave 56 agent 3 · slug `dxdao` (queue rank 2754, category Services, track `services-tools`)
- **Verdict / confidence:** `EXTRACTABLE` / `HIGH` (no EX number assigned; parent assigns)
- **Severity:** **HIGH** (direct unprivileged value loss, small current TVL ~$2.05)
- **Chain:** Gnosis (chain ID 100), pinned block **50035452**
- **Primary exploit contract:** `0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE` — DXdao "DXD Guild" (`SnapshotERC20Guild`, deployment artifact `dxdao-contracts/deployments/xdai/SnapshotERC20Guild.json`)
- **Related contracts:** xDXD token `0xb90D6bec20993Be5d72A5ab353343f7a0281f158` (transferable ERC20); DXswap pair `0xC0089390a8969330600bD9545897Dc8eb490Ef88`; TokenVault `0xcA85D6f8eDc4CEc0E92D3D4bE74aF569B5786eF6`; PermissionRegistry `0xAdCdEfa459168443b3667C2482ED8ECA8D1f2093`; guild deployer EOA `0x7A33dA4Bd3d9d6f1F6958d26A07E1135cC7E887e`

## 1. Bug

Two coupled defects combine into a permissionless drain:

1. **Governance threshold measured against `totalLocked`, not total token supply/rep.**
   `SnapshotERC20Guild` (DXdao 1.5 guild) derives proposal/execution power from the sum of tokens locked in the guild (`totalLocked`). The DXD Guild has only `71,000,000,000,000,000` wei xDXD (`0.071` xDXD) locked by existing members. `lockTokens` is public and permissionless; xDXD is a transferable ERC20 with live DXswap liquidity. Locking `80,000,000,000,000,000` wei xDXD (`0.08` xDXD) raises `totalLocked` to `151,000,000,000,000,000`, and the attacker's snapshot voting power (`80,000,000,000,000,000`) is greater than the 50% execution threshold (`151e15 * 5000 / 10000 = 75,500,000,000,000,000`). `createProposal` only requires `votingPower >= totalLocked * 500 / 10000` (5%), so the same 0.08 xDXD also passes creation.

2. **`PermissionRegistry.setETHPermissionUsed` skips the per-recipient authorization check when the call selector is `bytes4(0)`.**
   This old PermissionRegistry (`0xAdCdE...`, Sourcify exact_match) has:
   ```solidity
   if (valueTransferred > 0) {
       _setValueTransferred(ethPermissions[from][address(0)][bytes4(0)], valueTransferred);
   }
   (, uint256 fromTime) = getETHPermission(from, to, functionSignature);
   if (fromTime > 0) {
       require(fromTime < block.timestamp, "...");
       _setValueTransferred(ethPermissions[from][to][functionSignature], valueTransferred);
   } else if (functionSignature != bytes4(0)) {
       revert("PermissionRegistry: Call not allowed");
   }
   ```
   For `from = guild`, `ethPermissions[guild][address(0)][bytes4(0)].valueAllowed = 10000000000000000000000` wei (`10,000 xDAI`) and `fromTime = 1672347741` (already active). A proposal call with `data = 0x00000000` (4 zero bytes, selector `bytes4(0)`) and `value = guild native balance` passes the global native cap, gets `fromTime = 0` from the missing per-recipient entry, and because `functionSignature == bytes4(0)` does **not** revert. `BaseERC20Guild.endProposal` then calls the attacker contract with `data = 0x00000000` and `value = 2,049,985,300,000,000,000` wei; the attacker fallback receives all native xDAI.

## 2. Path (minimal)

1. Attacker starts with `0.0547 xDAI` equivalent; wrap `54,697,576,894,755,072` wei xDAI to WXDAI, transfer to DXswap pair `0xC0089390...`, call `swap(80,000,000,000,000,000, 0, attacker, "")` to receive `80,000,000,000,000,000` wei xDXD. Pair reserves at block 50035452: token0 xDXD `408,758,253,698,891,726`, token1 WXDAI `224,104,162,769,603,911` (xDXD is 0.0135% of total supply `525,017,560,919,008,656,089`).
2. Approve TokenVault `0xcA85...` and call `DXD Guild.lockTokens(80,000,000,000,000,000)`. `totalLocked` becomes `151,000,000,000,000,000`; attacker `votingPowerOf = 80,000,000,000,000,000`.
3. Call `createProposal([attacker], [0x00000000], [guildNativeBalance=2049985300000000000], totalOptions=1, "DXdao guild takeover PoC", "...")`; call `setVote(proposalId, 1, 80,000,000,000,000,000)`. Proposal snapshot is id 19; `votingPowerOfAt(attacker,19)=80e15`; `getVotingPowerForProposalExecution(19)=151e15*5000/10000=75.5e15`.
4. Warp `301` seconds (`proposalTime = 300`; `timeForExecution = 3600`). Call `endProposal(proposalId)` (public). The winning option slice executes one call to attacker with `data=0x00000000`, `value=2049985300000000000`; PermissionRegistry allows it through the global native permission and selector-zero skip; attacker receives `2,049,985,300,000,000,000` wei xDAI. `activeProposalsNow` decrements; state becomes `Executed`.

## 3. Before / after state (block 50035452, from fork output)

| State | Before | After |
|---|---|---|
| Guild native xDAI (`0x99Fa...`) | `2,049,985,300,000,000,000` wei | `0` wei |
| Guild WXDAI (`0x99Fa...`) | `50,000,000,000,000,000` wei | unchanged (no permission to transfer) |
| Guild xDXD balance | `0` | `0` |
| Vault xDXD (`0xcA85...`) | `71,000,000,000,000,000` wei | `151,000,000,000,000,000` wei |
| `totalLocked` | `71,000,000,000,000,000` wei | `151,000,000,000,000,000` wei |
| Execution threshold at snapshot 19 | — | `75,500,000,000,000,000` wei |
| Attacker snapshot voting power | — | `80,000,000,000,000,000` wei |
| Attacker WXDAI cost | — | `54,697,576,894,755,072` wei |
| Attacker net native profit | — | **`1,995,287,723,105,244,928` wei xDAI (~$1.995)** |

Fuzz (`testFuzz_lockAmountAboveHalfDrains`, 1,000 runs over lock amounts `71,000,000,000,000,001..100,000,000,000,000,000` wei) passed all runs with profit > 0 and threshold crossed.

## 4. Economics

- Spend: `0.054697576894755072 xDAI` to buy `0.08 xDXD` on DXswap (0.3% pair fee included; live liquidity present). Capital is not lost — xDXD remains a locked asset in the vault (lockTime 14,400s) and could be withdrawn after lock expiry.
- Gain: `2.0499853 xDAI` native (entire guild native balance).
- Net: **+1.995287723105244928 xDAI** before Gnosis gas (gas on Gnosis is small, ~1.36M gas test; at typical low gas price well under $0.01). No flash loan required; no admin/role/allowlist; only 300s proposal duration.
- Gate: permissionless xDXD purchase on live pair + `lockTokens`; timing 300s. All conditions verified on a fork of deployed code.

## 5. Proof of concept / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_56/work/dxdao/test/DxdaoExploit.t.sol`
  - `testExploitDXDGuildNativeDrain()` — concrete deployed-code fork exploit + PermissionRegistry control (`0xa9059cbb` non-zero selector denied; `0x00000000` allowed).
  - `testFuzz_lockAmountAboveHalfDrains(uint256)` — 1,000 fuzz runs on deployed code.
- CI (GitHub Actions, isolated branch, GitHub Actions run **52487637167**, success):
  - `forge test --match-test "testExploitDXDGuildNativeDrain|testFuzz_lockAmountAboveHalfDrains" -vv --fuzz-runs 1000`
  - Log: `waves/wave_56/work/dxdao/ci-artifacts/run-52487637167/audit-ci-w56-dxdao-poc2/ci-run-poc2.log`
  - CI output: `.../ci-output/poc-fuzz.log`
  - Result: `[PASS] testExploitDXDGuildNativeDrain` (guildNativeBefore 2049985300000000000; guildNativeAfter 0; attackerNativeProfit 1995287723105244928) and `[PASS] testFuzz_lockAmountAboveHalfDrains(uint256) (runs: 1000)`.
- Equivalence / source anchors:
  - On-chain runtime code at `0x99Fa...` at block 50035452 has sha256 `fd86767b9c7d80f075f7f88d2660348bbb0b36597872d80d4bf2292e7b393fa2`, exactly equal to the DXdao `dxdao-contracts/deployments/xdai/SnapshotERC20Guild.json` `deployedBytecode` (42,890 bytes).
  - `PermissionRegistry` `0xAdCdE...` source verified `exact_match` on Sourcify v2 (implementation source copied to `work/dxdao/source/sg_perm_adcde__PermissionRegistry.sol`).
  - Guild deployment tx `0x9c4c6314a16a8eb0d131932e97c261c956a5b364bc2dd91c747eb106f29ea8ba` from DXdao deployer `0x7A33...` via deterministic deployment proxy `0x4e59b44847b379578588920ca78fbf26c0b4956c`.

## 6. Risks / limits

- Native drain is limited to the guild's current native balance (`2.0499853 xDAI`); WXDAI `0.05` and any other tokens are not reachable through the selector-zero native path without per-token permissions. Other DXdao deployments reviewed did not yield a larger unprivileged path (see result JSON): mainnet/Gnosis controllers have only Safe `0x4942` active (6/14 owners); DXD token proxy admin is that Safe and implementation is initialized; public DXD token sweep functions pay only beneficiary avatar; Arbitrum has 9 active WalletSchemes but requires non-transferable reputation votes and has no active votable proposals; v1.5 SnapshotRep guilds use non-transferable guild-owned reputation tokens (VoiceGuild's 1,450 WXDAI is not attacker-acquirable); early dxDAO/dxDaoDemo prototype `DxLockEth4Rep` contracts hold ~0.406 ETH but `release`/`redeem` pay only the recorded locker/beneficiary.
- The `boostedVoteRequiredPercentage=0` configuration on 5 Arbitrum WalletSchemes is noted as a latent configuration risk, but a boosted proposal still needs `winningVote=YES`, which requires a reputation-positive vote (no attacker rep; `winningVote` initializes NO); no active signaled votes exist. Not promoted to EX.
- DXAP (other target) has no deployed contract; see `addresses/missing/dxap.md`.

## 7. Fix recommendations

1. For `SnapshotERC20Guild`/`BaseERC20Guild`: threshold against a canonical uncapped share/rep supply snapshot or require a minimum absolute stake/quorum; do not let an attacker become a majority of only self-selected locked supply. Use a properly initialized and snapshot-consistent total-supply denominator; add a timelock/guardian or immutable permission constraints for treasury native transfers.
2. For old `PermissionRegistry 0xAdCdE`: `getETHPermission` should never treat `bytes4(0)` as implicitly allowed for value transfers to arbitrary `to`; require explicit per-recipient permission or route native transfers through an allowlisted execution path; also fix `setERC20Balances`/removed limit handling.
3. Migrate/retire the old guilds and revoke/zero global native permissions on dormant treasury guilds; drain/rescue residual native balances via governed path before deprecation.
