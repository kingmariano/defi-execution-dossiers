# EX-275 — Bucket Farm / BucketProtocol V1 (Sui) — Broadcast package (NO-GO audit probe)

**Verdict: NO-GO — category `no_go`** · confidence HIGH · fresh checkpoint **361449745** (2026-12-30T03:45:18Z).

The historical exploit path (`point::default&lt;ATTACK&gt;` → `pond::deposit_to_center&lt;ATTACK,vSUI&gt;` → `buck::output` → `bucket::output` → `pool::loan_by_admin`) was real and succeeded on 2026-10-14 (15,000 vSUI), but at the fresh checkpoint it is **blocked at the first BucketProtocol call**: `BucketProtocol.version = 8` while every existing Pond package links buck package_version 7, so `buck::assert_valid_package_version` aborts **99**. The 1,295.780874831 vSUI still in `Bucket<vSUI>.collateral_vault` is not currently extractable; realizable value now = **$0**.

This folder is a guarded, reproducible gate probe. It never signs or broadcasts while the gate is closed.

## Addresses (Sui mainnet)

| Role | Address |
|---|---|
| Bucket Farm package latest (v7) / original | `0xf62488082fb7ad62c92d66c26b587728e987f160413b6b8aafe169d0c423098c` / `0x0db143afbc91b84a37c4bad1b9da19ca7a7b4afd0c594d618e1cb9b4bcf49a23` |
| PointCenter&lt;DROP&gt; (33 pools, claimable=false) | `0xc60fb4131a47aa52ac27fe5b6f9613ffe27832c5f52d27755511039d53908217` |
| AdminCap&lt;DROP&gt; owner | `0x19f528cf4b5d0d8bcbc33c66405d149ea726a4dc1bc773537dc65364d4e58be4` |
| BucketProtocol shared object | `0x9e3dab13212b27f5434416939db5dec6a319d15b89a84fd074d03ece6350d3df` |
| Bucket&lt;vSUI&gt; (collateral_vault 1,295.780874831 vSUI) | `0xf8cdc2b3f4a7129f784c280f1025fd874764380d81b6a6f3709dfb63e84d9d90` |
| Pipe&lt;vSUI,SCALLOP_POND&gt; | `0xa68124b518290f430f2133bcb679c519e51c99045e622cd6bcb00374c97f6d9d` |
| Pond SCALLOP latest v15 (links buck v22/pkg_version 7) | `0x94f42ba0cea3c5fd80dd997a9a2be86c3d7afffb9a3641587738b33a61a4391c` |
| Pond NAVI/NAVI_UNI latest v23 (links buck v24/pkg_version 7) | `0x305dff5dc30b066ae01ede65508b4531dc9d42ced211ab6f42f858b90aeb2e4e` |
| Buck v28 package (package_version 8) | `0xeb1e424a6a8caa786e2db568f9089876657b6a71f5318f0cfc3dd711225b3e42` |
| Historical attacker objects | CenterPond `0xb98fcc70...`, AdminCap `0x26d4390b...`, PointCenter `0xaa365d40...`, DegenPool `0xe34bac95...` |

## Exact commands

Dependencies are not vendored (no `node_modules/` in the package). Install locally in `broadcast/` (or any temp dir and run there):

```bash
cd broadcast
npm install --no-save @mysten/sui@3.2.0
```

Dry-run (default; no transaction sent; simulates the historical path at current mainnet state):

```bash
./run.sh --dry-run
# or: node run.mjs
# Expected result:
#   gate_status = "BLOCKED abort 99"
#   gate_deposit_to_center: FailedTransaction MoveAbort 99 in
#     0x0b6ba988...::buck::assert_valid_package_version
#   positive_control_extract: Transaction { status: { success: true } }
```

The script queries the latest checkpoint, `BucketProtocol.version`, `Bucket<vSUI>.collateral_vault`, and `AdminCap<ATTACK>` owner, then:
1. builds the historical `pond::deposit_to_center<ATTACK,CERT>` PTB for the live vault amount;
2. simulates it with `SuiGraphQLClient.core.simulateTransaction`;
3. simulates the positive control `attack::extract<CERT>` (succeeds because it never touches BucketProtocol);
4. exits with the printed gate status.

Broadcast attempt (deliberately guarded; will refuse while the gate aborts and will refuse if the key does not own the historical AdminCap):

```bash
export CONFIRM_BROADCAST=YES
export SUI_PRIVATE_KEY="<base64-sui-private-key>"   # env only; never printed
./run.sh --broadcast        # or ./submit.sh
```

If a future admin action re-arms the path (new Pond package linked to buck v28 or protocol version rollback), the script's simulation would return success; broadcast would still require the signing key to own the historical `AdminCap<ATTACK>` (owner `0x6044...`) or a newly published attack package. **Do not attempt to use someone else's AdminCap.** Re-arm exploitation requires publishing a fresh attacker package + `point::default` + `create_pool` + `create_center`/`add_bucket_position` + `deposit_to_center` + `extract` in one or more PTBs — see the original 2026-10-14 transaction sequence in `../evidence/historical_and_recent_txs.json`.

## Preflight / abort conditions

- `SUI_RPC_URL` optional; defaults to `https://graphql.mainnet.sui.io/graphql`.
- Abort if `BucketProtocol.version != 8` **only in negative sense**: if simulation no longer aborts 99, the gate is re-armed — do not treat the historical run as live without a fresh attack package and owner key.
- Never echo `SUI_PRIVATE_KEY`; the script never logs it. Refuses broadcast without `CONFIRM_BROADCAST=YES` and refuses if the simulation fails.
- `unsigned_tx.json` documents the exact `moveCall` template and the live simulation abort.

## Private mempool / ordering

Sui has **no public pending-transaction mempool** (validator-owned object submission/consensus ordering; fullnodes forward to validators). For any future re-arm: submit directly via your own fullnode/trusted RPC, keep the entire `point::default` → create pool → create CenterPond → deposit_to_center → loan_by_admin → extract sequence in as few PTBs as possible (ideally atomic within one PTB where object ownership/shared versions permit), do not pre-announce the new attacker package/objects, and use address prefix/version checks before signing. There is no Flashbots-style private bundle endpoint on Sui. Copycat risk: once a new CenterPond/Pipe drain PTB is seen in a validator's mempool/consensus, another actor could reproduce it if Bucket admin does not patch; currently no live copycat path because the gate blocks everyone.

## Economics / bridge routes

- At checkpoint **361449745**: `Bucket<vSUI>.collateral_vault = 1,295,780,874,831` raw = **1,295.780874831 vSUI**. Live vSUI price **$0.5848734** (DefiLlama, confidence 0.99; Cetus vSUI/SUI pool $0.5850) → **gross $757.87** if re-armed. Gas on Sui for the historical 11-tx sequence was <0.1 SUI (~$0.03–$0.06). No value is extractable now, so **realizable value = $0**.
- **ETH → Sui (documented for re-arm only):** official Sui Bridge for native ETH/WETH (Ethereum → Sui; exact Ethereum contract address to re-verify from Sui docs — `UNVERIFIED`); fallback Wormhole Portal Token Bridge (Ethereum TokenBridge `0x3ee18B2214AFF97000D974cf647E7C347E8fa585`, Sui token bridge package `0x26efee2b51c911237888e5dc6702868abca3c7ac12c53f76ef8eba0697695e3d`; fee/time not fetched), or Circle CCTP V2 USDC (V1 disabled 2026-12-01; use V2 package IDs/domain 8 per Circle docs) then swap to SUI on Cetus USDC/SUI pool `0x51e883ba7b0b566a26cbc8a94cd33eb0abd418a77cc1e60ad22fd9b1f29cd2ab`; fallback CEX.
- **Sui → ETH:** swap vSUI -> SUI on Cetus pool `0x6c545e78638c8c1db7a48b282bb8ca79da107993fcb185f75cedc1f5adb2f535` (TVL ~$19.65M, 0.01% fee, 2.2k+ trades/day); swap SUI -> USDC on Cetus USDC/SUI pool; return via Sui Bridge/Wormhole Portal/CCTP V2 to Ethereum, or CEX. Live fee/min/time not fetched because path is gated (`UNVERIFIED`).

## Files

- `run.mjs` — Sui GraphQL simulator / guarded broadcast probe.
- `run.sh`, `submit.sh`, `package.json`, `unsigned_tx.json`, `README.md`.
- Evidence in `../evidence/` (fresh state, gate simulation, 25-run fuzz, historical tx statuses, policy-change tx, package lineage, price/exit liquidity/calculations, UNVERIFIED.md).
