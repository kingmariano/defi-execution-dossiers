# EX-220 Guave srcDust sweep — guarded broadcast package (NO-GO economics)

**Verdict: NO-GO** (expected local net ~$0.0308; cross-chain repatriation impossible economically; not a profitable exploit). This package is provided for audit/reproducibility only. It never signs or sends by default.

## Deployments / addresses
| Chain | Chain ID | GuaveRouter | FeeCollector | Whitelisted Kyber MetaRouter | Explorer |
|---|---:|---|---|---|---|
| Polygon | 137 | `0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6` | `0xdfaa88d2371e81da0b0bcf40e4a8952180859a74` | `0x6131B5fae19EA4f9D964eAc0408E4408b66337b5` | https://polygonscan.com/address/0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6 |
| Base | 8453 | `0x94583743e729377367ccF6B7cC5a973A62be9e99` | `0x0811746e91d2afc12d9eab87eaf749dbeb26f867` | `0x6131B5fae19EA4f9D964eAc0408E4408b66337b5` | https://basescan.org/address/0x94583743e729377367ccF6B7cC5a973A62be9e99 |

- Fresh live pins: Polygon block `99626327`, Base block `74773568` (state); finance/bridge pins Polygon `99627652`, Base `74783509`.
- Token addresses swept by script: Polygon EVAA `0xfB10…5266`, BEAT `0x3504…4Bc0`, GENESIS `0x1Dd0…F681`, AI `0xC098…8D68`, SUT `0x000E…F000`; optional Base SANTA `0xBE5f…4CA3`. All exact addresses and calldata are in `unsigned_txs.json`.
- Script calls `swap(KYBER, token, 0, token, 0, 0x8da5cb5b)` with `msg.value = tierFees(0) = 6,099,435,462,298 wei`.

## Environment variables (names only; never put secrets in files)
- `RPC_URL` — Polygon (137) or Base (8453) HTTP RPC. For actual submission use your **private** RPC endpoint here.
- `PRIVATE_KEY` — required only in broadcast mode. Never commit; script reads `vm.envUint("PRIVATE_KEY")` only when `CONFIRM_BROADCAST=YES`.
- `CONFIRM_BROADCAST=YES` — explicit broadcast confirmation gate. Without it the script forces a dummy key and `run.sh` never passes `--broadcast`.
- Optional private mempool env names: `PRIVATE_RPC_URL`, `BLXROUTE_AUTH` (see below).

## Commands
Dry-run / simulation (default; no tx sent, no key needed):
```bash
cd execution-campaign/reports/EX-220-guave-router-srcdust-sweep/broadcast
export RPC_URL="<your Polygon or Base RPC>"
./run.sh
# or: ./submit.sh
```
Broadcast (NOT recommended; explicit confirmation required):
```bash
export RPC_URL="<your private Polygon/Base RPC>"
export PRIVATE_KEY="<your funded key from env/secret manager>"
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
# or: CONFIRM_BROADCAST=YES ./run.sh --broadcast
```
Expected dry-run output: `chainid 137` (or 8453), `router 0x00d257…`/`0x9458…`, `attacker <addr>`, `tier0 fee wei 6099435462298`, per-token `router balance` logs, then forge simulation success with no broadcasts. On Polygon five successful calls use ~117,883 gas each; on Base one SANTA call ~120,586 gas.

## Abort / preflight conditions
- Script reverts unless `block.chainid` is 137 or 8453; router has code; `whitelistedRouters(KYBER)==true`; `tierFees(0)>0`; `KYBER.staticcall(hex"8da5cb5b")` (owner view) succeeds.
- `submit.sh` aborts if chain ID is not 137/8453, router code missing, or `CONFIRM_BROADCAST != YES`.
- Abort manual run if `tierFees(0)`, router owner/feeCollector, or whitelist changed vs evidence; if any token balance is zero the loop simply skips it; if an expected balance moved (someone else swept) stop and re-quote.
- Do not broadcast on public mempool; no approvals are required (`srcAmount=0`).

## Private mempool / ordering route
- **Polygon:** Polygon Private Mempool (launched 2026-04-02, paid tiers, direct-to-elected-producer endpoint; procurement via Polygon team) or bloXroute BDN `polygon_private_tx` JSON-RPC at `https://api.blxrbdn.com/` with prepaid balance and env `BLXROUTE_AUTH`; example via `cast`:
  ```bash
  cast send --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" --value 6099435462298 \
    0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6 \
    "swap(address,address,uint256,address,uint8,bytes)" \
    0x6131B5fae19EA4f9D964eAc0408E4408b66337b5 \
    0xfB106B267d23A037893509E361275DCea6f55266 0 \
    0xfB106B267d23A037893509E361275DCea6f55266 0 0x8da5cb5b
  ```
  (bloXroute raw private tx: `{"jsonrpc":"2.0","id":1,"method":"polygon_private_tx","params":{"transaction":"<rawSignedTxNo0x>"}}` with `Authorization: $BLXROUTE_AUTH`.)
- **Base:** no public mempool in the traditional sense; transactions go to the Coinbase OP-stack sequencer (`https://mainnet.base.org` is the public sequencer RPC). Flashbots Protect is Ethereum mainnet only. bloXroute BackRunMe/Protect supports Base with a paid account (`BLXROUTE_BASE_RPC_URL`); otherwise direct sequencer submission is atomic and the exposure is low-value. Never use a key-bearing URL in files.
- Copycat risk: any searcher seeing calldata can replay the same `swap` for the same token first; atomic single-tx has no intra-tx ordering dependency besides inclusion. Value at risk is the token balance (~$0.03 Polygon), so private route is optional; for larger future airdrops use bloXroute/private RPC.

## Rollback / exit plan
- The sweep transfers router-held tokens directly to `msg.sender`; no approvals/allowances are created and no state can be rolled back after inclusion.
- If one of five Polygon calls fails/reverts, remaining router balances are untouched; loop can be re-run after re-reading balances; do not re-send already swept tokens.
- Exit: swap tokens on Uniswap V3 pools listed in `../evidence/token_prices_normalized.json` (all priced tokens have >$58k TVL; 0.3% fee + ~0 impact). Cross-chain exit is uneconomic: Across rejects $0.041 USDC `AMOUNT_TOO_LOW`; official bridge L1 claim gas > value. If any bridge/fee changes, re-quote before signing.
- No secrets in this package; no broadcast was performed.
