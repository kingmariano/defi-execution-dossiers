# Wolfswap (MoonSwapAggregator) — exact-in fee bypass via caller-supplied `amountOutTotal`

## Target

- Protocol: Wolfswap (DEX aggregator / Cronos trading terminal; docs also call it MoonSwap)
- Queue: wave 33, agent 17, slug `wolfswap`, queue rank 1632, category `DEX Aggregator`, track `aggregators`
- Primary chain: **Cronos (chain id 25)**
- Router proxy: `0xeC68090566397DCC37e54B30Cc264B2d68CF0489` (EIP-1967 proxy, 140 bytes)
- Router implementation (Cronos): `0x5f473EC1a13099aEdA99185da3559f083DB5E99F` (24,243 bytes, unverified closed source, `MoonSwapAggregator` v`0.1.24` by `version()`)
- Router owner: `0xFbfF4df52bD43D7AbC1fD9c5a9A29b856C4866c5` (EOA; nonce 28,153 on Cronos at the pin block)
- Protocol fee at pin: `Fee() = 50` bps (0.5%)
- Protocol fee recipient: `FeeCollector() = 0x580837BF30d5E3eC24C409887e809FFD11EF4bed` (EOA, code size 0)
- Wrapped native: `WETH() = 0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` (WCRO)
- Helper proxies: `TheBomb() = 0x135deeccfed64f5f61b23ee26676a3dafd96e1c4` (proxy → `0x8a7f733e8c0683f26796aab68d7ea447bd09a11f`), `ServiceWalletRegistry = 0xd4ee1b06a0c90b33ccd924eb5020322efd87271f` (proxy → `0x870294a13d17133d3d5afcae8eb3f5e7c5e281c7`; `getWallets()` returned 10 registered wallets at the pin block)
- Pinned fork block: **114,374,140** (Cronos)
- Counter at pin: `2,478,372`
- Source status: unverified on Cronos explorer / Sourcify / Etherscan V2. ABI recovered from the wolfswap.app frontend bundle (`wolfswap_abi_raw.json`, struct/field names preserved, e.g. `MoonSwapAggregator.SwapRequest.amountOutTotal`); behaviour confirmed on the deployed proxy with a pinned fork PoC. Heimdall decompile of the implementation is saved at `work/wolfswap/evidence/cronos_impl_decompiled.sol`.

## Bug

`MoonSwapAggregator.swap(SwapRequest)` is a public payable entrypoint. The `SwapRequest` struct carries:

- `amountInTotal` — total input amount
- `amountOutTotal` — caller-supplied minimum output (slippage bound)
- `deadline`, `to`, `exactIn`
- `splits[]` — per-route `amountIn`, `amountOut`, and `parts[]` (`dex`, `dataType`, `path`, `data`)

For exact-in swaps (`exactIn = true`), the router swaps the input through the specified route, then computes the protocol fee from the **caller-supplied `amountOutTotal`**, not from the actual received output:

```
fee = amountOutTotal * Fee / 10000        // Fee = 50 bps at pin
userOut = actualOutput - fee
```

Because `amountOutTotal` is only a minimum-output bound, an attacker can set it to `1` (the smallest non-zero value that passes the min-output check whenever the real swap yields ≥1 unit). Then `floor(1 * 50 / 10000) = 0`: the protocol fee rounds to zero and the user receives the entire swap output, while the minimum-output check still passes.

The same caller-controlled `amountOut` field exists in the V2 structs used by `swapPartnerV2` / `swapPartner` (`SwapRequestV2.amountOut`, `SwapPartnerRequestV2.fee`); the probe below confirms the partner-V2 fee is computed from that self-reported `amountOut` as well.

## Proof of concept

Harness: `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/poc/test/WolfswapFeeBypass.t.sol`
(Run against the deployed Cronos router proxy at block 114374140; Forge + `forge-std`, solc 0.8.26.)

```
cd research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/poc
forge test --match-test test_feeBypass -vv
```

Observed output (`work/wolfswap/evidence/fee_bypass.log`):

```
[PASS] test_feeBypass() (gas: 573049)
Logs:
  version: 0.1.24
  Fee bps: 50
  FeeCollector: 0x580837BF30d5E3eC24C409887e809FFD11EF4bed
  owner: 0xFbfF4df52bD43D7AbC1fD9c5a9A29b856c4866c5
  pin block: 114374140
  honest out (USDC units): 3211733
  honest protocol fee (USDC units): 15000
  bypass out (USDC units): 3226723
  bypass protocol fee (USDC units): 0
  attacker gain from fee bypass (USDC units): 14990
Suite result: ok. 1 passed; 0 failed; 0 skipped
```

Test detail:

- Route: `WCRO (0x5C7F...) → USDC (0xc212...)` through VVS router `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` (`dataType = 2`), `exactIn = true`, `amountInTotal = 100 CRO`.
- **Honest-style call** (`amountOutTotal = 3_000_000` USDC units, i.e. 3.0 USDC, below the actual ~3.226723 USDC output): user receives `3,211,733` USDC units, `FeeCollector` receives `15,000` units = `3,000,000 * 50 / 10000`.
- **Bypass call** (`amountOutTotal = 1`): the same 100 CRO swap returns the same gross output; user receives `3,226,723` units and `FeeCollector` receives `0`.
- Attacker gain per 100 CRO exact-in swap: `14,990` USDC units (0.014990 USDC). The gain scales with trade size: at 0.5% it is ~`$50` per `$10,000` swapped, ~`$500` per `$100,000`.

Additional probes (`work/wolfswap/evidence/partner_and_pack_probes.log`):

- `swapPartnerV2` with `amountOut = 30,000` on a 1 CRO exact-in swap: `FeeCollector` received `150` USDC units, confirming the fee is tied to the self-reported `amountOut` (`30000 * 50 / 10000 = 150`), so setting `amountOut = 1` yields 0 fee on the partner path as well.
- PACK exact-in route (`PACK/WCRO/USDC`, 1 PACK, `amountOutTotal = 1`): swap succeeded, attacker received `45` USDC units and `FeeCollector` received `0`.

## Before / after state (Cronos block 114374140)

| Field | Honest-style call (`amountOutTotal = 3,000,000`) | Bypass call (`amountOutTotal = 1`) |
|---|---:|---:|
| Input | 100 CRO (`amountInTotal = 100e18`) | 100 CRO (`amountInTotal = 100e18`) |
| User USDC delta | +3,211,733 | +3,226,723 |
| FeeCollector USDC delta | +15,000 | 0 |
| Protocol fee (implied) | 15,000 units (0.5%) | 0 units |
| Router state / balances | unchanged | unchanged |
| min-out check | actual ≥ 3,000,000 passes | actual ≥ 1 passes |

All state is on the deployed Cronos router proxy and live VVS/USDC contracts; no model contracts are used for the swap itself (only the test caller `address(0xB0B)` and `vm.deal` for native CRO).

## Economics

- Unprivileged actor: the attacker only needs their own CRO/ERC-20 input and a normal swap call. No role, allowlist, signature, or third-party approval is needed.
- Gain = avoided protocol fee. At the 50 bps fee, a 100 CRO swap gains 0.01499 USDC (as executed); a $10k swap gains $50, a $100k swap gains $500.
- Cost = normal gas for one swap. At typical Cronos gas prices this is a few cents or less; the bypass is net-positive for any trade where the 0.5% fee exceeds gas (roughly any swap above a few dollars).
- No flash loan, capital lockup, or victim approval is involved: it suppresses the protocol's revenue on the attacker's own trade. Per the campaign rule that positive-net secondary findings are promoted to EXTRACTABLE, this is submitted as a finding.
- `FeeCollector` EOA held ~40.008 CRO at the pin block; protocol fee losses are ongoing while the router implementation remains live.

## Scope notes / secondary checks (not separately extractable)

- Multiple Wolfswap router proxy deployments were found in the frontend chain map (Cronos, Polygon, Base, Avalanche, Linea, Chiliz, Robinhood, Ink, MegaETH, zkCronos, Stable; Blast address present in the map but its RPC/explorer was unreachable). They appear to run the same `MoonSwapAggregator` code family (versions 0.1.3–0.1.24, fee 50–100 bps). The verified bypass is on Cronos; the same struct/fee pattern is expected on the other readable chains with `SwapRequest.amountOutTotal`, but only Cronos was executed in the PoC.
- Public `swapOrder` / `swapOrderV2` require `ServiceWalletRegistry.isActive(msg.sender)` (10 wallets registered at pin) plus an off-chain signature; not usable by an arbitrary caller.
- `initialize()` is already initialized; `owner`, `setFee`, `setFeeCollector`, `setWETH`, `setTheBomb`, `setServiceAddresses`, `setQuoterV3`, `withdraw*`, `updateCode`, `approveErc20` are owner-gated.
- `swap` accepts an arbitrary `dex` address in `SwapPart`, but the router only approves/calls that `dex` with the caller's own deposited input; no victim approval pull was found through this path.
- `swap` requires splits total to equal `amountInTotal` (`InvalidAmounts`), and min-out is enforced (`InsufficientOutputAmount`); the bug is specifically that the min-out value is reused as the fee base.
- Blast (chain 81457) address from the frontend map `0xb86a6e5702C327c5C051Bf5323Cb2bAb5E628d0c` could not be verified on-chain because every public RPC/explorer endpoint tried failed (DNS, 403, free-plan restriction, unsupported chain); recorded as the only unreadable chain in `address_discovery`.

## Fix

Compute fees from the **actual** output balance delta for the swap (as is done for the swap output itself), not from the caller-supplied `amountOutTotal`. If a quote-derived fee base is desired, derive it from the measured amount received after the DEX call and cap the fee at `<= actualOutput`. Apply the same fix to `swapPartner` / `swapPartnerV2` (`SwapRequestV2.amountOut` is likewise self-reported).

## Reproduction files

- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/poc/test/WolfswapFeeBypass.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/evidence/fee_bypass.log`
- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/evidence/partner_and_pack_probes.log`
- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/evidence/chains_and_rpc_state.json`
- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/evidence/wolfswap_abi_raw.json`
- `research/campaigns/remaining-defi-categories/waves/wave_33/work/wolfswap/evidence/cronos_impl_decompiled.sol`
