# EX-358 CircleWarp (Arc) — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`). Do not broadcast.** The vulnerability is real in the legacy
WarpDex-pair curve template (7,517-byte runtime, e.g. curve `0x73115...` for FEF3 token
`0xFEF3...`), but at Arc block 39,018,330 **no curve is close to graduation** (max non-graduated
market cap 3,850.93 USDC vs 69,000 USDC threshold; minimum headroom 65,149 USDC), the five already
graduated curves are all migrated (`migrated()=true`), and self-triggering graduation loses money
even before gas (minimum observed loss **-108.78 USDC** on the top legacy curve; **-133.49 USDC** on
FEF3). A live external buyer spending >=$65k and pushing a curve to graduation is required and does
not exist at the pin. See `../REPORT.md` and `../evidence/` for exact fork proofs.

## Files

- `arc_execute.py` — chain-native dry-run/guard script (web3; builds unsigned tx plan from env; no key needed for dry-run; broadcast path is intentionally blocked in this NO-GO package).
- `submit.sh` / `run.sh` — launchers; `run.sh` = dry-run; `submit.sh --broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env and still aborts because the package is NO-GO.
- `ArcExploit.s.sol` — auditable Foundry reference script of the preseed→buy path for fork tests (Arc's native-USDC precompile at `0x1800...` is not executable by revm; fork evidence uses a 6-decimal mock at the `0x3600...` facade, exactly as dossier PoC).
- `unsigned_txs.json` — unsigned transaction-plan template (dry-run output).
- `foundry.toml` — Foundry config for the reference script.

## Pinned live state (Arc mainnet, chain id 5042)

- **Block:** 39,018,330 (`0x2535f5a`), hash `0x9574ce2b9f4f4119f14877d815de39e4ae281e91f2e8f873d6b6cbbf7f12c73a`, timestamp `1798602343` (2026-12-30T03:45:43Z).
- Vault/factory proxy `0x0dCad158e98bC24455f9e94F46709d8a5F6D1255`; implementation slot = `0xb3b6fce7a8cc4442a43d52350851137fedfb334f` (12,697 B, `0x1b7b05a1...`), unchanged.
- WarpDex factory `0x32330C2400a6e0830D56661169eBB6C147E3577a`; impl `0xea4bf...`; router `0x9D93c1B22E3fa6C817835513E76082089E98A9D7`.
- USDC native gas/ERC20 facade `0x3600000000000000000000000000000000000000` (native gas is USDC, 18 decimals; ERC20 facade 6 decimals).
- Target curve FEF3 `0x73115DF7a31142A4058AdA1BF2CD9c3f9B177dd2`, token `0xFEF3eB837089159CDdE89fBfd6978e392df27E1E`: `vUsdc=3281657682037435847836`, `vTokens=980906697739864668226014963`, `usdcReserve=281657682037435847836`, `graduated=false`, `migrated=false`, WarpDex `getPair(token,USDC)=0`. This is identical to the dossier pin (38,753,200).
- All 690 launch tokens scanned at pin: 654+36 states resolved (690/690 states valid), 5 graduated all `migrated()=true`; highest non-graduated `marketCap=3,850.93 USDC` (`0xcD303...` curve `0xac89...`); that top-MC curve is the newer 7,649-byte Uniswap-v4-migration template, **not** the WarpDex-pair template.

## Environment variables (names only; never commit values)

| Env | Purpose |
|---|---|
| `RPC_URL` | Arc mainnet RPC (must return chain id 5042) |
| `TARGET_TOKEN` / `TARGET_CURVE` | target legacy curve; defaults FEF3 / `0x73115...` |
| `B1_USDC_WEI` | seed buy in native USDC 18-decimal wei (default `1000000000000000000` = 1 USDC) |
| `PRIVATE_KEY` | only for a future broadcast; read from env, never printed; broadcast currently blocked |
| `CONFIRM_BROADCAST` | must be exactly `YES` to even attempt broadcast |
| `ALLOW_SELF_TRIGGER` | must be `YES` to build the loss-making self-trigger stage (audit only) |

## Exact commands

```bash
cd execution-campaign/reports/EX-358-circlewarp-preseed-pair-migration-theft/broadcast
# Load workspace env if desired (nothing is printed; PRIVATE_KEY is not required for dry-run)
set -a; . ../../../../.env; set +a
export RPC_URL="https://rpc.mainnet.arc.io"
export TARGET_TOKEN="0xFEF3eB837089159CDdE89fBfd6978e392df27E1E"
export TARGET_CURVE="0x73115DF7a31142A4058AdA1BF2CD9c3f9B177dd2"

# dry-run default: preflight reads + unsigned preseed plan (no signing, no broadcast)
./submit.sh --dry-run --stage preseed
```

Expected dry-run output: JSON showing chain_id 5042, curve state (vUsdc/vTokens/usdcReserve from `getState`), `graduated=false`, `getPair=0x000...0`, and a preseed transaction plan; exits without signing.

### Preflight / abort conditions

- RPC chain id must be 5042.
- `curve.token()` must equal `TARGET_TOKEN`.
- Preseed stage aborts if `graduated()==true` or WarpDex `getPair(token,USDC)!=address(0)`.
- `--stage exit` aborts if `graduated()==false`.
- Self-trigger is blocked unless `ALLOW_SELF_TRIGGER=YES` because it is a verified net loss (-108.78 to -133.49 USDC plus gas/bridge).
- Broadcast is blocked (`CONFIRM_BROADCAST=YES` still aborts with NO-GO policy notice).

## Cross-chain funding/repatriation (ETH treasury)

- **ETH → Arc:** bridge USDC from Ethereum to Arc. Live Relay quote (2026-12-30, `api.relay.link/quote`, 50 USDC in): out 49.973179 USDC, fee 0.026821 USDC (0.054%), ~1 s, 2 steps. Fallback: Circle CCTP / Arc App Kit USDC bridge (Arc native gas is USDC, so bridged USDC pays gas). Arc destination token address used: `0x3600...` USDC facade.
- **Arc → Ethereum:** Relay quote 50 USDC in → 49.769672 USDC, fee 0.230328 USDC (0.461%), ~5 s, 2 steps. Fallback CCTP USDC → Ethereum USDC; USDC is also native gas.
- Full raw quotes: `../evidence/arc_cross_chain_quotes.json`.

## Private mempool / ordering

Arc is an EVM chain; no documented public Flashbots Protect/MEV Blocker endpoint for Arc was found. Submit via own node/direct RPC private key-signed transaction; the preseed→exit path is multi-transaction (victim must land between), so ordering/front-run risk is material. Copycats can observe the preseed tx (pair creation is public) and either duplicate/front-run the graduation capture or avoid buying; no atomic steal is possible without the victim buy. Because the verdict is NO-GO, no broadcast route is enabled.

## Rollback / exit plan

If a user ever preseeded a pair on a token that does **not** graduate, unwind by selling the bought tokens back to the curve (`sell`) and/or burning the seeded LP after transferring LP back to the pair; expect ~1–2% curve round-trip fee loss plus gas. Provided script does not sign any transaction.

## Explorer links

- Arc explorer: `https://explorer.arc.io/address/0x73115DF7a31142A4058AdA1BF2CD9c3f9B177dd2`
- Factory: `https://explorer.arc.io/address/0x0dCad158e98bC24455f9e94F46709d8a5F6D1255`
- WarpDex factory: `https://explorer.arc.io/address/0x32330C2400a6e0830D56661169eBB6C147E3577a`
