# EX-338 — Unlock Protocol PublicLock V14 empty-purchase gas-refund drain — Gnosis

**Verdict: GO / executable_within_budget.** Target lock `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19`
holds 98 BREAD (`0xa555d5344f6FB6c65da19e403Cb4c1eC4a1a5Ee3`) with `gasRefundValue = 1e18` (1 BREAD).
98 empty `purchase([],[],[],[],[])` calls in one deployment transaction drain all 98 BREAD to the
deployer EOA. Net expected after Curve sale + Relay funding/repatriation ≈ **$97.40** (see REPORT.md).

## Files
- `src/UnlockDrainer.sol` — helper contract; its constructor reads `gasRefundValue()` and lock BREAD
  balance, loops `balance / refund` empty purchases, and transfers all BREAD received to `msg.sender`
  (the deployer EOA) in the same tx.
- `src/DrainScript.s.sol` — Foundry script reading `PRIVATE_KEY` from env via `vm.envUint`, then
  `vm.startBroadcast(pk) -> new UnlockDrainer() -> vm.stopBroadcast()`.
- `run.sh` — **dry-run/simulation only** against Gnosis fork at pinned block 50,048,239.
- `submit.sh` — guarded broadcast (requires `CONFIRM_BROADCAST=YES`, env `PRIVATE_KEY`, env `RPC_URL`,
  chain id 100 check and live preflight lock balance >= gasRefundValue).
- `unsigned_tx.json` — unsigned deployment tx template (bytecode, chainId 100, gasLimit 4,878,143,
  gasPrice 200 wei, `from`/`nonce` placeholders).
- `foundry.toml` — solc 0.8.24, no external dependencies (forge-std not required).

## Addresses (Gnosis chain id 100)
- Lock proxy: `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19` (PublicLock V14, impl `0xEAD6D1877452383AB5F74C689B6C3d0538FD3008`)
- BREAD token: `0xa555d5344f6FB6c65da19e403Cb4c1eC4a1a5Ee3` (18 decimals)
- Exit Curve pool BREAD/WXDAI: `0xf3d8F3DE71657d342Db60DD714c8A2ae37EaC6b4` (coin 0 BREAD, coin 1 WXDAI)
- WXDAI: `0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d`
- Explorer: https://gnosisscan.io/address/0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19

## Exact commands (no keys in files/commands)
```bash
# 1) Dry-run simulation (no PRIVATE_KEY needed; ephemeral simulation key generated in-memory)
cd broadcast
./run.sh
# expected: "SIMULATION COMPLETE", 98 BREAD transferred to deployer, Estimated total gas used 4,878,143

# 2) Preflight after funding Gnosis xDAI for gas; then broadcast ONLY with explicit confirmation
export RPC_URL="<YOUR_GNOSIS_RPC_URL>"
export PRIVATE_KEY="<YOUR_PRIVATE_KEY_FROM_ENV>"   # never written to disk
PIN_BLOCK=50048239 ./run.sh                        # optional re-simulate
CONFIRM_BROADCAST=YES ./submit.sh
```
If `PRIVATE_KEY` is exported, `run.sh` uses it only for local simulation; it still never broadcasts.
`submit.sh` aborts unless `CONFIRM_BROADCAST=YES`, chain id is 100, and lock BREAD balance >= refund.

## Expected output
- Dry-run simulation trace: 98× `purchase([], [], [], [], [])`, lock BREAD balance 98e18 -> 0,
  `UnlockDrainer` receives 98e18 and transfers 98e18 BREAD to the deployer EOA; then contract deploys
  with `PURCHASES = 98`.
- Estimated gas: actual fork constructor gas **3,777,118**; `eth_estimateGas` **3,795,912**; script
  gasLimit **4,878,143** (well below Gnosis block gas limit 16,999,984 at pin).
- Post-broadcast check: `cast call $BREAD 'balanceOf(address)(uint256)' 0x3448...` returns 0; the
  deployer EOA BREAD balance increases by 98e18.

## Abort / preflight conditions
- Abort if `gasRefundValue() == 0`, `tokenAddress() != BREAD`, lock BREAD balance < `gasRefundValue`,
  `publicLockVersion() != 14` (implementation upgraded), or lock already drained.
- `submit.sh` aborts on wrong chain id, missing env vars, or missing `CONFIRM_BROADCAST=YES`.
- If simulation fails or balance changed between simulation and broadcast, do not broadcast.

## Private mempool / ordering
Gnosis Chain (AuRa validator set) has **no public Flashbots/MEV Blocker private relay**
(`rpc.mevblocker.io` returns chainId 1 only; verified). Submit directly to a low-latency Gnosis RPC /
validator endpoint; the constructor drains all 98 BREAD in **one atomic transaction**, so two
transactions cannot split the balance. Copycat risk: a watcher who sees the tx could copy the same
bytecode with higher gas; first included tx wins, and worst-case loss is only gas (~$0.0000007 at 135
wei, ~$0.0049 at 1 gwei). Do not split into multiple transactions.

## Funding and exit
- ETH -> Gnosis: Relay (`api.relay.link`) ETH mainnet -> native xDAI; live quote 0.0005 ETH ($0.772)
  -> 0.745883 xDAI ($0.746), fee ~$0.031 incl mainnet gas, ~3 s; fallback canonical Gnosis bridge/CEX.
- Exit: approve BREAD to Curve pool, `exchange(0,1,98e18,min_dy)` -> ~97.916 WXDAI, unwrap WXDAI to
  xDAI, Relay xDAI -> ETH mainnet; quote 98.9 xDAI -> 0.063741 ETH ($98.41), cost ~$0.47, ~4 s.

## Rollback / failure handling
- The drain deployment is atomic: either all 98 BREAD are transferred to the EOA or the tx reverts
  and no BREAD moves (only gas lost).
- If exit swap fails/slippage too high, BREAD remains in the EOA; retry with lower size or alternate
  Curve/HNY pool or hold. If Relay is down, use canonical Gnosis bridge or CEX/OTC to sell BREAD.
