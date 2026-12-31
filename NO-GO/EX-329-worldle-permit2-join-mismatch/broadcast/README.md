# EX-329 Worldle Permit2 mismatch drain — broadcast package (NO-GO; guarded audit reproduction)

**Verdict: NO-GO (`no_go`)**. `Royale.joinWithPermit` and legacy `Duel.joinWithPermit` call
Permit2 `permitTransferFrom` with caller-supplied `transferDetails` (requestedAmount can be 0) and
then `_join` using `permit.permitted.amount` and a caller-supplied `token`. An attacker creates an
unbacked game with `resolver=attacker`, self-signs the resolution, and drains pooled tokens. The
bug is live and fork-proven at World Chain block 39631999, but live extractable value is only
**~$2.10 net** (7 WLD = ~$1.67 gross; plus ~$0.48 from airdropped ERC20s; DLY ~$0), below the $5 GO
threshold. Do not broadcast as profit.

## Live addresses (World Chain, chain id 480, pin block 39631999)
- Royale: `0x03D6ec933E452283a0CaC468F487F327d1baE9ba` (9,668 B, keccak
  `0xd867251b554680ee0940e0ca5420989e7814ffcd11854890f9728e4d4c0071d1`), holds 7 WLD + 156 DLY
  + 66 airdropped ERC20s; WLD `0x2cFc85d8E48F8EAB294be644d9E25C3030863003`, DLY
  `0x10A115DBC188B5217Cf914FDfa1B39104f203868`
- Duel: `0xDD7F09089ECA6759232c0C088326Dc2cBC04971F` (10,122 B, same bug; 0 WLD/0 DLY, 22 airdrops)
- Daily: `0xae4456BDED0a265dc6EF5832132F2117f18C47BD` (3,467 B; holds 985,342,565 DLY; separate
  WorldID claim contract, not the joinWithPermit bug)
- Permit2: `0x000000000022D473030F116dDEE9F6B43aC78BA3` (domain separator
  `0x7bbefd3f28aeae3614be24b551808c46797d48ce4b30bf73580ba9383c1edcf7`)
- WLD l1Token `0x163f8c2467924be0ae7b5347228cabf260318753`; L2 bridge `0x4200...0010`
- Explorer: https://worldscan.org/address/0x03D6ec933E452283a0CaC468F487F327d1baE9ba

## Files
- `script/WorldleDrain.s.sol` — Foundry script. Builds Permit2 signature and resolver signature locally;
  dry-run simulates draining `AMOUNT` of `TARGET_TOKEN` (default 7 WLD) from Royale.
- `foundry.toml` / `remappings.txt` — solc 0.8.28, forge-std vendored under `lib/` (unlisted).
- `run.sh` — chain/code-size/balance preflight; dry-run default; explicit gated `--broadcast`.
- `submit.sh` — refuses broadcast unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX329_NO_GO`,
  `PRIVATE_KEY`, and `RPC_URL` are set.
- `unsigned_txs.json` — unsigned calldata templates and live state summary.

## Exact commands (env names only; never put keys in files)
```bash
cd execution-campaign/reports/EX-329-worldle-permit2-join-mismatch/broadcast
export RPC_URL="https://worldchain-mainnet.g.alchemy.com/public"   # or trusted/own node
export PRIVATE_KEY="<fresh EOA key from env>"                       # never echo/commit
export FORK_BLOCK=39631999                                          # optional dry-run pin
bash run.sh --dry-run                                               # default simulation; no broadcast
# Broadcast is NOT recommended (NO-GO):
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX329_NO_GO bash submit.sh --broadcast
```
Optional env: `TARGET_TOKEN` (default WLD), `AMOUNT` (default 7000000000000000000),
`PERMIT_NONCE` (default 0; must be unused in Permit2 nonceBitmap), `DRY_RUN_ONLY`.

## Expected dry-run output
Preflight: `chain=480 royale_code_bytes=9668 royale_WLD_wei=7000000000000000000 target=0x2cFc... amount=7000000000000000000`.
Script logs chain/token/balances, simulates `joinWithPermit` + `resolve`, returns gameId
`0x89803d150851c606807d36bae15ca63880d6c9eeb7cdd2be2b9d6c4d4adcfd45` for the default run, shows
attacker receives 7 WLD and Royale balance goes to 0, and prints
`EX-329_NO_GO: live total realizable value is ~$2.10, below the $5 GO threshold.` It does not
broadcast unless `--broadcast` + confirmation env are present.

## Abort conditions
- chain id != 480; Royale code size != 9668; `AMOUNT` > Royale balance of target token;
  Permit2 nonce already used; target token zero; missing `CONFIRM_BROADCAST`/key/RPC; any
  RPC/decode/simulation revert. Use a fresh EOA with no EIP-7702 delegated code (some well-known
  test addresses on World Chain have EIP-7702 delegation code; Permit2 would use EIP-1271 and fail).

## Private mempool / ordering
- World Chain is an OP Stack L2 with a centralized sequencer and **no public pending-tx mempool**
  and no documented Flashbots/MEV-Blocker/builder private relay. Submit through a trusted RPC/own
  node after dry-run; ordering is sequencer priority/FIFO.
- Copycat: the drain is atomic in one transaction (`joinWithPermit` + `resolve` sent sequentially
  from the attacker, or bundled by a builder if supported). Output goes to the attacker's
  `winners` address; a copier cannot redirect it. A copier could replicate the same drain first,
  which is a race on the pooled balances (7 WLD) — low value, not profitable MEV.

## Rollback / exit plan
- If broadcast lands the first tx (`joinWithPermit`) but the `resolve` tx fails, the attacker has
  created an unbacked game with resolver=attacker and no token was pulled (requestedAmount=0); the
  game can be resolved later with a fresh resolver signature (signature does not expire) or left
  unsettled (no loss except gas). No allowance/permit token transfer occurred; Permit2 nonce is
  consumed only for the permit, so a retry needs a new `PERMIT_NONCE`.
- Exit: WLD received can be sold on World Chain Uniswap V3 WLD/USDC.e 0.3% pool
  `0xC19BC89ac024426F5A23c5bb8bc91D8017c90684` (466k WLD / 30k USDC.e live), then Across USDC.e
  World→Ethereum (fee ~1.46% at $1.67, fill ~7 s), or canonical WLD bridge (7-day challenge).
  Realizable WLD exit net ~$1.64; total all-token net ~$2.10 < $5.

## Cross-chain / treasury note
ETH (native gas on World Chain; WETH predeploy `0x4200...0006`) funds gas: Across Ethereum→World
live quote 0.01 ETH -> 0.009998721771 ETH, fee 0.000001278 ETH (~$0.002), fill ~2 s, minDeposit
~0.000325 ETH (~$0.50). Fallback: canonical OP Stack bridge (slow), Relay/LiFi, CEX. Gas cost is
~$0.001 per drain tx + negligible L1 data fee (GasPriceOracle `l1BaseFee` 73,201,123 wei;
`getL1Fee` for 500-byte sample 1,468,373,991 wei).
