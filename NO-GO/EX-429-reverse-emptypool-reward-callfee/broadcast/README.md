# EX-429 — Reverse (Harmony) broadcast package

**Status: NO-GO (`no_go`). Harmony shard-0 L1 permanently halted at block 93,624,315
(2026-09-10T14:41:43Z); no transaction can be mined. Default mode is DRY-RUN simulation.**
The author did not sign, broadcast, approve or transfer anything. No key is in any file.

## Chain / target

- Chain: Harmony One shard 0, chain id **1666600000**. Final block **93,624,315**, hash
  `0xfe561c86435707025a2652675585da26382eef247b97aafdc9452c4e78c67c90`, timestamp
  `1789051303` = 2026-09-10T14:41:43Z. Block 93,624,316 returns `null`; `api.harmony.one`,
  `rpc.s0.t.hmny.io`, `harmony-0.drpc.org` all return `0x59497fb`.
- ReverseVault `0x9a50FBc4914D920Dc54aF3B4AD4Ee38F7F72b9Ae` (code 8,287 B, keccak
  `0x5d3793f719b63a7155d43110781103d38e6b6a0f9bede480556be44d6e2c16b6`)
- CoffinMakerV2 `0xa385399b4De3B5F01A31b0e753F32E18e526dB8f` (code 14,478 B, keccak
  `0x95f19629d5e75059f62b39b8939b58ada5eed6754257ba341309d5499d44e0c8`)
- T2 (TESTRVRS) `0x5A24E33c1F3Ac55B96F818D40d0ad97F71b42658` (code 6,382 B, keccak
  `0x652093cb98c6cd4f24dd40463e3b6a57ab880014099a2b56d01296f8e6e9dd31`)
- Pairs: T2/WONE `0x006d392B015D154F6580f68d659f803F0D22BcEE` (105.011713960651436257 T2 /
  98.064115410053324169 WONE); UST/T2 `0x513568F49e384811d7cf7E6de4DAa4dDC3c4a779`
  (1.384891535296890658 UST / 1.523674171492158375 T2). Reverseum `0xB6901a6A…` owns
  99.03% of T2/WONE LP.
- Explorer: no working explorer (Harmony official explorer/ RPC retired); verify via RPC
  `https://api.harmony.one` (archival frozen state). Web evidence: `evidence/shutdown_evidence.json`.

## What the package does

1. `ReverseVault.earn()` from an EOA (`msg.sender == tx.origin`, no code): harvests the uncapped
   CoffinMakerV2 pool-0 reward backlog and pays the caller `callFee=50` (0.5%) of available T2 =
   **365,849.697985337133541459 T2**. This transaction cannot execute because the chain has no
   blocks after 93,624,315.
2. `ReverseDumper` (owner-restricted helper) atomically transfers 364,849.697985337133541459 T2
   to T2/WONE pair and swaps → **98.035813655829633956 WONE**, then 1,000 T2 to UST/T2 pair and
   swaps → **1.382778291998577443 UST**, sending outputs to owner. It also has owner `rescue(token)`.
3. Historical true value at final-block prices (WONE **$0.00064727**, DefiLlama historical +
   CoinGecko 2026-09-10 close $0.00064558; UST/WONE official pair 0x61356c… → 1.344599 WONE):
   **gross $0.064326, gas $0.0000418, net $0.064284** — NOT the dossier's $17.84 (dossier valued
   depegged Harmony bridged 1USDC at $1; implied 1USDC is $0.003603). Even pre-halt this is <$5.

## Files

- `run.sh` — guarded runner: `status`, `dry-run` (default), `--broadcast` (aborts on halted chain).
- `submit.sh` — thin wrapper to `run.sh`.
- `foundry.toml` — standalone Foundry config (no vendored libs).
- `script/Exploit.s.sol` — `ReverseDumper` + `ExploitScript` (dry-run from 0xBEEF; broadcast from
  `PRIVATE_KEY` only when CONFIRM_BROADCAST=YES and head > 93,624,315).
- `unsigned_txs.json` — unsigned calldata templates for deploy/earn/transfer/dump (no signature).

## Env (names only; never put values in files)

| Var | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Harmony JSON-RPC (chain id 1666600000), e.g. `https://api.harmony.one` |
| `CONFIRM_BROADCAST` | only `--broadcast` | must be `YES` |
| `PRIVATE_KEY` | only `--broadcast` | signer key read from env by Forge cheatcode, never printed |
| `PRIVATE_RPC_URL` | only `--broadcast` | required private/validator RPC (chain id 1666600000) |

## Exact commands

```sh
cd execution-campaign/reports/EX-429-reverse-emptypool-reward-callfee/broadcast
export RPC_URL=https://api.harmony.one     # or another Harmony shard-0 RPC
./run.sh status                             # read-only; reports head=93624315 HALTED
./run.sh dry-run                            # local fork simulation at head; no key needed
# BROADCAST IS IMPOSSIBLE NOW — this command aborts before forge:
./run.sh --broadcast                        # exit 10: Harmony L1 permanently halted
```

## Expected output

- `status`: `head_block=93624315`, `vault_codehash=0x5d3793…c16b6`, `t2_codehash=0x652093…dd31`,
  `pair_T2_WONE_token0_reserve=105011713960651436257`, `HALTED: Harmony shard-0 has produced no
  block after 93,624,315; exploit is NOT executable now.`
- `dry-run` logs: `chainid=1666600000 block=93624315 vault_shares_before=2312000000000000000000
  t2_harvested=365849697985337133541459 wone_gain=98035813655829633956
  ust_gain=1382778291998577443`.
- `--broadcast`: aborts with `ABORT: Harmony L1 permanently halted at block 93624315 ...`.

## Abort conditions

- RPC chain id != 1666600000; `RPC_URL` missing.
- `--broadcast` when head block <= 93,624,315 (always true now), or `CONFIRM_BROADCAST!=YES`,
  `PRIVATE_KEY`/`PRIVATE_RPC_URL` missing, private RPC wrong chain.
- Vault/T2 codehash mismatch, vault `paused()==true`, `token()!=T2`, `trustees/totalShares==0`,
  `t2Bal <= 1000e18`, pair token order mismatch, pair reserves insufficient, forge simulation revert.
- Do not run a real broadcast even if a fork exists unless independently re-verified; this dossier is NO-GO.

## Cross-chain funding & repatriation

**None executable.** Harmony L1 permanently ceased 2026-09-10; ONE was snapshotted and reissued as
ERC-20 on Ethereum, but contract-held LP/WONE/T2 positions cannot migrate/exit, and Harmony-network
bridge/CEX deposits are permanently closed (Binance.US notice). There is no ETH→Harmony or
Harmony→ETH route now. Realizable value = **$0**.

## Private mempool / ordering

Harmony historically had no Flashbots/MEV private relay; transactions went through validator RPCs
(`api.harmony.one`, `s0.t.hmny.io`). No private route helps because there is no block production.
Pre-halt, a copycat watching the public tx could call `earn()` first and take the T2 callFee;
mitigation would be direct submission to a validator with an atomic atomic-bundle not available.

## Rollback / exit plan

No execution possible. If this package were ever run on a resumed fork: `earn()` is one tx;
if the second dump step fails, T2 is held only by owner-restricted `ReverseDumper`, and the owner
can call `rescue(T2)` to recover it. There is no admin function on ReverseVault/CoffinMakerV2.
