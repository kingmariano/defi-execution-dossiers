# EX-196 OCTOplace — guarded broadcast package (NO-GO at live state)

**Verdict: NO-GO · Category: `no_go`.** The replay bug is live in `SwapFlat.removeListingById`
on Theta mainnet (chain 361) and Kava EVM (chain 2222), but the extractable value is dust:
Theta v1 `0x6E4c...Df1` holds **50 TFUEL** (≈ **$0.2914**), Kava v1 `0x61F9...b925` holds
**1.007003 KAVA** (net +1 KAVA ≈ **$0.0273**). Live fragmented writes at fresh pins:
Theta block **37185972** (`0xae7d2b…7b1c`) balance `50e18`, `getTxCharge()=10e18`, listing 3
`isCancelled=true` and owner `removeListingById(3)` eth_call succeeds (`0x`);
Kava latest read block **24098874** (`0x0707c3…82b1`), fork test block **24098702** PASS
(swap balance 1,007,003,000,000,000,000 → residual 7,003,000,000,000,000, attacker +1 KAVA).
Theta and Kava bytecode sizes/keccak hashes match dossier (`19233` / `0x9934…c1da`; `10909` /
`0xd34b…8a3a`), and all five v1 selectors are present (note dossier mis-mapped two selectors;
see `evidence/source_excerpts.md`).

**Economics (live prices at evidence/prices_llama.json):**
- Theta: gross 50 TFUEL = `$0.29143`; 1.2M gas × 4e12 wei/gas = 4.8 TFUEL = `$0.02798`; net
  target-chain = **`$0.26345`** (45.2 TFUEL). Min working capital 14.8 TFUEL (`$0.0863`).
- Kava: gross +1 KAVA = `$0.02729`; measured fork gas 947,659 × 1 gwei = 0.000947659 KAVA =
  `$0.0000259`; net target-chain = **`$0.02726`**. Min working capital 0.500947659 KAVA
  (`$0.0137`).
- Combined target-chain net = **`$0.29072`** (`$0.29`), far below `$5`.
- **Repatriation to ETH treasury:** no trust-minimized Theta bridge is live (Meter Passport
  page: "Bridge transfers are temporarily unavailable", checked 2026-12-24); fallback is
  Binance/Cex (KYC). Binance ETH ERC20 withdrawal fee `0.00015 ETH` = `$0.2306` and minimum
  `0.001 ETH` = `$1.5373`; USDT ERC20 min `5 USDT`. The combined `$0.29` profit cannot meet any
  standalone withdrawal minimum; if an account already has ≥0.001 ETH, marginal net after
  funding fees (2.8 TFUEL + 0.002 KAVA = `$0.0164`), withdrawal fee and ~0.2% trading fee is
  **`$0.0431`**. Adding self-custody ETH deposit gas (~$0.05) drives standalone net to ~$0.
  **Realizable standalone to ETH treasury = `$0.00`; max marginal with existing CEX balance =
  `$0.04`.** Target-chain accounting value remains `$0.29` but is not standalone-repatriable.
- **No flashloan required:** required capital is dust (Theta 14.8 TFUEL `$0.0863`; Kava
  0.50095 KAVA `$0.0137`; total `$0.10`). Canonical Aave V3 Pool / Balancer V2 Vault have code
  size 0 on both chains; WKAVA `0xc86c…A225b` has 8.39M KAVA native backing but no flash source.
  Not loopable (single balance drain, then residual < txCharge).

## Files
- `script/OctoplaceExploit.s.sol` — `OctoplaceExecutor` (deploys minimal MockNFT, creates one
  listing, calls `removeListingById` `count` times atomically, forwards all native proceeds to
  beneficiary) + Foundry script reading `PRIVATE_KEY` from env only. Checks chain id 361/2222,
  code size, balance, `getTxCharge`, and requires `CONFIRM_EXECUTE=yes` + `ACK_BELOW_5USD=yes`
  when `EXECUTE_MODE=1`.
- `run.sh` — **default `--dry-run`**; chain-id/code-hash/balance/txCharge preflight;
  `--broadcast` requires explicit flag plus both env gates.
- `submit.sh` — alternate read-only preflight/guarded entry point; default dry-run.
- `unsigned_tx.json` — unsigned deployment + `attack(address)` tx templates for Theta and Kava.
- `foundry.toml` — solc 0.8.17, `evm_version = "istanbul"` (Theta compatibility), no libs.

## Env vars (names only — never commit values or key-bearing RPC URLs)
- `RPC_URL` — Theta mainnet RPC (chain 361) or Kava EVM RPC (chain 2222); script detects chain.
- `PRIVATE_KEY` — sender key via env only.
- `FORGE_BIN` — Foundry binary; default `forge`.
- `CONFIRM_EXECUTE=yes` — required for `--broadcast`.
- `ACK_BELOW_5USD=yes` — **NO-GO guard override** required for `--broadcast`.
- `PRIVATE_RPC_URL` — optional direct validator/own-node RPC for `--broadcast`.

## Addresses
| Chain | Contract | Address | Runtime size / keccak256 | Live state |
|---|---|---|---|---|
| Theta 361 | SwapFlat v1 | `0x6E4c614da85DD861E08f84706742239dBA892Df1` | 19,233 B / `0x993435c3…c476c1da` | 50 TFUEL; txCharge 10 TFUEL |
| Theta 361 | DataFlat v1 | `0xdfB00e816bC17f46f90aeD507f9e36C3C1db1f53` | 13,050 B | 17 listings; listing 3 cancelled |
| Kava 2222 | SwapFlat v1 | `0x61F91266F6abEA61447E00EB781A3c38a3D1b925` | 10,909 B / `0xd34b5d41…c548a3a` | 1.007003 KAVA; txCharge 0.5 KAVA |
| Kava 2222 | DataFlat v1 | `0xd676051dAC65E1a96ab738e94F6a5a91905dC582` | 6,990 B | 13 listings; listing 1 completed (old 0.001 KAVA charge) |
| Theta 361 | v2 proxies | `0xa53693f5…afac7`, `0x14459D6C…5781b` | 2,206 / 2,227 B | 0 native balance, txCharge 0 |
| Kava 2222 | v2 proxy | `0xBfb7Dde2…4842` | 2,206 B | 0 native balance |

## Exact commands
```bash
cd execution-campaign/reports/EX-196-octoplace-remove-listing-replay/broadcast
export RPC_URL="<Theta mainnet RPC or Kava EVM RPC>"  # chain id must be 361 or 2222
export PRIVATE_KEY="<your key>"                        # env only; never write to a file

# 1) DRY-RUN simulation (default; no tx broadcast)
./run.sh --dry-run

# 2) LIVE (NOT RECOMMENDED — NO-GO): requires both gates
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./run.sh --broadcast
```
Alternate preflight:
```bash
./submit.sh --dry-run
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./submit.sh --broadcast
```

## Expected output / preflight
Theta preflight: `chain=361`, `code_len=19233`, matching code hash, `balanceWei=50000000000000000000`,
`txChargeWei=10000000000000000000`; dry-run emits `swap_balance_before=50000000000000000000`,
`expected_net_target_wei=50000000000000000000`, then simulated `profit_wei=50000000000000000000`
and `swap_balance_after=0`. Kava: `chain=2222`, `code_len=10909`, matching hash,
`balanceWei=1007003000000000000`, `txChargeWei=500000000000000000`; dry-run simulated
`profit_wei=1000000000000000000`, `swap_balance_after=7003000000000000`.
Evidence: `evidence/fork_kava_fresh.log` (block 24098702 PASS; gas breakdown deploy 214,635,
approve/mint 92,002, createListing 196,816, remove 79,004/56,601/56,613), and Theta live
`eth_call` removeListingById(3) on already-cancelled listing succeeds at block 37185972
(`evidence/live_reads_raw.json`).

## Abort conditions (hard)
1. Chain id not 361 or 2222; code size not 19,233 (Theta) / 10,909 (Kava) or code hash differs
   from the pinned hashes.
2. SwapFlat native balance changed from `50e18` (Theta) / `1,007,003,000,000,000,000` (Kava),
   or `getTxCharge()` changed from `10e18` / `5e17` (another caller drained or admin changed fee).
3. Missing `PRIVATE_KEY`/`RPC_URL`; missing `CONFIRM_EXECUTE=yes` or `ACK_BELOW_5USD=yes` for
   `--broadcast`; attacker balance below deposit + gas; RPC failure.
4. Expected net < `$5` (run.sh/script guard; dossier is NO-GO). Do not override unless you
   accept a sub-$5 result.

## Explorer links
- Theta SwapFlat: https://explorer.thetatoken.org/address/0x6e4c614da85DD861e08f84706742239dBA892Df1
- Theta DataFlat: https://explorer.thetatoken.org/address/0xdfB00e816bC17f46f90aeD507f9e36C3C1db1f53
- Kava SwapFlat: https://kavascan.com/address/0x61F91266F6abEA61447E00EB781A3c38a3D1b925
- Kava DataFlat: https://kavascan.com/address/0xd676051dAC65E1a96ab738e94F6a5a91905dC582

## Private mempool / ordering (Theta, Kava)
- **Theta mainnet:** no known Flashbots/MEV Blocker/builder private relay; transactions are
  ordered by Theta validators/consensus. Submit via direct RPC or own node (`PRIVATE_RPC_URL`),
  keep the entire flow in one atomic `OctoplaceExecutor.attack()` call. A public-mempool copycat
  could copy the same tx; because the swap balance is drained by the first successful tx, the
  copycat race costs only gas but could steal the `$0.29` pool.
- **Kava EVM:** Cosmos/Tendermint mempool is visible to validators; no private builder bundle
  endpoint found. Mitigations: single atomic helper tx (no interleaving of create/removes),
  direct validator/own-node RPC (`PRIVATE_RPC_URL`), low value limits searcher interest. A
  front-runner replacing the tx with the same attack drains the balance; our tx then reverts
  (only gas lost).

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Theta:** Meter Passport (`passport.meter.io`) historically bridged Theta↔Ethereum/BSC/
  Avalanche, but live page returns "Bridge transfers are temporarily unavailable" (checked
  2026-12-24; fee/time/min UNVERIFIED while disabled). Fallback: Binance (KYC) — buy/withdraw
  TFUEL on Theta network; public fee trackers list withdrawal fee **2.8 TFUEL**, minimum
  **5.6 TFUEL**, withdrawal/deposit open as of 2026-12-24. Thirdweb advertises a Theta bridge
  but exact contract/fee/min was not verifiable (UNVERIFIED fallback). Funding 14.8 TFUEL costs
  ~$0.086 + CEX spread/network fee.
- **Theta → ETH:** deposit TFUEL to Binance (Theta network, KYC), sell to ETH/USDT, withdraw
  ETH ERC20: fee **0.00015 ETH** (`$0.2306`), minimum **0.001 ETH** (`$1.5373`); or USDT ERC20
  min **5 USDT**, fee `$0.40–0.60`. Standalone profit `$0.291` is below every minimum; cannot
  be withdrawn standalone. Fallback: hold TFUEL/TNT-20 quoted on ThetaSwap (no deep stable pool
  verified) or custodial swap (GhostSwap/xswap; KYC/AML/min UNVERIFIED).
- **ETH → Kava EVM:** Stargate Finance supports wETH/USDT on Kava EVM (Kava docs); native KAVA
  acquisition via Binance KAVA EVM (fee **0.002 KAVA**, min **0.1 KAVA**) or IBC from Cosmos.
  Axelar was reported paused by Kava on 2026-11-14 (current status UNVERIFIED); do not rely on
  it without rechecking. Stargate fee/min for `$0.03` is not economic.
- **Kava → ETH:** deposit KAVA to Binance KAVA EVM (KYC), sell, withdraw ETH (fee `$0.2306`,
  min `$1.5373`) — standalone impossible; or swap KAVA→USDT on Kava DEX then Stargate USDT to
  Ethereum (bridge fixed fee/min dominates `$0.027` profit). Realizable standalone to ETH
  treasury = **$0.00**. Combined marginal with a pre-existing Binance balance ≥0.001 ETH:
  **`$0.043`** (after funding fees/trading/withdrawal; before any self-custody ETH deposit gas).

## Rollback / failure plan
- If deployment succeeds but `attack()` reverts: executor holds 0 tokens and no swap-owner
  privileges; retry only if preflight still shows unchanged balance/txCharge, or abandon (loss =
  gas + deployment only; deposit is only sent inside `attack()`).
- `attack()` is atomic: if it lands, all withdrawals and forwarding to beneficiary happen in the
  same transaction; no second leg to fail. If another attacker drains first, our call reverts
  (`swap balance below txCharge`/profit guard) and only gas is lost.
- Exit: if you proceed despite NO-GO, keep proceeds as TFUEL/KAVA or deposit to a CEX only with
  an existing balance meeting withdrawal minimums; worst-case stranded value ~$0.29.
