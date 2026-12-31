# Factor V1 — VaultGenesis share-price inflation via user-supplied OpenOcean swap valuation

- **Protocol:** Factor V1 (DefiLlama child `parent#factor`, category Indexes)
- **Chain:** Arbitrum (chain id 42161)
- **Pinned block:** 536111000
- **Verdict:** EXTRACTABLE — confidence HIGH (deterministic Fork PoC, net positive)
- **Primary address (live vault):** `0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4` (ArbDerivatives Index, ARDI, VaultGenesis proxy)
- **Implementation:** `0x707457F90a8582E0A9C15C4557cBB399aD3A993B` (VaultGenesis, verified source)
- **Other live VaultGenesis proxies affected:** `0x95C34a4efFc5eEF480c65E2865C63EE28F2f9C7e` (RNDTX), `0xb4d19ce1e6c0bfb2c36091531a577794c9ebf4f5` / `0x4dfac5dfe92b79cd56614743d29be17f0824f5a6` / `0xfdf37c398e0739ec0d3b9e92a0706943970849e5` / `0x388f11ccdc8ad4556c3df4d02c879ccdad37d52a` / `0x69d2ead28210ef7ed10c43a8aa86e0e756f06a27` (see `addresses/factor-v1.json`); ARDI holds ~$7.25 of the ~$7.43 live index TVL.
- **External router:** OpenOceanExchange proxy `0x6352a56caadC4F1E25CD6c75970Fa768A3304e64` (impl `0x94E8da4a7707b2eDD1688C1ab3B09fD0fB8267Eb`)

## Bug

`VaultGenesis.deposit(amount, receiver, minShares, bytes[] data)` trusts a **user-supplied swap execution price** to value the vault's pre-existing underlying assets. For each underlying asset `i` it snapshots `vaultUnderlyingAssetBalance`, executes the caller-supplied OpenOcean `data[i]`, measures `amountOut = balanceAfter - balanceBefore`, and derives:

```
underlyingAssetPrice = swapAmount * 10**decimals_i / amountOut;
totalUnderlyingAssetsInDenominator += vaultUnderlyingAssetBalance * underlyingAssetPrice / 10**decimals_i;
```

`totalUnderlyingAssetsInDenominator` is then used as the denominator for share issuance:

```
outShares = netAmount * totalSupply() / totalUnderlyingAssetsInDenominator;
```

`netAmount` still sums to the deposit amount (≈ `sum(swapAmount) = amount`), so making `amountOut` artificially large makes `underlyingAssetPrice` tiny and collapses the valuation of the vault's existing treasury. Shares minted for the same deposit increase proportionally.

The swap route is not priced from an oracle and is not restricted to safe pools. `VaultGenesis._swapOpenOcean` for the `swap(...)` selector validates only `desc.srcToken == tokenIn`, `desc.dstToken == tokenOut`, `desc.amount == amount`, and `desc.dstReceiver == vault`. It does **not** validate `desc.flags` or `desc.srcReceiver`. OpenOcean's `swap()` then:

1. with `flags = 2 (_SHOULD_CLAIM)`, calls `_claim(srcToken, desc.srcReceiver, desc.amount)`, pulling the vault's `swapAmount` of USDC.e to attacker-controlled `srcReceiver` — returning the attacker's deposit;
2. calls the user-supplied `IOpenOceanCaller.makeCalls(calls)`, which can be an attacker contract that simply transfers a chosen amount of the underlying token into the vault (`dstReceiver`).

An attacker therefore injects selected underlying tokens (cap tokens) into the vault, receives the deposited USDC back, and manipulates the per-deposit price so the existing assets are valued down. They then withdraw inflated shares. `VaultGenesis.withdraw` has the same unchecked `srcReceiver`/`flags`; using `flags=2` with `srcReceiver=attacker` pulls the proportional underlying tokens directly from the vault to the attacker while burning shares (netAmount settles at 4 wei USDC, below the 0.3% fee rounding). This avoids swap slippage on the exit.

## Path

1. Attacker funds/borrows cap tokens (GMX/GNS/DPX/VELA) and 2 USDC.e.
2. Call `VaultGenesis.deposit(2e6, attacker, 0, data[4])` on ARDI. For each underlying asset, `data[i]` is an OpenOcean `swap(caller, desc, calls)` call with:
   - `desc.srcToken = USDC.e`, `desc.dstToken = asset_i`, `desc.amount = 0.5e6` (25% ratio);
   - `desc.flags = 2`, `desc.srcReceiver = attacker`, `desc.dstReceiver = vault`, `desc.minReturnAmount = 1`;
   - `calls` = transfer asset_i amount (`capGMX`, `capGNS`, `capDPX`, `capVELA`) from attacker's caller contract to the vault.
   OpenOcean `_claim` returns the 2 USDC.e to attacker. The attacker's caller transfers the cap tokens to the vault. `deposit` computes the artificially low denominator and mints 41,652.18 ARDI shares (95.01% of supply) for the 2 USDC.e deposit.
3. Call `withdraw(allShares, attacker, attacker, 0, data[4])`. For each asset, `data[i]` is again an OpenOcean `swap` with `flags=2`, `srcReceiver=attacker`, `srcToken=asset_i`, `dstToken=USDC.e`, `amount=swapAmounts[i]`; the caller sends 1 wei USDC.e per leg to satisfy `minReturn=1`. OpenOcean `_claim` transfers `swapAmounts[i]` of each underlying asset from the vault directly to the attacker; the vault burns the attacker's shares.
4. Attacker ends with 95.01% of the old vault assets plus 95.01% of the cap tokens injected, minus the cap tokens they supplied.

## Before / after state (block 536111000)

Live ARDI vault before:

| Item | Value |
|---|---|
| `totalSupply()` | 2,184.905050771079651372 ARDI |
| GMX balance | 1.036699294848924444 GMX (~$7.07) |
| GNS balance | 1.107837571750582263 GNS (~$0.177) |
| DPX balance | 41.947753274872697043 DPX (~$0.0004) |
| VELA balance | 37.336525957532661520 VELA (~$0.00000003) |
| Total live value | ~$7.25 |
| USDC.e balance | 0 |

After deposit, before withdrawal:
- Attacker shares: 41,652.181305994208003127 ARDI; old holders' remaining fraction 4.99%.
- Attacker USDC.e recovered by `_claim`: 2,000,000 raw (2 USDC.e).
- Vault holds old assets + cap tokens (6.002 GMX, 40.58 GNS, 6,992 DPX, 18,670 VELA).
- Vault `totalUnderlyingAssetsInDenominator` implied by deposit was ~0.104 USDC.e for the pre-existing assets (vs ~$7.25 true), because the attacker chose cap amounts so each existing asset was valued at ~$0.01-0.086.

After `withdraw`: attacker holds (in the PoC):

| Token | Initial (cap) | Final | Delta | USD at pinned prices |
|---|---:|---:|---:|---:|
| GMX | 6.002 | 6.687880138780609251 | +0.685880138780609251 | +$4.680 |
| GNS | 40.58 | 39.610054250912119928 | -0.969945749087880072 | -$0.155 |
| DPX | 6,992 | 6,683.365421047895952296 | -308.634578952104047704 | -$0.0028 |
| VELA | 18,670 | 17,774.935277174926153153 | -895.064722825073846847 | ~$0 |
| USDC.e | 2.000000 | 2.000004 | +0.000004 | ~$0 |

**Net token value at block prices:** GMX $6.82394, GNS $0.15983, DPX ~$0.000009 => **+$4.5226**.

## Economics

- Gross extraction: **+$4.52** at pinned-block prices (0.68588 GMX + GNS/DPX/VELA net; primary value is the 75% of the old GMX balance the attacker keeps after the 25%-ratio leakage).
- Capital: cap tokens worth ~$47.5 at market (6.002 GMX, 40.58 GNS, 6,992 DPX, 18,670 VELA) + 2 USDC.e; the 2 USDC.e deposit is refunded inside the same `deposit` via OpenOcean `_claim`, so the only consumed capital is the cap tokens; the cap tokens are ~95% recovered on withdrawal and can be sold/flash-repaid. These amounts are small relative to Arbitrum DEX liquidity (GMX/USDC.e pools hold deep liquidity; DPX/VELA caps are worth <$0.10 and can be bought on DEX or supplied by attacker).
- Costs: PoC used 2,875,553 gas; at 0.02 gwei/gas and ETH $1519 => ~$0.087 gas. Flash-loan fee on ~$48 (if borrowed, e.g., Uniswap V3 0.05%) ≈ $0.024; DEX sale slippage/fees on ~$4.5 proceeds <$0.05. Total cost <$0.20.
- **Net profit: ~$4.3-4.4 per full drain of ARDI at this pinned state**, positive after gas/flash/slippage; no bridging and capital lockup is one transaction.
- The same path applies to other live VaultGenesis vaults (RNDTX, ARBLX, ARBDX), though their current balances are dust (<$0.2 total); ARDI is the value-bearing target. The cap-token economics scale with existing asset value; no admin/privileged role is used — `whitelistEnabled` is `false` on all live vaults.

## PoC path

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_25/work/factor-v1/fuzz/test/FactorVaultGenesisExploit.t.sol`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_25/work/factor-v1/evidence/factor-v1-poc.log`
- Result: `[PASS] test_exploit_ardi_vault() (gas: 2875553)`; logs show `shares minted: 41652181305994208003127`, `our supply fraction bps: 9501`, `GMX final: 6687880138780609251`, `GNS final: 39610054250912119928`, `DPX final: 6683365421047895952296`, `VELA final: 17774935277174926153153`, `USDC final: 2000004`.

The PoC seeds the attacker with the cap tokens via forge `deal` (model change) to isolate the accounting exploit; an actual attacker can buy or flash-borrow these amounts from Arbitrum DEX pools, as the amounts are ~$47 notional. The test forks deployed Arbitrum state at block 536111000 and calls the deployed proxy/OpenOcean addresses with no changes to deployed code.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/factor-v1/fuzz
FORK_URL=https://arb1.arbitrum.io/rpc forge test -vv
```

Or against a fresh archive RPC. The harness constructs OpenOcean `swap(address,(address,address,address,address,uint256,uint256,uint256,uint256,address,bytes),(uint256,uint256,uint256,bytes)[])` calldata, sets `flags=2` and attacker `srcReceiver`, and uses a tiny `AttackCaller.makeCalls` implementation that transfers cap tokens to the vault.

## Risks / caveats

- The exploit requires pricing **all** pre-existing valued assets low in the same deposit (otherwise the denominator keeps the un-manipulated assets' value and dilution is smaller); the PoC does all four assets. The attacker needs cap tokens for each, though only GMX/GNS have material value and DPX/VELA caps are tiny.
- Recovered assets are ERC-20s (GMX/GNS/DPX/VELA), not USDC; the $4.52 net is at pinned-block market prices and realisation costs are small but nonzero. Values are tiny in absolute USD (~$4.4 net) because the live vault TVL is only ~$7.25; the bug is still net positive and permissionless.
- The new governance veFCTR/esFCTR and legacy veFCTR staking contracts were checked separately: public entrypoints are role/ownership-gated or require the caller's own expired position/vesting; no unprivileged withdrawal path was found. The `FCTR` token implementation is unverified but the token is standard fixed-supply and its proxy admin is a multisig.
- Contract `VaultGenesis` implementations are verified (three of four; `0x187176` is verified-equivalent by selector/code size but source not verified on Etherscan); the live ARDI proxy uses verified impl `0x707457`.
- Owner/manager/deployer is EOA `0x504cFDb57231b29AA4f4f823B8849d975873aa36`; privileged upgrade/pause paths exist but are not needed and were not used in the PoC.
