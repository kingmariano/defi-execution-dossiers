# EX-290 — Picnic / DeFi Basket allowance theft — guarded broadcast package (NO-GO)

**Verdict at 2026-12-30 / Polygon block 99926447: NO-GO.** The bug is live and
fork-verified (victim 667,728 USDC units drained to attacker 667,061), but the
maximum net extractable value is **$0.6545** (optimal top-3 pairs; top victim alone
$0.6463) after live Polygon gas, far below the $5 floor. All-in from an Ethereum
treasury it is ~$0.61. This package is complete and guarded; the default preflight
aborts at the $5 gate. No secrets live here.

## Files

| File | Purpose |
|---|---|
| `PicnicExploit.s.sol` | Standalone Foundry script; `vm.startBroadcast(PRIVATE_KEY)`, deploys `PicnicAttacker` and calls `attack()` for top victim USDC. No forge-std needed. |
| `foundry.toml` | Compiler config (solc 0.8.19). |
| `run.sh` | Preflight (chain-id 137, DeFiBasket codehash, victim allowance+balance, live gas net-profit gate) → dry-run by default → broadcast only with `CONFIRM_BROADCAST=YES` and nonzero `MIN_OUT_USDC`. |
| `addresses.json` | Chain/contract/token/victim/bridge addresses. |
| `unsigned_txs.json` | Unsigned calldata template for the exploit call (placeholder attacker contract address). |

## Environment variables (names only; never commit values)

- `RPC_URL` — Polygon (137) RPC endpoint, e.g. `https://polygon.drpc.org` (public; no key in files).
- `PRIVATE_KEY` — funded attacker EOA key; read by Foundry via `vm.envUint("PRIVATE_KEY")` and by `cast wallet address`; never written anywhere. It is used only to derive the destination EOA and (only with `--broadcast`) sign.
- `MIN_PROFIT_USD` — preflight net-profit abort threshold (default `5`; live top-victim net ~$0.65 so default aborts).
- `MIN_OUT_USDC` — minimum USDC units the attacker EOA must receive; defaults to `amount - amount/1000` (99.9%), must be nonzero for broadcast.
- `VICTIM` — optional override for another live pair from `../evidence/live_allowances.json` (script currently has top victim hardcoded in `PicnicExploit.s.sol`; edit constant to target another).
- `PRIVATE_RPC_URL` — optional private submission RPC; set `https://polygon.rpc.blxrbdn.com` (bloXroute Polygon Protect).
- Optional price overrides for the gate: `POL_PRICE_USD`, `USDC_PRICE_USD`.
- `CONFIRM_BROADCAST` — must equal `YES` to add `--broadcast`.

## Exact commands

```bash
cd execution-campaign/reports/EX-290-picnic-allowance-theft/broadcast
export RPC_URL=https://polygon.drpc.org
export PRIVATE_KEY=<funded-attacker-eoa-key>    # never commit

# Default: preflight + simulation only; live state aborts at the $5 gate.
./run.sh

# Inspect a full simulation despite the sub-$5 gate (state is NO-GO):
MIN_PROFIT_USD=0.01 PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com ./run.sh

# Guarded broadcast (NOT recommended at current state; only if state changes and net > gate):
MIN_OUT_USDC=667000 CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com ./run.sh
```

## Addresses (Polygon, chain ID 137, pinned block 99926447)

- DeFiBasket: `0xee13C86EE4eb1EC3a05E2cc3AB70576F31666b3b` (runtime 11,370 B; keccak `0xd6c44e8b890efb59112c57578715e8474d592510647e78fcf69585a2c657c555`; owner `0x13be18cee264d1bda8ed618a4b5d836ceca871ea`; tokenCounter 15056).
- Wallet implementation: `0x2b0c8762904fcce8112492a2d21ddc39e8bb5234` (2,970 B).
- Native USDC: `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`.
- Top victim: `0x15306610741d09355F6D6F68a963b40CF7580e10` — 667,728 USDC units (allowance max); next two: amDAI 0.01 (`0x164df5...`), jEUR 0.007284 (`0x9b6131...`).
- Full list of 43 live pairs: `../evidence/live_allowances.json`.

## Expected output (at pinned state, top victim)

Preflight: `expected top-victim net after Polygon gas only: $0.646...` then **aborts**
because < `$5`. With `MIN_PROFIT_USD=0.01` the fork/simulation (`evidence/fork_live.log`)
produces:

- `nft_owner_after = victim 0x153066...`
- `victim_usdc_after = 0`
- `attacker_usdc_after = 667061` (0.667061 USDC; 667 units 0.1% fee to owner)
- `wallet_usdc_after = 0`
- gas ~1,396,895 (deploy attacker + attack; measured fresh fork)
- expected net after Polygon gas $0.6463; after CCTP/gas round trip ~$0.61.

## Abort conditions (in `run.sh` / `script` / `attacker`)

- chain-id != 137; DeFiBasket codehash changed; victim USDC balance/allowance zero or allowance < balance; estimated net < `MIN_PROFIT_USD`; `CONFIRM_BROADCAST` != YES; `MIN_OUT_USDC` = 0; sender zero POL; tx revert (victim spent/changed allowance, guard `MIN_OUT` fails, delegatecall sweep empty).
- `MIN_OUT` guard means if a copycat drains the victim first or NFT callback fails, the entire tx reverts and only gas is lost (~$0.021).

## Private-mempool route

Use bloXroute **Polygon Protect RPC** `https://polygon.rpc.blxrbdn.com` (public Protect endpoint) for submission: `PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com CONFIRM_BROADCAST=YES ./run.sh`. Flashbots Protect/MEV Blocker are Ethereum-only; no permissionless Polygon Flashbots relay exists. Copycat risk: public mempool reveals victim/calldata; private RPC mitigates; atomic tx, worst case gas only.

## Rollback / exit plan if tx lands partially

The exploit is one atomic transaction (`createPortfolio` + delegatecall sweep in the same call). There is no partial state if it reverts. If it lands, attacker EOA holds 667,061 native USDC; the freshly minted NFT is owned by the victim and the attacker wallet is emptied by the sweep. To exit, keep USDC on Polygon or bridge to Ethereum via CCTP V2 (`TokenMessengerV2 0x28b5a0e9...`, domain 7 → 0, standard 0 fee, ~15–30 min, Ethereum mint gas ~$0.02); for $0.65, bridging is optional and still leaves <$5. Never leave POL in the exploit contract (the script sends nothing to it).
