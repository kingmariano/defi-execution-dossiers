# EX-138 Punk.Coffee — broadcast package (NO-GO, holder-gated)

**Verdict:** NO-GO / `no_go` — the duplicate-payout bug is live and fork-proven, but it
requires the stale pre-upgrade holder `0x8eA73656A890F600d1116028B29CfA9ba2AC169f` (EOA,
no code) to transfer shares or call `claimWinnings()` themselves. An unprivileged attacker
cannot move the shares; `safeTransferFrom` from attacker reverts and `claimWinningsFor`
is ACLManager-restricted. Permissionless max = **$0**; conditional single-market gross =
**5.575880281690140845 USDT** (~$5.57 before gas/bridge, and requires holder cooperation).

## Addresses (BSC, chain id 56)

| Role | Address |
|---|---|
| Market 41 proxy | `0xbF47883c111f42E5709651aFA1c027503Ec0B237` |
| Beacon | `0x0d5D1685c82E933fF0cB50454B2E10b32e40a157` |
| Current impl (live `implementation()`) | `0x5164352870eAb3076e92afCcce7F3526a2a14A5e` |
| Stale holder (pre-upgrade claimer) | `0x8eA73656A890F600d1116028B29CfA9ba2AC169f` |
| USDT (BSC, 18 decimals) | `0x55d398326f99059fF775485246999027B3197955` |
| ACLManager | `0xb1a04194d627116203041f05cb599f9902601f4e` |

## Dry-run proof (default; no key; simulate only)

```bash
cd broadcast
export RPC_URL=https://bsc-dataseed.binance.org
./run.sh --dry-run
```

Dry-run pranks `STALE` locally to transfer 5e18 shares to a fresh address, then pranks
the fresh address to call `claimWinnings()`. Expected log:
`dry_run_paid_usdt_wei=5575880281690140845`, market USDT `18247816901408450705 ->
12671936619718309860`. This does not broadcast anything and does not require any key.

## Guarded broadcast (requires holder action)

The stale holder must cooperate. If the holder agrees to transfer shares:
1. Holder (or their own signer) runs the transfer with their own key from env:
   ```bash
   export RPC_URL=https://bsc-dataseed.binance.org
   export STALE_HOLDER_PRIVATE_KEY=...   # env only
   export RECIPIENT=<fresh recipient>
   export CONFIRM_BROADCAST=YES
   ./run.sh --holder-transfer
   ```
2. Fresh recipient then claims with their key:
   ```bash
   export PRIVATE_KEY=...                # env only (fresh recipient)
   export CONFIRM_BROADCAST=YES
   ./submit.sh
   ```
   Alternatively, the holder can call `claimWinnings()` directly themselves (fork-proven).
   **Do not expect an attacker to possess the holder key; this package is NO-GO.**

`unsigned_txs.json` documents both unsigned calls and exact selectors.

## Abort conditions

- chain id != 56; beacon `implementation() != 0x5164...` (upgrade)
- market not resolved / aborted / disputed / winningOutcome != 1
- `hasUserClaimed(STALE) != true` or `balanceOf(STALE,1) != 5e18`
- fresh signer has `balanceOf(fresh,1) == 0` or already claimed
- market USDT balance < claimable or simulation revert
- any RPC failure / stale state change

## Mempool / ordering

BSC has no Flashbots-style private mempool; transactions propagate to public validators.
Mitigation: submit via direct/private RPC or own node, keep holder transfer and fresh-address
claim back-to-back in the same block window, use exact gas, low value makes copycat
unattractive. A copycat who observes the holder transfer in public mempool could try to
front-run the fresh claim only if it also controls the recipient address (it would need the
holder's signature/transfer destination); the recipient is chosen by the cooperating holder.
If the holder transfers to an attacker-chosen fresh address, the attacker controls the
claim transaction; no other party can claim without the shares.

## Cross-chain funding / exit

ETH treasury -> BSC: no canonical rollup bridge; CEX route (Binance ETH deposit -> BNB
BEP20 withdraw, KYC) or third-party bridge (Stargate/LayerZero/Relay); live quote APIs
returned 429/404 -> fee UNVERIFIED. Gas token BNB can be bought via PancakeSwap V2
USDT/WBNB pair `0x16b9a82891338f9bA80E2d6970FDDa79D1eb0dAE` (router
`0x10ED43C718714eb63d5aA57B78B54704E256024E`, reserves 6.2037M USDT / 13,543.67 WBNB).
BSC -> ETH: sell USDT to BNB/USDT BEP20 to CEX withdrawal or bridge; fees/min UNVERIFIED;
BSC gas at pin 50,000,000 wei = 0.05 gwei, 300k gas = 0.000015 BNB = $0.0069.
Conditional single-market payout 5.57588 USDT minus gas/fees; holder payment/coordination
and bridge costs reduce it further.

## Evidence

See `../REPORT.md` and `../evidence/` (`live_state.json`, `archive_pin_reads.json`,
`fork_test.log`, `PunkFork.t.sol`, `calculations.json`, `bridge_routes.json`,
`decompiled_summary.md`, `siblings_dupes.json`, `unverified.md`).

## Explorer links
- Market 41: https://bscscan.com/address/0xbF47883c111f42E5709651aFA1c027503Ec0B237
- Stale holder: https://bscscan.com/address/0x8eA73656A890F600d1116028B29CfA9ba2AC169f
