# EX-77 broadcast package — Chisino JIT pUSD yield reward capture (MegaETH mainnet)

> **Verdict: NO-GO (`no_go`) at live pin block 35,105,418.** The bug path is live and was
> proven at historical block 33,181,738 (real Aave V3 flashloan net +129.891530 USDm), but at
> live state `pendingYieldAssets = 3.470049 pUSD` versus flashloan break-even **13.732339 pUSD**
> (and $500-budget direct-capital break-even 25.026417 pUSD). Best $500 direct net is
> **−2.584 pUSD**; optimal Aave flashloan (765.41 USDm) nets **−2.817 pUSD** before gas;
> unbounded own-capital asymptote is −1.265 pUSD. The script guard **reverts** until live
> pending yield clears threshold. **Do not broadcast now.** Complete package is retained for
> reproducible guarded execution once yield accrues (~65.4 days at measured 0.15683908 pUSD/day;
> projected 2027-02-25T11:42:31Z break-even, 2027-05-25T01:56:13Z for $5 net).

## Addresses (MegaETH mainnet, chain ID 4326)

| Role | Address |
|---|---|
| pUSD receipt token (StableYieldWrapper) | `0x4fd02a1A80923cE1D7E70A8719421431Ea286941` |
| Aave yield adapter | `0x99B09549CA6e0F082E449D341111290e50F5cdB2` |
| YieldController / GameRewardsController | `0xe44ea66B1e1B60aeCb892384C632f407558f21AD` |
| ScratchGame (`play()`, 3 pUSD ticket) | `0xe237cbd7a4A758250b0906EBf2BaBa8CDd88B7C6` |
| FeeDistributor / Rewarder (`claim`) | `0x30995ba1eFfEFd23d29d8D97410A0d4be080657b` |
| Aave V3 Pool (USDm flashloan, 5 bps) | `0x7e324AbC5De01d112AfC03a584966ff199741C28` |
| USDm (MegaUSD, 18 dp) | `0xFAfDdbb3FC7688494971a79cc65DCa3EF82079E7` |
| aMegUSDm (aToken; holds 2,447,608.75 USDm) | `0x5dF82810CB4B8f3e0Da3c031cCc9208ee9cF9500` |
| TicketClaimVault / ScratchPrizePool / FeePool | `0x0C2336821E0769AD3e12Bb306992637197791589` / `0xbc8582eb31fFd0202d241620c967f5914388888a` / `0xB332b6D3579C24C1F1A789Bc232e135Dd1F4Bf0c` |
| Protocol owner Safe (2/5) | `0x7ACFFA20dc59b17aDa1fb90952dD3Ae361E32726` |
| Ethereum L1StandardBridge (ETH -> MegaETH) | `0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75` (Ethereum mainnet) |
| MegaETH L2StandardBridge (withdraw) | `0x4200000000000000000000000000000000000010` (MegaETH) |

Explorers: MegaETH Blockscout `https://megaeth.blockscout.com/address/<ADDRESS>`; L1 bridge
`https://etherscan.io/address/0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75`.
Bridge routes: official Rabbithole `https://rabbithole.megaeth.com/bridge` (USDm Bridge
USDC->USDm 1:1; LI.FI/Aori intent swaps) and `https://bridge.megaeth.com` (Superbridge).

## Files

- `script/Ex77Borrower.sol` — atomic Aave V3 USDm flashloan borrower; deposit→approve game 3→
  `play()`→`rewarder.claim`→`withdraw`→approve Aave repayment; no constructor args/keys.
- `script/Ex77Attack.s.sol` — no-dependency Foundry script reading env only; checks chain 4326,
  6 code hashes, pUSD paused/migration/exclusions, cooldown, computes exact optimal flash amount
  and expected net; `EX77_PREFLIGHT_ONLY=1` (default) is read-only; `DRY_RUN=0` simulates
  attack; `--broadcast` path uses `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`; hard guard
  reverts unless `pending >= EX77_MIN_PENDING_YIELD` and `expectedNet >= EX77_MIN_NET_USDM`.
- `run.sh` — preflight + chain-id/codehash checks + dry-run default + confirm gates.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX77`.
- `unsigned_tx.json` — unsigned deploy bytecode + example `attackFlash(uint256)` calldata.
- `test/Ex77Fork.t.sol` — live negative controls, historical positive control, future warp gate.
- `foundry.toml`.

## Environment variables (names only)

```
RPC_URL                # required MegaETH mainnet RPC (chain id 4326); no key-bearing URL in files
FORK_RPC_URL           # only for `forge test` fork tests (default to RPC_URL)
LIVE_BLOCK             # only for `forge test` (use 35105418 pinned block)
PRIVATE_KEY            # broadcast / optional dry-run signer; never store in files or logs
CONFIRM_BROADCAST      # must equal YES_BROADCAST_EX77 for --broadcast
ACKNOWLEDGE_NO_GO      # must equal YES_I_UNDERSTAND_EX77_LIVE_NO_GO while live state is NO-GO
EX77_MIN_PENDING_YIELD # optional uint default 13735000000000000000 (13.735 pUSD guard)
EX77_MIN_NET_USDM      # optional uint default 5 (USDM net guard)
EX77_FLASH_AMOUNT      # optional override flash amount wei; default computed optimum
EX77_PREFLIGHT_ONLY    # default 1 for run.sh dry-run; set 0 only for simulation/broadcast
DRY_RUN                # default 1; broadcast sets 0
```

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Default dry-run (read-only preflight + forge script preflight; sends nothing)
export RPC_URL="https://mainnet.megaeth.com/rpc"   # or own MegaETH RPC; chain id 4326
./run.sh --dry-run

# 2. Full local fork tests (negative controls + historical proof + future warp; no key/broadcast)
FORK_RPC_URL="$RPC_URL" LIVE_BLOCK=35105418 forge test --match-path test/Ex77Fork.t.sol -vv

# 3. Guard-revert demonstration at live state (expected revert; no key)
DRY_RUN=0 EX77_PREFLIGHT_ONLY=0 forge script script/Ex77Attack.s.sol:Ex77Attack --rpc-url "$RPC_URL" -vvv
# expected: Revert: EX77 NO-GO: pending yield below break-even guard

# 4. Broadcast — NO-GO NOW / GUARDED. Only after live pending clears threshold and re-preflight:
export PRIVATE_KEY="0x..."                         # locally in shell only; never in a file
export CONFIRM_BROADCAST="YES_BROADCAST_EX77"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_EX77_LIVE_NO_GO"
./run.sh --broadcast
```

Expected live dry-run output (at block ~35,106,xxx):
```
EX-77 preflight
  chain_id=4326 block=35106xxx timestamp=1797903xxx
  pUSD=0x4fd02a1A80923cE1D7E70A8719421431Ea286941 pendingYieldAssets=3472... eligibleSupply=1575331611187781722905
  lastHarvest=1795978750 cooldown=3600 paused=false migrationPending=false
  aave_usdm_liquidity=2447608754902515265944208
  economic guard: default MIN_PENDING_YIELD=13735000000000000000 (~13.735 pUSD flashloan break-even); MIN_NET_USDM=5
  NO-GO at current state: pending yield is ~3.47 pUSD, below flashloan break-even; any attack loses USDm.
  mode=DRY_RUN (no signing, no broadcast)
Script ran successfully.
DRY-RUN complete. No transaction broadcast.
```
With `DRY_RUN=0 EX77_PREFLIGHT_ONLY=0` at live state the script reverts
`EX77 NO-GO: pending yield below break-even guard` (evidence `../evidence/broadcast_guard_revert.log`).

## Preflight checks and abort conditions

1. `RPC_URL` missing or `cast chain-id != 4326`.
2. Any code hash mismatch: pUSD `0xa2d0...4be8`, adapter `0x062c...6c85`, controller
   `0x8dced6...6397`, game `0xd549...2677`, rewarder `0xcc7d...3559`, Aave pool `0xd71f...c0fc`.
3. `pUSD.isEffectivelyPaused() == true` or `migrationPending() == true`; exclusion config changed.
4. `block.timestamp < lastHarvest + harvestCooldown`.
5. `pendingYieldAssets < EX77_MIN_PENDING_YIELD` (default 13.735 pUSD) or computed
   `expectedNet < EX77_MIN_NET_USDM * 1e18` (default 5 USDm). **This aborts now.**
6. Flash amount `<= 3e18` or `>= aToken USDm liquidity`; `PRIVATE_KEY` missing for broadcast;
   `CONFIRM_BROADCAST != YES_BROADCAST_EX77`; `ACKNOWLEDGE_NO_GO` missing while NO-GO.

## Private mempool / MEV route (MegaETH)

MegaETH is an OP Stack EVM L2 with a **single centralized sequencer and no public mempool**;
there is no documented Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan endpoint.
Transactions go to RPC endpoints and are forwarded to the sequencer's private mempool, ordered
by the sequencer (priority fee). Submit the single atomic attack tx directly to the official
sequencer RPC (`RPC_URL`) or a low-latency/own node; never split the attack across public
transactions. The sequencer and RPC operator see pending txs; no private bundle guarantee.
Copycats can race `play()` once pending yield crosses threshold (harvest resets the bucket);
mitigate with atomic single tx, preflight, low-latency RPC, and no advance disclosure. At live
state there is no profit to front-run.

## Cross-chain funding / repatriation / rollback

- **ETH -> MegaETH:** canonical OP Stack L1StandardBridge `0x0CA3...a2eE75` native ETH deposit
  (plain transfer or `depositETH(uint32,bytes)`), L1 gas only, ~1-2 min, no protocol minimum;
  fallbacks Rabbithole LI.FI/Aori, Across, Stargate, deBridge, Portal/Wormhole, Relay (quotes
  UNVERIFIED; LI.FI 429). Gas token is native ETH.
- **MegaETH -> ETH:** canonical L2StandardBridge `0x4200...0010`, 7-day nominal OP Stack
  challenge + L1 prove/finalize gas; fast LI.FI/Aori/Rabbithole/Relay/deBridge/Across
  fallbacks (quotes UNVERIFIED). Profit USDm swap to USDC/ETH via Rabbithole USDm Bridge
  (USDC->USDm 1:1 per docs; reverse UNVERIFIED)/DEX/LI.FI; fallback hold USDm.
- **Rollback:** `attackFlash` is one atomic tx inside Aave callback; any failure reverts the
  flashloan and loses only gas. If the deployed `Ex77Borrower` remains after a failed attack,
  it holds no funds. If a future successful attack leaves USDm in the borrower, add/call a
  sweep before real use (current package is a guarded NO-GO template; `lastProfit` records it).
