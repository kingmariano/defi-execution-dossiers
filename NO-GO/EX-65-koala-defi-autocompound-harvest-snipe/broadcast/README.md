# EX-65 broadcast package — Koala Defi NALISAutoCompound stale-share-price reward snipe (BSC, chain id 56)

**Verdict: NO-GO — `no_go` (economic).** The bug is live and fork-proven, but expected net now is only **~$0.154** after gas (gross BUSD profit `0.181820618118821950` BUSD at 6.2 BUSD; gas 1,249,438 at 0.05 gwei ≈ $0.0275); absolute pending-reward cap net is ~**$0.214**. One-shot, not loopable (`nalisPerBlock=0`), below the campaign's $5 threshold. This complete package is provided for reproducibility / guarded execution only if conditions change.

## Addresses (chain id 56)
| Contract / account | Address | Explorer / notes |
|---|---|---|
| NALISAutoCompound vault (target) | `0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd` | https://bscscan.com/address/0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd — runtime keccak `0x83cb61666d26f942fb8bd2f50d41be452ac552d12d11def06afd4252f0a9e407` |
| BSC MasterChef (reward custody) | `0x7b3cA828e189739660310B47fC89B3a3e8A0E564` | pool 0 (NALIS), `nalisPerBlock=0`, pending 1,382.1102025752 NALIS at pin |
| NALIS token | `0xB2EbAa0aD65e9c888008bF10646016f7FcDd73C3` | 18 decimals; `burnRateTax=0` |
| BUSD token | `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` | 18 decimals |
| ApeSwap NALIS/BUSD pair | `0x138ACb44F9f2e4E7F3bbcB7BBb1a268068dC202C` | token0=NALIS, token1=BUSD; reserves at pin 7,171,324.933465134945687266 NALIS / 1,218.840658541322602728 BUSD |
| ApeSwap router | `0xcF0feBd3f17CEf5b47b0cD257aCf6025c5BFf3b7` | factory `0x0841BD0B734E4F5853f0dD8d7Ea041c241fb0Da6` |
| WBNB / Pancake router (gas/route) | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` / `0x10ED43C718714eb63d5aA57B78B54704E256024E` | for BNB/BUSD swaps if needed |

Pinned state: block **140741893** (`0xa22269ad1868541e7eb1482f653625f1fa278bca497a0a04da420e07db4c922f`, 2026-12-22T01:06:07Z); latest recheck **140744489** (`0x40c489dfe5343c9fc37ea62e2157ac89bab568831372639d38b558c8aa4720db`, 2026-12-22T01:25:35Z) — pending/vault/code unchanged.

## Files
- `script/Exploit.s.sol` — Foundry script: `SIMULATE_ONLY=1` dry-run (deals BUSD to placeholder sender and pranks as sender so `notContract` EOA checks pass) or live EOA broadcast (`PRIVATE_KEY`): approve BUSD→router, swap 6.2 BUSD→NALIS, approve NALIS→vault, `deposit(nalisBought)` (harvests 1,382.11 NALIS pending), `withdrawAll()`, approve NALIS→router, swap all NALIS→BUSD with minOut 6.36 BUSD. Must be plain EOA because `deposit`/`withdrawAll` enforce `msg.sender == tx.origin && !isContract(msg.sender)`.
- `run.sh` — preflight + dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, chain-id 56, code-hash/state checks, sender BUSD/BNB checks.
- `submit.sh` — private-mempool wrapper; dry-run unless `--send`.
- `unsigned_txs.json` — 7 unsigned tx templates with placeholder `<YOUR_EOA>`/`0x...BEEF` and pinned fork amounts; regenerate via script for real EOA.
- `test/Exploit.t.sol` — fork positives + 3 independent negative controls.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not in verdict file list).

## Env vars (names only; never put keys or key-bearing URLs in files)
- `RPC_URL` — BSC mainnet read JSON-RPC (required for preflight).
- `FORK_RPC_URL` — optional archive-capable BSC RPC for fork dry-run (defaults to `RPC_URL`).
- `PRIVATE_KEY` — only for actual signing/broadcast; export in your own shell.
- `PRIVATE_RPC_URL` — private BSC route; default `https://bsc.rpc.blxrbdn.com` (bloXroute Protect). Alternatives: `https://privacy.bsc-rpc.com` (48Club), personal `https://{prefix}.rpc.48.club`, `https://bscrpc.pancakeswap.finance` (PancakeSwap MEV Guard).
- `CONFIRM_BROADCAST=YES` — explicit broadcast gate.
- `PIN_BLOCK` — fork block; default `140741893`.
- `SENDER_ADDRESS` — dry-run sender; default `0x000000000000000000000000000000000000BEEF`.
- `CAPITAL_BUSD_WEI` — default `6200000000000000000` (6.2 BUSD).
- `MIN_BUSD_OUT_WEI` — default `6360000000000000000` (6.36 BUSD abort guard on sell).

## Commands
```bash
cd execution-campaign/reports/EX-65-koala-defi-autocompound-harvest-snipe/broadcast
export RPC_URL="<your BSC mainnet RPC>"
export FORK_RPC_URL="<your BSC archive RPC>"   # optional; needed for historical fork if RPC_URL is pruned

# 1) DRY-RUN (default; no signing, no broadcast)
./run.sh --dry-run

# 2) PRIVATE BROADCAST (only after reviewing REPORT.md; NO-GO economically)
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="<your funded plain EOA private key in your own shell>"
export PRIVATE_RPC_URL="https://bsc.rpc.blxrbdn.com"   # or https://privacy.bsc-rpc.com / https://bscrpc.pancakeswap.finance
./submit.sh --send
```
`submit.sh --send` checks chain id 56 on `PRIVATE_RPC_URL` and executes `./run.sh --broadcast`, which runs `forge script script/Exploit.s.sol:ExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vv`. Sender must be a **plain EOA** (smart-contract wallets/multisigs revert `contract not allowed`).

## Expected output
- Preflight: `chain_id=56`, vault code hash `0x83cb61666d26f942fb8bd2f50d41be452ac552d12d11def06afd4252f0a9e407`, `pending_nalis_wei=1382110202575200000000`, `vault_balance_wei=4900000000000000000000`, `totalShares_wei=4900000000000000000000`; pair reserves printed. Aborts if pending 0/shares 0/balance <4,900 NALIS/code hash changed.
- Dry-run: `Script ran successfully.` and `DRY-RUN complete: no transaction signed or broadcast.` See `../evidence/dry_run.log`; trace in `../evidence/dry_run_trace.log`.
- Fork tests (`BSC_RPC=<archive> PIN_BLOCK=140741893 forge test -vv`): 5 tests PASS; positive logs `nalis_bought_wei=36222258424589697736465`, `nalis_after_wei=37439680688027565401726`, `nalis_profit_wei=1217422263437867665261`, `busd_after_wei=6381820618118821950`, `busd_profit_wei=181820618118821950`, `pending_after_wei=0`; gas 1,249,438. See `../evidence/fork_tests.log`.
- Broadcast: 7 tx hashes from your EOA; expected gross `0.181820618118821950 BUSD`; gas ~`0.00006247 BNB` (~$0.0275 at BNB $440.20); net **~$0.1543**. Explorer: https://bscscan.com/address/0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd (vault), https://bscscan.com/address/0x138ACb44F9f2e4E7F3bbcB7BBb1a268068dC202C (pair), https://bscscan.com/token/0xB2EbAa0aD65e9c888008bF10646016f7FcDd73C3 (NALIS).

## Abort conditions (run.sh enforces most)
- chain id != 56 on read or broadcast RPC.
- vault code hash != `0x83cb61666d26f942fb8bd2f50d41be452ac552d12d11def06afd4252f0a9e407`.
- `pendingNalis(0,vault)==0` (opportunity harvested/consumed), `totalShares==0`, vault balance <4,900 NALIS.
- Sender BUSD < `CAPITAL_BUSD_WEI` or BNB gas balance 0; sender is a contract (`notContract` reverts).
- `CONFIRM_BROADCAST != YES` or `PRIVATE_KEY` unset in broadcast mode; any Forge simulation revert.
- Final ApeSwap sell output below `MIN_BUSD_OUT_WEI` (6.36 BUSD) reverts the sell tx; re-quote or abort.
- Gas price materially above ~0.33 gwei makes BUSD route unprofitable (gross 0.18182 BUSD vs ~1.25M gas).

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → BSC:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → BSC `0x4e8E101924eDE233C13e2D8622DC8aED2872d505`. Live quote 0.005 ETH: fee `2,221,427,205,652` wei (~$0.0033), output `4,997,778,572,794,348` wei pegged WETH `0x2170Ed0880ac9A755fd29B2688956BD959F933F8`, ~2 s. 0.00001 ETH is rejected `AMOUNT_TOO_LOW`; use ≥~0.001 ETH or CEX. Gas token BNB: swap part of WETH `0x2170...` → WBNB via PancakeSwap router `0x10ED43C718714eb63d5aA57B78B54704E256024E`, then `WBNB.withdraw()`. Funding BUSD: swap WETH/BUSD on PancakeSwap/ApeSwap. Fallback: Binance CEX withdrawal of BNB/BUSD to BSC, or Stargate/LayerZero.
- **BSC → ETH:** swap BUSD → pegged WETH `0x2170...`, bridge via Across BSC → Ethereum. Live quote 0.01 WETH: fee `10,715,167,433,786` wei (~0.107%), output `9,989,284,832,566,214` wei, ~8 s. Single-run net $0.154 is below practical bridge minimum (0.0002 WETH quote returns HTTP 400 `AMOUNT_TOO_LOW`); fallbacks: accumulate BUSD/BNB ≥~0.01 WETH and bridge once, CEX withdrawal to ETH, or hold BSC assets. Repatriation of one run is uneconomic.
- Gas cost is included in net: 1,249,438 gas × 0.05 gwei = 0.000062472 BNB (~$0.0275) at BNB $440.20.

## Private mempool / front-running
- Use **bloXroute Protect** `https://bsc.rpc.blxrbdn.com` (default `PRIVATE_RPC_URL`), **48Club** `https://privacy.bsc-rpc.com` / personal `https://{prefix}.rpc.48.club`, or **PancakeSwap MEV Guard** `https://bscrpc.pancakeswap.finance`. Never submit `deposit`/`withdrawAll` to a public mempool.
- A public pending `deposit` can be front-run by another EOA (same `notContract` eligibility) which harvests the 1,382.11 NALIS to its own stale-price shares first. The absolute prize (~$0.18) reduces rational copycat interest, but private routing is still required. Submit approve/buy/deposit/withdraw back-to-back. `notContract` prevents contract-based atomic wrapping/flashloans.

## Rollback / failure plan
- Buy swap lands but `deposit` reverts (opportunity harvested first or sender issue): EOA holds ~36,222 NALIS; approve router and swap back to BUSD (loss ≈ fees/price impact ~$0.12–0.15 + gas).
- `deposit` succeeds but `withdrawAll`/sell fails: shares/NALIS remain in EOA; call `withdrawAll()` (if shares still present) then sell NALIS via router.
- Final swap reverts on `MIN_BUSD_OUT_WEI`: NALIS stays in EOA; re-quote reserves and rerun sell with a fresh minOut.
- No contract deployed, no admin role, no bridge if pre-funded on BSC; no key/secret written to any file.
