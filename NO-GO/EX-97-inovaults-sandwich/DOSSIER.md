# InoVaults — permissionless ticket-capital swap sandwich (missing min-out)

**Verdict:** EXTRACTABLE (HIGH)
**Target:** InoVaults (queue rank 906, Gaming / `nft-gaming`, Cronos chainId 25; auxiliary Oasis Sapphire lock chainId 23294)
**Agent:** wave 19, agent 3
**Dossier slug:** `inovaults-sandwich` (no EX number assigned here; parent assigns EX IDs from EX-01)

## 1. Protocol and relevant addresses (Cronos)

| Role | Address |
|---|---|
| Game proxy (`NftGame`/`VaultGame`) | `0x750DFB2EE21e9cEb361fdb7bAe2C74AD8D427a51` (impl `0x1c6d6f18eb34ae3868b5730ed31475513ed8e953`) |
| Round vault proxy (`NftRoundVault`) | `0x0F7AA5b029d86596f44875F98EfD9713F9C377B4` (impl `0x8D64831e93915eD53D87ef859892284AFBf942F9` at block 105,998,125; current `0x8D64...`) |
| Ticket escrow proxy | `0x4253fbD3c0DbdaD1919F1aAA8e69F63E8A9DeaFa` (impl `0x77b1c3A0a4736e0bE626531eeB6e7cD87cECce30`) |
| Market proxy (`NftMarket`) | `0x681CbdC19d25705A03E71D431CC47693c69f0299` (impl `0x36EFd0ade5d76D86639D25667749623AF0C2866D`) |
| Adapter at historical proof block | `0x53776dDCADc2c15B8d030fa1d8371cc967938bF8` (`InoSwapFallbackAdapter`) |
| Adapter at recent proof block/current | `0x5FE01caeE2389c9D71ee0F7b26a938167cf21bd4` (`InoSwapPoolAdapter`; BASE `0x53776...`) |
| USDC (native) | `0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D` |
| XTC | `0xe45Fe733bC8617FA6Dac8437Fc44B5ffFA949991` |
| CANDY | `0x06C04B0AD236e7Ca3B3189b1d049FE80109C7977` |
| VVS V2 XTC/WCRO pair | `0x847FAe87E6Ac4337CDDA36d0864Db2e6F4f0b1F8` |
| VVS V2 CANDY/WCRO pair | `0x56E0eBFAcAa3A4b627cA1a5EaC888a4d8B03181b` |
| Stock payout | `0x5c351ec169f98beED8fb2913Cf4Cca110d332383` |

## 2. Bug

`NftMarketStockUpgradeable._atMarket()` uses `marketFloorBps` as the **only** slippage floor for market swaps. On-chain `marketFloorBps() == 0` (verified at block 105,998,125, block 112,984,658 and current block 113,616,595), so `minimum` becomes `1` and `ADAPTER.swapExactIn(..., minOut = 1, ...)` executes the route at whatever manipulated spot price exists:

```solidity
uint256 bps = marketFloorBps;
if (bps != 0) { try this.quote(input, output, amount) returns (uint256 expected) { minimum = expected * bps / 10000; } catch {} }
if (minimum == 0) minimum = 1;
...
ADAPTER.swapExactIn(input, output, amount, minimum, recipient, block.timestamp, data);
```

`NftMarketStockUpgradeable._execute()` overrides the base `NftMarketUpgradeable._execute()` 2% TWAP floor and calls `_atMarket()` directly. `NftVaultInvest.trySwap()` checks `market.quote(input, output, amount)` only to reject dust before calling `market.convert()`, but it never passes the quote/minimum to `convert()`. Therefore every market swap made by the vault has min-out = 1.

The stock branch is also bypassable permissionlessly: `_referenceInPlace()` calls `guardedQuote()` -> `ReferencePriceGuard.check()`, which reverts if any reference V2 pair's spot differs from its 2-hour TWAP by more than 2%. An attacker front-running a swap through the thin reference pair makes `_referenceInPlace()` return 0, so the vault is forced from the stock onto `_atMarket()`.

The victim trigger is permissionless and atomic:
`NftGameUpgradeable.processValidated(round, through)` (any caller) -> `NftTicketEscrow.releaseValidated` -> `NftRoundVault.fundTickets` -> `_invest` -> `NftVaultInvest.invest` -> `NftMarket.convert` -> `NftMarketStockUpgradeable._execute` -> `_atMarket` with `minOut = 1` -> VVS swap.

## 3. Exploit path

1. A player buys tickets for a round. The game records tries and funds the escrow; the lock later answers via `submitCheckpoint` (or the pending prefix already exists between checkpoint and `processValidated`).
2. Attacker front-runs: swaps input USDC -> prize token through the same market route (the adapters' `swapExactIn` is permissionless; input is supplied to the adapter and unused input is returned). The front-run displaces the reference pair spot >2% from TWAP.
3. Attacker calls `GAME.processValidated(round, through)` (or sandwiches the pending transaction). `NftMarketStockUpgradeable._referenceInPlace` returns 0 because the spot guard fails; `_atMarket` executes the vault's USDC -> token swap at the manipulated price with `minOut = 1`.
4. Attacker back-runs: sells the token bought in step 2 back to USDC through the reverse route, capturing the vault's price impact.

## 4. Before / after state and economics (deployed-code fork PoCs)

### Historical proof — block 105,998,125 (pending round 5, through 424)

State before (`eth_call` at block 105,998,125):
- `TICKET_ESCROW.rounds(5)` = `lastSeq=424`, `validated=374`, `cash=149,000,000` (149 USDC), `closed=false`.
- `marketFloorBps() = 0`; `ADAPTER = 0x53776d...`; `stockOf(XTC) = 3,735,286,277,115,585,206,721,370`.
- `processValidated(5, 424)` was the real tx `0x146059c402427e5cda137ec425bffa7f0b22ea28cf8351310ba2c4304e97eb7d` at block 105,998,126 (gas used 3,296,527; gas price 378.75 gwei; fee 1.24855960125 CRO; exchange rate $0.03225159/CRO => $0.0403).

Attack (`test_sandwich_processValidated_round5`, fork at 105,998,125):
- Attacker starts with **80.000000 USDC**.
- Front-run 80 USDC -> XTC via route: received `574,630,351,166,290,463,491,976` wei XTC.
- Call `processValidated(5, 424)`: vault invested the 140 USDC ticket batch (80% current = 112 USDC, 10% next = 14 USDC).
- `stockOf(XTC)` before = `3,735,286,277,115,585,206,721,370`; after = identical (`stockUsed = 0`). The stock branch was bypassed and the market route used.
- Back-run all XTC -> USDC: final **86.059579 USDC**.
- **Profit = 6.059579 USDC** before gas; gas for the attack (~5M gas total at 378.75 gwei ≈ 1.89 CRO ≈ $0.061) => **net ≈ +6.00 USDC**.
- Control (`test_control_no_processValidated`, no victim `processValidated`): same front-run/back-run yields **79.452920 USDC**, i.e. a 0.547080 USDC loss. The profit therefore comes from the vault's forced swap, not from the attacker's own round-trip.
- Front-run size sweep (20, 40, 60, 80, 100, 150, 200, 300, 500, 800 USDC) is profitable at every tested size: 20 USDC gives 0.071700 USDC (stock partially used), 40 USDC gives 3.082398 USDC and fully bypasses stock, 80 USDC gives 6.059579 USDC, and 800 USDC gives 45.007296 USDC. Larger front-runs also displace the V3 USDC/WCRO leg and increase the victim's loss.

### Recent proof — block 112,984,658 (pending round 15, through 24; current adapter 0x5FE01...)

State before: `TICKET_ESCROW.rounds(15)` = `lastSeq=24`, `validated=19`, `cash=18,400,000` (18.4 USDC), `closed=false`; `marketFloorBps()=0`; `ADAPTER=0x5FE01...`; `stockOf(CANDY)=470,820,033,268,110,440,321,699`.
- Front-run **20 USDC** -> CANDY; call `processValidated(15, 24)`; back-run CANDY -> USDC.
- `stockOf(CANDY)` before = after (stock bypassed).
- Final USDC = **22.798779** vs 20.000000 input => **profit 2.798779 USDC** before gas (net ≈ +2.74 USDC after ~$0.05 gas).
- The real pending `processValidated(15, 24)` tx was `0x4a9adf93616b0a054daf88e19a81e5284a773862567fb95bd41475d38b7d6c21` at block 112,984,700; the fork block 112,984,658 is after the checkpoint at block 112,984,657 and before that call, so the pending authenticated prefix and current adapter are both real.

### Current configuration (block 113,616,595)

- `NftMarket.marketFloorBps() = 0`; `ADAPTER = 0x5FE01caeE2389c9D71ee0F7b26a938167cf21bd4`; `stockPaused = false`; `stockOf(XTC)=1,909,931.923303277276487604`, `stockOf(INO)=6,899,084.718406275137494985`, `stockOf(CANDY)=386,075.894030954402537349`.
- The vulnerable implementation `0x36EFd0...` and the zero floor are live. No pending validated prefix exists at the current block (round 15 validated=last=25; round 14 validated=last=11), so extraction is **timing-gated**: it requires a pending authenticated prefix, which exists after every ticket batch and lock checkpoint until someone calls `processValidated`. The attacker can also sandwich the pending `processValidated` transaction directly.

## 5. PoC files and reproduction

Harness (Foundry, read-only fork tests; no broadcasts, no keys):
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/inovaults/fuzz/test/InoVaultsSandwich.t.sol`
  - `test_sandwich_processValidated_round5` (fork `https://cronos.drpc.org` block `105998125`, historical proof, 80 USDC -> 86.059579 USDC).
  - `test_control_no_processValidated` (control loss 79.452920 USDC).
  - `test_frontIn_sweep` (profit curve 20..800 USDC).
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/inovaults/fuzz/test/InoVaultsSandwichRecent.t.sol`
  - `test_sandwich_recent_round15` (fork block `112984658`, current adapter `0x5FE01...`, 20 USDC -> 22.798779 USDC).
- Logs: `fuzz/test_sweep.log`, `fuzz/test_recent.log`, `fuzz/control.log`.

Reproduce:
```
cd research/campaigns/remaining-defi-categories/waves/wave_19/work/inovaults/fuzz
forge test --match-path test/InoVaultsSandwich.t.sol -vv
forge test --match-path test/InoVaultsSandwichRecent.t.sol -vv
```
Note: archive `eth_call` on `https://cronos.drpc.org` is required for the historical blocks; `evm.cronos.org` currently returns 429/Cloudflare 1015. The fork tests execute the deployed bytecode at the pinned blocks (no source reimplementation).

## 6. Risks / conditions

- **Timing/MEV gate:** requires a pending authenticated ticket prefix (`answeredUpTo >= through > validated`, `validated < lastSeq` in `NftTicketEscrow`). Trigger: after any ticket purchase and lock checkpoint, before `processValidated`. If there is no pending prefix, no extraction is possible.
- **Capital:** 20–80 USDC own capital is sufficient; no flash loan needed; capital is locked only for one transaction. Gas on Cronos at the proof block is ~$0.05–0.06 per attack.
- **Stock bypass:** front-run must displace at least one reference V2 pair >2% from TWAP to make `_referenceInPlace` fail; a 20 USDC CANDY trade on the ~$265 CANDY/WCRO pool or 40+ USDC on the ~$3.7k XTC/WCRO pool achieves this. If stock is already empty/insufficient, the market path is used even without bypass.
- **Mitigation:** set `marketFloorBps` (e.g., 9800) or make `_atMarket` enforce a TWAP minimum; pass the pre-swap `expected` min-out from `NftVaultInvest.trySwap` into `market.convert`; do not allow stock bypass on a manipulated reference pair; consider making `processValidated` atomic with checkpoint or private/keeper-restricted.
- **Related family (audited):** lineage found the same deployer created a USD badge-rewards family (`UsdRewardLedger 0x4caB32...`, three `UsdRewardCustody` reserves `0x7ba831...`/`0xab40d2...`/`0xeC3a7c...`, `UsdRewardsControllerProxy 0x89e1e1...` / impl `0x01A8A0...`). It holds ~$838 of CANDY/INO/XTC reserves (liabilities ~$10.8) and was audited: controller is initialized (governance Safe), prices are stale (claims blocked), only governance/ledger/manager roles can move funds, and claim/eligibility paths require authority signatures bound to account/epoch/nonce; no unprivileged extraction found.

## 7. Affected class IDs

U-04 (exit/claim/min-out), U-06 (oracle/price manipulation), U-07 (JIT/sandwich), U-09 (ordering/permissionless call), NFT-05 (vault/strategy share & floor oracle manipulation), NFT-07 (game/score trust boundary not used here), FARM-14/FARM-09 analogues for manipulable swap valuation. Primary: **U-04 + U-06 + U-07 / NFT-05**.
