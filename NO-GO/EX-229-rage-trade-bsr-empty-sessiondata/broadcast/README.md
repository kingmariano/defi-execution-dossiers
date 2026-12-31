# EX-229 — Rage Trade / Biconomy BatchedSessionRouter empty-sessionData drain (Optimism + Arbitrum)

**Verdict: NO-GO / `no_go`.** The exploit is live and fork-proven at fresh pins, but the entire extractable value is dust: **$0.0236 local max** (5 × 1e9 LARRY sold on Uniswap V2 + 99 raw USDT), **$0.00 to an Ethereum treasury** (Across/Relay minimums dwarf proceeds), ~211× below the $5 GO threshold. Package is complete so the path is auditable/reproducible; **do not broadcast**.

## Fresh pins and code identity
- Optimism pin **161507848** (hash `0x34b7a7346f69e5bb247ea36cec107fb0879ff574caf6728a20a4f1a20680a469`, 2026-12-30T07:07:53Z); Arbitrum pin **537978687** (hash `0xf811f98c04b096897cb43326c3479441026c64e28c6d8e5391af3f709c71b178`, 2026-12-30T07:07:54Z).
- EntryPoint v0.6 `0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789` (23,689 B, codehash `0xc93c806e…`); old Biconomy BSR `0x000008dA71757C0E1D83CE56c823E25Aa49bC058` (3,784 B, `0x4844fd46…`); Rage-deployed BSR `0x9dE1e01dC0f041FF1bB3F01a0a21BCB7459fFdC5` (3,810 B, `0x8b8100fc…`); patched control `0x00000D09967410f8C76752A104c9848b57ebba55` (4,048 B, `0x2cb899f2…`, rejects empty sessionData). Identical code hashes on OP and Arb. SmartAccount impl `0x0000002512019Dafb59528B82CB92D3c5D2423aC`; factory v2 `0x000000a56Aaca3e9a4C479ea6b6CD0DbcB6634F5`.

## Vulnerable setup
- `validateUserOp` validates `sessionData.length` loop only. An empty `SessionData[]` skips all checks and returns validation success (`address(0)` aggregator / validation data `0x000000000000ffffffffffff0000…`) for arbitrary destinations/callData and any ECDSA-recovered signer. Enabled module on SmartAccount causes account to execute attacker's `executeBatch` calls.
- Old BSR `0x000008dA…`: enabled on 47/49 OP accounts and 52/54 Arb accounts (known set). Rage BSR `0x9dE1…`: enabled on 2/27 accounts.
- Value-bearing OP accounts at fresh pin:
  - `0x47021B60E0Fc9eD371D0e2Eb531501C3a4458491` (old BSR): LARRY `1e27` raw (1e9 tokens), WGC `1,000,000` raw.
  - `0xf5433b068A87141C5e214931288942B2Ceb212b0` (old): LARRY `1e27`, WGC `1e6`.
  - `0x6730d6e14be44b169f5432454f10089522280f91` (old): LARRY `1e27`.
  - `0xe4718282022518a2499dd73fc767654095f198a5` (old): LARRY `1e27`.
  - `0xfc8dee0e29A9a4bb39af7029c0B30dFe4cfD84a4` (old): LARRY `1e27`.
  - `0x53edE8649C8bc7B1c702C97Cd42869d84Ee009B5` (Rage BSR): USDT `99` raw, ETH `1` wei, EntryPoint deposit `296,937` wei.
  - Dust-only old-BSR accounts: `0xb09619fa29Edf36792983281a842de27B6b0bbE7` (DTORO 1e18), `0xc72da52abA150cF7c1B71728a14d9Ed13A26214e` (OPTOPUS 1e22 + OPT 1e22), `0xf22d6316143F676bb00E724feebD60FAbAA95736` (DTORO 1e18 + OPTOPUS 1e22 + OPT 1e22) — all no observable DEX exit; $0.
  - Arb: `0x53edE864…` Rage BSR EP deposit `305,893` wei; `0x0a8ec446…`, `0x29621e51…`, `0x80fe798e…` old BSR EP dust 323,695 / 278,598 / 323,695 wei; prior OX/FTW dust ~$0.0017 excluded.
- Token contracts: LARRY `0xad984fBd3Fb10d0B47D561bE7295685aF726fDb3`; WGC `0x67631FF69130ea1a6c4feaA4A0Abf0a1E0148be7`; USDT `0x94b008aA00579c1307B0EF2c499aD98a8ce58e58`; DTORO `0x1CeF2d62aF4cd26673C7416957CC4Ec619A696a7`; OPTOPUS `0x88888888CCda9A4b85c531b4a18247FCe9F8abA5`; LARRY/WETH pair `0x3D0159b767F4C8BDA37118c27F79582ca272E470` (Uniswap V2, NOT V3 — dossier error).
- Explorer links: https://optimistic.etherscan.io/address/0x000008dA71757C0E1D83CE56c823E25Aa49bC058 , https://optimistic.etherscan.io/address/0x9dE1e01dC0f041FF1bB3F01a0a21BCB7459fFdC5 , https://arbiscan.io/address/0x9dE1e01dC0f041FF1bB3F01a0a21BCB7459fFdC5 , https://optimistic.etherscan.io/address/0x3D0159b767F4C8BDA37118c27F79582ca272E470 .

## Files
- `script/RageActions.s.sol` — Foundry broadcast script; reads `PRIVATE_KEY` from env, never prints it; `ACTION` values `op_old_larry`, `op_old_larry_all`, `op_rage`, `arb_rage_ep`, `unwind_larry`, `control_patched` (read-only reject control). Builds `UserOperation` with empty `SessionData[]`, dummy 65-byte signature via `vm.sign(0xA11CE, …)` (loop skipped, so signer need not be authorized), calls `EntryPoint.handleOps([op], attacker)`.
- `test/RageBSRFork.t.sol` — 6 fork tests at fresh pins: old BSR drains LARRY+WGC; Rage BSR drains 99 raw USDT + 1 wei ETH + 296,937 wei EP deposit; direct validation success for old + Rage BSR; patched BSR rejects; Arb Rage BSR accepts empty sessionData; Arb EP deposit 305,893 wei.
- `run.sh`, `submit.sh` — dry-run default (forge tests, no keys); broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX229`, `PRIVATE_KEY`, `OP_RPC`/`ARB_RPC` or private RPC env, and `--action`. `submit.sh --send` maps to guarded broadcast.
- `unsigned_txs.json` — unsigned transaction/UserOp templates; no keys/signatures.
- `foundry.toml` — local config.

## Commands
```bash
cd execution-campaign/reports/EX-229-rage-trade-bsr-empty-sessiondata/broadcast
./run.sh --dry-run    # runs 6 fork tests; no key needed; expected 6 passed
# Guarded broadcast (only if you explicitly choose to despite NO-GO verdict):
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX229
export PRIVATE_KEY="<key from env/secret store>"     # never write to files
export OP_RPC="<Optimism read RPC>"; export ARB_RPC="<Arbitrum read RPC>"
export OP_PRIVATE_RPC_URL="<bloXroute/private RPC>"; export ARB_PRIVATE_RPC_URL="<private RPC>"
ACTION=op_old_larry_all ./run.sh --broadcast --action op_old_larry_all
ACTION=op_rage ./run.sh --broadcast --action op_rage
ACTION=unwind_larry ./run.sh --broadcast --action unwind_larry
# Arb EP dust is $0.0000000000005; not worth gas; for completeness:
ACTION=arb_rage_ep ./run.sh --broadcast --action arb_rage_ep
```
Expected dry-run logs: `op_larry_before: 1000000000000000000000000000`, `op_larry_attacker_delta: 1000000000000000000000000000`, `op_wgc_attacker_delta: 1000000`; `rage_usdt_attacker_delta: 99`, `rage_eth_attacker_delta: 296938`, `rage_ep_after: 0`; `old_bsr_validation_data: 411376139330300049037104964736419422560851250125375309904609280` (0 aggregator, max validUntil), same for Rage BSR; `patched_bsr_ok: 0`; `arb_rage_bsr_validation_data` same success; `arb_ep_deposit: 305893`.

## Preflight and abort conditions
- Chain ID must be 10 (OP actions) or 42161 (Arb action); script enforces.
- Require EntryPoint/old BSR/Rage BSR/patched BSR code sizes and codehashes equal the fresh-pin values above (directly verified at broadcast time; abort if upgraded/replaced).
- Require `isModuleEnabled(target, module) == true` for each victim; require exact balances >= pinned values (LARRY 1e27, WGC 1e6, USDT 99; EP 296937 OP / 305893 Arb; ETH 1 wei for 0x53ede). Abort if balances changed or zero.
- Require `patched_bsr_ok == 0` (negative control) and `validateUserOp` on old/Rage BSR returns aggregator address(0); abort on any mismatch.
- Require attacker EOA has OP ETH for gas (~350k gas; with sample effective gas price 11,642 wei + L1 fee 4,118,? wei < 0.00000001 ETH). Do **not** use `eth_getBalance` of a delegated EOA as beneficiary; use a plain EOA (test `0x…dEaD` has preexisting token balances, not used).
- Require `nonce = getNonce(victim,0)` current; userOp `maxFeePerGas=0`, `maxPriorityFeePerGas=0`, no paymaster; if EntryPoint validates with non-zero aggregator or revert, abort.
- Abort if any target token balance differs from pinned snapshot; do not broadcast `unwind_larry` unless LARRY received and pair reserves produce output > 0.

## Private mempool / ordering
- **Optimism:** no official sequencer private mempool; transactions go to sequencer RPC (`https://mainnet.optimism.io`) first-come-first-served. For private submission use bloXroute `optimism_private_tx` via an authenticated private RPC (set `OP_PRIVATE_RPC_URL`), or a direct low-latency sequencer connection. Copycat: the exploit is permissionless and visible if sent publicly; any observer can copy `handleOps` with own attacker and drain the same victims in the same block/next block. Mitigation: private submission + immediate per-account execution; worst-case loss is gas only (~$0.00002 with sample gas; ~$0.47 at 1 gwei estimate) and profit is only $0.024 so copying is not rational for a searcher; do not expose calldata.
- **Arbitrum:** no official private mempool; sequencer orders by arrival; use bloXroute `arbitrum_private_tx` via `ARB_PRIVATE_RPC_URL`; copycat same analysis; worst-case gas loss dust.
- No atomicity/profit stealing risk beyond first-come: once our tx executes, attacker receives tokens; copying after cannot reverse. Use `--broadcast` only with private RPC and minimal retry.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Optimism gas:** Across SpokePool `0x6f26Bf09B1C792e3228e5467807a900A503c0281` (OP) → `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (ETH); 0.0001 ETH quote returns `400 AMOUNT_TOO_LOW`; minDeposit ≈ `0.000317621649091602 ETH` (~$0.50); 0.0005 ETH quote fee `0.0000469747 ETH` (~$0.074), fill ~6 s, output 0.0004530 ETH. Relay POST quote also 200 at 0.0001 ETH; 0.00001507 ETH returns `AMOUNT_TOO_LOW` (min 0.00003397 ETH ~$0.06). Fallback canonical OP StandardBridge deposit (slow ~minutes) or CEX (KYC/fee).
- **Exit / repatriation:** exploit yields tokens on OP; sell LARRY on Uniswap V2 pair directly: transfer LARRY to `0x3D0159b7…`, then `swap(amount0Out=15,069,841,874,453, amount1Out=0, attacker, 0x)` (reserves at pin: 0.300944 WETH / 99,595,224,849,087 LARRY). Output `0.0000150698 WETH` ≈ **$0.02363**; swap gas ~$0.00001; local net ~$0.02370 with 99 raw USDT. WETH/ETH repatriation to L1 via Across/Relay impossible economically: proceeds 0.00001507 ETH < Across min 0.0003176 ETH and < Relay min 0.00003397 ETH; top-up needed ~$0.47–$0.50 > proceeds. Net ETH treasury **$0.00**. No CEX viable (minimums > value).

## Rollback / failure plan
- If `handleOps` reverts: no token movement; check nonce/balance/module and retry with fresh userOp; loss gas only.
- If one victim drained but another fails: continue only for remaining victims after re-reading balances; no funds can be clawed back from attacker; tx is atomic per UserOp.
- `unwind_larry` failure: tokens stay in attacker EOA; retry pair swap with fresh reserve quote; do not transfer LARRY if pair reserves changed (re-quote).
- Because verdict is NO-GO, operational rollback is simply: do not send; stop. All evidence preserved.
