# EX-380 — UniDerp fake-auction migrate — Unichain (chainId 130)

**Verdict:** NO-GO / `no_go` — current launcher balance is dust; the path is reproducible but loses ~$1.10 per attempt.

## Addresses (fresh pin block 67856398)

- Launcher proxy (ERC1967/UUPS): `0xb42B41140d921b621246016eC0ecb8dbE3216948`
- Launcher implementation: `0x1b2bad098d6d54c58ac67be2b7ded59c87ffd260`
- Active hook: `0x782d2a5624cfac246fd8f001ccd4d7582a0b8444`
- PoolManager (Uniswap v4): `0x1F98400000000000000000000000000000000004`
- Historical exploit tx (reference only): `0x86bb7b321eb8677eb95fe469ac510eb663e4924659587adba5564c4c5f529654` (block 64457530, pre-state 64457529)
- Historical attacker/helper: `0x04b078E3026bfE729f8920B38a821F60E5E7391f` / `0x0a1b8cfc4d4358845e0793405fafa81bd58bfda8`
- History mock factory/auction/token: `0xa6a29bdadce7a423064ad8119ee3b3f8f20801f3` / `0x0c4f9243ceE6295629eBb275cdf2Ab144BC969e1` / `0xC36F9fB7bEefcf44F4cc6578F24367aDB3d53466`
- Legit/legacy token held by launcher: `0xE7CAc5Aa0eF1bFa66315Cb740db4Fd3F327eA338` (DONCCA, 18 decimals)
- Explorer: https://explorer.unichain.org/address/0xb42B41140d921b621246016eC0ecb8dbE3216948 and https://uniscan.xyz/address/0xb42B41140d921b621246016eC0ecb8dbE3216948 (check live explorer availability)

## Live state / why NO-GO

- Launcher ETH balance at pin 67856398: **901,111,808 wei** (0.000000000901 ETH ≈ $0.0000014).
- `deployFee()` = **690,000,000,000,000 wei** (0.00069 ETH ≈ $1.08). `launch` (`0x87252692`) requires `msg.value == deployFee` (decompiled string `"invalid fee"`).
- Fork replay at 67856398 (evidence/UniDerpFork.t.sol, evidence/fork_test_output.log): exact path succeeds and pays attacker **883,089,571 wei** gross = floor(0.98 × 901,111,808). Net after deployFee before gas = **-689,116,910,429 wei** (-0.0006891169 ETH). Add ~4.96M gas at 1.5 gwei + L1 fee ≈ $0.012; expected net now ≈ **-$1.10** (or -$1.25 including a $0.15 Ethereum→Unichain funding reserve).
- Historical replay (block 64457529) reproduces exactly: launcher 191,820,000,000,000,000 → 901,111,808 wei, gross 187,983,600,000,000,000 wei. Live balance has not moved since block 64457530 (39.34 days), so no launch fees accrued. Pre-gas break-even requires launcher balance ≥ 0.0007040816 ETH (including reference gas/L1 0.0007120263 ETH); ≥$5 net requires ≥ 0.0039610298 ETH (~6 new launches at 0.00069 ETH each). No permissionless way to trigger launches/fees.
- Launcher token balances (30B DONCCA/`0xE7CA...` and 29,999,999,999.999999999955B mock `0xC36F...`) have **no DEX market** (DexScreener `pairs: null`); realizable value $0.
- Old launcher proxies `0x505e4baf...`, `0x56c3de7b...`, `0x1392b12d...`, `0xe3bf45c4...` hold 0.00276/0.00138/0.00207/0.00138 ETH each (total 0.00759 ETH ≈ $11.9), but their implementations have **no `migrate(address)` selector** and only role-gated `withdrawETH(address)` (admin Safe `0xb27561ddf899fbb868418f8ac668925ba0befa83`); not extractable via this bug. Base deployments have zero code.

## Files

- `script/EX380.s.sol` — Foundry script: reads `UNICHAIN_RPC`, reads live launcher state, aborts/does nothing by default in dry-run; optional local simulated attack; guarded `vm.startBroadcast(pk)` path only with explicit confirmation env vars.
- `exploit_creation.hex` — exact historical creation bytecode (4,793 bytes); constructor args are `(launcher, recipient)`; script patches the last 20 bytes to `RECEIVER`.
- `foundry.toml`, `run.sh` (dry-run default), `submit.sh` (guarded broadcast), `unsigned_tx.json` (direct contract-creation template; replace recipient placeholder before signing).

## Exact commands

```bash
cd execution-campaign/reports/EX-380-uniderp-fake-auction-migrate/broadcast
export UNICHAIN_RPC=https://mainnet.unichain.org   # or any Unichain RPC
./run.sh --dry-run
```

Expected dry-run output: `Preflight(chainId: 130, ..., launcherBalanceWei: 901111808, deployFeeWei: 690000000000000, grossProceedsAtCurrentBalanceWei: 883089571, netBeforeGasWei: 0, breakEvenLauncherBalanceWei: 704081632653062)` and `Script ran successfully.` No key is read.

To locally simulate the attack (no broadcast, no key; intentionally negative EV):

```bash
export UNICHAIN_RPC=https://mainnet.unichain.org
ALLOW_NEGATIVE_EV=YES SIMULATE_ATTACK=YES RECEIVER=0xYOUR_ADDRESS ./run.sh --dry-run
# or directly:
ALLOW_NEGATIVE_EV=YES SIMULATE_ATTACK=YES RECEIVER=0xYOUR_ADDRESS \
  forge script script/EX380.s.sol:EX380 --rpc-url "$UNICHAIN_RPC" -vvvv
```

Expected: `SimulatedAttack(..., receiverAfter: 883089571, launcherAfter: 1520107520)` — receiver gets 0.000000000883 ETH while the script/factory spent 0.00069 ETH deployFee.

**Broadcast is intentionally blocked by default.** It is NOT recommended because it loses money:

```bash
export UNICHAIN_RPC=https://mainnet.unichain.org
export PRIVATE_KEY=...        # env only; never write to files
export RECEIVER=0xYOUR_ADDRESS
CONFIRM_BROADCAST=YES ALLOW_NEGATIVE_EV=YES ./submit.sh
```

`submit.sh` refuses unless both `CONFIRM_BROADCAST=YES` and `ALLOW_NEGATIVE_EV=YES` are set and `PRIVATE_KEY`/`RECEIVER` are present. Do not run against mainnet unless you accept a ~$1.10 loss.

## Abort conditions / preflight

- Abort if `deployFee()` is not 690,000,000,000,000 wei or launcher code/hash changed.
- Abort if launcher balance is below break-even (0.0007040816 ETH pre-gas / 0.0007120263 ETH including reference gas/L1) — currently it is 901,111,808 wei (far below).
- Abort if gross proceeds `floor(0.98 × launcherBalance)` ≤ deployFee + gas/L1; at current state gross 883,089,571 wei < 690,000,000,000,000 wei by 689,116,910,429 wei.
- Abort if receiver address is zero / env missing; abort if chainId != 130.
- For any future GO retest: require launcher balance ≥ 0.00396103 ETH (≥$5 net at ETH ≈$1,570) and re-run fork test before broadcasting.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Unichain:** OP Stack canonical bridge, Ethereum L1StandardBridgeProxy `0x81014F44b0a345033bB2b3B21C7a1A308B35fEeA` → Unichain L2StandardBridge predeploy `0x4200000000000000000000000000000000000010` (OptimismPortalProxy `0x0bd48f6B86a26D3a217d0Fa6FfE2B491B956A7a2`). Asset: native ETH. Fee ≈ $0.10–0.30 L1 gas at ~0.78 gwei + ~$0.001 L2 gas (reserved $0.15); ETA ~1–5 min; practical minimum ≥ 0.00071 ETH (deployFee+gas). Fallback: Relay/Across fast bridge (live quote UNVERIFIED) or CEX withdrawal of ETH on Unichain.
- **Unichain → Ethereum:** L2StandardBridge/predeploy `0x4200000000000000000000000000000000000010` → Ethereum OptimismPortalProxy `0x0bd48f6B86a26D3a217d0Fa6FfE2B491B956A7a2`; 7-day challenge period for canonical finalization, L1 finalization gas ~$0.10–0.50. Fast fallback: Relay/Across (~minutes, fee 0.1–1%, UNVERIFIED). No profit exists to repatriate at current state.

## Private mempool / ordering

- Unichain is an OP Stack L2 with a sequencer; no canonical Flashbots Protect/MEV Blocker/builder relay was verified for Unichain. Use direct sequencer RPC `https://mainnet-sequencer.unichain.org` or the public RPC `https://mainnet.unichain.org`; submit one atomic transaction.
- Because the current attack is negative EV (~-$1.10), a copycat/front-runner cannot profit from copying it (they would pay the same deployFee and receive only 883,089,571 wei). If state later becomes profitable (launcher balance ≥ ~0.004 ETH), the exploit is atomic and copycats could replay the same creation; use a private/sequencer route if available and abort on any state mismatch.

## Rollback / exit plan

- The guard script does not broadcast by default; there are no approvals and no token transfers.
- If a broadcast is intentionally sent and succeeds, the helper contract receives/forwards proceeds to `RECEIVER` in the same creation tx; no second transaction is required. If it reverts, only gas/L1 fee is lost (≤ ~$0.03); the deployFee is returned with the reverted create.
- Do not attempt to recover the tiny Launcher-held tokens; no market exists.
