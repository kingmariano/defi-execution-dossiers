# EX-194 Crack & Stack — allowlisted RewardsCrackAndStack arbitrary-reward drain (Taiko mainnet, chain id 167000)

**Status: NO-GO.** The bug is live and fork-proven at fresh block **15748594** (hash `0xe00bf9c3…550af`, 2026-12-24T19:53:31Z): `CrackAndStackRewards` `0x12689b6d…` still holds **10 TAIKO (10e18) + 650,157,696,790 wei ETH** and `RewardsCrackAndStack` trusts caller-supplied `Job[]`/`Reward[]`. However: (1) **role gate** — only an owner-allowlisted EOA can call; all **100,230 unique allowlisted addresses are EOAs (eth_getCode=0x for every one at pin, scanned 0 errors)** and we hold none; allowlist add is onlyOwner and attacker call reverts; (2) **absolute value is only $0.4565 gross** (10 TAIKO × $0.04555063 = $0.4555 + ETH dust $0.001) < $5 threshold before any gas/exit/bridge cost; net after Taiko gas ≈ **$0.4536** and DEX exit to WETH yields ≈$0.4426; funding/repatriation from Ethereum L1 via official bridge costs more than the gross. No size can exceed this (contract holds only this). Do not attempt without an allowlisted key; even then value is sub-$5.

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.** Default mode is `--preflight` read-only or forge simulation without `--broadcast`; broadcast requires explicit env confirmation and NO-GO override.

## Addresses & live state (Taiko Alethia, chain id 167000, pinned block 15748594)

| Role | Address / value |
|---|---|
| CrackAndStackRewards (non-proxy Ownable, code 5540 B, keccak `0x573649da24e2db32c758abffdb62dbbaeb0de43ede3f2a1878583c2c2c3df0c2`) | `0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1` |
| TAIKO token (18 dp) | `0xA9d23408b9bA935c230493c40C73824Df71A0975` |
| Owner/deployer EOA | `0x199354726C0B781FF04AB8f0Bc9E3632794F1999` |
| Allowlisted test EOA (sample) | `0xe8173A65EA3e407dac743424016bEdc2CD6cA722` (allowed=true, code=0) |
| Rewards live balances | ETH `650157696790` wei; TAIKO `10000000000000000000` wei |
| Allowlist | 55 `bulkAllowAndDisallowAccount` txs (all allow=true): 108,230 entries, **100,230 unique addresses**; all code=0 at pin; sampled 11 allowed=true, nonce 34–184 |
| Gas / price | Taiko gasPrice/baseFee 10,000,000 wei (0.01 gwei); TAIKO $0.04555063 (CoinGecko; DefiLlama $0.045458; Ritsu pool spot $0.04441); ETH $1536.23515743 (Chainlink) |
| Exit | Ritsu WETH/TAIKO pool `0x3bebd0720f857def80af8dd44b5970a3749743bc`: 0.713357559774806513 WETH / 24,677.885102889162435083 TAIKO (~$2,188 TVL); 10 TAIKO -> ~0.0002881 WETH (~$0.4426 with 0.3% fee, $0.4395 at 1%) |
| Exploit call | gas 189,318 (dossier) / 222,549 wrapper (fresh fork); 189,318 × 10,000,000 wei = 0.00000189318 ETH = $0.002908 |

Explorer links:
- Rewards: https://taikoscan.io/address/0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1
- TAIKO: https://taikoscan.io/address/0xA9d23408b9bA935c230493c40C73824Df71A0975
- Ritsu pool: https://taikoscan.io/address/0x3bebd0720f857def80af8dd44b5970a3749743bc
- L1 Taiko Bridge: https://etherscan.io/address/0xd60247c6848B7Ca29eDdF63AA924E53dB6Ddd8EC
- L2 Taiko Bridge: https://taikoscan.io/address/0x1670000000000000000000000000000000000001

## Files

| File | Purpose |
|---|---|
| `script/CrackStack.s.sol` | Foundry script reading `PRIVATE_KEY`; aborts unless signer is allowlisted, chain id 167000, codehash match, topic/id unused, balances match dossier state; sends entire TAIKO+ETH balance to signer |
| `submit.sh` | Guarded runner: preflight (read-only, no key), default dry-run (forge simulation), broadcast requiring `CONFIRM_BROADCAST=YES_EX194` + `CONFIRM_NO_GO_OVERRIDE=YES`; pre-checks codehash, balances, signer allowlist |
| `run.sh` | Thin wrapper to `submit.sh` |
| `foundry.toml` | solc 0.8.20, paris, no libs |
| `unsigned_tx.json` | Unsigned legacy tx template calling RewardsCrackAndStack with full 10 TAIKO + 650157696790 wei ETH reward to placeholder receiver |

## Exact commands

```bash
cd execution-campaign/reports/EX-194-crack-and-stack-allowlisted-rewards-drain/broadcast

# 1) Read-only preflight (no key; verifies chain, codehash, balances, owner)
RPC_URL=https://rpc.taiko.xyz ./run.sh --preflight

# 2) Default dry-run simulation (needs an allowlisted PRIVATE_KEY in env; script aborts "signer is NOT in allowlist" for ordinary keys — expected NO-GO)
RPC_URL=<taiko-rpc> PRIVATE_KEY=<env-only> ./run.sh --dry-run

# 3) Broadcast (EXPLICIT NO-GO OVERRIDE; only for diagnostic replay with an allowlisted EOA key you legitimately control)
RPC_URL=<trusted-taiko-rpc> PRIVATE_KEY=<env-only-allowlisted-EOA> \
  CONFIRM_BROADCAST=YES_EX194 CONFIRM_NO_GO_OVERRIDE=YES \
  ./run.sh --broadcast
```

Env vars (names only): `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_EX194`, `CONFIRM_NO_GO_OVERRIDE=YES`. Keys are never printed or written; URLs are scrubbed from forge output.

## Expected output / abort conditions

- Preflight prints `chain=167000 block=... codehash=0x573649da... rewards_ETH_wei=650157696790 rewards_TAIKO_wei=10000000000000000000 owner=0x199354...`; aborts on chain mismatch, codehash change (upgrade/redeploy), zero ETH/TAIKO (already drained).
- Dry-run/broadcast aborts if: signer not allowlisted (`allowedAccounts=false`), code length != 5540 or codehash changed, `hasSentReward(777001,777002)` already true, TAIKO >10e18 or ETH >650157696790 (unexpected state/dossier drift), zero balances, recipient did not receive assets, residual >0, or broadcast env gates missing.
- Rollback/exit plan: single atomic tx; any revert leaves Rewards untouched and loses only gas (~$0.003). If it succeeds, funds go directly to the signer; no second step needed. If TAIKO needs exit, swap on Ritsu WETH/TAIKO pool (~0.000288 WETH for 10 TAIKO) or deposit to a CEX supporting TAIKO (min/fee UNVERIFIED; likely uneconomic at 10 TAIKO). No lock/maturity.

## Private mempool / ordering (Taiko)

- Taiko has a **public L2 mempool** via public RPCs and based preconfirmations; **no Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay endpoint exists on Taiko**. Mitigation: single atomic tx directly to Rewards, submit via trusted/own Taiko RPC or preconfer RPC, no split/approval steps; low-profile key. Copycat analysis: calldata is visible; only another allowlisted EOA (100,230 EOAs, all code=0) can replicate it, and it drains full Rewards atomically in one tx. A copycat/validator can at worst cause your tx to revert (lose ~$0.003 gas) or censor/delay; no principal at risk (msg.value=0). There is no permissionless contract allowlisted to route through (all allowlisted addresses code=0).
