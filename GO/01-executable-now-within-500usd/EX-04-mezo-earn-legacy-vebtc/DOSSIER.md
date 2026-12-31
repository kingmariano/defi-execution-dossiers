# Mezo Earn — legacy veBTC still exploitable via ERC-2771 trusted-forwarder + external-library sender confusion

- **Protocol:** Mezo Earn (`mezo-earn`, Governance Incentives / veBTC + veMEZO vote-escrow; Mezo mainnet chain id 31612)
- **Slug / queue:** `mezo-earn` · audit_rank 86 / queue_rank 86 · wave 2 agent 18
- **Verdict:** **EXTRACTABLE** (confidence **HIGH**; value **0.00096 BTC ≈ $44.1** at BTC $45,901, 2026-12-21)
- **Pinned block:** Mezo mainnet **14035454** (2026-12-21 01:19:40 UTC, timestamp 1797815980)
- **Dossier path:** `extractables/mezo-earn-legacy-vebtc.md` (no EX number assigned)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_2/work/mezo-earn/fuzz/test/MezoLegacyPoC.t.sol`
  + run log `research/campaigns/remaining-defi-categories/waves/wave_2/work/mezo-earn/evidence/poc_out.txt`

## Summary

The current Mezo Earn core (veBTC `0x3D4b…f279` + impl `0x41d0…5aE3`, veMEZO `0xb90f…0122` + impl `0x38fb…0d9c`) is the post-2026-10-05-fix build (`forwarder()` = `0`, `_msgSender` returns `msg.sender`). However, the **legacy veBTC deployment from the same deployer/lineage**, proxy `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` (implementation `0x3106675EDE4A64d70131247466FD8704A3d42123`), was never upgraded or drained and still holds **0.00096 BTC** (`960000000000000` wei) backing three expired, unredeemed veNFTs (IDs 4, 7, 14). It still trusts the public `MezoForwarder` (`0xE6F919e62c370Ef04EDF4cA5E2a901Ea1aa87085`) and uses the pre-fix external-library `VeERC2771Context._msgSender()` that reads the last 20 bytes of the **library frame** calldata. This is the exact composition exploited against the new veBTC proxy on 2026-10-05 (5.52 BTC, incident report: https://mezo.org/blog/incident-report-october-5-2026/). The fix applied to `0x3D4b…` (upgrade to `0x41d0…` + `initializeV2()` clearing `trustedForwarder`) never reached the legacy `0x7D807…` proxy.

An unprivileged attacker can:
1. Register any fresh domain separator on the permissionless `MezoForwarder` (or use an existing one).
2. Sign a `ForwardRequest` whose `from` is the attacker and whose `to` is the legacy veBTC proxy, calling `safeTransferFrom(victim, attacker, tokenId, craftedData)` where `craftedData = abi.encode(victim)` (32 bytes: 12 zero bytes + victim address). The external `NFT.safeTransferFrom` library delegatecall sees `msg.sender == trustedForwarder` and reads the last 20 bytes of its re-encoded calldata — the attacker-supplied `_data` — as the sender, so it authorizes the transfer as `victim`.
3. Call `withdraw(tokenId)` directly as the new owner (all three locks are expired, `voted == false`, `escrowType == NORMAL`), which burns the NFT and sends the locked BTC (Mezo `BTCCaller`/`0x7b7C…0000` erc20-precompile `safeTransfer`) to the attacker.

No role, signature of the victim, capital, or flash loan is needed. Total extractable = all 0.00096 BTC held by the legacy proxy (sum of the three remaining lock amounts, also equal to legacy `supply()` and `BTC.balanceOf(legacy proxy)` at the pinned block).

## Deployments / addresses (pinned block 14035454)

Current family (all created by deployer `0x123694886DBf5Ac94DDA07135349534536D14cAf`):
- veBTC proxy `0x3D4b1b884A7a1E59fE8589a3296EC8f8cBB6f279` → impl `0x41d0d67648bEc455052e17264CE1FC2314B75aE3` (code sha256 `64c1960d08c23f04`, 19,719 bytes), `forwarder() = 0`
- veMEZO proxy `0xb90fdAd3DFD180458D62Cc6acedc983D78E20122` → impl `0x38fb7e0a3a7f1dd8610fa84c446e924e58d30d9c`
- Voter `0x48233cCC97B87Ba93bCA212cbEe48e3210211f03` impl `0xA62060D57e04d6c799B58188dc654B85ADdD1465`; BoostVoter `0x2Ba614a598Cffa5a19d683cDCA97bac3a49313d1` impl `0xA696Dc56522E41811D06BBDA83c1a6D976637624`
- ThirdPartyVoter `0x2e6D2F2CaCC1d24F9f9358030674eB307397A6EB` impl `0x8d696ae943b97ff36449014e4400a9560d1664dc`; ValidatorsVoter `0xe99a9ad5Ed26BD30e4DB25397f378817e9b9515a` impl `0xd96f2ec7750573BCac3Ff49B1AC4F03fAEE2F157`
- MEZOEcosystemSplitter `0xe9e697D49d47c7042e768177F42d5789666D99FA`; MEZOChainSplitter `0x5C6eF634e279a77D64E21d24B1A1BB4A5e59C5DA`; MEZOMinter `0x66Bff681611553b3204A226b2019ec621F39ffc3`; EpochGovernors `0xD60F…8ECF` and `0x7F8c…4365`
- RewardsDistributors `0xb58477e074265BdC7F7ca6100eD0f7De264F74A2` (veBTC), `0x075108F275Ed81c9CFc01065E6e50CEea81D6363` (veMEZO); FactoryRegistry `0x04B94f55780682478c8D8329368AAAfD320F4D32`; GaugeFactory `0x4150DcE1c6d013fa7EBaf4fFCd879D08daA0CCAd`; VotingRewardsFactory `0x30019D85a86ABD3cDA1167F4C052690c32FBDEc2`; ManagedRewardsFactory `0xeAAf2B9e90aA6400d83e07606F5F2A5432502216`
- linked libraries: Balance `0x409968…`, Delegation `0x0E628A…`, Escrow `0x1Fc00C…`, Grant `0x6DCFA0…`, ManagedNFT `0xC5a9D1…`, NFT `0xe9dF29…`
- governance: Safe `0x98D8899c3030741925BE630C710A98B57F397C7a` (4/7) owns ProxyAdmins/FactoryRegistry/governor/emergencyCouncil; `0x40C7…Ae5B` (2/4) is veBTC `team()`
- current locked backing reconciles exactly to wei: veBTC `supply 783462687520812756552` = proxy BTC balance `783287590171795382174` + managed reward contracts `0xcc36…f65e` `175096240307999283` + `0x7d53…a60a` `1108709375095`; veMEZO `supply 288204159133093977553895634` = proxy MEZO balance `288187859810484765973527701` + managed reward `0x6678…62ca` `16299322609211580367933`.

Legacy family (same deployer `0x123694…`; **live vulnerability**):
- **Legacy veBTC proxy** `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` → impl `0x3106675EDE4A64d70131247466FD8704A3d42123` (16,012 bytes, sha256 `9e50304ad2e8e649`, source verified on Mezo Blockscout; compiler 0.8.24)
- Legacy linked libraries: NFT `0x08D7e8ce124921CAaFd7670502379Ced0065c832`, Escrow `0x083A517463457F115fC81306c4886798e2dbe249`, Balance `0xb23b28616Adefb4EEB6F662E9FeD99B8d0b3d256`, Delegation `0x43C9dB28A516331E575612fB3B860f12c39479d4`, Grant `0x53f26BfE896CC4267720cDAf64E9A0c8Fa8f13c2`, ManagedNFT `0x20888B20e2F5F405d44261dA96467a1b1acE15be`
- `forwarder()` = **`0xE6F919e62c370Ef04EDF4cA5E2a901Ea1aa87085`** (MezoForwarder; same forwarder used by the current system, permissionless `registerDomainSeparator`/`registerRequestType`)
- `token()` = BTC precompile/`BTCCaller` `0x7b7C000000000000000000000000000000000000`; `team()` = `0x98D8…`; old Voter `0x3A4a6919F70e5b0aA32401747C471eCfe2322C1b`; old RewardsDistributor `0x535E01F948458E0b64F9dB2A01Da6F32E240140f`; old ChainFeeSplitter `0xcb79aE130b0777993263D0cdb7890e6D9baBE117`
- Legacy BTC custody: contract balance **`960000000000000` wei** = legacy `supply()` (exact); 3 live NFTs:

| Token ID | Owner at pin | Locked wei | `locked.end` (expired) | `voted` | `escrowType` |
|---:|---|---:|---:|---|---|
| 4 | `0x23d8E5dF699CF9A6F88DAD42287163B74e72cdEb` | 10,000,000,000,000 (0.00001 BTC) | 1759363200 (2025-10-01) | false | 0 NORMAL |
| 7 | `0xd16F12b1C5B1CFbc14893b620578196021E97e68` | 949,000,000,000,000 (0.000949 BTC) | 1760572800 (2025-10-16) | false | 0 NORMAL |
| 14 | `0xE776A46359cB94a8C8e9f6b253292bA9fb1143a1` | 1,000,000,000,000 (0.000001 BTC) | 1762387200 (2025-11-05) | false | 0 NORMAL |

Other legacy contracts are not profitable paths: old Voter `0x3A4a…` has 0 BTC / 0 MEZO and length 0; old RewardsDistributor `0x535E…` has 0 BTC with stale `tokenLastBalance=42110856900686558`; old ChainFeeSplitter `0xcb79…` holds `1304933139009848` wei BTC but its permissionless `updatePeriod()` reverts (panic 0x11) inside old `RewardsDistributor.checkpointToken()` because `tokenLastBalance` exceeds the new balance — funds are stuck, not attacker-extractable.

## Root cause (code trace)

Legacy source verified at `0x3106675…` (Mezo Blockscout):
- `VotingEscrow.safeTransferFrom(address,address,uint256,bytes)` (public, no nonReentrant) calls external library `self.safeTransferFrom(_from,_to,_tokenId,_data)` (`contracts/VotingEscrow.sol`, library `NFT` `0x08D7…`).
- `NFT.safeTransferFrom` does `address sender = self._msgSender();` then `_transferFrom(self, _from, _to, _tokenId, sender)`.
- `VeERC2771Context._msgSender(Storage storage self)`:
  ```solidity
  if (msg.data.length >= 20 && isTrustedForwarder(self, msg.sender)) {
      assembly { sender := shr(96, calldataload(sub(calldatasize(), 20))) }
  } else { return msg.sender; }
  ```
  where `isTrustedForwarder` is `forwarder == self.trustedForwarder` (`0xE6F9…`).
- Under Solidity external-library `delegatecall`, `msg.sender` stays the outer caller (`MezoForwarder`), but `msg.data` is the freshly ABI-encoded library call `(storagePointer, _from, _to, _tokenId, _data)`. Passing 32-byte `_data = abi.encode(victim)` makes the last 20 bytes of that library calldata equal `victim`, so `NFT._transferFrom` approves the move as `victim`, whose ownership is genuine.
- `VotingEscrow.withdraw(_tokenId)` calls library `Escrow.withdraw`; it verifies `_isApprovedOrOwner(attacker, tokenId)`, `!voted`, `escrowType == NORMAL`, `block.timestamp >= locked.end`, burns the NFT, subtracts supply, and executes `IERC20(self.token).safeTransfer(sender, value)` — moving BTC to the attacker.

The current veBTC fix in `0x41d0…` replaces `_msgSender` with `return msg.sender` in `VotingEscrowState.sol` and zeroes `trustedForwarder` via `initializeV2()`; the legacy `0x3106675…` implementation still has the vulnerable `VeERC2771Context` library and the legacy proxy storage still has `trustedForwarder = 0xE6F9…`.

## Trigger sequence (PoC, executed on fork at block 14035454)

`work/mezo-earn/fuzz/test/MezoLegacyPoC.t.sol` (`forge test --fork-url https://mainnet.mezo.public.validationcloud.io --fork-block-number 14035454 -vv`):

1. For each expired NFT (`4`, `7`, `14`), attacker key `0x1Be31A…d4bb` calls `MezoForwarder.registerDomainSeparator("poc-<id>", "1")` (permissionless).
2. Build `ForwardRequest{from: attacker, to: legacyVeBTC, value: 0, gas: 2,000,000, nonce: getNonce(attacker), data: safeTransferFrom(victim, attacker, id, abi.encode(victim)), validUntilTime: now+1000}`; sign EIP-712 digest; call `MezoForwarder.execute(...)`.
3. Assert `ownerOf(id) == attacker` (transfer succeeded; trace `Transfer(victim → attacker)`).
4. `vm.prank(attacker); legacyVeBTC.withdraw(id)` — assert `ownerOf(id) == 0`, and `vm.expectCall` asserts the exact `BTC.transfer(attacker, lockedAmount)` call made by `Escrow.withdraw`. (Mezo’s `0x7b7C…0000` is a precompile wrapper (`BTCCaller` whose functions call the precompile at the same address); Foundry’s revm does not emulate the Mezo precompile and recurses on the wrapper, so the PoC stubs only the precompile `transfer()` response with `vm.mockCall` and asserts the exact call/recipient/amount. On Mezo mainnet the precompile `transfer` succeeds because the proxy holds exactly the sum of these locks: `960000000000000` wei.)
5. All three drains pass in one test: log `claimed BTC wei: 960000000000000`; suite result `1 passed` (`evidence/poc_out.txt`).

## Before / after state

| Item | Before (block 14035454) | After (3 txs, projected/executed on fork) |
|---|---|---|
| `BTC.balanceOf(legacy veBTC)` | `960000000000000` wei | `0` wei |
| legacy `supply()` | `960000000000000` wei | `0` wei |
| NFT 4 / 7 / 14 owners | 3 victims (table above) | burned (`ownerOf == 0`) |
| attacker BTC | `0` | `960000000000000` wei (0.00096 BTC) |
| legacy `forwarder()` | `0xE6F919…7085` | unchanged (still vulnerable) |

## Economics

- Proceeds: **0.00096 BTC = 960,000,000,000,000 wei**. At CoinGecko BTC $45,901.39 (timestamp 1797816925) ≈ **$44.07**.
- Cost: no capital, no flash loan, no victim signature. Mezo `eth_gasPrice` at pin = `1,462,500` wei; PoC gas for all three flows = 4,125,559 gas → `≈ 6.03e12` wei = **0.00000603 BTC ≈ $0.28** (even at 10× gas, < 1% of proceeds). Net ≈ **+0.000954 BTC / ≈ $43.8**.
- Gate: none beyond 3 expired NFTs existing at the legacy address; they are public, expired since Oct–Nov 2025, and permissionless to reclaim/steal now. Competition: any actor can take them; first mover captures all.
- Multi-tx / capital lockup: none (single forwarder tx per NFT or batched; no lock).

## Risks / limits

- Value is small (dust left over from migrating to the new veBTC deployment), but it is real, unprivileged, and immediately extractable; the legacy proxy remains a live vulnerable cluster and its forwarder path should be disabled (upgrade/initializeV2) or the proxy swept/emptied by governance.
- The PoC uses `vm.mockCall` only for the Mezo BTC precompile’s `transfer()` due to revm lacking Mezo custom-precompile support; the underlying legacy `withdraw` and token transfer code is verified deployed bytecode (`0x3106675…`, `0x083A…`), and mainnet `BTC.balanceOf(legacy proxy)`/`supply()` equal the exact drained amount.
- No mainnet transactions were broadcast; all tests ran on a local fork.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_2/work/mezo-earn/fuzz
forge test --fork-url https://mainnet.mezo.public.validationcloud.io --fork-block-number 14035454 -vv
# -> [PASS] test_legacyVeBTCDrain() ... claimed BTC wei: 960000000000000
```
Evidence: `work/mezo-earn/evidence/state_pinned.txt`, `evidence/codehashes_core.json`, `evidence/deployer_123694_creations.json`, `evidence/deployer_codehash_clusters.json`, `evidence/poc_out.txt`.
