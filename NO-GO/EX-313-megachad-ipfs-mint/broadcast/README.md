# EX-313 MegaChad `/api/ipfs-mint` — broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`)** at MegaETH block **35,797,100** (hash
`0xa34e7cd9973f4b5de076745ad516b1420cedae997df8c3f9ebfea775a0787d4d`, ts 1798594111 /
2026-12-30T01:28:31Z). The unauthenticated fallback route is live in source and responds 405/400,
but there is **no realizable exit**: MEGACHADNFT has no observable market/bids, the only staking
reward token (MEGAGOONER) has no WETH pool and its sole MC/MG LP holds 840 MC / 42 MG (~$0.0025),
capping all MG exit at < 840 MC ≈ **$0.00125**. The dossier's "avoided burn ≈ $0.3345" is a cost
avoidance, not cash. Contract-held protocol value ≤ $0.003; the 77.8M MC treasury sits in an EOA.

## Addresses (MegaETH mainnet, chain id 4326)

- Endpoint: `https://megachad.xyz/api/ipfs-mint` (GET 405, POST malformed 400, no auth)
- `MEGACHADNFT` (ERC-721, onlyOwner mint): `0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296`
  (5,059 bytes, keccak `0x12b3b1616722cb1fbe6275e580e07dca3263561fdd83f4e8320972dad4075d6a`)
- Owner / minter EOA: `0x85bf9272DEA7dff1781F71473187b96c6f2f370C` (holds `MINTER_PRIVATE_KEY`)
- `MEGACHAD` (18 dp, 1B supply): `0x374A17bd16B5cD76aaeFC9EAF76aE07e9aF3d888`
- `MEGAGOONER` (18 dp, 3,162,245 supply): `0x11d819Dbd6e9aF0b13A54e88EA411155764e3F46`
- MegaChadLP MC/MG (840 MC / 42 MG): `0x437a433534FF6e7712D7e0A03Fa6CE577EeA1fef`
- Kumbaya V3 1% MC/WETH pool (86.6M MC + 0.08364 WETH, ~$257.8 TVL):
  `0x1C08A462E50532640441B4fC64385E610BA3a78D`
- Deployer source commit: `megachadxyz/mega-chad@044aaf5c5603cd49caf3b8171e794442f179d86c`
- Explorer: https://megaexplorer.xyz/address/0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296
- Bridge contracts: L1 `0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75`; L2
  `0x4200000000000000000000000000000000000010`

## Files

- `ipfs_mint_client.py` — stdlib Python client. Default `--dry-run` does read-only preflight
  (GET 405, POST `{}`/partial 400, chain id, NFT owner, LP reserves) and sends **no** valid mint
  payload. `--broadcast` requires both env gates and a public `BURNER_ADDRESS`; it generates a
  fresh unique `burnTxHash` (or uses `BURN_TX_HASH`) and POSTs the payload. No keys are read,
  stored, or needed by this client.
- `script/MegaChadPreflight.s.sol` — no-dependency Foundry read-only preflight checking chain id,
  NFT/MC/LP codehashes, NFT owner, LP reserves/balances, Kumbaya pool balances. Never signs.
- `foundry.toml` — solc 0.8.24, no dependencies.
- `run.sh` — cast preflight checks + Python dry-run + forge preflight; `--broadcast` requires
  both gates and `BURNER_ADDRESS`, then sends the one HTTP request.
- `submit.sh` — broadcast-only wrapper requiring the env gates.
- `request_template.json` — illustrative payload with placeholders (not valid as-is, no key).

## Environment variables (names only)

```
RPC_URL              # MegaETH mainnet RPC (chain id 4326); env name only in files
BURNER_ADDRESS       # public recipient address for the NFT (burn-mode broadcast only)
METADATA_URL         # optional non-empty metadata URL
BURN_TX_HASH         # optional unique random string; auto-generated if unset
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND_EX313_NO_GO for --broadcast
ACKNOWLEDGE_NO_GO    # must equal YES_I_UNDERSTAND_EX313_NO_GO for --broadcast
```

## Exact commands

```bash
cd execution-campaign/reports/EX-313-megachad-ipfs-mint/broadcast
export RPC_URL="https://mainnet.megaeth.com/rpc"   # or own MegaETH RPC
bash run.sh                                        # DRY-RUN default: no valid POST, no tx
# Reproduction of the mint (state-changing on third-party server; NO-GO economics):
export BURNER_ADDRESS="0x000000000000000000000000000000000000bEEF"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX313_NO_GO \
ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX313_NO_GO \
bash submit.sh
```

## Expected dry-run output

Prints chain_id=4326 block, NFT codehash/owner, LP reserves (`840 MC / 42 MG` at pin), Kumbaya
WETH/MC balances, gas price; Python prints GET 405, POST 400 Missing required fields, URL/owner
checks, `max realizable net now = $0 (NO-GO)`; forge script preflight succeeds read-only; then
`DRY-RUN complete. No valid POST sent, no transaction broadcast.`

## Abort conditions

- chain id != 4326; NFT codehash != `0x12b3b1...5d6a`; NFT owner != `0x85bf...370C`; LP reserves
  materially changed (Python warns if pair MC > 1,000,000); endpoint not 405/400; RPC failure;
  missing env gates or `BURNER_ADDRESS` for broadcast; any secrets in env are never read/logged.

## Private mempool / ordering

- The exploit action is an off-chain HTTPS POST to `megachad.xyz` (Cloudflare/Vercel). It cannot
  be submitted via a private relay; anyone can call the same endpoint (copyable, rate-limited
  120/min per IP in memory). There is no MEV theft vector because per-call value is ~$0 and the
  server pays gas.
- Any optional on-chain follow-up (approve/stake/claim/swap) on MegaETH goes to the single
  centralized sequencer: **no public mempool and no documented Flashbots Protect / MEV Blocker /
  bloXroute / Merkle / Titan endpoint**; submit via `RPC_URL` (official sequencer endpoint or own
  node), single preflighted tx. Copying the stake/claim path is permissionless and dilutes
  rewards, another reason the stream is not profitable.

## Rollback / exit

- No attacker-signed transaction exists for the mint; once the server mines the NFT to
  `BURNER_ADDRESS`, it is irreversible (ERC-721 transfer needed to move it). No approvals needed.
- Rewards path: `distributeWeeklyRewards()` and `stake()` lock MC in MoggerStaking; `unstake()`
  returns MC (no lock period). MG can only be sold into MegaChadLP with catastrophic slippage
  (max < 840 MC out). Exit proceeds after gas/bridge are negative; do not execute for profit.
