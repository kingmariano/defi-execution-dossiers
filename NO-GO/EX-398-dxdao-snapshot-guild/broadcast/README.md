# EX-398 broadcast package — DXdao DXD Guild `SnapshotERC20Guild` governance takeover -> native xDAI drain (Gnosis, chain id 100)

**Verdict: NO-GO — `no_go` (one-shot gross 2.0499853 xDAI ≈ $2.05; local max ~$2.05; all-in ETH-treasury full-cycle net ~$1.81 < $5 threshold).**
Target `0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE` is a `SnapshotERC20Guild` whose proposal thresholds use `totalLocked` (only 0.071 xDXD) instead of total supply. Permissionlessly buying and locking `totalLocked + 1 = 71,000,000,000,000,001` wei xDXD (cost 0.0461556653 xDAI at fresh pin 50049288) makes the attacker >50% of locked voting power and passes a one-call proposal to send the guild's entire native xDAI balance to the attacker through `PermissionRegistry`'s `bytes4(0)` selector bypass. Fresh fork proof PASS at pin 50049288 (concrete exploit gas 1,394,720; 1,000-run fuzz PASS; Balancer V2 zero-fee flashloan PASS). This complete package is provided for auditability/reproducibility and guarded execution only if conditions change.

## Addresses (chain id 100, Gnosis)
| Item | Value |
|---|---|
| Vulnerable guild | `0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE` — runtime 21,444 bytes, keccak `0xa6fb0147a0a35f1c60b44cd2b68bff18cd42d1b32069f07a767b33b80a480032`, sha256 `fd86767b9c7d80f075f7f88d2660348bbb0b36597872d80d4bf2292e7b393fa2` |
| xDXD token | `0xb90D6bec20993Be5d72A5ab353343f7a0281f158` (totalSupply 525.017560919 xDXD) |
| WXDAI | `0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d` |
| DXswap pair | `0xC0089390a8969330600bD9545897Dc8eb490Ef88` (token0 xDXD, token1 WXDAI; reserves at pin xDXD `413125503139819717`, WXDAI `221741649741041957`) |
| TokenVault | `0xcA85D6f8eDc4CEc0E92D3D4bE74aF569B5786eF6` |
| Old PermissionRegistry | `0xAdCdEfa459168443b3667C2482ED8ECA8D1f2093` — global native permission `(from=guild,to=0,sel=0x00000000)`: valueAllowed `10000000000000000000000` wei, fromTime `1672347741`; per-recipient WXDAI `a9059cbb` permission 0; getERC20Limit(guild,WXDAI)=0 |
| Guild state at pin | totalLocked `71000000000000000`; lockTime `14400`; proposalTime `300`; timeForExecution `3600`; activeProposals `4/10`; votingPctCreation `500`; votingPctExecution `5000`; native balance `2049985300000000000`; WXDAI balance `50000000000000000` (not reachable) |
| Balancer V2 Vault | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` — WXDAI 156,210.200323 WXDAI, flash fee 0 (fork-tested) |
| Aave V3 Gnosis Pool | `0xb50201558B00496A145fE76f7424749556E326D8` — premium 5 bps; WXDAI aToken `0xd0Dd6cEF72143E22cCED4867eb0d5F2328715533` holds 263,636.112113 WXDAI |

Pins: fresh **50049288** (`0x60551dc1...72342a6`, 2026-12-30T04:37:20Z, baseFee 16 wei); dossier **50035452** (`0x14048262...09141d1b`, 2026-12-29T08:59:50Z); later recheck **50050055** (05:42:45Z) unchanged balances; live preflight 50050055 pair reserves slightly moved (xDXd 411.275e15 / WXDAI 222.742e15; amountIn 0.0466159 xDAI — script reads live). Explorer: https://gnosisscan.io/address/0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE .

## Files
- `script/Dxdao.s.sol` — guarded Foundry script. `STEP=open` wraps xDAI, buys `totalLocked+1` xDXD on DXswap pair, approves vault, locks; `STEP=propose` creates one-option proposal `([attacker],[0x00000000],[guildNativeBalance],1,...)`; `STEP=vote` calls `setVote(PROPOSAL_ID,1,votingPowerOf(attacker))`; `STEP=end` calls `endProposal(PROPOSAL_ID)` after >300s (sends guild native xDAI to attacker EOA). Reads `PRIVATE_KEY`, `STEP`, `PROPOSAL_ID` from env; requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398`; never prints key.
- `run.sh` — preflight + guard. Default dry-run runs fork test (`forge test --match-path test/Ex398Fork.t.sol -vv --fuzz-runs 1000`), no signing/broadcast. `--broadcast` requires `CONFIRM_BROADCAST`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, sender >= required amountIn + 0.001 xDAI gas cushion, chain id 100.
- `submit.sh` — wrapper; `--send` maps to `run.sh --broadcast` with same gates.
- `unsigned_txs.json` — unsigned audit templates (placeholder sender, no keys/signatures).
- `test/Ex398Fork.t.sol` — live fork proof at 50049288: concrete min-lock exploit, positive/negative PermissionRegistry controls, 1,000-run fuzz, Balancer flashloan zero-fee test.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not listed in verdict files).

## Env vars (names only; never store keys or key-bearing URLs in files)
- `RPC_URL` — Gnosis read RPC (required; dry-run fork/preflight).
- `STEP` — `open` (default) | `propose` | `vote` | `end`.
- `PROPOSAL_ID` — required for `vote` and `end` (fetch after `propose`: see command below).
- `PRIVATE_KEY` — required only for broadcast; read inside Solidity via `vm.envUint`.
- `PRIVATE_RPC_URL` — required for broadcast: Gnosis direct validator/private-tx endpoint (see private mempool section).
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398` — explicit broadcast gate.

## Commands
```bash
cd execution-campaign/reports/EX-398-dxdao-snapshot-guild/broadcast
export RPC_URL="<Gnosis read RPC>"

# 1) DRY-RUN (default; no key, no signing, no broadcast) -> fork proof at pin 50049288
./run.sh

# 2) Broadcast (NO-GO economically; only after review)
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<Gnosis direct validator/private-tx endpoint>"
STEP=open ./submit.sh --send
STEP=propose ./submit.sh --send

# 3) Read the proposal id created by STEP=propose (last proposal in array) and vote
export PROPOSAL_ID=$(cast call 0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE \
  "proposalsIds(uint256)(bytes32)" "$(($(cast call 0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE \
  "getProposalsIdsLength()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}') - 1))" \
  --rpc-url "$RPC_URL")
STEP=vote ./submit.sh --send

# 4) Wait >300s after proposal creation (proposalTime=300; execution allowed until endTime+3600s), then end
STEP=end ./submit.sh --send
```
Expected preflight: `chain=100`, `guild_runtime_hash=0xa6fb0147...a480032`, `totalLocked=71000000000000000`, `lockAmount=71000000000000001`, `guildNative=2049985300000000000`, `guildWxdai=50000000000000000`, `vaultToken=71000000000000000`, `activeProposals=4/10`, `proposalTime=300`, `lockTime=14400`, `globalNativeAllowed=10000000000000000000000`, `wxDaiTransferAllowed=0`. Expected dry-run: 3 tests PASS, logs `wxdaiIn 46155665326619848`, `totalLockedAfter 142000000000000001`, `executionThreshold 71000000000000000`, `votingPowerAtSnapshot 71000000000000001`, `guildNativeAfter 0`, `attackerNativeProfit 2003829634673380152`; Balancer flashloan fee 0. See `../evidence/dryrun.log` and `../evidence/fork_tests.log`.

## Abort conditions
- chain id != 100; guild codehash != `0xa6fb0147a0a35f1c60b44cd2b68bff18cd42d1b32069f07a767b33b80a480032`; pair tokens mismatch; totalLocked=0; guild native=0; activeProposals >= maxActiveProposals; voting percentages changed from 500/5000; lockTime !=14400 or proposalTime !=300; global native cap < guild balance or global fromTime not active; unexpected WXDAI transfer permission; pair reserve <= lock amount.
- broadcast: `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY`/`PRIVATE_RPC_URL` unset; sender xDAI < amountIn + 0.001 xDAI; private RPC chain id !=100; `PROPOSAL_ID` missing for vote/end.
- If proposal execution is past endTime+3600s (`timeForExecution`), endProposal marks Failed (no drain); abort if block.timestamp > endTime+timeForExecution (re-create if needed).
- Any revert: do not resend blindly; re-read guild state/proposal state.

## Private mempool / ordering
- Gnosis Chain has **no permissionless Flashbots Protect / builder private relay** comparable to mainnet (validators receive txs through their RPC/validator endpoints; no public MEV relay with default access). Mitigation/route: set `PRIVATE_RPC_URL` to a direct validator/sequencer RPC endpoint (e.g. the official Gnosis RPC endpoint you obtain from your node/provider) and never float exploit calldata through a broad public mempool; submit each step immediately after preflight.
- Submission command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398 PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="<direct validator RPC>" STEP=open ./submit.sh --send`.
- Copycat/front-run analysis: a searcher observing lock/proposal could buy/lock more xDXD and race a competing proposal over the same 300s window, but they must outbid on the thin pair and pass the same >50% threshold; if they call `endProposal` on your proposal after it ends, the call still pays **your attacker EOA** (proposal `to[0]=attacker`), so they would pay gas for you. Once your proposal ends, anyone can execute it but cannot redirect the native xDAI. If a copycat drains the guild first with their own proposal, your loss is gas + 0.04616 xDAI acquisition (xDXd still locked/recoverable after 4h) ≈ max loss ~$0.05.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Gnosis gas/principal:** Relay live quote (chain 1 -> 100) native ETH -> native xDAI: 0.005 ETH -> `7.771869210221936207 xDAI` (~3 s; quote-time total impact -$0.0883; gas+relayer fee ~0.000111 ETH). Fallback: Gnosis xDai Bridge `eth:0x4aa42145Aa6Ebf72e164C9bBC74fbD3788045016` <-> `gno:0x7301CFA0e1756B71869E93d4e4Dca5c7d0eb0AA6` (USDS/DAI -> native xDAI, ~30 min, 4-of-7 validator multisig, 8-of-15 governance), or CEX xDAI withdrawal. Omnibridge `eth:0x88ad09518695c6c3712AC10a214bE5109a655671` <-> `gno:0xf6A78083ca3e2a662D6dd1703c939c8aCE2e268d` is for ERC20s (bridging DAI via Omnibridge does NOT mint native xDAI).
- **Gnosis -> ETH profit:** Relay live quote WXDAI -> ETH: `2.049756185934224726 WXDAI` -> `0.00127852645299817 ETH` (~4.5 s; quote-time total impact -$0.0565). At ETH $1571.03 that is $2.0086; wrap native xDAI to WXDAI (`WXDAI.deposit`) before bridging. Full-cycle quote: 0.005 ETH -> `9.821625121962785928 WXDAI` input -> `0.006150473954951994 ETH` ($9.66245) net **$1.8074** after both bridge legs and token round-trip at ETH $1571.03. Fallback: xDai Bridge xDAI -> USDS/DAI on Ethereum ~30 min, or CEX deposit/withdraw. Realizable all-in treasury net **~$1.81** (still < $5).

## Rollback / failure plan
- If `open` tx fails/reverts: no lock/proposal, xDAI stays in EOA (or WXDAI if partially wrapped); can withdraw WXDAI or retry; loss gas dust.
- If `open` succeeds: xDXD locked for 14,400s in TokenVault; can recover via `withdrawTokens` after lock timestamp even if proposal fails. If `propose`/`vote` lands but `end` is missed past endTime+3600s, proposal becomes Failed; xDXD remains recoverable after 4h; no native drain.
- If `end` succeeds: guild native xDAI transferred to attacker EOA; proposal state Executed; no second drain. Wrap/sell/bridge per treasury plan; no rollback of executed governance call.
