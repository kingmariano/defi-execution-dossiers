# EX-395 — DeNet File Token v3 fake storage proof inflation drain — Polygon (chain id 137)

**Verdict: GO / `executable_within_budget`** — live fork-proven unprivileged path; expected all-in ETH-treasury net now ≈ **$23.23**, min capital ≈ **$1.64** (from ETH treasury) / ≈ **$0.11** prefunded on Polygon.

Read the full report at `../REPORT.md` and evidence at `../evidence/` before broadcasting.

## Files
- `src/DenetInterfaces.sol` — minimal interfaces for ProofOfStorage, Payments/TBY, StakerV2, NodeNFT, UserStorage.
- `src/ExitSeller.sol` — Uniswap V4 / Balancer V2 / Uniswap V3 exit + seed-buy helper.
- `script/Exploit.s.sol` — Foundry script (vm.startBroadcast reads `PRIVATE_KEY` from env; dry-run default).
- `script/ProofData.sol` — **placeholder**; `prepare.py` overwrites it with fresh proof constants (FILE_A/B, roots, ECDSA signatures, proof block/hash, size2, derived B).
- `prepare.py` — reads `RPC_URL`/`PRIVATE_KEY` from env, verifies fresh attacker A, computes the lower-bound TBY reward and grinds the PoS files for the current parent blockhash; never prints the key.
- `run.sh` — regenerates ProofData then runs Forge dry-run; broadcasts only with `CONFIRM_BROADCAST=YES`.
- `submit.sh` — guarded broadcast wrapper using optional `PRIVATE_RPC_URL` (Polygon Private Mempool / private RPC).
- `unsigned_tx.template.json` — transaction sequence template; `prepare.py` + `forge script` construct exact calldata at runtime.
- `foundry.toml` — solc 0.8.20, evm_version cancun (required for Uniswap V4 transient storage).

## Contracts
- DE token: `0x081Ec4c0e30159C8259BAD8F4887f83010a681DC` (18 decimals)
- Payments/TBY: `0x1a9b54A3075119f1546C52cA0940551A6ce5d2D0`
- ProofOfStorage v3: `0x4d37D386462D16e25079E5c6d24f5176E64C4118`
- TBY_Mined: `0xF98590aaeAcaC2Abfe29126b5BE8793714dc7553`
- StakerV2: `0x0F872713510626ECAfA51B8fb4c6c5D969840856` (rtTBY `0x442Ca15aB54B22b33F4C600B530a22aeA9D8EE4E`)
- NodeNFT: `0x9e8e137DCFd05aEC8208D379c5f5792b7aCf65c1`
- UserStorage: `0xC719dA7cec15A8dEF5488528498315F5A0b8d48d`
- Exit venues: Uniswap V4 PoolManager `0x67366782805870060151383F4BbFF9daB53e5cD6`; DE/USDT pool id `0xb1224a43c100c5443cf7ab8d32671efaf69bc34fbcbe0813d47ef42110c78ba8` (fee 200000, spacing 2000); Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` pools `0xe3cab...000e54` and `0xda53...000c9a`; Uniswap V3 SwapRouter02 `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` (WPOL/USDT 0.05% pool `0x9B08288C3Be4F62bbf8d1C20Ac9C5e6f9467d8B7`).

## Commands (copy-paste)
```bash
cd execution-campaign/reports/EX-395-denet-file-token-inflation-fake-proof/broadcast
export RPC_URL="https://polygon.drpc.org"      # Polygon mainnet RPC; no key in URL
# export PRIVATE_KEY=<from local wallet/secret manager>                     # FRESH attacker EOA; never commit or paste into files
# Recommended: prefund A with >= 2.5 POL and >= 0.02 USDT on Polygon.
# The script can swap 0.35 POL -> USDT -> ~33.77 DE seed if A has POL and no USDT/DE.
./run.sh                                       # prepares fresh proofs and dry-runs only
# Fork-only simulation with cheat-funded 25 DE + 5 POL (no real funds needed):
SIMULATE_FUND=1 ./run.sh
# Broadcast after reviewing and within ~5 minutes of prepare (256-block blockhash window):
CONFIRM_BROADCAST=YES ./run.sh
# Private submission (recommended):
export PRIVATE_RPC_URL="https://..."            # Polygon Private Mempool write-RPC endpoint or trusted private RPC
CONFIRM_BROADCAST=YES ./submit.sh
```
Funding from Ethereum treasury: Relay depository quote live at check: send `0.001 ETH` -> `27.9055075504660732 POL` (L1 gas ~0.000042 ETH, ~$0.07-0.17; fees included); fallback LI.FI Layerswap (0.00005 ETH fixed) or official Polygon PoS Bridge then swap PoS ETH -> POL on Uniswap V3. Do not reuse the same EOA after a prior proof (prepare.py aborts if UserStorage root/nonce is nonzero or 30-day credit unavailable).

## Expected output
- Local package simulation with `SIMULATE_FUND=1` at block ~99,937,xxx (2026-12-30) returned `usdtOut ≈ 23,615,456` raw USDT (23.615456 USDT) after consolidating Uniswap V4 USDT + Balancer WPOL via Uniswap V3, with ~0.417 POL native left and 2 wei DE dust.
- Fresh exploit fork test at pinned block `99933040` (2026-12-30T04:31:36Z): `[PASS] test_fullInflateExploit()` — DE final A `72,396.971323975426928149` (net new `72,371.971323975426928149` DE vs 25 DE seed); `[PASS] test_exitSwaps()` outputs: 19,891,688 raw USDT, 51.342698205998368005 WPOL (pool 1), 16.169764141795718967 WPOL (pool 2), 0.417394960248492635 POL.
- Expected all-in ETH-treasury net now ≈ **$23.23** (bridge/repatriate 24.9 USDT -> 0.015751602077747588 ETH; ~$0.14 residual USDT; live prices 2026-12-30T05:50Z).
- Explorer: https://polygonscan.com/address/0x4d37D386462D16e25079E5c6d24f5176E64C4118 , https://polygonscan.com/address/0x1a9b54A3075119f1546C52cA0940551A6ce5d2D0 , https://polygonscan.com/token/0x081Ec4c0e30159C8259BAD8F4887f83010a681DC

## Preflight / abort conditions
- `eth_chainId == 137`; code hashes must match pinned: DE `0x16d963...896f`, TBY `0xf49521...8f9d`, POS `0x52b66f...808c`, NodeNFT `0x87d7e6...5bea`, Staker2 `0xf33217...2425`.
- `prepare.py` aborts if A is not a fresh user (UserStorage root/nonce != 0 or 30-day period unavailable), if blockhash is zero, or if TBY lower bound <= 0.001 TBY. Run prepare immediately before dry-run/broadcast: `PROOF_BLOCK` must remain within the last 256 blocks (~8.5 min on Polygon); if older, re-run prepare (it rewrites ProofData.sol).
- Abort if `lastProofTime`/`getSystemReward` changed between prepare and execution (another proof landed first), if `nextNodeID != 75` (node threshold changed), or if dry-run reverts. Do not set `CONFIRM_BROADCAST=YES` if `SIMULATE_FUND` was used to fake funds on a live broadcast.
- Verify DE payout before selling is >= 60,000 DE (expected ~72,397 DE); verify exit quote is live; abort if A has no POL for gas (~2.5 POL prefunded).
- Private mempool: Polygon official **Private Mempool** write-RPC (launched 2026-04; request access/free tier at polygon.technology — put URL in `PRIVATE_RPC_URL`), or **bloXroute** `polygon_private_tx` at `https://api.blxrbdn.com/` with `Authorization: $BLXR_AUTH` and raw signed tx hex (pay-per-tx prepaid); fallback trusted RPC with high priority and no pre-published signed txs. Public mempool exposes the deployment/exploit sequence to copycats: they can re-run with their own signatures or front-run the exit swaps. The success path is atomic per tx but spans several proof/exits transactions; use private submission for all of them.
- Do not broadcast, sign, approve, or move funds from this package's test scripts; the user does so locally with their own env key.

## Rollback / exit plan
- If `makeDeposit` succeeds but later proof fails: 25 DE is deposited in Payments and A holds TBY ~0.036 + Renter token; retry with fresh proofs after `prepare.py` (rewrites ProofData for the new blockhash). If proof1 succeeds but proof2 fails, A holds the inflated TBY (~149 TBY) and node NFT 75; re-run prepare and retry proof2/close; TBY can also wait for next `minTimeToInflation` (5727 s) and re-proof. Max locked dust is 25 DE (~$0.012) + gas.
- If closeDeposit succeeds but an exit swap reverts, DE remains in A (no loss beyond gas); call `ExitSeller` functions manually or swap DE on Uniswap UI/Balancer; approved helper `ExitSeller` is stateless and cannot pull funds back except for the approved amount called by the user in that tx.
- If bridge funding arrives after execution, funds remain on Polygon; convert WPOL/POL -> USDT via the same Uniswap V3 WPOL/USDT 0.05% pool and bridge via Relay (USDT -> ETH) or fallback Polygon PoS Bridge / LI.FI.
- No private keys, mnemonics, or key-bearing RPC URLs are stored in this package.
