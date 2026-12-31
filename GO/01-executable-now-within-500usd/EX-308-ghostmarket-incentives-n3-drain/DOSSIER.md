# GhostMarket — unauthenticated `nep17Transfer` on NEO N3 Incentives drains the contract's GM incentive pool (`ghostmarket-incentives-n3-drain`)

- **Protocol:** GhostMarket (cross-chain NFT marketplace; primary DefiLlama chain NEO, category `NFT Marketplace`, track `nft-gaming`)
- **Target:** `ghostmarket` (queue rank 2041, wave 41, agent 22)
- **Verdict / confidence:** `EXTRACTABLE` / `HIGH`
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **Pinned chain state:** NEO N3 mainnet height **16,088,519**, block hash `0x3b6eca79cb012ecc9d8d57f9c9cc71df8704a7d8885031e060a0208f6924ba5f` (seed1/seed2.neo.org agreed for all calls below; `isPaused() = false`)

## Addresses

| Role | Address / script hash | Notes |
|---|---|---|
| **Vulnerable GhostMarket Incentives contract** | `0x77ea91034026654ba85ab0042dcc43b91ac6e442` (`NS1fquHEXyfBHWAEHmnuyupTy6y3GxqPGx`) | N3 contract, manifest name `GhostMarket Incentives contract`, compiler `Neo.Compiler.CSharp 3.7.4`, update counter 5, author Mathias Enzensberger / Vincent Geneste. Listed in GhostMarket SDK `N3_MAINNET_ADDRESSES.INCENTIVES` and docs. |
| GM NEP-17 token (drained asset) | `0x9b049f1283515eef1d3f6ac610e1595ed25ca3e9` | `GhostMarketToken` NEP-17, 8 decimals, supply 100,000,000 GM, same address as DefiLlama adapter token. |
| GhostMarket Exchange (N3) | `0xcc638d55d99fc81295daccbaf722b84f179fb9c4` | Listed in SDK/docs; holds 53.55 GM + 10,269.96 FLM (separate N3 trading contract; checked and not the drain path). |
| GhostMarket GFUND (N3) | `0xb91888ba149f267ad91817822bf2adaa0e3aa697` | NEP-17 staking-share token; holds 7,426,163.22 GM; `withdraw` currently reverts on BANK minting-reward claim (see secondary notes). |
| GhostMarket GBANK (N3) | `0xb938375178f780e6f38937a7b5d35fc3bbcf9e7c` | Holds 33,625.43 GM; `claimMintingRewards` is gated to the GFUND calling script. |
| N3 LP staking (external Flamingo official Staking) | `0xd1a9f78e1940f6322fef4df2340a963a9ec46f63` | SDK `LP_STAKING`; holds 152,571.50 of 153,636.33 FLM-GM LP plus other Flamingo pool LP tokens. Audited Flamingo `Staking.cs` behaviour; not target-owned, recorded as external dependency. |
| Flamingo FLM-GM LP pair | `0xf23221a92c29beffbea6e46c681c8380d9794579` | `getToken0=GM`, `getToken1=FLM`; reserves 55,193.5679644 GM / 488,278.96783214 FLM at pinned state (use for exit economics). |

Full cross-chain address/lineage evidence for the target is in `research/campaigns/remaining-defi-categories/addresses/ghostmarket.json`, `.../waves/wave_41/work/ghostmarket/evidence/`, and the target result JSON.

## Root cause

The deployed Dora/Neo N3 contract `GhostMarket Incentives contract` (`0x77ea9103…`) exposes a public, non-safe NEP-17 forwarding helper:

```csharp
// decompiled from deployed NEF (checksum verified against RPC getcontractstate)
fn nep17Transfer(baseScriptHash: hash160, from: hash160, to: hash160,
                 amount: int, data: any) -> bool {
    return Contract.Call(baseScriptHash, "transfer", CallFlags.All,
                         [from, to, amount, data]);
}
```

There is **no caller authentication, witness check, `from` allow-list, or contract-whitelist** on `nep17Transfer`. It is intended as an internal helper (or a leftover admin primitive), but the manifest marks it non-`safe` and it is directly callable by any transaction.

When the target token is GM (`GhostMarketToken.transfer(from, to, amount, data)`), the call executes with `Runtime.CallingScriptHash == 0x77ea9103…` (the Incentives contract). Neo's `Runtime.CheckWitness(from)` returns true for the current calling script hash; therefore passing `from = 0x77ea9103…` (the Incentives contract itself) satisfies the GM token's witness check and transfers the contract's entire GM balance to the attacker-supplied `to`.

The same bug transfers any other NEP-17 token held by the Incentives contract (currently only GM is held). It is not a model-only observation: the contract's NEF was fetched from mainnet RPC, its checksum verified, decompiled, and the exact call was simulated on the deployed contract with Neo N3 `invokefunction` (read-only; no key or broadcast).

## Exploit path

1. Attacker signs one NEO N3 transaction invoking `INCENTIVES.nep17Transfer`:
   - `baseScriptHash = 0x9b049f1283515eef1d3f6ac610e1595ed25ca3e9` (GM)
   - `from = 0x77ea91034026654ba85ab0042dcc43b91ac6e442` (the Incentives contract itself)
   - `to = attacker address`
   - `amount = 150427956327` (full GM balance, 1,504.27956327 GM)
   - `data = ""`
2. `Incentives.nep17Transfer` calls `GM.transfer(from=Incentives, to=attacker, amount=150427956327, data="")` via `Contract.Call` with `CallFlags.All`.
3. Inside GM, `CheckWitness(Incentives)` passes because the calling script hash is the Incentives contract; GM debits `Incentives` and credits `attacker`, emitting `Transfer(Incentives, attacker, 150427956327)`.
4. Attacker swaps the 1,504.27956327 GM into FLM on the Flamingo FLM-GM pair (`0xf23221a9…`) and/or sells FLM for GAS/USD.

## Before / after state (pinned at N3 height 16,088,519)

| State | Before | After (simulated) |
|---|---:|---:|
| Incentives GM balance (`GM.balanceOf(0x77ea9103…)`) | 150,427,956,327 raw = **1,504.27956327 GM** | 0 |
| Attacker GM balance | 0 | 150,427,956,327 raw = 1,504.27956327 GM |
| Incentives `isPaused()` | false | false |
| N3 GM `Transfer` event in simulation | — | `from = 0x77ea9103…`, `to = 0x1122…3344`, `amount = 150427956327` |

The simulation response (read-only `invokefunction`) returned `state: HALT`, `stack: [Boolean true]`, with the above `Transfer` notification. Full raw request/response is saved at `research/campaigns/remaining-defi-categories/waves/wave_41/work/ghostmarket/evidence/n3_incentives_drain_repro_output.json`.

## Economics (net positive)

- Flamingo FLM-GM pair reserves at the pinned state: **55,193.5679644 GM** and **488,278.96783214 FLM** (`getReserve0/getReserve1` on `0xf23221a9…`), implying GM ≈ **8.846664 FLM/GM**.
- CoinGecko spot price at 2026-12-28: **FLM = $0.00053932**; direct value of 1,504.27956327 GM ≈ **$7.18**.
- Selling the full amount into the existing FLM/GM pair (constant product, before fee): `488,278.9678 * 1504.2796 / (55,193.5679 + 1504.2796) = 12,954.78 FLM ≈ $6.99`; at 0.3% swap fee ≈ **$6.96**.
- N3 system fee from the simulation: `gasconsumed = 166,781` (≈0.00166781 GAS) × GAS price $0.838764 = **≈$0.0014**. No capital, flash fee, slippage on entry, or lockup is required.
- **Net attacker profit:** ≈ **$6.95–$7.18** per transaction; positive by ~5,000× gas cost. (The same call can be repeated for any future incentive balance.)

## PoC and reproduction

- Reproduction script: `research/campaigns/remaining-defi-categories/waves/wave_41/work/ghostmarket/poc/n3_incentives_drain_repro.py`
- Captured output: `research/campaigns/remaining-defi-categories/waves/wave_41/work/ghostmarket/evidence/n3_incentives_drain_repro_output.json`
- Decompiled bytecode / manifest / NEF: `.../work/ghostmarket/evidence/decompiled_INCENTIVES.txt`, `manifest_INCENTIVES.json`, `nef_INCENTIVES.json`, `INCentives.nef`, `n3_contracts.json`, `n3_state_full.json`
- Reproduction (read-only; no broadcast):
  ```bash
  python3 research/campaigns/remaining-defi-categories/waves/wave_41/work/ghostmarket/poc/n3_incentives_drain_repro.py
  ```
  It performs `getblockcount/getblockhash`, `getnep17balances`, `isPaused`, and the full-balance `invokefunction` simulation and prints the HALT/Transfer evidence.
- The decompiler (`neo-decompiler-js` 2.1.4) parsed the deployed NEF after verifying its NEF checksum against the on-chain `getcontractstate` checksum; the decompiled `nep17Transfer` is also visible in `.../evidence/decompiled_INCENTIVES.txt`.

## Risks / impact

- Any unprivileged account drains the full NEP-17 incentive balance of the GhostMarket Incentives contract (`150,427,956,327` GM at the pinned block); beneficiaries with pending incentives can no longer be paid, and the GM exits to the attacker.
- The same primitive can move any other NEP-17 token accidentally sent/held by the Incentives contract.
- No privileged role, victim signature, or off-chain dependency is needed. The only external gate is that a liquid exit exists for GM (present on the N3 Flamingo FLM-GM pair). The contract is not paused at the pinned block.

## Secondary observations (not the primary EX path)

- **N3 GFUND withdrawal DoS:** `GFUND.withdraw(amount, address)` calls `BANK.claimMintingRewards(getMintingRewards())`. At the pinned block `getMintingRewards()` = 614,187.61 GM while `BANK` holds only 33,625.43 GM, so every `withdraw` reverts `ClaimMintingRewards - insufficient Balance in Bank` (confirmed by `invokefunction` with a signer). This locks ~7.43M GM in GFUND for users (owner could fix config), but it is a DoS/insolvency condition, not an unprivileged attacker payoff.
- **EVM ExchangeWrapper stuck-balance sweep (latent):** `ExchangeWrapperCore.singlePurchase/bulkPurchase` calls `transferChange()`/`transferFeeChange(token)` which send the wrapper's entire ETH/ERC-20 balance to `msg.sender`; wrappers currently hold 0 ETH and no known valuable tokens, so this is not currently extractable without a stranded balance.
- **Legacy lineage contracts (86 additional previous-generation deployments discovered by the deployer sweep):** old GM token proxies/implementations (fixed supply 100M; old GM), old ExchangeV2/ExchangeWrapper/RoyaltiesRegistry/TransferProxy/ProxyAdmin/NFT/staking implementations, and two old ERC20Incentive proxies holding old GM: Polygon `0x8bd85e91b20308449e4115faf544a4275b4b30f1` holds 9,764.183513 old GM (reserveBalance 5,076.257818) and Ethereum `0x3417e77e81cf31bb210c2364883eb83e5077f0dd` holds 20,000 old GM (reserveBalance 11,361.561766). In both legacy ERC20Incentive implementations `claim()` pays only `incentives[msg.sender].availableIncentives` and allocation is `onlyOwner`; no unprivileged drain. Legacy `StakingPoolForDexTokens` implementation `0x7fd479...` is uninitialized with no proxy, and legacy PolyNetwork `LockProxy` `0x3517...` holds no known balances. EVM LP staking / current+legacy ERC20Incentive / GM token / ExchangeV2 / ExchangeWrapper were reviewed and EIP-1967 proxies verified; their public paths are gated or standard OZ/MasterChef patterns.
- **N3 Exchange `bidTokenLucky` and `EXCHANGE`:** inspected via decompiled bytecode and read-only calls; its bid/offer paths check witness/script patterns; no additional unprivileged drain found.
- **Phantasma partial chain:** no Phantasma contract address was recoverable (the old `market#tab_overview` link is an app route; `explorer.phantasma.io` is blocked with `ERR_BLOCKED_BY_CLIENT`); the 7 readable EVM/N3 chains and 213 deployment rows are verified, and Phantasma is recorded as partial in `addresses/missing/ghostmarket.md`, not as a negative.

## Falsifier

The finding is disproven if the deployed N3 Incentives contract rejects a direct `nep17Transfer(GM, 0x77ea9103…, attacker, 150427956327, "")` transaction (no `Transfer` from the Incentives contract) or if GM's `transfer`/`CheckWitness` semantic differs in a signed mainnet transaction from the simulated RPC execution; the pinned simulation returning `HALT:true` with the exact `Transfer` notification and the on-chain `nep17balances` of 150,427,956,327 GM are the positive evidence.
