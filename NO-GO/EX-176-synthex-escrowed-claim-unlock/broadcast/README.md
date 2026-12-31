# EX-176 — SynthEx EscrowedSYX claimUnlocked theft — Arbitrum One broadcast package

**Verdict: NO-GO (category `no_go`).** The permissionless theft is live and fork-proven at fresh pin: any caller can claim the victim's matured `10,000 SYX` request. However, SYX has **no observable DEX/OTC exit** (every checked Arbitrum pool is zero; Dexscreener `pairs=null`; GeckoTerminal 404; EscrowedSYX holds 100% of the 10,000,000 SYX supply), so **gross realizable value is $0** and net after gas is about **-$0.0044** (L2 gas; L1 data fee small/UNVERIFIED). Do not spend gas on this as an economic action. This guarded package is complete for reproducibility/review. No keys or key-bearing RPC URLs are stored here.

## Files

| File | Purpose |
|---|---|
| `ClaimUnlocked.s.sol` | Foundry script with live guards; reads `PRIVATE_KEY` from env; `vm.startBroadcast()` only in broadcast mode; no-op local simulation in dry-run. |
| `run.sh` | Preflight (chain id 42161, proxy/impl code lengths + impl code hash, paused=false, requestId/unlocked/escrow balance), dry-run default, `--broadcast` + `CONFIRM_BROADCAST=YES` gate, optional `PRIVATE_RPC_URL`. |
| `submit.sh` | Guarded alternative for `unsigned_txs.json` (preflight + `cast estimate` + dry-run default + `CONFIRM_BROADCAST=YES`). |
| `unsigned_txs.json` | Unsigned `claimUnlocked([requestId])` transaction template (chain id 42161). |
| `foundry.toml`, `remappings.txt` | Foundry config (out/cache routed to `/tmp`); forge-std vendored under `lib/`. |

## Live state / pinned block

- Chain: **Arbitrum One, chain id 42161**
- Fresh pin: block **536383473**, hash `0x106160f4f8875d322b30ae9175a47b27d5ca7c6852d4eb46b8f47c0ffcdcefc5`, timestamp `1798142744` (2026-12-24T20:05:44Z), gas price `20,056,000 wei` (0.020056 gwei).
- `EscrowedSYX` proxy: `0xd4b3e086ad2132aCFd51b692ee3c58DA84218888` (680 B, code hash `0x932cddc50793da935ccf915651ad67f6b746e9936fcc5614f0ff492563782c75`)
- `EscrowedSYX` implementation (EIP-1967 slot): `0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f` (22,002 B, code hash `0x75aee1e9dc64a32fef027dc275f0cec0dfe81d1822ae913817750d0f26c1ab49`)
- `SYX` token proxy: `0x18Fa738852eDa3FE309459c97782c44aFa5C199b` (680 B); implementation `0x6adfda982910f9396a40524b2e18a4ca13158e91` (10,701 B, hash `0x95a8380d62f9a75502e9d412fa2a236098067cb89e961166aab7910c3928718e`).
- Victim: `0x25d5c669c18C13CD09ee4576E1B5D2f35fE5d2c7`; requestId `0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4`; request `(amount=10,000e18, claimed=0, requestTime=1695435176)`; `unlocked(reqId)=10,000e18`; `paused=false`; `lockPeriod=15,552,000`; `unlockPeriod=4,838,400`; `percUnlockAtRelease=500`; `reservedForUnlock=10,000e18`; escrow SYX balance `10,000,000e18`; SYX totalSupply `10,000,000e18`.
- Explorer: proxy `https://arbiscan.io/address/0xd4b3e086ad2132aCFd51b692ee3c58DA84218888`; implementation `https://arbiscan.io/address/0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f`; tx `https://arbiscan.io/tx/<txhash>`.
- Raw reads / code hashes / source excerpt / market checks: `../evidence/`.

## Environment variables (names only; never commit values)

- `RPC_URL` — Arbitrum One RPC (default public `https://arb1.arbitrum.io/rpc`; set to your archive/private RPC as needed)
- `PRIVATE_KEY` — **only** for actual signing/broadcast; never in files or history. Dry-run generates an ephemeral local key and never prints it.
- `CONFIRM_BROADCAST=YES` — required together with `--broadcast`
- `PRIVATE_RPC_URL` — optional MEV-protected Arbitrum RPC used when broadcasting (see below)
- `TX_JSON` — optional path for `submit.sh` (default `unsigned_txs.json`)
- `DRY_RUN` — internal flag set by `run.sh` (1 dry-run, 0 broadcast)

## Exact commands

```bash
cd execution-campaign/reports/EX-176-synthex-escrowed-claim-unlock/broadcast
export RPC_URL=https://arb1.arbitrum.io/rpc

# Dry-run (default; no transaction broadcast):
./run.sh

# Broadcast only after explicit confirmation (uses env PRIVATE_KEY, never printed):
export PRIVATE_KEY=<your-funded-arbitrum-key-from-secret-manager>
export PRIVATE_RPC_URL=<mev-protected-arbitrum-rpc>
CONFIRM_BROADCAST=YES ./run.sh --broadcast

# Alternative unsigned-tx path (edit 'from' in unsigned_txs.json first):
TX_JSON=./unsigned_txs.json ./submit.sh
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

## Expected output (dry-run at pin)

```
preflight: chain=42161 proxy_len=680 impl_len=22002 impl_hash=0x75aee1e9...1ab49 paused=false
preflight: requestId=0xfc2b...05f4 unlockedWei=10000000000000000000000 escrowSYX=10000000000000000000000000 gasPriceWei=20044000
preflight: WARNING NO-GO economics: SYX has no observable DEX market; realizable value is $0 (net negative after gas).
Script ran successfully.
== Logs ==
  sender: <ephemeral/your address>
  escrowedSYX: 0xd4b3e086ad2132aCFd51b692ee3c58DA84218888
  SYX: 0x18Fa738852eDa3FE309459c97782c44aFa5C199b
  claimable_syx_wei: 10000000000000000000000
  syx_total_supply_wei: 10000000000000000000000000
  sender_syx_after_wei: 10000000000000000000000
  escrow_syx_after_wei: 9990000000000000000000000
  unlocked_after_wei: 0
```

Broadcast simulation shows one tx: `to=0xd4b3e086...8888`, `value=0`, `data=claimUnlocked([0xfc2b...05f4])` (selector `0xd369181a`), gas ~154k max / ~116k internal.

## Abort conditions (enforced by run.sh and script)

1. RPC chain id != 42161.
2. Proxy code length != 680, implementation code length != 22,002, implementation code hash != `0x75aee1...1ab49`, SYX proxy code length != 680.
3. `paused() == true`, requestId mismatch, request amount != 10,000e18, `claimed != 0`, request not mature (`block.timestamp < requestTime + lockPeriod`), `unlocked(reqId) == 0`, escrow SYX balance < claimable, SYX totalSupply != 10,000,000e18.
4. `--broadcast` without `CONFIRM_BROADCAST=YES` or without `PRIVATE_KEY`.
5. For `submit.sh`: unedited placeholder `from` (`bEEF`) or missing to/data; chain id != 42161.

## Private mempool / ordering route

- **Arbitrum One has a private sequencer mempool:** pending transactions are not gossiped like Ethereum; they are ordered by the sequencer (PGA/builder rules) and visible only once sequenced. There is no canonical Flashbots Protect / MEV Blocker Arbitrum relay verified. Use a provider's MEV-protected Arbitrum endpoint (e.g., Alchemy MEV-protected Arbitrum, QuickNode/Chainstack optimized submission) by setting `PRIVATE_RPC_URL`; or run your own/trusted RPC that does not sell flow. Docs confirm Alchemy/QuickNode provide MEV-protected Arbitrum endpoints; exact endpoint is your account-specific URL and must come from env.
- **Submission command:** `PRIVATE_RPC_URL="${PRIVATE_RPC_URL}" PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES ./run.sh --broadcast`.
- **Copycat analysis:** `claimUnlocked` is a single atomic call. Anyone who sees the calldata before inclusion can copy it with their own address as `msg.sender` and take the 10,000 SYX to themselves (the victim request becomes claimed). On Arbitrum there is no public pending-tx mempool, but an RPC provider/sequencer could see your tx; use a private/MEV-protected endpoint. Theft value is currently $0 (no SYX market), so a copycat has no monetary gain except griefing; worst-case loss is gas (~$0.005).

## Rollback / exit plan

- The claim is a single external call with no approval, no token input and no follow-up transaction. If it reverts, state is unchanged (no rollback needed). If it succeeds, 10,000 SYX sits in your EOA; there is no on-chain DEX exit at pin, so do not expect cash. If a market/OTC buyer appears later, transfer/sell from your own wallet; this package does not approve any third party.
- Cross-chain treasury (for completeness): ETH is native gas on Arbitrum; ETH→Arbitrum via canonical Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` / Bridge `0x8315177aB297bA92A06054cE80a67Ed4DBd7ed3a` or fast Across/CEX; Arbitrum→ETH via canonical ~7-day withdrawal or fast bridge/CEX. Net repatriable value $0; bridge fixed fees exceed the $0 claim value.
