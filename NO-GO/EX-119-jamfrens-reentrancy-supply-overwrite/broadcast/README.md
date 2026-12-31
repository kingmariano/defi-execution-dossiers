# EX-119 — JamFrens v1 `sharesSupply` overwrite — Polygon — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the reentrancy bug is live and fork-proven at fresh pinned Polygon block **99,629,073** (prior 99,625,128 also passed), but the extracted value is dust: **+5.425 POL pre-gas**, **≈$0.279 net after gas** at live POL ≈ $0.05652 and 280 gwei. See `../REPORT.md`. This package is complete and guarded so the path is auditable/reproducible; it refuses broadcast unless you explicitly accept the NO-GO economics.

## What the path does

`JamfrensKeysV1` v1 `0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b` `buyShares(creatorId, amount)` reads `supply = sharesSupply[creatorId]`, calls `jamfrensLensKey.mint(...)` (ERC721A `_safeMint` → `onERC721Received` on a contract buyer) **before** writing `sharesSupply[creatorId] = afterSupply`. During that callback the attacker calls `sellShares` on 4 keys it already owns; `_sell` decrements the still-old supply to 2 and pays the seller, then the outer `buyShares` overwrites supply to 7 with its stale `afterSupply`. The same high supply band is then sold again. No role/oracle/victim is needed; only the attacker's own ERC721 receiver callback.

Sequence for creatorId `29009` (live `sharesSupply == 1`, v1 balance 7.48 POL):
1. `buyShares(29009, 5)` — cost 13.75 POL, supply 1→6, attacker receives 5 keys.
2. `buyShares(29009, 1)` — cost 9 POL. In `onERC721Received`, sell 4 old keys at supply 6 (13.50 POL gross → 13.23 POL net); supply set to 2 by `_sell`; outer tx then overwrites supply to 7.
3. `sellShares([remaining 2 keys])` at recorded supply 7 (15.25 POL gross → 14.945 POL net); supply 7→5.
4. Sweep contract balance back to caller.

Pre-gas attacker net: `13.23 + 14.945 − 22.75 = +5.425 POL`. v1 balance 7.48 → 1.7675 POL.

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| JamfrensKeysV1 v1 (vulnerable) | `0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b` | https://polygonscan.com/address/0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b |
| JamfrensLensKey v1 (ERC721A keys) | `0x7bF16a338E846Db68d0617f1CcA3dFDC431C79aB` | https://polygonscan.com/address/0x7bF16a338E846Db68d0617f1CcA3dFDC431C79aB |
| LensHub (creator owner lookup) | `0xDb46d1Dc155634FbC732f92E853b10B288AD5a1d` | https://polygonscan.com/address/0xDb46d1Dc155634FbC732f92E853b10B288AD5a1d |
| v2 (sells bricked, 0 POL) | `0xda78c03A7e4C44e570FDB7c6046D3e6387d5fDDC` | https://polygonscan.com/address/0xda78c03A7e4C44e570FDB7c6046D3e6387d5fDDC |
| v3 (nonReentrant, 4743.9425 POL) | `0xF06B6dF2e5aabE6E53Cf496E7063bECbbFb50ABf` | https://polygonscan.com/address/0xF06B6dF2e5aabE6E53Cf496E7063bECbbFb50ABf |
| protocolFeeDestination | `0xf0cEDB4762E03d653fF36441B307274436641DCc` | https://polygonscan.com/address/0xf0cEDB4762E03d653fF36441B307274436641DCc |

Pinned codehash (keccak256) of v1 runtime: `0xd0aaa2287ff7222552f3244aa054285e4cae6705a55e343851ab377181680031`, 9,298 bytes (matches Etherscan verified source and dossier). Token 29009 owner `0xe908c2D5613d24D49E376f19715c795DB8E04f81`.

## Environment variables (names only)

- `RPC_URL` — required; must return chain id 137 (Polygon PoS). Use a trusted/private endpoint for broadcast if available.
- `POLYGON_RPC_URL` — optional archive RPC for `--fork-sim` (defaults to `RPC_URL`; publicnode archive returns 403 for historical state, use e.g. `https://polygon.drpc.org`).
- `PRIVATE_KEY` — required only for `--broadcast`; optional dry-run simulation. Use `export PRIVATE_KEY=...` locally only; never in a file.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX119` for broadcast.
- `EX119_UNDERSTAND_NO_GO` — must equal `YES` for broadcast (acknowledges net ≈ $0.28 < $5).
- `EX119_CAPITAL_WEI` — default `23000000000000000000` (23 POL); guarded range `22.75–30 POL`.
- `EX119_PREFLIGHT_ONLY` — internal script flag used by `run.sh` when no key is present.

Never place a real key or key-bearing RPC URL in any file. No keys are stored here.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) Default read-only preflight (no key, no signing, no broadcast)
export RPC_URL="https://polygon-bor-rpc.publicnode.com"
./run.sh --dry-run

# 2) Local fork test at pinned block 99629073 (override with PIN_BLOCK; no key, no broadcast)
POLYGON_RPC_URL="https://polygon.drpc.org" ./run.sh --fork-sim

# 3) Forge-script dry-run simulation from your sender (still NO --broadcast; requires local key only if you want sender simulation)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run

# 4) Broadcast ONLY after accepting NO-GO dust economics (not recommended)
export RPC_URL="<trusted/private Polygon RPC or bloXroute protected endpoint>"
export PRIVATE_KEY="0x..."
export EX119_UNDERSTAND_NO_GO="YES"
export CONFIRM_BROADCAST="YES_BROADCAST_EX119"
./run.sh --broadcast
# or: ./submit.sh
```

Installed tooling required: `forge`, `cast` (Foundry 1.10.1 used here), `python3`.

## Expected output

- `./run.sh --dry-run` prints chain id 137, `v1_balance=7.48000000`, `supply(29009)=1`, `buy5=13.750000`, `buy6=22.750000`, gas price, and `pre-gas +5.425 POL; est gas ~0.49 POL; net ~$0.279 (< $5 => NO-GO)`.
- `./run.sh --fork-sim` runs two tests: `test_exploit_v1_fresh_pin()` PASS (attacker profit `5425000000000000000` wei, v1 loss `5712500000000000000` wei, final supply 5; deploy gas ~872,382, attack call gas ~887,509) and `test_negative_controls_and_lineage()` PASS. Fork log: `../evidence/fork_test.log`.

## Abort conditions (hard checks in `run.sh` / script)

- `cast chain-id` ≠ 137.
- v1 `sharesSupply(29009)` ≠ 1 (another trader bought creator 29009) or `getBuyPrice(29009,5)` ≠ 13.75 POL / `getBuyPrice(29009,6)` ≠ 22.75 POL.
- v1 balance < 7.48 POL; `protocolSellFeePercent` or `creatorSellFeePercent` ≠ 1%; Lens owner of 29009 is zero; `jamfrensLensKey` changed; `jamfrensLensKey.mint` no longer invokes receiver.
- Gas price rises so net ≤ 0 (the package prints the break-even check; at current 280 gwei net ~$0.28 but below the $5 GO floor; script also prints NO-GO warning).
- Sender balance < 23.25 POL; `EX119_CAPITAL_WEI` outside guarded range; chain/RPC mismatch; unexpected `owned.length` (token callback behavior changed); keys remain after sells; sweep fails.
- Any broadcast attempt without both `CONFIRM_BROADCAST` and `EX119_UNDERSTAND_NO_GO=YES` aborts.

## Private mempool / MEV route (Polygon PoS)

Polygon PoS has **no permissionless Flashbots-Protect-style private mempool** that we could verify (Flashbots Protect and MEV Blocker are Ethereum-mainnet; LiFi/public bridge APIs rate-limited). Options:
- Use a **bloXroute Protect / protected RPC** endpoint on Polygon if your account has one (requires API key/terms — availability UNVERIFIED; key from env only), or submit directly to a **trusted Bor validator/own node** RPC rather than a public RPC.
- If only a public RPC is available: the transaction is a single atomic deploy+attack (or two txs; prefer bundling deploy via deterministic CREATE2/private orderflow or accept the mempool window). A copycat sees `buyShares(29009,5)` and can buy creator 29009 first, making our attack revert (loss limited to gas) or steal the tiny profit. Because paying 22.75 POL to make ≈$0.28 is economically irrational for a searcher, practical front-run risk is low, but it is not zero; never expose a large balance to this path.
- Bundle pattern if using bloXroute/validator: submit deployment + attack in one bundle/tx sequence with private ordering and exact nonce/chainId 137.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Polygon:** best fast route for sizing is **Across V3**: Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` (Across API `suggested-fees` fresh quote for 0.01 WETH Eth→Poly: total relay fee 0.000003731 WETH ≈ $0.0058, fill ~2 s, minDeposit 0.000323 WETH ≈ $0.50; verify destination contract on live Polygon RPC before use). On Polygon swap part of WETH→POL via Uniswap V3 WMATIC/WETH pools `0x86f1d8390222a3691c28938ec7404a1661e618e0` (fee 500) or `0x167384319b41f7094e62f7506409eb38079abff8` (fee 3000) / QuickSwap, or use a CEX withdrawal of POL to Polygon. Fallback: official Polygon PoS bridge RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` on Ethereum for POL `0x455e53CBB86018Ac2B8092FdCd39d8444aFFC3F6` (slower, withdrawal challenge period; not suitable for fast exit).
- **Polygon → ETH:** exploit profit is native POL. Swap POL→WETH on the same Uniswap V3 pool, then bridge WETH Polygon→Ethereum via Across SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. **Across fresh quote for 4.9 WETH poly→eth: total relay fee 0.0004788 WETH (~$0.741), fill ~10 s, minDeposit 0.000323 WETH (~$0.500)**. Our entire net profit is only ≈$0.279 (≈0.000180 WETH), which is **below Across minDeposit** and the fixed relay/swap costs exceed the profit; repatriation is uneconomic. Fallback CEX (POL deposit/withdraw fees/KYC) or official PoS bridge (7-day challenge).
- Gas token acquisition: POL on Polygon is the native gas token; obtain by swapping bridged WETH as above or CEX withdrawal. On-chain exploit + deployment gas at 280 gwei is ≈0.493 POL (~$0.028).

## Rollback / exit if a tx lands but the next fails

All three exploit steps execute in one atomic `attack()` call: if any buy/sell/receiver assertion fails, the entire call reverts and only gas is lost. If deployment tx succeeds but attack tx fails, the deployed `Ex119Attacker` holds 0 balance (unless value sent; script only sends value in `attack()`), can be abandoned (no funds at risk). If a third party changes supply before attack, `require(sharesSupply==1)` reverts. If the attack lands, the contract sweeps all proceeds to `msg.sender` in the same tx; there are no leftover keys or funds. Worst-case loss: gas for deployment+attack (~0.493 POL ≈ $0.028) or up to the 23 POL capital (~$1.30) only if a non-atomic manual sequence leaves keys unsold (not possible with `attack()` atomic call).
