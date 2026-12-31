# EX-399 broadcast package — ENS mainnet Graveyard `clear()` stale ENSv1 resolver (Ethereum, chain id 1)

**Verdict: NO-GO — `no_go` (no protocol funds; realizable extraction now $0; requires victim legacy ENSv1 payer after multi-year reservation lapse).**
Immutable mainnet `Graveyard` `0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6` has `Graveyard.clear(bytes[] names)` return early (`State.OWNED`) when the ENSv1 node owner is already the Graveyard, without calling `ENSRegistry.setResolver(node,0)`. Any ENSv1 node owner can set an attacker resolver and hand the node to the Graveyard; `clear()` then leaves the stale resolver live permanently for ENSv1-resolution consumers. Fixed source (PR #491 commit 21db1e1/567be9ef) adds `_clearResolver(node)` but the mainnet Graveyard is immutable; mainnet manifest at commit 567be9ef (2026-12-11) and current main has no `GraveyardRepairer` entry, and deployer `0xeb4200f750335efb67e726485445d302d64b1c8a` last tx is 2026-11-19. Graveyard holds **0 ETH/0 USDC/0 WETH/0 DAI**; canonical ENSv2 resolution is not spoofed. Fresh fork proof PASS at pin 26740779 (spoof + real ENSv2 re-registration + legacy payer test; gas measured). This complete package is provided for auditability/reproducibility and guarded execution only if conditions change.

## Addresses (chain id 1, Ethereum mainnet)
| Item | Value |
|---|---|
| ENSv1 Graveyard (target) | `0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6` — runtime 5,173 bytes, keccak `0x297caf9299a47b9b18936a7770fe3152de15ee0eccf445ebc32e515e907c3b93`, sha256 `bfa9d9f5...`; Sourcify exact_match solc 0.8.25; native balance 0 |
| ENSv1 Registry | `0x00000000000C2E074eC69A0dFb2997BA6C7d2e1e` — codehash `0xd6bfd5d6...f529e4` |
| ENSv1 BaseRegistrar | `0x57f1887a8BF19b14fC0dF6Fd9B2acc9Af147eA85` — nameExpires(vitalik)=2538961909 (2050-06-16); controllers(Graveyard)=true |
| ENSv1 NameWrapper | `0xD4416b13d2b3a9aBae7AcD5D6C2BbDBE25686401` |
| ENSv2 ETHRegistry | `0xf60aba43E1f7F3DAB1186Ff03B561401C9Df85E2` — vitalik label getStatus=1 RESERVED, getExpiry=2544318709 (**2050-08-17**, not 2028-05-05) |
| ENSv2 ETHRegistrar | `0xD6D8369e55c94Ae8AFA714E6cF7AB5bE54D5CC81` — MIN_COMMITMENT_AGE=60, GRACE_PERIOD=2419200 |
| UniversalResolver proxy | `0xeEeEEEeE14D718C2B47D9923Deab1335E144EeEe` → `0xcFFd2Ae680CD110D28739a70922636B5937b022B` → `0x06Fdd07F007ADaC667177b46aB2EB9A75132Cfd5` |
| VerifiableFactory | `0x77510ba162dfeA3d8989E3f0928a691B345730D2` |
| PermissionedResolver impl | `0x565b0F456a04Ac9b48758190e90030623Cff57C5` |
| GraveyardRepairer | **not deployed** in official manifest commit 567be9ef or main; deployer last tx 2026-11-19 block 26448734 |
| USDC (ETHRegistrar payment) | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` |

Pins: fresh **26740779** (`0xeecf9d44...f66930`, 2026-12-30T04:37:11Z, baseFee 73,704,479 wei); dossier **26734811** (`0x7bede6c3...5a292522`, 2026-12-29T08:34:59Z); later recheck **26741193** (06:00:59Z) identical state. Explorer: https://etherscan.io/address/0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6 .

## Files
- `script/Ens.s.sol` — guarded Foundry script. `STEP=setup`: requires sender is current ENSv1 node owner of `NAME_LABEL.eth`, deploys/uses a minimal `EnAttackerResolver` returning attacker for `addr(bytes32)`, calls `ENSRegistry.setResolver(node,resolver)` then `setOwner(node,Graveyard)`. `STEP=clear`: anyone calls `Graveyard.clear([dnsName])` and asserts resolver is still non-zero. Reads `PRIVATE_KEY`, `NAME_LABEL`, `ATTACKER_RESOLVER`, `STEP` from env; requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399`; never prints key.
- `run.sh` — preflight + guard. Default dry-run runs fork test (`forge test --match-path test/Ex399Fork.t.sol -vv --fuzz-runs 1000`), no signing/broadcast. `--broadcast` requires `CONFIRM_BROADCAST`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `NAME_LABEL`; checks chain id 1, Graveyard/ENS/Base codehashes, sender ENSv1 owner for setup, sender ETH gas cushion, resolver non-zero for clear.
- `submit.sh` — wrapper; `--send` maps to `run.sh --broadcast` with same gates.
- `unsigned_txs.json` — unsigned audit templates (placeholder sender/any label, no keys/signatures).
- `test/Ex399Fork.t.sol` — live fork proof at 26740779: full stale-resolver spoof with real ENSv2 registration/UniversalResolver/LegacyPayer; setup gas measurement; oracle fuzz.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not listed in verdict files).

## Env vars (names only; never store keys or key-bearing URLs in files)
- `RPC_URL` — Ethereum mainnet read RPC (required; dry-run fork/preflight).
- `NAME_LABEL` — ENSv1 `.eth` label without `.eth` (e.g. `vitalik`; required).
- `STEP` — `setup` (default) | `clear`.
- `ATTACKER_RESOLVER` — optional address of an existing attacker resolver contract; if unset script deploys a minimal one (included in gas estimate).
- `PRIVATE_KEY` — required only for broadcast; read inside Solidity via `vm.envUint`.
- `PRIVATE_RPC_URL` — required for broadcast: Ethereum private relay (MEV Blocker / Flashbots Protect).
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399` — explicit broadcast gate.

## Commands
```bash
cd execution-campaign/reports/EX-399-ens-graveyard-stale-resolver/broadcast
export RPC_URL="<Ethereum mainnet read RPC>"
export NAME_LABEL="vitalik"

# 1) DRY-RUN (default; no key, no signing, no broadcast) -> fork proof at pin 26740779
./run.sh

# 2) Broadcast (NO-GO; only after review; for demo/audit reproduction only)
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<Ethereum private relay, e.g. MEV Blocker or Flashbots Protect>"
STEP=setup ./submit.sh --send
STEP=clear ./submit.sh --send
```
Expected preflight: `chain=1`, `block=26740779` (or latest), `graveyard codehash=0x297caf92...`, `ens codehash=0xd6bfd5d6...`, `base codehash=0x15557327...`, `v1Owner=0xd8dA6BF...` for vitalik, `v1Resolver=0x231b0Ee1...`, `baseNameExpires=2538961909`, `v2Status=1`, `v2Expiry=2544318709`, `graveyardNativeWei=0`. Expected dry-run: 3 tests PASS, logs `gasDeployResolver 162067`, `gasSetResolver 34150`, `gasSetOwner 29657`, `gasClear 34925`, `gasSetupTotalApprox 260799`, `pinnedBlock 26740779`, `v1Expiry 2538961909`, `v2Expiry 2544318709`, `warpedTimestamp 2575854709`, `victimRegisterPriceUsd6 8000021`. See `../evidence/dryrun.log` and `../evidence/fork_tests.log`.

## Abort conditions
- chain id != 1; Graveyard codehash != `0x297caf9299a47b9b18936a7770fe3152de15ee0eccf445ebc32e515e907c3b93`; ENS codehash != `0xd6bfd5d6...f529e4`; Base codehash != `0x15557327...d4b62e0a`; `NAME_LABEL` empty/too long; `cast namehash` node mismatch.
- setup: sender is not current ENSv1 node owner; sender ETH < 0.03 ETH gas cushion; resolver address has no code if provided.
- clear: node owner not Graveyard; resolver already zero; sender ETH < 0.005 ETH.
- No recipient/victim payment path is created by these transactions; if you intended profit, abort and do not broadcast (NO-GO).

## Private mempool / ordering
- Ethereum mainnet private routes: **MEV Blocker** `https://rpc.mevblocker.io` or **Flashbots Protect Fast** `REDACTED/fast` (also bloXroute/Merkle/Titan private RPCs). Use a normal read RPC for preflight and set `PRIVATE_RPC_URL` to the private relay for submission; never submit to the public mempool.
- Submission command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399 PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="<MEV Blocker/Flashbots Protect>" NAME_LABEL="vitalik" STEP=setup ./submit.sh --send`, then `STEP=clear`.
- Copycat/front-run analysis: only the ENSv1 node owner can call `setResolver`/`setOwner`; after handover to the Graveyard no one can alter the stale resolver. `clear()` is permissionless, so a copycat can call it too, but that only preserves the same stale record and spends their gas. There is no valuable pending payment in this transaction sequence; MEV risk is gas-only, not theft. Front-running the victim's ENSv2 registration by poisoning the name first is the intended bug but still needs a later legacy ENSv1 payer; you cannot force that payer.

## Cross-chain funding / repatriation (ETH treasury)
- Ethereum mainnet **is** the treasury chain. **ETH -> target chain:** not applicable — fund gas with native ETH in the executing EOA; no bridge/protocol/fee/minimum/time. **Target chain -> ETH:** not applicable — there is no profit asset to repatriate; any hypothetical victim payment would already be native ETH on Ethereum mainnet. No bridge costs; realizable treasury value **$0**.
- Gas-token acquisition: hold ETH on mainnet. No L2 gas token, no bridge fallback needed. If an alternate chain were used there is no Graveyard deployment at the same address on Arbitrum/Base/Optimism code checks.

## Rollback / failure plan
- If `setup` partially lands (resolver set but owner not yet changed): ENSv1 node remains owned by attacker; can reset resolver/owner by sending missing tx; no funds at risk beyond gas.
- If `setOwner` lands, ENSv1 node ownership is permanently Graveyard; resolver remains attacker-controlled; `clear` no-op preserves resolver. There is no rollback of ENSv1 owner transfer except repairing via GraveyardRepairer (if ever deployed/authorized) or DAO action; attacker loses nothing but gas and the ENSv1 name.
- If `clear` fails/reverts (e.g. name wrapped/Locked path requires preimage), no state change; abort. If name has expired/owned by Graveyard already, no additional value.
- If you accidentally broadcast: no funds moved by these calls; only registry record changes. Stop; do not sign/pay any victim-related transfers.
