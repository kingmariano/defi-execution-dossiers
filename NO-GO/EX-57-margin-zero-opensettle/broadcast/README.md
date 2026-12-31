# EX-57 broadcast package — Margin Zero OpenSettlement optionId mismatch (Sonic mainnet, chain 146)

> **Verdict: NO-GO (`no_go`).** The bug is live, permissionless and fork-proven at pinned block
> **84,437,256** (2026-12-22T01:05:42Z), but net extractable value after gas and bridge is
> **~$0.910** from an ETH treasury (**~$0.964** in-kind if S is already on Sonic) — far below the
> **$5** campaign NO-GO threshold, and there is **no loop** (option 3 is the only profitable
> expired option; options 1–2 have zero profit). This package is complete and guarded so the path
> can be dry-run/simulated, and broadcast only if the user knowingly accepts dust economics.

## Addresses (Sonic mainnet, chain ID 146)

| Role | Address | Pinned codehash @ 84437256 |
|---|---|---|
| Vulnerable `OpenSettlement` | `0x7Da345f6c8746d1E3818410846f480De4f17A722` | `0x3177cae1...afaaa7d` |
| Active `OptionMarketOTMFE` | `0x76D6253c915721F62DDaDB2491cD10dB1DACD652` | `0xd4cb108f...622246` |
| `ShadowV3Handler` | `0x6a5660a471AE692f4342e167F38697528159fbf5` | `0x61e0d394...622fc1` |
| `SwapRouterShadow` (approved swapper) | `0x9AC5B1D73011a75C8D34155F69560A7a2a7D33e0` | `0x39dfd078...192c192` |
| `PositionManager` | `0xC87520C85c56Eb83122ABA145912A5F7a7f927c5` | `0x5e8209ec...54dd6690` |
| `GOGLZ` (call asset, 18d) | `0x9fDbC3f8Abc05Fa8f3Ad3C17D2F806c1230c4564` | `0x39d77671...5bcc0c` |
| `wS` (wrapped S, put asset, 18d) | `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38` | `0xfbd5d84b...bbc7f331` |
| Shadow v3 pool wS/GOGLZ fee 100 | `0x1f4eFC47e5A5Ab6539d95A76e2dDE6d74462acEa` | `0x64280a9c...6f9e10` |
| Hook `BoundedTTLHook_0Day` | `0xDb0Da9A929aC30E123695EEa8E44B1e167213dCb` | `0xaab9ad2d...c4b8ea92` |
| Shadow SwapRouter (underlying) | `0x5543c6176FEb9B4b179078205d7C29EEa2e2d695` | (from `SwapRouterShadow.sr()`) |
| Victim expired option 3 owner | `0x1349865F3f1F4caA7B77778E9bc9d30D9E4F1f71` | — |

Explorer links (SonicScan):
- OpenSettlement: https://sonicscan.org/address/0x7Da345f6c8746d1E3818410846f480De4f17A722
- Market: https://sonicscan.org/address/0x76D6253c915721F62DDaDB2491cD10dB1DACD652
- Pool: https://sonicscan.org/address/0x1f4eFC47e5A5Ab6539d95A76e2dDE6d74462acEa
- GOGLZ: https://sonicscan.org/address/0x9fDbC3f8Abc05Fa8f3Ad3C17D2F806c1230c4564

## Files

- `src/EX57Executor.sol` — atomic single-tx executor: wraps sent S to wS, buys tiny GOGLZ on
  Shadow v3, mints LP position + sink option NFT (owned by executor), calls `openSettle(market,
  sinkId, {optionId:3,...})` so profit is sent to `ownerOf(sinkId)=executor`, sells all GOGLZ→wS
  on Shadow v3, unwraps wS→native S, returns all S to owner. Implements `onERC721Received`.
  `BUY_WS_WEI = 0.0015 S` fixed acquisition; requires `msg.value >= 0.0015 S`.
- `script/EX57Exploit.s.sol` — Foundry script reading `PRIVATE_KEY` (broadcast) / `DRY_RUN=1`
  (keyless local simulation), chain-id 146 check, `EXEC_VALUE_WEI` (default 0.002 S); deploys
  `EX57Executor` + calls `execute()` atomically under `vm.startBroadcast(pk)`.
- `run.sh` — preflight + chain-id/codehash/state/fee/whitelist checks + `eth_call` profit check +
  keyless dry-run default; `--broadcast` requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`,
  broadcast RPC chain-id 146, and sender S balance >= `EXEC_VALUE_WEI + 0.2 S` gas reserve.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` (identical gates).
- `tx.json` / `calldata.txt` — unsigned example `execute()` call to the deployed executor
  (selector `0x...`; replace placeholder `0x...bEEF` with the deployed address from script output). The Foundry script itself
  deploys the executor and executes in one broadcast session.
- `foundry.toml` — solc 0.8.26, cancun, via_ir; vendored `lib/forge-std/` (not listed in verdict files).

## Environment variables (names only)

```
RPC_URL              # required Sonic mainnet read RPC (chain id 146)
BROADCAST_RPC_URL    # optional broadcast RPC, default https://rpc.soniclabs.com
PRIVATE_KEY          # broadcast only; never commit/paste; run.sh derives sender from it
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
PIN_BLOCK            # optional dry-run pin (evidence uses 84437256)
EXEC_VALUE_WEI       # optional S sent to execute(); default 2000000000000000 (0.002 S); min 1.5e15
```

No secret/key-bearing RPC URL is stored in this package. Load secrets from your local env only
(`set -a; . ./.env; set +a`) and override `RPC_URL` with a Sonic RPC.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Read-only dry-run (default; keyless; no broadcast)
export RPC_URL="<sonic-mainnet-rpc-chain-146>"
./run.sh --dry-run
# pinned replay matching evidence:
PIN_BLOCK=84437256 ./run.sh --dry-run

# 2. Broadcast (ONLY if knowingly accepting NO-GO dust economics ~$0.91 net)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
./run.sh --broadcast
# direct node alternate:
BROADCAST_RPC_URL="https://rpc.soniclabs.com" ./run.sh --broadcast
```

Expected dry-run output (pinned 84437256, public RPC):
```
EX-57 preflight
  chain_id=146 head=<latest> pin_block=84437256 block_ts=1797901542
  codehash OpenSettlement OK (0x3177cae194a17dec2bfa653ab432d199a38f8d9ffb804cbdda1518f2cafaaa7d)
  ... (9 codehashes OK) ...
  optionIds=3 owner3=0x1349865F3f1F4caA7B77778E9bc9d30D9E4F1f71 expiry=1750406400 liquidityToUse=20242720515177556895393
  openSettle whitelist OK; settleFeeProtocol=0 settleFeePublic=0
  simulated option3 profit_wei=245706481782616840725 (245.70648178261686 GOGLZ)
  WARNING: NO-GO economics: net after gas+bridge ~$0.91 (<$5 campaign threshold); see ../REPORT.md
  mode=DRY_RUN (keyless local simulation; no tx broadcast)
  ...
  EX-57 executor 0x...
  EX-57 netProfit_s_wei 40539496829573174773
  EX-57 netProfit_s 40
DRY-RUN complete. No transaction broadcast.
```
`EX57Executor.execute()` measured upper-bound gas 2,032,152; deployment 1,144,797; total
3,176,949 gas = 0.15884745 S = $0.003794 at pinned 50 gwei and S $0.02388588. Fork exit at block
84437256 yielded 40.540506697628385177 wS/S from 245.704781270541854700 GOGLZ.

## Preflight checks and abort conditions (enforced in run.sh + script)

1. `RPC_URL` chain id must be 146; `BROADCAST_RPC_URL` chain id must be 146 for broadcast.
2. Runtime codehashes of OpenSettlement, Market, Handler, Swapper, PositionManager, GOGLZ, wS,
   Pool, Hook must equal pinned values (upgrade/change abort).
3. `optionIds >= 3`; option 3 owner non-zero; `expiry < block.timestamp`; `opTickMap(3,0).liquidityToUse
   >= 20242720515177556895393` (abort if already settled/consumed).
4. `settleFeeProtocol == 0` and `settleFeePublic == 0` (else abort: expected full payout changed).
5. `settlers(OpenSettlement)==true`, `approvedSwapper(Swapper)==true`, `approvedHooks(Hook)==true`,
   `approvedPools(Pool)==true`, `approvedTTLs(86400)==true`, `whitelistedHandlers(Handler)==true`.
6. `openSettle(optionId=3, settleParams.optionId=3)` `eth_call` totalProfit > 0.
7. In `--broadcast`: `PRIVATE_KEY` set, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, sender native S
   balance >= `EXEC_VALUE_WEI + 0.2 S` gas reserve, script chain id 146 check and `msg.value >= 0.0015 S`.

## Private mempool / MEV route (Sonic EVM)

- **No Flashbots Protect / MEV Blocker / verified bloXroute protected RPC or private sequencer
  endpoint was found for Sonic mainnet chain 146** in public docs during this pass (Sonic is an EVM
  L1 with validator block production; transactions normally go to the public node). Check whether
  your RPC provider offers a private/validator submission endpoint and set `BROADCAST_RPC_URL` to it;
  otherwise the exact submission route is `forge script ... --rpc-url "$BROADCAST_RPC_URL" --broadcast`
  to `https://rpc.soniclabs.com` (direct node).
- Mitigation: the exploit is packaged in a single atomic `EX57Executor.execute()` transaction
  (plus one harmless deployment tx). There is no intermediate state where a searcher can redirect
  an approval/profit. A competitor could only race to settle option 3 first (causing our `execute()`
  to revert, losing only ~$0.004 gas); they cannot steal our profit from our tx, and our executor
  is `onlyOwner`. Submit immediately after preflight and avoid publicizing the mint/settlement
  calldata; use a low-value transaction at <$1 so copycat incentive is tiny.
- Copycat analysis: searcher sees `execute()` on EX57Executor without asset transfers in calldata
  (value 0.002 S); to steal they must realize the option-3 mismatch themselves, deploy their own
  executor, and land before us; reaction time next block; private orderflow is unavailable on
  Sonic, so the residual is a first-settlement race, not theft of our tx. Check option-3 state
  immediately before broadcast (run.sh preflight does).

## Cross-chain funding / exit

See `../evidence/funding_exit_routes.md`, `../evidence/routes_prices_fees.json`,
`../evidence/exit_liquidity.json`. Primary ETH->S route: Relay quote 0.0002 ETH ($0.295311) ->
11.426620636201101313 S (fee $0.022615, ~1s). Exit S->ETH: Relay quote 51.79 S ($1.235968) ->
0.000816314587945554 ETH ($1.205332, fee $0.030636, ~4.5s). Fallback: Sonic Gateway native bridge
(deposit ~15 min, heartbeat ~10 min ETH->Sonic / ~1 h Sonic->ETH, Fast Lane fee variable/unverified)
or swap S->USDC then Relay/CCTP. Net from ETH treasury after round trip: **+$0.910423**; in-kind if
S already on Sonic: **+$0.964527** ($0.968322 gross minus $0.003794 gas); exit-only via Relay
~$0.940620.

## Rollback / failure plan

- `EX57Executor` holds no funds between txs. If deployment tx lands and `execute()` fails/reverts:
  only deployment + gas is spent (no principal locked); the executor has no tokens. Retry with
  `cast send <DEPLOYED_EXECUTOR> "$(cast sig 'execute()')" --value 0.002ether --private-key "$PRIVATE_KEY"`
  only if option 3 is still unsettled; otherwise abandon (loss <= gas ~$0.004).
- If `execute()` reverts because option 3 was settled by someone else in the meantime, do not
  retry; the bug's one current payout is gone. If a fee/approval/state check changed, preflight
  aborts before signing.
- If the internal Shadow swap returns less GOGLZ than needed for LP/option mint, the whole tx
  reverts atomically (no partial state). If the exit swap reverts after settlement, the whole tx
  reverts too (atomic); no partial S/GOGLZ state.
- No approvals left on user EOA (approvals only inside executor contract, which is single-use and
  holds no residual funds). Owner can `sweep`? Contract has no sweep function; no tokens remain
  after successful `execute()`. Worst-case loss: gas + deployment (~$0.004–$0.005) and 0.002 S
  working capital returned atomically on success or reverted on failure.
