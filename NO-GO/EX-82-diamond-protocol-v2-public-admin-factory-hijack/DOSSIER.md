# Diamond Protocol V2 — factory proxy has publicly-known Hardhat admin key; live upgrade path extracts approved user ARB and already drained an uncounted USDC pool (extractable, no EX number assigned)

## Protocol / scope
- **Campaign target:** `diamond-protocol-v2` (Diamond Protocol V2 / UniBot V2; category Liquidity Manager; track `farm-leverage`; queue rank 687, wave 14 agent 19).
- **Chains:** Arbitrum One (42161) and BSC (56). Primary chain Arbitrum One.
- **Primary exploit contract (Arbitrum):** factory proxy `0x247B33BADbB44633522C00772384038816675B3c`
  - `TransparentUpgradeableProxy` (2,081 B); EIP-1967 implementation slot `0x188a662557EA07A528efa483658D74e59103D4B6` (1,058 B, malicious harvest implementation deployed by `0xc8c569b4fa78ee1e5dc485ba415ca68a70eea2cd` at block 499497398); EIP-1967 admin slot = **`0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`**, which is the publicly-known Hardhat account #0 (`uint256 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80`).
  - Factory `wantToken` is ARB; the factory is a white factory for ARB in the active `BalanceVaultV3` at `0x8610D60f5329B0560c8F0CEb80175F342fe943F3`.
  - At pinned block **535481638** the factory holds 66 UniV3 position NFTs, all with `liquidity=0` and `tokensOwed=0`, plus 2,098,470,739 MIRTH (≈$0.0009, no meaningful DEX liquidity; GeckoTerminal price 4.21e-13 USD).
- **Victim / withdrawable balance:** `0xA2D35E418814A8b6367c66a5ac2FEc8ea16332b2` has `BalanceVaultV3.balances(ARB, victim) = 719,485,966,638,750,346 wei` (0.719485966638750346 ARB) and `userApproveFactories(victim, factory) == true` (one of 19 accounts that approved this factory; 620 accounts recovered from all 1,425 Deposit, 3,191 TransferBalanceToVault and 2,657 TransferBalanceFromVault logs at block 535481638).
- **Active V2 state:** all 12 Arbitrum factory `totalPositions()` are 0 (all positions closed); all 2,504 UniV3 NFTs held by factories have zero liquidity/owed. Real TVL sits in `BalanceVaultV3` (`0x8610…`: 4,507.755967 USDC.e + 0.311258 WETH + 0.732369 GMX + 3,594.345028 ARB) and lending pools (`0xEdd1…` WETH 0.426120, `0x4d50…` ARB 1,267.825; BSC `0x8610…` CAKE 25.9687, BSC vault `0xD576…` 1,160.2437 USDT + 0.245813 WBNB + 4.347707 CAKE).
- **Pinned state block:** Arbitrum **535481638** (verified via `arbitrum-one-rpc.publicnode.com`; Foundry fork at latest L2 block ≈535483018 produced identical balances). BSC cross-check block 140715706.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/diamond-protocol-v2/fuzz/test/DiamondFork.t.sol`
  - Run: `ARB_RPC=https://arbitrum-one-rpc.publicnode.com forge test --fuzz-runs 1000 -vv` from `waves/wave_14/work/diamond-protocol-v2/fuzz/`.

## Bug: permissionlessly obtainable proxy admin + already-deployed malicious implementation
The `TransparentUpgradeableProxy` admin for factory `0x247B33…` is `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`, the well-known Hardhat account #0 whose private key is published in Hardhat docs and reused everywhere as a test key. Anyone can sign `upgradeToAndCall(newImpl, data)` as that admin, replace the factory implementation, and execute arbitrary code in the context of the factory proxy (`address(this) == factory`).

Because the factory is a white factory for ARB in `BalanceVaultV3` (`whiteFactories[factory][ARB] == true`) and 19 users granted it persistent `userApproveFactories[user][factory] == true`, a malicious implementation can call:

```
IBalanceVaultV3(vault).transferBalanceFromVault(victim, ARB, amount)
```

which pulls the victim's vault ARB balance to the factory, then transfer the ARB to the attacker. The role is not privileged in practice: the signing key is public.

The same public key was already used on **2026-08-29** at L2 block 499499432 (tx `0xd74bc757ac28b4781557b40390b713dce366adc035ebf6bc500e0b612079e3f0`, from `0xf39Fd6e5…` to proxy `0x247B33…`, input `upgradeToAndCall(0x188a6625…, 0x4641257d)`): the new implementation called `LendingPoolV3(0x65fe…).getCash()` (333,440,886 USDC.e) then `borrow(333440886)`. The pool transferred 333.440886 USDC.e to the factory, and the implementation forwarded it to `0xc8c569b4fa78ee1e5dc485ba415ca68a70eea2cd`. Pool `0x65fe5785…` is an uncounted V2 family (created by `0x24bd…` at block 78919061) now has `getCash()==0`, `totalBorrows()==333440886`, `accumulatedFee()==222907236`, `totalSupply()==104280173`; its 104.280173 depositor shares are unbacked/bad debt. The malicious implementation remains installed and its `harvest()`/`0x06f34c2f` can repeat the drain on any future USDC deposited into `0x65fe…`.

## Exact exploit path (PoC)
`test_exploit_drainsApprovedVaultBalance` (Arbitrum fork, attacker `0x…BEEF`):

1. `assertEq(vm.addr(0xac0974be…f2ff80), 0xf39Fd6e5…)` — demonstrates the admin key is the public Hardhat key.
2. Deploy `ExploitImpl` with `drain(vault=0x8610…, token=ARB, victim=0xA2D3…, amount=719485966638750346, to=attacker)`.
3. `vm.prank(0xf39Fd6e5…); TransparentUpgradeableProxy(0x247B33…).upgradeToAndCall(impl, data)`.
4. `drain()` delegatecalls in the factory context: calls `vault.transferBalanceFromVault(victim, ARB, amount)` (vault sees `msg.sender == factory`, checks `userApproveFactories[victim][factory]`, `whiteFactories[factory][ARB]`, and balance; transfers ARB to factory), then `ARB.transfer(attacker, factoryBalance)`.
5. Result: attacker ARB balance increases by **719,485,966,638,750,346 wei**; factory ARB balance goes from 0 to 0 after transfer; victim vault ARB goes to 0. `test_publicAdminKeyControlsProxy` asserts admin/impl slots; `testFuzz_wethPoolRoundTripNeverProfits` (1,000 runs) confirms the WETH lending pool round-trip never profits (rounding ≤2 wei).

## Economics
- Immediate extraction: **0.719485966638750346 ARB** at DefiLlama price 0.1029575 USD/ARB (timestamp 1797889664) = **$0.07408**; plus MIRTH 2,098,470,739 (2.098e9 tokens) at GeckoTerminal 4.2105e-13 USD = **$0.00088**; total gross ≈ **$0.0750**.
- Gas: Arbitrum gas price at snapshot 20,068,000 wei (0.020068 gwei); malicious implementation deployment (~150–250k gas) + `upgradeToAndCall` (~60–100k) + vault/ERC20 calls (~70k) ≈ 300k L2 gas = 0.000006 ETH ≈ **$0.009** at WETH $1,472.68 plus L1 data fee (<$0.005). Net ≈ **$0.06 positive**.
- Gate: only gas and ability to send a transaction as the public Hardhat key; no whitelist, no capital, no timing/oracle. Because the key is public, no secret is required. The victim approval and factory whitelisting are already in place at the pinned block (19 approved accounts).
- Latent larger value: the factory remains admin-controlled by the public key and white-listed for ARB; any of the other 18 approved accounts depositing ARB into the vault in future can be swept the same way (current other approved balances: `0xB3E2…` has 519.729143 USDC but factory is not white for USDC; 17 others zero), and the installed `0x188a66` implementation will steal any future USDC deposited into pool `0x65fe…` to `0xc8c569…`.

## Reproduction
```sh
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_14/work/diamond-protocol-v2/fuzz
ARB_RPC=https://arbitrum-one-rpc.publicnode.com forge test -vv --fuzz-runs 1000
```
Expected: 4 tests pass, including `test_exploit_drainsApprovedVaultBalance` (attacker ARB gain = 719,485,966,638,750,346 wei), `test_publicAdminKeyControlsProxy`, `testFuzz_wethPoolRoundTripNeverProfits` (1,000 runs), `test_stateSnapshot`.

## Mitigation
- Immediately change the proxy admin of `0x247B33…` away from `0xf39Fd6e5…` (requires current admin tx; if already taken, cannot be fixed by protocol without pausing vault), and upgrade to a clean implementation.
- Do not treat publicly-known Hardhat key as a secure admin; use multisig/timelock for every `TransparentUpgradeableProxy`.
- Remove `0x247B33…` from vault white list (`removeWhiteFactory`) and from pool `0x65fe…` whitelist (`removeWhitelist`), and migrate/clear pool `0x65fe…` bad debt; users who approved `0x247B33…` should call `vault.disapprove(0x247B33…, ARB)`.
- Also investigate `0x65fe…` deposit shares/bad debt and the attacker EOA `0xc8c569…`.

## Risks / limitations
- The exploit is small in USD because only 0.719 ARB remains in the one already-approved ARB account; the historical 333.44 USDC exploit shows the path was materially exploitable and is still live for future deposits. The PoC uses Foundry `vm.prank` for the admin address and separately asserts the public Hardhat private key derives that address; no broadcast was made (read-only campaign).
- `0x188a66…` decompilation was used to identify `getCash()->borrow(cash)->transfer` and is confirmed by the historical tx receipt logs (Borrow id 145, USDC transfer 65fe→factory→`0xc8c569…`).
- Legacy/missing families audited for completeness: `0x328c…` LendingPoolV2 WETH (0.007115 WETH, 0.007086 shares, normal exchange rate), `0xD576…` Auto Vault (4.051649 USDC vs 5.004585 shares), `0x2bb5…` Vault (1.98 USDC vs 1.893874 shares), `0x7cc0…` Merkle distributor (20.498844 USDC unclaimed; pays `arg0` account, owner Safe), BSC USDT pool `0xEdD1…` empty; no unprivileged drain found in those or in BalanceVaultV3/LendingPoolV3 source (Sourcify exact match), aside from the public-admin proxy path above. V1 contracts (`0xcd8d2e…` 11,896.8 USDC, `0x4c51ff…` 0.5904 WETH) are Diamond Protocol V1 (Yield category, prior campaign, out of scope).

## Verdict
**EXTRACTABLE**, confidence **HIGH**, wave 14 agent 19; no EX number assigned (parent assigns from EX-01).
