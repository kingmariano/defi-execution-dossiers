# EX-151 — Pencils Protocol uninitialized PenPadStake (Scroll) — broadcast package

**Verdict: NO-GO / no_go.** The claim is live and permissionless, but gross exit value is ~$0.033 and all-in net from an Ethereum treasury is negative (~-$0.028); best-case pre-positioned net ~$0.004, far below the $5 threshold. Package retained for auditability/reproduction. No signing/broadcast has been performed.

## What this does

The old PenPadStake implementation `0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303` was deployed directly (not behind a proxy), never initialized, and holds 662.55628 DAPP. `PencilsHelper.execute` atomically:
1. Calls `initialize(owner,owner,owner,owner,owner,1,1000,4000000000,0,DAPP)` assigning all roles + SIGNER_ROLE to the EOA.
2. Builds `UserAllocationData{user=helper, allocation=662556280000000000000, unlockAmount=0, expirationTime=9999999999, functionName=0xb8b7..., activityName=0xf0af..., userDecision=0, vaultAddress=0x1}`, computes the EIP-712 digest (formula in `evidence/old_impl_digest_formula.txt`) and passes a signature by the EOA signer.
3. Calls `claim`, receiving 662.55628 DAPP, then transfers DAPP to the EOA.

Atomic helper prevents a front-runner from initializing the implementation with their own signer between initialize and claim.

## Addresses (Scroll chain id 534352)

- Old uninitialized PenPadStake impl `0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303` (holds 662.55628 DAPP, 0 ETH)
- DAPP token `0xb0643F7b3e2E2F10FE4e38728a763eC05f4ADeC3` (18 decimals)
- DAPP/WETH iZiSwap pool `0x9761FAB940dAc9cDc40ad83f1ad11A6377E0Bf09` (tokenX WETH `0x5300...0004`, tokenY DAPP, fee 10000 = 1%)
- Active PenPadStake proxy `0x8F53fA7928305Fd4f78c12BA9d9DE6B2420A2188` (0 DAPP, 0 ETH; unrelated)
- Other old impl `0x516629ec1632bd723dbb39b2c697222b612bf416` (0 DAPP, 0 ETH)
- Explorers: https://scrollscan.com/address/0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303 , https://scrollscan.com/address/0xb0643F7b3e2E2F10FE4e38728a763eC05f4ADeC3

## Environment variables (names only)

```bash
export RPC_URL="https://scroll-rpc.publicnode.com"   # Scroll JSON-RPC; no key in files
# set PRIVATE_KEY in env (never write the value in files)                           # dedicated funded wallet; env only
export CONFIRM_BROADCAST=YES   # required only for broadcast
export BCAST=YES               # required only for broadcast
```

## 1) Dry-run (default; simulation only)

```bash
cd execution-campaign/reports/EX-151-pencils-protocol-uninitialized-penpadstake/broadcast
./run.sh --dry-run
# or pinned simulation:
# forge script script/PencilsExploit.s.sol --rpc-url "$RPC_URL" --fork-block-number 37161384 -vvvv
```

Expected output: helper deployed, `initialize` succeeds, `claim` emits DAPP Transfer of `662556280000000000000` wei from `0x5FC4...` to helper then to EOA; asserts `DAPP.balanceOf(OLD)==0` and `DAPP.balanceOf(EOA)>=allocation`. Fork evidence: `evidence/fork_test_positive_and_negative.log` and `evidence/fork_test_atomic_helper.log` at Scroll block 37161384.

### Preflight / abort conditions

- Wrong chain id (must be 534352).
- Old impl `paused()` true or already initialized (second initialize reverts).
- `DAPP.balanceOf(OLD) == 0` (someone already claimed).
- `claim` does not deliver full DAPP balance.
- Do not broadcast for profit: gross exit is ~$0.033 and bridge/repatriation costs exceed it. This package is a NO-GO reproducibility artifact.

## 2) Broadcast (guarded; not economically recommended)

```bash
export CONFIRM_BROADCAST=YES
export BCAST=YES
export RPC_URL="https://scroll-rpc.publicnode.com"
# set PRIVATE_KEY in env (never write the value in files)
./submit.sh
```

**Ordering/private mempool:** Scroll has a centralized sequencer and no public MEV relay/private mempool equivalent to Flashbots. Mitigation implemented: single atomic helper transaction after a benign helper deployment; transactions sent directly through your own RPC node/sequencer endpoint. Do not split initialize and claim into separate public transactions.

## Exit / rollback plan

After claim, DAPP sits at the EOA. Sell 662.55628 DAPP through the iZiSwap DAPP/WETH pool `0x9761FAB940dAc9cDc40ad83f1ad11A6377E0Bf09` (live reserves: 503,449.28 DAPP / 0.016429 WETH, 1% fee; constant-product estimate 0.00002134 WETH ≈ $0.033 — exact iZiSwap concentrated-liquidity execution UNVERIFIED). Bridge WETH→ETH via LiFi Relay: quote 0.0000213772 WETH → 0.000004121 ETH (fixed fees ~$0.025, 81% loss at dust). Alternative: hold WETH on Scroll (still only ~$0.033) or native Scroll bridge (slow, higher/unknown L1 finalization cost). If claim fails, no funds are at risk except gas; the helper can be abandoned. Funding ETH→Scroll: LiFi Layerswap 0.0005 ETH → 0.00049709 ETH (+~0.00001762 ETH L1 gas) or native Scroll bridge.

## Files

- `script/PencilsExploit.s.sol` — helper contract + guarded Forge script; computes EIP-712 digest and signs with env key.
- `run.sh` — dry-run default; broadcast requires `CONFIRM_BROADCAST=YES BCAST=YES`.
- `submit.sh` — explicit broadcast wrapper (double guard).
- `tx_plan.json` — transaction sequence.
- `unsigned_tx.json` — unsigned transaction skeleton (no keys/signatures).
- `foundry.toml` — build config (vendored `lib/forge-std` unlisted).
