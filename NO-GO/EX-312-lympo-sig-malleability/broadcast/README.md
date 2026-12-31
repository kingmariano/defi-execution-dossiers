# EX-312 Lympo claim replay — broadcast package (NO-GO; conditional key required)

**Verdict: NO-GO (`no_go`)** at Polygon block **99,925,600** (hash
`0x7543c986e997b5bbc3aae29c213e653fea068ad5fc8df39a7a0115e6519042f0`, ts 1798593936 /
2026-12-30T01:25:36Z). The bug is real but requires the private key/control of one of 386
historical claimant addresses, because the backend voucher signature binds `msg.sender`.
No key we hold can pass `verify()`. Do not broadcast from an unrelated key.

## Addresses (Polygon, chain id 137)

- Claim contract (vulnerable): `0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a` (2,731 bytes, keccak
  `0x2d217d329311ab165416e23c9394589597f4722731913d48e663ed89fdccda0e`, verified unchanged)
- SPORT token: `0x503836c8c3A453c57f58CC99B070F2E78Ec14fC0` (18 dp); claim balance at pin
  `213,548.461256456 SPORT`
- Historical top claimant / required msg.sender: `0x611909B813359e3FAcC833812559E07dF37E418F`
  (EOA, nonce 98, code `0x`); voucher amount 7,890 SPORT, deadline 1,442,397,427,550
- `verifyAddress()` = `owner()` = `0x57765e6916408c2ac49ff84a8fb53d8c48738091`
- Explorer: https://polygonscan.com/address/0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a

## Files

- `script/LympoReplay.s.sol` — no-dependency Foundry script. Checks chain id 137, claim codehash,
  verifyAddress, usedSig(base)=true, verify(base||uint256(1)) for historical claimant = true and
  for arbitrary caller = false. `DRY_RUN=1` (default) does read-only preflight plus ONE local
  simulated claim as the historical claimant (state discarded, never broadcast). `DRY_RUN=0`
  requires `PRIVATE_KEY` whose address equals `0x611909...` and broadcasts 27 trailing-byte
  claim calls.
- `foundry.toml` — solc 0.8.20, no dependencies; build outputs `out/`/`cache/` are disposable.
- `run.sh` — chain id/codehash/verifyAddress/EOA/balance preflight; dry-run default; `--broadcast`
  requires `CONFIRM_BROADCAST=YES_BROADCAST_EX312_CONDITIONAL_KEY`, `PRIVATE_KEY` in env, and
  checks signer address == historical claimant before calling forge.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST`.
- `tx_unsigned.json` — unsigned template for the i=1 replay calldata (from = historical claimant,
  nonce/gas placeholders). Not signed, not broadcast.

## Environment variables (names only)

```
RPC_URL            # required Polygon mainnet RPC (chain id 137); never store key-bearing URLs in files
PRIVATE_KEY        # only for --broadcast; must be historical claimant's key; never put in a file
CONFIRM_BROADCAST  # must equal YES_BROADCAST_EX312_CONDITIONAL_KEY for --broadcast
```

## Exact commands

```bash
cd execution-campaign/reports/EX-312-lympo-sig-malleability/broadcast
export RPC_URL="https://polygon.drpc.org"   # or own/private Bor RPC
bash run.sh                                  # DRY-RUN default: preflight + local simulation only
# Only the actual historical claimant (or an authorized party holding that key) may broadcast:
export PRIVATE_KEY="<claimant key from your own env>"   # never in files/logs
CONFIRM_BROADCAST=YES_BROADCAST_EX312_CONDITIONAL_KEY bash submit.sh
```

## Expected dry-run output

Preflight prints chain_id=137, codehash `0x2d217d...`, claim SPORT balance
213,548,461,256,456,000,000,000 wei, verifyAddress `0x5776...8091`, gas price, then forge script
runs one local simulated claim as `0x611909...` and succeeds (delta +7,890 SPORT locally, no
broadcast), then prints `DRY-RUN complete. No transaction broadcast.` and NO-GO warning.
No `out/` or `cache/` should be left in the package after use.

## Abort conditions

- chain id != 137; claim codehash changed; `verifyAddress()` changed; claimant has code; claim
  balance < 27 × 7,890 SPORT; `usedSig(base)` false; verify succeeds for a non-claimant;
  `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY` missing; signer != `0x611909...`; any RPC error.
- The broadcast script itself aborts with `EX-312 NO-GO: signer is not the historical claimant`
  for any other key.

## Private mempool / ordering (Polygon PoS)

Polygon PoS has a public Bor/validator mempool; there is no canonical permissionless Flashbots
Protect/MEV-Blocker relay. Use Polygon Private Mempool (paid endpoint from Polygon dashboard,
set as `PRIVATE_RPC_URL`/`RPC_URL`), bloXroute Polygon private tx (`api.blxrbdn.com`, auth from
env `BLXR_AUTH`), or your own Bor node. Copycat risk is structurally nil for value theft: the
signed preimage binds `msg.sender`, so a copycat sending the same calldata from another address
fails `verify()` (live/fork proven). Only another tx from the same claimant address could
compete (nonce ordering).

## Rollback / exit

Each claim is a single atomic transfer of SPORT to `msg.sender`; if a call fails, no state
change. Stop after 27 replays (claim has 518.461256456 SPORT left, less than one 7,890 voucher).
If any tx lands, the recipient is the historical claimant address, not the operator; SPORT exit
liquidity is only ~$12.4 gross across three QuickSwap V2 pools (24h volume ~$3 total), so
liquidate cautiously if at all. No approvals or locks are created. Replaying is irreversible;
there is no contract pause/owner rescue for a successful claim.
