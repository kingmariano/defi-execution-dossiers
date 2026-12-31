# RoyalBet / SuperBet WPOL LiquidityVault first-deposit donation capture

**Protocol:** RoyalBet (`royalbet`) — SuperBet Telegram bot / on-chain match & prediction stack  
**Chain:** Polygon (chain ID 137)  
**Addresses:**
- Exploit target proxy: `0x4A4E4a65C9FF4cC7c6aAB6B0754731648615F6B5` (ERC-1967 proxy)
- Implementation: `0xdfc7877e6ff217ebe05de1dc11c7b08557004aa4` (verified `LiquidityVault`, Solidity 0.8.24)
- Asset: WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`
- Related protocol owner/deployer EOA: `0x30a47bf09600cf3632bc94ef647968791d054ecf`
- Related POL MatchExchange proxy (uses this vault as `treasury()`): `0xccdf36acaaa8c868b4b6e198207bad2ee0aa6600`
- Related deployment tx: `0xa350f72817f0b2371f58f685724e2fe9488b67fb9d039d53d662f8b0b45a2b8e` (proxy `0x4A4E...` created by `0x30a47...`, block 91419509; implementation created block 91419508)

**Pinned snapshot:** Polygon block **99911101** (`0x...` snapshot 2026-12-29).  
**Verdict:** EXTRACTABLE / HIGH — one-shot unprivileged extraction of protocol-owned WPOL dust/fees.

## Summary

The WPOL `LiquidityVault` at `0x4A4E...` holds **1,011,536,248,873,001,299 wei WPOL (1.011536248873001299 WPOL)** while `totalShares() == 0`, `market() == 0`, `deployed() == 0`, `paused() == false`. Its `deposit()`/`convertToShares()` logic assumes an empty vault has no assets:

```solidity
function convertToShares(uint256 assets) public view returns (uint256) {
    uint256 supply = totalShares;
    if (supply == 0) return assets;       // ignores asset.balanceOf(address(this))
    return (assets * supply) / totalAssets();
}

function deposit(uint256 assets) external nonReentrant whenNotPaused returns (uint256 shares) {
    if (assets == 0) revert ZeroAmount();
    shares = convertToShares(assets);
    if (shares == 0) revert ZeroAmount();
    asset.safeTransferFrom(msg.sender, address(this), assets);
    if (totalShares == 0) {               // only 1000 wei dead shares burn
        if (shares <= DEAD_SHARES) revert ZeroAmount();
        shares -= DEAD_SHARES;
        totalShares += DEAD_SHARES;
    }
    totalShares += shares;
    sharesOf[msg.sender] += shares;
}

function totalAssets() public view returns (uint256) {
    return asset.balanceOf(address(this)) + deployedValue(); // includes pre-existing D
}
```

Source: `waves/wave_63/work/royalbet/evidence/verified_contracts/LiquidityVault1_LiquidityVault.sol` (Etherscan verified source for `0x0f399...` and `0xdfc787...`; same runtime code `0xc106e86d558befa7a07ed786908f3a7445049f5b3f49019fb542500454de9b6b`). Because the vault already has `D = 1.011536248873001299 WPOL` before the first deposit, an attacker deposits tiny `A` (`A >> 1000 wei`), mints `A - 1000` shares against `totalShares = A`, while `totalAssets = D + A`. Withdrawing the shares returns pro-rata `floor((A - 1000) * (D + A) / A)`, capturing essentially all pre-existing `D` for the cost of `1000 wei` dead shares.

This is a direct instance of the first-depositor/donation capture class (U-05/SVC-06) when a vault is initialized empty of shares but already holds tokens. The 1.0115 WPOL appears to be protocol dust/fees sent to the vault (it is the configured `treasury()` of POL MatchExchange and is not assigned any share supply).

## Path / trigger

1. At block 99911101, read `0x4A4E`: `asset()=WPOL`, `totalShares()=0`, `totalAssets()=1,011,536,248,873,001,299`, `available()=1,011,536,248,873,001,299`, `market()=0`, `deployed()=0`, `paused()=false`.
2. Attacker wraps tiny POL into WPOL (e.g. `A = 1,000,000,000,000,000 wei = 0.001 WPOL`) and approves the vault.
3. Call `LiquidityVault.deposit(A)`: mints `shares = A - 1,000`, updates `totalShares += A`, transfers `A` WPOL in.
4. Call `LiquidityVault.withdraw(shares)`: computes `assets = shares * (D + A) / A = 1,012,536,248,871,988,762 wei WPOL` and transfers it to attacker (leaving 1,012,537 wei locked to 1000 dead shares).

## Before / after state (pinned block 99911101)

- **Before:** vault WPOL `1,011,536,248,873,001,299 wei`; `totalShares = 0`; `totalAssets = 1,011,536,248,873,001,299`; `market = 0`; `deployed = 0`; attacker WPOL = 0.
- **After deposit A=1,000,000,000,000,000:** vault WPOL = `1,012,536,248,873,001,299`; `totalShares = 1,000,000,000,000,000`; attacker shares = `999,999,999,999,000`.
- **After withdraw all attacker shares:** attacker payout = `1,012,536,248,871,988,762 wei WPOL`; attacker net profit = `1,011,536,248,871,988,762 wei WPOL`; vault residual = `1,012,537 wei WPOL` locked to 1,000 dead shares; `totalShares` residual = 1,000.

## Economics

- Stolen WPOL: `1.011536248871988762 WPOL`; DefiLlama WPOL price at snapshot `$0.0539646336829733` → **$0.054587** gross.
- Attacker capital: `0.001 WPOL` (`1,000,000,000,000,000 wei`, ~$0.000054), returned in the same tx plus profit; no flash loan needed.
- Gas: deterministic Foundry test uses `390,377` gas including test/wrap overhead; at observed Polygon `eth_gasPrice` 280 gwei, cost = `0.10930556 POL` ≈ **$0.005899**. Net ≈ **+$0.04869** (net positive). Even using the actual deposit+withdraw gas (lower), net remains positive; high gas price >~2.5 Twei would be needed to make it negative at this balance.
- One-shot: after first successful deposit, `totalShares > 0`; a later attacker can no longer exploit the zero-supply branch (remaining dust ~1,012,537 wei is locked to dead shares).

## Verification / reproduction

PoC: `waves/wave_63/work/royalbet/poc/test/RoyalBetVaultExploit.t.sol`  
Run (CI default was attempted; GitHub Actions runs `52595892321` and `52595968469` returned `startup_failure`; local fallback completed):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_63/work/royalbet/poc
POLYGON_RPC=https://polygon.drpc.org forge test --match-test "testExploit|testFuzz" -vvv
POLYGON_RPC=https://polygon.drpc.org forge test --match-test testFuzz_firstDepositorCapturesDonatedWPOL --fuzz-runs 1000 -vv
```

Logs: `waves/wave_63/work/royalbet/evidence/local_forge_poc.log` (2/2 pass; deterministic logs above), `local_forge_fuzz_1000.log` (1,000 fuzz runs passed). Reference state: `work/royalbet/evidence/royalbet_pinned_state_99911101.json`.

## Risks / notes

- **Materiality:** gross extraction is dust-scale (~$0.055); this is a HIGH-confidence code/economics finding but tiny absolute USD value. It remains an unprivileged, net-positive value path belonging to the protocol.
- **Mitigation:** initialize/seed share supply before funding, or make `convertToShares` account for pre-existing `asset.balanceOf(address(this))` when `totalShares == 0` (e.g., mint dead shares for pre-existing balance or require vault balance == 0); pausing vault also stops it, but owner has not paused at snapshot.
- **Other RoyalBet on-chain holdings reviewed:** MatchArena `0xdCBA...` holds `200 POL` for stale Open match id 8; `cancelUnaccepted(8)` refunds only player1 (not extractable by attacker). POL MatchExchange `0xccdf...` holds `59.194422541701766144 WPOL` backing market 8; `settle(8)`/`redeem` pay eligible holders; operator-gated `fill` and owner-only `emergencyVoid`/upgrades are privileged. No other unprivileged drain found.
- **Centralization / off-chain:** all UUPS proxies' owner is single EOA `0x30a47...`; docs describe custodial Solana Telegram-bot private-key storage; Solana manager `6LdMpwd...` is null/0 at current slot, treasury `MoEc...` is a System EOA with 890,880 lamports; no Solana program. These are admin/off-chain trust boundaries, not counted as unprivileged extraction; not claimed safe.
