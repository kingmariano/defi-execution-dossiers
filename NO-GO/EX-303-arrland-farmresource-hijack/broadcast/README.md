# EX-303 Arrland `farmResource(isRestake=true)` hijack — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. `ResourceFarming.farmResource(..., isRestake=true)` on Polygon
`0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` checks that an expired pirate is staked and the
previous period ended, but never checks `farmingInfo.owner == msg.sender`; it overwrites `owner`
and lets the attacker call `IslandManagement.transferResourceToCapital` to move the full resource
balance of the pirate's assigned island storage to the attacker's own capital island. Fresh
Polygon block 99927663 confirms 577 staked Inhabitants, 400 expired, 392 assigned to 105 islands,
102 islands with resources, 106,503.9148 total units; a fresh fork at that pin moves island 3475's
1,555.544267999999999459 units using token 487. However the stolen resources are **internal
accounting balances**, not ERC20 tokens: there is no live resource marketplace/conversion on-chain
(current authorized registry has 32 contracts; `TRADE_MISSION`, `MARKETPLACE_STORAGE`,
`RESOURCE_MANAGEMENT` keys are zero; TradeManager is not live), ARRC has zero DEX pairs, RUM has
only $5,912 liquidity / $15.24h volume, and no observable bids for loaded island NFTs. The only
required attacker input is an IslandNft (OKX external floor 2,039.3 POL ≈ $110 with 4 listings and
0 transactions in 24h; capacity 6,000 units for island 2). Realizable cash is $0; the optimistic
2.5 RUM/unit paper value for all 102 islands is only $18.54 gross and requires ~17.8 islands
(~$1,953 capital) plus gas > $12, while one 6,000-unit island caps paper gross at $1.04. Do not
broadcast as an income strategy; included so the path is auditable.

## Addresses (Polygon, chain id 137)
- CentralAuthorizationRegistry: `0xdAf8728C9eD7CBCCf8E24226B0794943E394f778` (8,390 B)
- ResourceFarming (target): `0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` (18,416 B, codehash in evidence)
- Inhabitants ERC-721: `0xa1B3Afc3e025C617BAc5BF89ed259FDb789d506C` (12,606 B)
- IslandNft ERC-721: `0xd861AE58F9F098Ed0D6Fe6347288Ff26bda6aAD1` (12,159 B)
- StorageManagement: `0x9E01862A7Ec1865e047834356B19d8E81111C45D`
- IslandManagement: `0xa28F15cf6F9E616A8870563325A47765B92a0290` (6,663 B)
- FeeManagement: `0x83823206c23B3570027050D5dA8B18bd1f5c814c` (`calculateMaticFee(1)=0.05 POL`)
- Explorer: https://polygonscan.com/address/0x2B448C5218c3aABf8517B5B3DE54b0E817231daF

## Files
- `script/ArrlandFarmResourceHijackDemo.s.sol` — preflight reads; dry-run by default; broadcast only
  when `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX303_NO_GO`, `PRIVATE_KEY`, and an owned `ISLAND_ID`
  are set. Executes setCapitalIsland (if needed), farmResource(isRestake=true) with msg.value=fee,
  then transferResourceToCapital for every non-zero resource balance.
- `foundry.toml` — solc 0.8.25, via_ir=true, no external libs.
- `run.sh` — chain/code-size/registry/escrow/fee/storage-balance preflight, dry-run default,
  explicit guarded broadcast path.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX303_NO_GO`, `PRIVATE_KEY`,
  `RPC_URL`, and `ISLAND_ID` are provided by env.
- `tx_unsigned.json` — unsigned illustrative template for step 1 (hijack) plus follow-up calls.

## Exact commands
```bash
cd execution-campaign/reports/EX-303-arrland-farmresource-hijack/broadcast
export RPC_URL="https://polygon-bor-rpc.publicnode.com"   # or private/paid RPC; no key in files
bash run.sh                                               # DRY-RUN preflight + simulation; sends nothing
# Only if you deliberately want to reproduce the NO-GO demo:
export PRIVATE_KEY="<from your own env>"                  # never commit; never echo
export ISLAND_ID="<island token id you own>"              # required for broadcast
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX303_NO_GO bash submit.sh
```
Optional env vars (names only): `PIRATE_ID` (default 487). Env names: `RPC_URL`, `PRIVATE_KEY`,
`CONFIRM_BROADCAST`, `ISLAND_ID`, `PIRATE_ID`.

## Expected output (dry-run)
`Preflight OK: chain=137 RF=0x2B448C5218c3aABf8517B5B3DE54b0E817231daF
ISLM=0xa28F15cf6F9E616A8870563325A47765B92a0290 pirate=487
owner=0x2B448C5218c3aABf8517B5B3DE54b0E817231daF feeWei=50000000000000000
islandStorageResources=1555544267999999999459`
then `DRY_RUN: preflight OK. Expired pirate is hijackable; island storage has resources. VERDICT
NO-GO`. No tx is sent. If armed, the sender must own ISLAND_ID; gas is ~7.95M for the 10-resource
PoC at 275 gwei (~2.19 POL ≈ $0.12) plus 0.05 POL fee, and the resulting resource balances have
no verified cash exit (expected realized value $0).

## Abort conditions
- chain id != 137; any of RF/ISLM/INH/ISL code-size changed; registry `IResourceFarming`/
  `IIslandManagement`/`IStorageManagement` changed; target pirate not staked or not expired;
  pirate NFT not escrowed in ResourceFarming; no assigned island storage; island storage total
  resources == 0; fee > 0.1 POL; `ISLAND_ID` missing/not owned by sender; `CONFIRM_BROADCAST`
  missing/wrong; `PRIVATE_KEY` missing for broadcast; any RPC/decode failure.

## Private mempool / ordering
- Polygon PoS uses a public Bor mempool; there is no keyless Protect RPC verified
  (`polygon.rpc.blxrbdn.com` did not answer). Use **bloXroute `polygon_private_tx`** via
  `https://api.blxrbdn.com` with an Authorization header sourced from env (paid, docs updated
  2026-07; submit raw tx hex and optional `backrunme_reward_address`), or Polygon Private Mempool
  (paid/contact), or your own node with atomic batching; otherwise mitigation is same-block
  batching of hijack+transfers to reduce copycat window. A copycat who sees `farmResource`
  could front-run the same expired pirate and overwrite `owner` again; atomic single-sender batching
  and private submission are the mitigation, but there is no positive cash edge to steal here.

## Rollback / exit plan
- Each call is atomic. If `farmResource` reverts, no state changes (the pirate stays with its old
  owner). If it lands and a resource transfer reverts mid-batch, the pirate remains hijacked to
  the sender (owner overwritten) and any already-transferred resources stay in the sender's
  capital island; no on-chain recovery or conversion exists. Worst-case loss is the island NFT
  purchase (~$110 at external floor) + 0.05 POL fee + gas (~$0.12) + bridge fee (~$0.06) ≈ $110.2
  with the island still owned (resale unverified/no 24h sales). There is no profitable exit.
