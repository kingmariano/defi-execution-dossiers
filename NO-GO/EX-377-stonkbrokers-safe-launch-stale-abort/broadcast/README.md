# EX-377 — StonkBrokers Safe Launch stale `abort(id)` — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`).** The unpatched `abort(id)` bug is live on 16 unpatched pads on
Robinhood Chain and the fork PoC passes, but **there is no live victim / armed external-token
supply to steal**. The only permissionless value today is stray token balances sweepable via
`createLaunch(token)+abort`: **$0.0206 gross** across all reachable entries (best single token
$0.00786), below per-sweep gas (~$0.0126) and far below $5. The profitable path requires a
future third-party `createLaunch` + `arm` of an external token (`X != quote`) on an unpatched
pad after the attacker pre-squats `X`; it cannot be manufactured.

## Target addresses (Robinhood Chain 4663)

- Default representative pad: `0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4` (V2 original, 24,257 B,
  codehash `0xd668fca053f7a82cfeb38a9afd2a57829c90236ba42e470fe1be87fc66437133`, quote
  STONKBROKER `0xe934e36A439C94017B64a3FecE66AF12099aBF50`, launchCount 145).
- 16 unpatched pads are hardcoded in `script/StonkStaleAbort.s.sol`:
  - 8 V2 original (`24,257 B`): `0x0c3b4eded41696eff0ed70841f132b519d81c947`,
    `0x4b9dcd6ccfaef0f6d23065dd78e79d5e20ec8cfd`, `0x8f6782c5aa37804d08a9b7bf3984ff3245fd6cd4`,
    `0xb0453a81cbf963903409fff18ad92941e1c7a864`, `0xd4f20033586977a2511f4a2db4af7c79a340d70a`,
    `0xdb3c81c841ff88db6cdfbddb0ee049d162a6053b`, `0xee96d955d5634813374ece4c74f2c0ff71b1f9fb`,
    `0xfcd61b25bbf3abd6cf0070d6328e351cc30eec9f`.
  - 8 V1 quoted (`24,486 B`): `0x2e512f316751589eb521b7c55ee9e824abb80b8e`,
    `0x77103b69f680bcd3df75f7d7ed3a67030130736a`, `0xa70a17f5522bb0c701380df1b0897b4be5161564`,
    `0xabea69101b2a19347a34339f24cad8b9523e9c29`, `0xbab114c56d12d26e901d0f14b4583cc0a02537b4`,
    `0xccfe8a38d0c1ba104e362edcf85dada11de2ae62`, `0xd31228e555d0759ed627e3249ab6f7c286b9b8af`,
    `0xfdeb6d19354ed2eb905bfb9899086a5270302ef3` (launchFeeWei 0.00025 ETH).
  - 1 V1 ETH (`24,456 B`): `0xEcA5726dae1e53365c37fFc02369d947A91d71f9` — launchFeeWei 1e24
    wei (1,000,000 ETH), blocks squatting; huge CLOCKIN strays unreachable.
- Explorer: https://robinhoodchain.blockscout.com/address/0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4

## Files

- `script/StonkStaleAbort.s.sol` — Foundry script with `vm.startBroadcast`, chain 4663 and
  exact per-pad codehash preflight. Actions: `preflight` (default), `sweep_stray`,
  `squat`, `abort`.
- `run.sh` — dry-run default (dummy key 1, no tx sent). Broadcast requires
  `CONFIRM_BROADCAST=YES`, `ACK_NO_GO=YES`, `PRIVATE_KEY`.
- `submit.sh` — dry-run unless `--broadcast` + both confirmations; checks chain id 4663, pad
  byte length in {24257,24486,24456}, and `launchIdOfToken(token)==0` for squat/sweep.
- `unsigned_txs.json` — 6 unsigned templates: permissionless stray sweep demo (createLaunch+
  abort), pre-squat create+abort on 0x8f67, victim-only arm (annotated non-attacker), and
  stale abort sweep. chainId 4663, placeholder senders.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (vendored, unlisted).

## Exact commands

```bash
cd execution-campaign/reports/EX-377-stonkbrokers-safe-launch-stale-abort/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
./run.sh                                    # dry-run preflight on 0x8f67, no tx sent
# Permissionless stray-sweep simulation (still dry-run, no tx sent):
ACTION=sweep_stray PAD=0x0c3b4eded41696eff0ed70841f132b519d81c947 \
  TOKEN=0xd2a577e92438fd0c1f2485f4fb91b9f866eb1e6c ./run.sh
# NOT RECOMMENDED (NO-GO; conditional on a future victim):
# CONFIRM_BROADCAST=YES ACK_NO_GO=YES ACTION=squat PAD=... TOKEN=... PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh --broadcast
```

## Expected dry-run output

Preflight: chainid 4663, pad 0x8f67, quote 0xe934..., launchFeeWei 0, launchCount 145,
sender 0x7E5F..., action preflight, confirmed broadcast 0, NO-GO warning, "Script ran
successfully." Sweep simulation: creates id 30 on pad 0x0c3b and aborts it in simulation,
"swept id 30 / swept token amount 11000000000000000000" (PEPONS 11e18), gas estimate ~364,961
gas, no transaction sent. Logs: `evidence/broadcast_dryrun_preflight.log` and
`evidence/broadcast_dryrun_sweep.log`.

Fork proofs at fresh state: `evidence/fork_test.log` (stale-abort victim PoC PASS, 100 WETH
synthetic victim sweep, 256-run fuzz PASS) and `evidence/stray_sweep_fork.log` / 
`evidence/stray_sweep_result.txt` (live NVDA 25e18 and PEPONS 11e18 swept via createLaunch+
abort on live pads; gas 403,815 / 379,233).

## Abort conditions

- wrong chain id; pad not in the 16 unpatched list; codehash changed; token == quote;
  `launchIdOfToken(token) != 0` (active launch blocks squat); missing `TOKEN` for
  sweep/squat; missing `ID` or non-creator / bonded / buyCount>0 for abort; missing
  `CONFIRM_BROADCAST=YES` or `ACK_NO_GO=YES` or `PRIVATE_KEY` in broadcast.

## Private mempool / ordering

Robinhood Chain (Arbitrum Nitro) has a centralized sequencer and no documented public pending
mempool. Use the direct official RPC `https://rpc.mainnet.chain.robinhood.com` (or the
configured blockvectra endpoint); no Flashbots/Merkle/Titan/bloXroute private relay was verified
for 4663. Mitigation: single atomic tx per action, direct official RPC, avoid third-party
broadcasters. Copycat risk if a real victim ever appears is high: pre-squatting an external
token is public state, and a competing squatter can win the token slot first (`TokenInUse`);
because `abort` is atomic and only the stale creator can call it, a copycat cannot steal an
already-squatted id, but it can pre-squat other likely victim tokens. No private submission
route exists to hide the pre-squat; the conditional path is therefore fragile even if a victim
appears.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Robinhood Chain (4663):** Relay live quote (2026-12-30): 0.01 ETH ->
  0.009980418768097383 ETH, fee 0.000019581231902617 ETH (~$0.030), time ~1s. Fallback:
  Across V4 L1 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` to Robinhood spoke
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978` (code verified), or canonical Arbitrum Nitro
  bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3` / Delayed Inbox
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` on Ethereum (deposit ~10 min, withdrawal ~7d).
- **Robinhood Chain -> ETH:** Relay live quote: 0.0001 ETH -> 0.000080914141885764 ETH, fee
  0.000019085858114236 ETH (~$0.030), time ~4s. Fallback: Across spoke 0xD29C... to L1
  0x5c7B... (~seconds, small fee), or ArbSys precompile `0x...0064` sendTxToL1 + 7-day
  challenge + Outbox claim on Ethereum, or CEX.
- **Gas token:** Robinhood Chain native ETH; bridge native ETH from L1.
- **Net repatriated value now:** $0 (no victim). If a victim ever armed 100 WETH, gross
  $155,572 at $1,555.72/ETH; gas per attacker tx ~400k gas at 20.046M wei = 0.000008 ETH
  (~$0.0126); bridge round-trip fixed fees ~$0.060; DEX exit slippage on the victim token would
  be material if large.

## Rollback / exit plan

If a sweep tx lands: recipient holds the swept ERC-20 (or stale abort of victim token); approve
and swap on the chain's DEX (pools found via Uniswap V3 factory `0x1f7d7550b1b028f7571e69a784071f0205fd2efa` /
up CL factory `0x1ac9db4a2608ba45d6127b1737949b51bb54b7f3`) or bridge/CEX; then repatriate ETH
via Relay/Across. If a tx fails, no state changes except gas; for squat the stale id remains
reusable. If the token is a restricted/fee-on-transfer token, `arm` rejects FoT tokens; `abort`
uses SafeERC20 and may revert (e.g., AVNT hook reverts for pad senders). No approvals are
required by the attacker; no funds are locked in the pad for the attacker. NO-GO: package is
audit-reproducibility only; do not broadcast expecting profit.
