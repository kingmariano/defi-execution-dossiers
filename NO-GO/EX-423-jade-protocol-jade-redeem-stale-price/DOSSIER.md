# Jade Protocol — stale fixed-price `JadeRedeem` lets anyone drain residual BUSD with cheaply bought JADE

**Slug:** `jade-protocol`  **Chain:** BSC (chain id 56)  **Primary track:** `stablecoins` (Reserve Currency)
**Verdict:** `EXTRACTABLE`  **Confidence:** `HIGH` for the path/state; value is tiny (residual dust)
**Pinned block:** `142435000` (`0x88754f9bce1173f7c36d6b2623842fb2e8169972ddb16ec6b0374671b841b1a0`, ts `1798663977`)
**Queue rank:** 3320  **Wave:** 67  **Agent:** 11

## Protocol / deployment

Jade Protocol is a dead OlympusDAO fork. Core BSC deployments are owned/policy-controlled by EOA
`0x1b462629d6608354bc1a7f67f3d4a58105ab2534` (nonce 814):
- JADE token: `0x7ad7242A99F21aa543F9650A56D141C57e4F6081` (9 decimals)
- BSC `JadeRedeem` transparent proxy: `0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD`
  - implementation: `0x06f43796d0193c3949921cb904a26bab558636db` (verified source `JadeRedeem.sol`)
  - proxy admin: `0x5731889731ecb3718ffa0f3e072ed552845cd0aa`
  - owner: `0x9448e099761da0253ef2fa9296d2ba77d322e28c` (EOA)
- Market venues: PancakeSwap V2 JADE/WBNB pair `0x73a348Ef3BBd14bDB98bE1f92891582251AC4f45`; JADE/BUSD pair `0x46503d91D7a41FCbDC250E84ceE9D457d082D7b4` (JADE ~ $0.00923).

`JadeRedeem` is initialized with JADE, BUSD, `burnVault`, `burnWallet`, fixed
`jadePriceInUsd = 835` with `priceDecimals = 2` (i.e. **$8.35 per JADE**) and `vaultPct = 10000` (100%).
Its `redeemJade(uint256 amountToRedeem, uint256 slippage)` is permissionless: it pulls JADE from the
caller, sends it to the burn vault/burn wallet, and transfers BUSD from the contract at the stored
$8.35/JADE price. The contract still holds **0.032011997384412537 BUSD** (`32,011,997,384,412,537`
wei) at the pinned block, while JADE trades around $0.009 on PancakeSwap. Because the contract has
no oracle/live-price check and no owner-withdraw guard on the residual once JADE is provided, anyone
can buy the tiny amount of JADE needed on the open market and redeem it for the remaining BUSD at
the stale $8.35 price.

## Bug / path

1. Attacker buys `3,833,772` JADE base units (`0.003833772 JADE`) from PancakeSwap V2
   JADE/WBNB pair `0x73a348...` using `swapETHForExactTokens` on Router
   `0x10ED43C718714eb63d5aA57B78B54704E256024E`. Cost is `76,416,789,899` wei BNB
   (about `$0.0000348` at the pinned BNB price).
2. Attacker approves `JadeRedeem` to spend JADE.
3. Attacker calls `JadeRedeem.redeemJade(3_833_772, 0)`.
   - `stableAmount = amount * 835 * 10^(18-9) / 100 = 32,011,996,200,000,000` wei BUSD
     (`0.0320119962 BUSD`), which is ≤ the contract's BUSD balance.
   - `32,011,996,200,000,000` BUSD is sent to the attacker; `3,833,772` JADE is burned via the
     configured burn vault/wallet.
   - `1,184,412,537` wei BUSD (`1.18e-9 BUSD`) remains in the contract because it is below the
     smallest JADE unit redemption increment.
4. Attacker swaps the received BUSD to USDT/BNB on PancakeSwap (optional; not required to realize
   value) and keeps the net.

## Before / after state (pinned block 142435000, Forge fork)

| State | Before | After |
|---|---:|---:|
| `JadeRedeem` BUSD balance | `32,011,997,384,412,537` wei (`0.032011997384412537` BUSD) | `1,184,412,537` wei (`0.000000001184412537` BUSD) |
| Attacker JADE balance | `0` | `0` (all `3,833,772` base units redeemed) |
| Attacker BUSD balance | `0` | `32,011,996,200,000,000` wei (`0.0320119962` BUSD) |
| Attacker BNB spent on swap | — | `76,416,789,899` wei (`0.000000076416789899` BNB) |

PoC logs (`waves/wave_67/work/jade-protocol/evidence/forge_poc.log`):

```
redeem_before_wei: 32011997384412537
jade_need_wei: 3833772
expected_busd_out_wei: 32011996200000000
attacker_busd_out_wei: 32011996200000000
residual_left_in_contract_wei: 1184412537
swap_bnb_spent_wei: 76416789899
swap_gas: 163674
approve_gas: 49833
redeem_gas: 121171
jade_left_after_wei: 0
```

## Economics (pinned block, BSC gas price at block = 50,000,000 wei = 0.05 gwei)

Pinned BNB price from PancakeSwap V2 WBNB/USDT pair `0x16b9a82891338f9ba80e2d6970fdda79d1eb0dae`
at block 142435000: reserves `6,217,910.785504376982893949 USDT` / `13,657.336915164725606483 WBNB`
→ **$455.279885/BNB**.

- Gross BUSD out: **$0.0320119962**
- JADE purchase cost: `76,416,789,899 wei BNB` = **$0.000034791**
- Swap + approve + redeem execution gas: `163,674 + 49,833 + 121,171 = 334,678` gas
  - = `16,733,900,000,000` wei = `0.0000167339 BNB` = **$0.007619**
- Net before BUSD→USDT conversion and before intrinsic 21k-per-tx costs: **+$0.024359**
- Including 21,000 intrinsic gas × 3 transactions (62,999? 3×21,000 = 63,000) and one optional
  BUSD→USDT swap (~100k gas + 21k): total ~518k gas = **~$0.01179** → net **~+$0.0202**.
- Breakeven gas price is ~130+ gwei even after conversion gas; current BSC gas price is 0.05 gwei.
  Even if BUSD is swapped with slippage, the trade remains net positive. The absolute profit is
  tiny (~$0.02), so this is a dust-residual opportunity rather than a high-value drain.

AVAX sibling `JadeRedeem` `0xaeA6B4AAd5e315a40aFD77a1F794F61161499Fa5` holds only `7,953` USDC
base units = `$0.007953`; after AVAX gas and bridge/swap costs it is non-realizable and documented as
not economically viable (no separate finding).

## Why other value cannot be swept

Full lineage in `addresses/jade-protocol.json` covers BSC, AVAX, Ethereum, Arbitrum, and Optimism
deployments. BSC Treasury `0x2841c20f1f4c814b1f212d9198d258d5db98ef7d` holds only 0.0031867 LP1 +
dust; its reserveSpenders array is empty and reserveManagers/liquidityManagers are EOAs
`0x1b46...`, `0x45ec...`, `0x1aa8...`, so no unprivileged sweep. BSC JADE token contract holds
1,733.014 BUSD, 5,342.147 USDT, 19 CAKE and 446.639 JADE, but OlympusERC20Token has no sweep path.
Bonds hold JADE/BUSD dust but are standard OlympusBondDepository contracts whose deposit paths are
closed/uneconomic and whose `recoverLostToken` is owner-only. BSC airdrops and AVAX airdrop pay only
`amounts[msg.sender]` to the caller; test-suite treasuries (BUSD ~1,370 across 11 contracts, policy
`0xb7e4...`) have empty reserveSpenders and admin-only withdrawal paths. Avalanche bonds are
`Progress.CLOSED` and `BaseBond.redeem` only pays JADE to the keyed `_recipient`, not the caller.
Arbitrum `SignatureStorage` holds 7.883983 ARB but has no withdrawal function.

## PoC / reproduction

- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_67/work/jade-protocol/fuzz/test/JadeProtocolAudit.t.sol`
- Foundry config: `.../work/jade-protocol/fuzz/foundry.toml`
- Evidence log: `.../work/jade-protocol/evidence/forge_poc.log`
- Command (local short fork test, ~0.1 s):
  ```
  cd research/campaigns/remaining-defi-categories/waves/wave_67/work/jade-protocol/fuzz
  forge test --fork-url https://bsc-rpc.publicnode.com --fork-block-number 142435000 -vv
  ```
- Test: `testExtractBscJadeRedeemDust()` (uses `vm.createSelectFork("bsc", 142435000)` in `setUp`).
- Machine: `prized` (short local test <60 s; no CI heavy job required).
- Result: PASS at block 142435000; attacker receives `32,011,996,200,000,000` wei BUSD.

## Risks / caveats

- The extractable BUSD balance is only `0.032011997384412537` BUSD (residual dust left after prior
  redemptions). This is a **low-value** EXTRACTABLE finding; confidence is `HIGH` on the technical
  path and pinned-block state, `LOW` on real-world profitability if the chain gas price spikes.
- On-chain execution requires the attacker to hold a tiny amount of BNB for gas and to submit
  transactions; no privileged key or role is required.
- BUSD is Binance-Peg BUSD; the attacker can convert to USDT via existing PancakeSwap liquidity, or
  keep BUSD. No reliance on Jade-controlled or third-party bridge contracts.
- If a third party fills the remaining BUSD before the attacker's transaction, the opportunity
  disappears (the falsifier). The contract could also be upgraded by its owner, but no upgrade
  changes were observed at the pinned block.
