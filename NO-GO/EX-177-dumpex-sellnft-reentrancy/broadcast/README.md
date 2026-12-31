# EX-177 — DumpEX `sellNft` reentrancy — multi-chain broadcast package

**Verdict: NO-GO (category `no_go`).** The reentrancy is live and fork-proven at fresh pins across all readable v1 deployments, but every chain holds only native dust. Best single-chain net (Gnosis, optimized k=991, 112 payouts) is **+$0.9985**; sum of positive net across all chains is **~$1.78** before bridge/repatriation costs and L1 data fees — decisively below the $5 floor, and every bridge/CEX fixed cost exceeds each chain's profit. Do not broadcast as an economic action. This guarded package is complete for reproducibility/review. No keys or key-bearing RPC URLs are stored here.

## Files

| File | Purpose |
|---|---|
| `DumpEXExploit.s.sol` | Foundry script supporting 11 v1 chains; `STAGE=1` deploys `Attacker` (+`FakeNFT`) / optional grid top-up / `prime()`; `STAGE=2` validates `ATTACKER_ADDRESS`, price/payouts/gross, calls `strike{value:P+fee}()` then `sweep()`. Reads `PRIVATE_KEY`/env only. |
| `run.sh` | Preflight by chain id (DumpEX address/code length/hash prefix/admin/balance), dry-run default, `--broadcast` + `CONFIRM_BROADCAST=YES` gate, optional `PRIVATE_RPC_URL`. |
| `submit.sh` | Guarded alternative for the Gnosis `unsigned_txs.json` templates. |
| `unsigned_txs.json` | Unsigned Gnosis stage-1 deploy template (creation bytecode + constructor args) and stage-2 `strike()`/`sweep()` templates with k=991 values. |
| `foundry.toml`, `remappings.txt` | Foundry config (out/cache routed to `/tmp`); forge-std vendored under `lib/`. |

## Deployments / fresh pins (all balances unchanged from dossier)

| Chain (id) | DumpEX | Code len / hash prefix | Balance (native) | Pin block | Pin ts |
|---|---|---|---:|---:|---:|
| Gnosis (100) | `0x35629b4749E0bF0396A11bD626CeD54c6A4c2F55` | 9,632 / `0xd58ca3dba8` | 0.999999999999999999 xDAI | 49,958,790 | 1798142700 |
| Cronos (25) | `0x404df8Bc73d3632338c4E43c4971BF469a849D79` | 9,632 / `0x1c7866c7c6` | 10 CRO | 113,834,941 | 1798142701 |
| BSC (56) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 / `0x1c7866c7c6` | 0.001 BNB | 141,277,513 | 1798142701 |
| Fantom (250) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,993 / `0x23b84ca05d` | 1 FTM | 124,503,814 | 1798142688 |
| Arbitrum (42161) | `0xA570F965681D15A2b760Adda2693d624295221d4` | 9,632 / `0x3ac75f76df` | 0.000249999999999998 ETH | 536,383,315 | 1798142697 |
| Base (8453) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 / `0x3ac75f76df` | 0.00025 ETH | 74,761,623 | 1798142700 |
| Avalanche (43114) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 / `0xd58ca3dba8` | 0.01 AVAX | 104,003,589 | 1798142696 |
| Linea (59144) | `0xFFadfa2855513f353B10cbbaAd23c7d8DBa5a068` | 9,993 / `0x23b84ca05d` | 0.00025 ETH | 32,983,207 | 1798142703 |
| Ethereum (1) | `0xbc06b693a1B6A02739EA7c6B3d3660BCEA3Fd186` | 9,632 / `0x3ac75f76df` | 0.00025 ETH | 26,702,499 | 1798142687 |
| Optimism (10) | `0x404df8Bc73d3632338c4E43c4971BF469a849D79` | 9,632 / `0x3ac75f76df` | 100 wei (dust) | 161,271,961 | 1798142699 |
| Polygon (137) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 / `0x28e6947168` | 100 wei (dust) | 99,624,779 | 1798142701 |

All v1 `admin()` = `0xb55d5B59f121E497b2833d658a8093B38d3A7c64`; `pendingAdmin()` = 0. Full 32-byte code hashes/balance/block hashes in `../evidence/live_state_all_chains.json`. Legacy v0 deployments also exist (Ethereum, BSC, Avalanche, Fantom) and are non-extractable (sell pays 1 wei; buy paths underflow). Explorer: `https://gnosisscan.io/address/0x35629b4749E0bF0396A11bD626CeD54c6A4c2F55`, `https://cronoscan.com/address/0x404df8Bc...`, `https://bscscan.com/address/0xAB6a...`, `https://arbiscan.io/address/0xA570...`, `https://basescan.org/address/0xAB6a...`, etc.

## Environment variables (names only; never commit values)

- `RPC_URL` — target-chain RPC (default `https://rpc.gnosischain.com`); chain id selects deployment in script/run.sh
- `STAGE` — `1` deploy+prime, `2` strike+sweep
- `PRIVATE_KEY` — only for actual signing/broadcast; dry-run generates an ephemeral local key (never printed)
- `ATTACKER_ADDRESS` — required for `STAGE=2` (Attacker address printed/created by stage 1)
- `CONFIRM_BROADCAST=YES` — required together with `--broadcast`
- `PRIVATE_RPC_URL` — optional private/mempool-protected RPC used when broadcasting
- `DRY_RUN` — internal flag set by `run.sh` (1 dry-run, 0 broadcast)
- `TX_JSON` — optional path for `submit.sh` (Gnosis template only)

## Exact commands

```bash
cd execution-campaign/reports/EX-177-dumpex-sellnft-reentrancy/broadcast

# Primary chain: Gnosis (id 100)
export RPC_URL=https://rpc.gnosischain.com
STAGE=1 ./run.sh                                   # dry-run: deploy Attacker/FakeNFT + prime()

# Broadcast stage 1 (explicit confirmation; uses env PRIVATE_KEY, never printed):
export PRIVATE_KEY=<your-funded-key-from-secret-manager>
export PRIVATE_RPC_URL=<optional-private-rpc>
CONFIRM_BROADCAST=YES STAGE=1 ./run.sh --broadcast
# Copy the printed attacker address (or read deployment receipt) to ATTACKER_ADDRESS.

# Wait k blocks. Recommended k per chain (P=1e18+1-k*1e15):
#   Gnosis: k=991 (best, 112 payouts, ~83 min at ~5s blocks; k=1 gives +0.96893 xDAI)
#   Cronos: k=91 (12 payouts; k=1 gives 11 payouts)       BSC: k=999 (2 payouts)
#   Arbitrum/Base/Ethereum/Linea: k=999 (L1/chain blocks; top-up auto-computed in stage 1)
#   Avalanche: k=990 (2 payouts)                          Fantom: k=973 (38 payouts) or k=991

export ATTACKER_ADDRESS=<stage-1 attacker address>
STAGE=2 ./run.sh                                   # dry-run/simulate stage 2 (requires attacker owned by sender)
CONFIRM_BROADCAST=YES STAGE=2 ./run.sh --broadcast # strike() + sweep()

# Guarded unsigned-tx template path (Gnosis only; edit from/owner first):
TX_JSON=./unsigned_txs.json ./submit.sh
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

Other chains: set `RPC_URL` to that chain's RPC and repeat stage 1/2; bytes for stage-1 deploy in `unsigned_txs.json` are Gnosis-only (regenerate bytecode/constructor args for other DumpEX addresses or use `run.sh` which handles all mapped chains).

## Expected output (dry-run stage 1 at Gnosis pin)

```
preflight: chain=100 dumpEX=0x35629b4749E0bF0396A11bD626CeD54c6A4c2F55 code_len=9632 code_hash=0xd58ca3dba8... admin=0xb55d5B59... balanceWei=999999999999999999 stage=1
preflight: NO-GO economics: best single-chain net ~$0.00-$1.00 (Gnosis $0.9985 optimized); total positive <$5; bridge fixed cost > profit.
Script ran successfully.
== Logs ==
  chainid: 100
  dumpEX: 0x35629b4749E0bF0396A11bD626CeD54c6A4c2F55
  dumpEX_balance_wei: 999999999999999999
  stage: 1
  sender: <ephemeral/your address>
  dry_run_attacker: <locally simulated attacker address>
  dry_run_fakeNFT: <locally simulated FakeNFT address>
  topup_wei: 0
  prime_cost_wei: 100000000000001
```

Stage 2 at Gnosis k=991 (fork-verified numbers in `../evidence/forge_fresh_fork.log` and `gnosis_optimization_17m_gas.log`): `getNftBuyPrice(fake)=9,000,000,000,000,001 wei`, protocol fee `270,000,000,000,000 wei`, expected payouts `112`, gross `998,630,000,000,000,110 wei` = `0.99863 xDAI`, residual DumpEX balance `~0.0019999999999995 xDAI`; strike gas ~1.89M, total tx gas ~2.71M; net after gas `~0.99858 xDAI = $0.9985`.

Dossier reference k=1 numbers (also fork-confirmed): `P=999,000,000,000,000,001`, fee `29,970,000,000,000,000`, 2 payouts, gross profit `968,930,000,000,000,000 wei = 0.96893 xDAI`.

## Abort conditions (enforced)

1. Unsupported chain id; DumpEX code length/hash prefix mismatch; `admin()` != `0xb55d...7c64`; native balance == 0 (already drained).
2. `--broadcast` without `CONFIRM_BROADCAST=YES` or without `PRIVATE_KEY`.
3. Stage 1: sender balance insufficient for top-up + prime cost (real broadcast); `prime()` requires `msg.value >= price+fee`.
4. Stage 2: missing `ATTACKER_ADDRESS`/no code; attacker dump mismatch; sender != owner; fake NFT missing; `P == 1` (same block / not waited); `P > B+1` (not waited enough or state changed); payouts `<2` (no reentrancy profit); payouts `>112` (recursion gas/OOG risk — evidence shows k>=992 on Gnosis OOG-cascades and yields less); gross `<=0`; sender lacks `P+fee`.
5. `submit.sh`: unedited placeholder `from` (`bEEF`); chain != 100; DumpEX balance 0.

## Private mempool / ordering routes per chain

- **Gnosis (primary):** Gnosis Chain has a public validator mempool; no canonical Flashbots/MEV Blocker-style private relay was verified. Mitigation: the value-extracting `strike()` is a single atomic tx; the `prime()` tx only sets state for your own FakeNFT (no value to steal, only 0.0001 xDAI fee). Submit strike with low slippage of attention (no swap), ideally via a direct/private RPC or own node; a copycat who sees `strike()` in public mempool could front-run with their own attacker and drain the ~1 xDAI balance. Worst-case loss if front-run: your strike reverts or gets less; you lose only gas + prime fee (~0.0002 xDAI) because buy+sell atomic. Exact private endpoint UNVERIFIED.
- **BSC:** public mempool -> use bloXroute Protect `https://bsc.rpc.blxrbdn.com`, 48Club `https://rpc.48.club` / `https://privacy.bsc-rpc.com`, or PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`; set `PRIVATE_RPC_URL`. (Net +$0.34, still NO-GO.)
- **Arbitrum / Base / Linea / Optimism:** private sequencer mempool (no public pending-tx gossip per docs); use provider MEV-protected RPC via `PRIVATE_RPC_URL`. Arbitrum/Base/Linea profit only $0.04/$0.07/-$0.001.
- **Cronos / Fantom / Avalanche / Ethereum:** no canonical private relay verified for Cronos/Fantom/Avalanche; Ethereum mainnet has Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io` (but Ethereum net is -$0.096). Mitigation: atomic strike, own/direct RPC, abandon if front-run (loss limited to prime fee + gas).

## Cross-chain funding/repatriation (ETH treasury)

See `../evidence/bridge_quotes.json`. ETH→Gnosis via Gnosis/xDai Bridge `0x4aa42145Aa6Ebf72e164C9bBC74fbD3788045016` or OmniBridge `0x88ad09518695c6c3712AC10a214bE5109a655671` (DAI->xDAI, then gas token xDAI acquired; fixed fee/minimum ~$1-5, 5-15 min, live quote UNVERIFIED LiFi 429); other chains via canonical/fast bridges or CEX withdrawal of native gas token. Target→ETH via swap to WETH/USDC on target DEX + bridge/CEX. **Net repatriated value $0**: every chain's profit (max $0.9985) is below fixed bridge/CEX minimums; do not fund.

## Rollback / exit plan

- Stage 1 prime is harmless state setup on your own FakeNFT; if you abandon before stage 2 you lose only prime fee `0.0001 native` + gas (on Gnosis total <$0.001). No approvals to third parties.
- Stage 2 `strike()` is atomic: `buyNft` + `sellNft` reverts entirely on failure (only gas lost). If it succeeds but the separate `sweep()` tx fails, profit stays in the `Attacker` contract owned by your sender; re-send `sweep()` (`STAGE=2` cannot re-strike because price/lastSale updated; call `sweep()` directly from owner using `cast send <ATTACKER> "sweep()"`).
- Exit: native proceeds arrive in your sender after `sweep()`; no token swap/approval needed. Repatriation routes above are uneconomic for these dust amounts.
