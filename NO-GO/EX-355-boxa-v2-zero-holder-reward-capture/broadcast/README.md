# EX-355 — Boxa V2 zero-holder holder-reward capture — broadcast package (GUARDED / NO-GO)

Chain: **Elysium, chainId 99901** (Arbitrum Orbit L3 on HyperEVM 999; native gas HYPE, 18 decimals).
Fresh pinned state: block **33384421** (`0x2047df28d923dc05782a4c1c437461a25b67709e1703dfa7b59f1bb7bd27bdbd`, 2026-12-30T03:48:44Z, baseFee 500,150,000 wei = 0.50015 gwei).
Explorer: `https://elysiumexplore.com/address/<address>`.

**Verdict: NO-GO.** Exploit is live and fork-proven, but live extractable pending across all zero-holder pools is
only **0.004610475 HYPE gross = $0.299**; after gas ~0.000965 HYPE ($0.063) on-chain net is **0.003645 HYPE
= $0.237**, far below $5. Exit is also blocked: Synthra gateway is **paused** (`paused()=true`), min exit is
**0.01 HYPE** (> holding), HyperEVM reserve holds only 0.0161 HYPE, and no pending accrues (0 swaps in 1.491
days; 0 new launches). Not loopable.

## Addresses (verified at pin 33384421; codehashes unchanged from dossier pin 32783000)
- Hook `BoxaUniHookV2` `0x5125Be1752dE3c7dC16D68Fa10b2D6236697eAeC` (17,855 B, hash `0x47aec2855e286fc715f90e7c1f0f86120abc82cedabc4bcd012a78e5d24fa1e2`)
- Launcher `BoxaUniLauncherV4` `0x5999C897033a2425aAc81aB2a2DE85e5c6350194` (17,520 B, hash `0x563b6d9e4802f7acdb0040f5239063cf6ed1595537bddbc703c97d8739650664`)
- Official Uniswap v4 PoolManager `0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1` (24,009 B, hash `0xbb5fb2091cfd38e71f56d14a2b6b5e71a22ac2b8e5881faa422ccf92b40df7a1`)
- Zero-holder targets:
  - CHUTORO token `0xfE00d1B15c57E5Fb79e2cdBFBb2d626D83694e69`, poolId `0xdfc6125c176907979989e97f72e01e75ef637d0fded696980f84c3c9a2fb0c6b`, pending **4,410,000,000,000,000 wei**
  - NONONO token `0x19240df9BC1772D11239397d4F59BD33AeA0ca39`, poolId `0x9f7a84d178ce2f4746a310e5fcd29de4e73cbad1befc3992f544cee18c254f82`, pending **178,200,000,000,000 wei**
  - AMU token `0x9a466bBCC0338B69C65Bde42CA7D4dc6F8585120`, poolId `0x223562ae5a2d9e3f1818633f078cf55cdc37ad3d069208b70638fd604006fff5`, pending **22,275,000,000,000 wei**
- All three have `earningSupply()==0`; all 46 launcher pools scanned (30 zero-holder; only these 3 have pending).

## Files
- `script/Capture.s.sol` — `BoxaV2Runner` (owner-only `buyAll` via PM.unlock dust swaps, then `claimAll`
  release+claim forwarding HYPE to owner; `rescueToken`) + `CaptureScript` guarded Foundry script (preflight
  codehash/pending/earningSupply checks; default preflight only).
- `tx_unsigned.json` — unsigned templates: deploy bytecode, `buyAll(address[])` value 3e11 wei, `claimAll(address[],bytes32[])`.
- `run.sh` — dry-run default; chain-id check; adds `--broadcast` only with explicit `CONFIRM_BROADCAST` + `PRIVATE_KEY`.
- `submit.sh` — hard env-gate wrapper (`CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX355_BROADCAST`, `PRIVATE_KEY`, `RPC_URL`).
- `foundry.toml` — solc 0.8.26, via_ir; no vendored libs.

## Env vars (names only — never commit values)
- `RPC_URL` — Elysium 99901 RPC (e.g. `https://rpc.elysium.kinetiq.xyz`).
- `PRIVATE_KEY` — EOA key (owner/recipient); read only from env when armed; never printed.
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX355_BROADCAST` — required to arm broadcast; absent => dry-run.

## Exact commands
```bash
cd execution-campaign/reports/EX-355-boxa-v2-zero-holder-reward-capture/broadcast
export RPC_URL=https://rpc.elysium.kinetiq.xyz
# Dry-run preflight (default; no tx sent; no key required):
bash run.sh
# Equivalently:
forge script script/Capture.s.sol:CaptureScript --rpc-url "$RPC_URL" -vvvv
# Guarded broadcast (NO-GO; not economically viable):
# export PRIVATE_KEY=0x<your_eoa_key>
# export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX355_BROADCAST
# bash submit.sh
```

## Expected output (dry-run at pin 33384421; see ../evidence/broadcast_dryrun.log)
```
pending_wei: 4410000000000000 / earning_supply: 0
pending_wei: 178200000000000 / earning_supply: 0
pending_wei: 22275000000000 / earning_supply: 0
total_pending_wei: 4610475000000000
dry_run: 1
net_before_gas_wei: 4610175449999997
warning_profit_below_5usd_and_gateway_paused: 1
```
Broadcast sends **3 separate transactions** (deploy `BoxaV2Runner`, `buyAll` 3e11 wei = 1e11/pool, `claimAll`).
Separate txs are required: fork-proven single-call-frame buy+release+claim returns token `distribute` status 2
and `claimRewards` reverts `NothingToClaim` (see ../evidence/fork_boxa_fresh_1.log and fork_BoxaFresh.t.sol).
Fresh fork results (../evidence/fork_boxa_fresh_2.log): claim receipts 4,410,000,449,999,999 + 178,199,999,999,999
+ 22,274,999,999,999 = 4,610,475,449,999,997 wei; net before gas 4,610,175,449,999,997 wei; gas ~1.93M ×
0.50015 gwei = 0.000965 HYPE; net after gas **0.003645 HYPE = $0.237** at HYPE $64.9535.

## Abort conditions
- Wrong chain id (must 99901); codehash/size mismatch for Hook, Launcher, PoolManager.
- Any target pending == 0 or `earningSupply() != 0` -> script reverts.
- Gateway paused / min exit 0.01 HYPE / reserve 0.0161 HYPE / all-in <$5 -> abort; NO-GO.
- If another actor calls `releaseHolderRewards` first, pending moves to buyback budget (fork control: CHUTORO
  pending 4.41e15 -> buyback +4.41e15, attacker gets 0); `claimAll` then reverts `NothingToClaim`.
- Sender lacks HYPE for 3e11 wei dust + gas; gas/base fee spike.

## Private mempool / ordering
- Elysium is a single-sequencer Arbitrum Orbit L3; **no public mempool / no Flashbots/MEV-Blocker relay** per
  chain architecture and prior EX-48 research. Submit directly to sequencer-backed RPC with priority fee.
- Copycats cannot see pending `buyAll`; but pending is one-shot and small; if race, first `releaseHolderRewards`
  takes rewards (to holder if they bought first, or to buyback if no holder).

## Rollback / exit
- After `buyAll`, runner holds only dust tokens (~3.26e18 raw each, negligible); `claimAll` forwards all HYPE to
  owner. If claim fails, dust cost is 3e11 wei (~$0.00002); call `claimAll` again if pending still >0, or
  `rescueToken` to recover dust tokens. Runner has no owner-withdraw of other funds beyond `rescueToken`.
- Do not leave HYPE on runner; claimAll sweeps native balance to owner.
- Cross-chain exit: Synthra gateway `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638` is live **paused=true**;
  minExit=0.01 HYPE > net 0.003645 HYPE; instantCapacity=0; HyperEVM reserve
  `0x18a70381030a90A46c8B8E4363d2732545827945` holds 0.0160786 HYPE. Canonical fallback: ArbSys 0x…64
  withdrawal -> HyperEVM Outbox `0xec6b106dfa14428fe5eec2a4065a7be599f02728` after live
  `confirmPeriodBlocks=86,400` HyperEVM blocks; then HyperEVM->ETH LI.FI ~0.58% all-in ($0.386 on 1 HYPE).
  All-in realizable USD from ETH treasury = **$0**.

## Bridge / funding route
- ETH -> HyperEVM: LI.FI Relay Deposit (2026-12-30): 1 ETH -> 23.513 HYPE (fees ~$6.95 = 0.45%; 0.06 ETH ->
  1.40883 HYPE, fees $0.451, 2 s); fallback Relay/Symbiosis/CEX. Then HyperEVM official Inbox
  `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff` `depositEth()` payable (selector 0x439370b1) -> Elysium same EOA
  ~1–3 min, HYPE native gas on both.
- Elysium -> HyperEVM -> ETH: gateway paused (above) / canonical withdrawal 86,400 parent blocks; then
  HyperEVM->ETH LI.FI 1 HYPE -> 0.041804 ETH (0.58% all-in).
