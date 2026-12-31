# EX-12 — ICHI legacy `ICHIVault` first-depositor share inflation — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the deployed legacy 0.7.6 `ICHIVault` code does lack `MIN_SHARES`, but the dossier vault `0x2e39...` is **no longer empty** (`totalSupply = 10,012,507,202` at block 26682321) and the exploit requires a **victim deposit** into a zero/dust-supply vault. All 4 live zero-supply Ethereum legacy vaults hold only uncollectable `tokensOwed` fees (fork-proven: withdraw returns only the new deposit, net 0 before gas). See `../REPORT.md`.

## What the historical path does (context; NOT executable live)

Ethereum mainnet (chain id 1). Legacy `ICHIVault` (solc 0.7.6, factory `0x5a40DFaF8C1115196A1CDF529F97122030F26112`) mints `shares = deposit1 + deposit0 * min(spot,twap)/1e18` with no minimum/dead shares. If attacker is first/dust depositor, attacker donates token0 directly to the vault, a victim deposit then mints **0 shares** (floor), and attacker's single share withdraws donation + victim deposit. The historical PoC at block **20,630,545** (one block before first deposit of `0x2e39...`) steals 5 AUSD from a 5 AUSD victim deposit.

## Files

- `script/Ex12Ichi.s.sol` — Foundry script with `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`; stages `seed` (deposit 1 raw + donate token0) and `sweep` (withdraw attacker shares); `EX12_PREFLIGHT_ONLY=1` read-only mode. `_preflight` **aborts** unless `totalSupply() <= EX12_MAX_SEED_SUPPLY` (default 1 raw), i.e. no armed zero/dust-supply vault.
- `test/Ex12Fork.t.sol` — local fork tests: historical PoC at block `20630545` and live guard check at block `26682321` (no broadcast, no key).
- `run.sh` — guarded wrapper: chain-id check, live read-only preflight, dry-run default, confirmation env gate, sender token/share balance check.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX12`.
- `unsigned_tx.json` — unsigned template for a hypothetical zero-supply legacy vault (deposit/donation/withdraw); not valid against live `0x2e39...`.
- `foundry.toml` + vendored `lib/forge-std/` (not part of verdict `files` list).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| Legacy factory (Ethereum) | `0x5a40DFaF8C1115196A1CDF529F97122030F26112` | https://etherscan.io/address/0x5a40DFaF8C1115196A1CDF529F97122030F26112 |
| Other legacy factories (Ethereum) | `0x8Dd50926e12BD71904bCCc6D86DFA55D42715094`, `0xEAeC81F0eD4F622D4b389672d9859166C0832b3E` | https://etherscan.io/address/0x8Dd50926e12BD71904bCCc6D86DFA55D42715094 · https://etherscan.io/address/0xEAeC81F0eD4F622D4b389672d9859166C0832b3E |
| Dossier vault (live, NOT empty) | `0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a` | https://etherscan.io/address/0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a |
| Accepted token0 | `0x00000000eFE302BEAA2b3e6e1b18d08D69a9012a` (AUSD, 6 dec) | https://etherscan.io/address/0x00000000eFE302BEAA2b3e6e1b18d08D69a9012a |
| token1 (not accepted) | `0xdAC17F958D2ee523a2206206994597C13D831ec7` (USDT, 6 dec) | https://etherscan.io/address/0xdAC17F958D2ee523a2206206994597C13D831ec7 |
| Uniswap V3 AUSD/USDT pool | `0xe56f322182834d4b9Bc7E39d4e0f2863c19D07C6` | https://etherscan.io/address/0xe56f322182834d4b9Bc7E39d4e0f2863c19D07C6 |

## Environment variables (names only)

`RPC_URL` (required; chain id 1; archive-capable only for `--fork-sim` historical block), `PRIVATE_KEY` (required for `--broadcast`; optional for dry-run), `CONFIRM_BROADCAST` (must equal `YES_BROADCAST_EX12` for broadcast), `EX12_STAGE` (`seed` default or `sweep`), `EX12_VAULT` (default dossier vault), `EX12_DEPOSIT0` (default `1` raw), `EX12_DONATION` (default `20000000` raw = 20 AUSD), `EX12_MAX_SEED_SUPPLY` (default `1` raw), `FORK_URL` (for `forge test`).

Never place a real key or key-bearing RPC URL in any file. `export PRIVATE_KEY=...` locally only.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT / DRY-RUN (default, no key needed). Expected on live state:
#    ABORT: vault totalSupply=10012507202 > EX12_MAX_SEED_SUPPLY=1; first-depositor/dust condition absent
export RPC_URL="https://ethereum-rpc.publicnode.com"
./run.sh --dry-run --stage seed

# 2) HISTORICAL + LIVE-GUARD FORK SIMULATION (no key, no broadcast; archive RPC required for block 20630545)
./run.sh --fork-sim
# or: FORK_URL="$RPC_URL" forge test --match-contract Ex12ForkTest -vv

# 3) DRY-RUN forge-script simulation (requires a target vault that passes the zero/dust guard)
export PRIVATE_KEY="0x..."   # local only
export EX12_VAULT="0x<fresh-zero-supply-legacy-vault>"
./run.sh --dry-run --stage seed

# 4) PRIVATE-MEMPOOL BROADCAST (only if a genuine zero-supply legacy vault + victim deposit exist)
export RPC_URL="REDACTED"      # or https://rpc.mevblocker.io
export PRIVATE_KEY="0x..."
export CONFIRM_BROADCAST="YES_BROADCAST_EX12"
export EX12_VAULT="0x<zero-supply-legacy-vault>"
./run.sh --broadcast --stage seed
# ... wait for a victim deposit tx on the vault ...
./run.sh --broadcast --stage sweep
```

### Private mempool / MEV route (mandatory on Ethereum)

- Use **Flashbots Protect** `REDACTED` (preferred) or **MEV Blocker** `https://rpc.mevblocker.io` as `RPC_URL`, or submit a bundle via `eth_sendBundle` to `https://relay.flashbots.net`; `run.sh --broadcast` uses the RPC_URL you set.
- A public mempool exposes `deposit`+donation: a searcher can front-run/outbid the first deposit or a victim can see the inflated share price and abort; the victim deposit itself is external orderflow and cannot be forced. Private submission does not create a victim.

## Expected output

- Live `./run.sh --dry-run --stage seed` exits non-zero with:
  `Preflight: vault=0x2e39... totalSupply=10012507202 allowToken0=true token0=0x00000000...`
  and `ABORT: vault totalSupply=10012507202 > EX12_MAX_SEED_SUPPLY=1; first-depositor/dust condition is absent (live vault is NO-GO)`.
- `./run.sh --fork-sim` passes both tests:
  - historical block 20630545: `victim shares minted: 0`, `attacker profit raw AUSD: 5000000`;
  - live block 26682321: `live totalSupply: 10012507202` guard assertion passes.
- If a genuine zero-supply vault were supplied, `seed` logs shares minted (1 raw deposit gives 1 share when price factor = 1) and donation; `sweep` logs out0/out1 and remaining supply.

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` ≠ `1` (Ethereum package).
- `seed` stage: `vault.totalSupply() > EX12_MAX_SEED_SUPPLY` (default 1 raw) — the live dossier vault aborts here.
- `allowToken0()` false (package supports token0 one-sided vaults only), zero tokens, deposit0 = 0 or ≥ `deposit0Max()`, zero shares minted, donation transfer fails.
- `sweep`: attacker vault share balance = 0; withdraw reverts (`IV.withdraw: shares`).
- Broadcast mode requires `CONFIRM_BROADCAST=YES_BROADCAST_EX12`, `PRIVATE_KEY`, and sender token0 balance ≥ `EX12_DEPOSIT0 + EX12_DONATION` (seed) or nonzero vault shares (sweep).
- No victim deposit has occurred: `sweep` gives the attacker back only their own deposit/donation less gas (or reverts on 0 shares); abort if totalSupply ≤ attacker shares/donation not yet absorbed.

## Cross-chain funding / repatriation

Treasury chain is Ethereum mainnet = target chain (chain id 1). **ETH → chain: none** (native ETH; 0 bridge fee, instant). **Chain → ETH: none** (AUSD/USDT proceeds on Ethereum; swap to WETH/ETH via Uniswap V3/Curve/aggregator; gas token ETH already native). Fallback if capital is elsewhere: bridge to Ethereum via native rollup bridge / Across / Stargate (not needed, not priced). Token acquisition: AUSD is a stablecoin with on-chain AUSD/USDT Uniswap V3 pool `0xe56f...`; for the historical PoC attacker needs only ~25 AUSD (~$25) + gas; live path has no victim so acquisition is moot. CEX/off-chain routes not relied on.

## Rollback / exit if a tx lands but the next fails

1. **First deposit landed** (attacker holds 1+ vault share, totalSupply small): do not withdraw before victim; you can recover your own deposit/donation by withdrawing your shares (you get only your own assets back, minus gas) or hold until a victim deposits. No other exit; share transferable to another address (ERC20) but value depends on vault AUM.
2. **Donation landed but first deposit/shares missing**: donation is stuck in the vault and accrues to existing share holders; only recovery is owning shares (deposit now and withdraw proportional; no profit). Worst-case loss = full donation + gas.
3. **Victim deposit landed**: call `sweep` (`withdraw(shares, sender)`) privately/then withdraw; if you wait, another holder could withdraw their shares first if totalSupply is not just your 1 share (victim has 0 shares in the successful case). If sweep tx fails, your shares remain; retry withdraw.
4. **Historical/live note:** default live vault cannot seed; nothing is at risk if run.sh aborts preflight.
