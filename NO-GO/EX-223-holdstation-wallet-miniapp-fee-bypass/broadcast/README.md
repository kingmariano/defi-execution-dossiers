# EX-223 Holdstation Wallet miniapp zero-fee bypass — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. The World Chain proxy `0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0`
(implementation `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2`) accepts caller-supplied fee = 0 on
`fillQuoteEthToToken` / `fillQuoteTokenToToken` / `fillQuoteTokenToEth`, bypassing the published
0.6% fee. This is a discount on the caller's **own** swap, not extractable profit: a $1,000
round-trip still loses the venue fee (~$5.99 even at zero Holdstation fee; -$17.94 at the honest
0.6% fee). Router-held residuals (77.871 WLD ≈ $20.17 + 24.368866 USDC.e ≈ $24.36) are owner-only
and have no unprivileged sweep path (6/6 fork tests at block 39404207). Do not broadcast as income.

## Addresses (World Chain, chain id 480)
- Router proxy: `0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0` (806 B, EIP-1967 impl slot
  `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc`)
- Implementation: `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2` (10,002 B)
- Owner/ProxyAdmin owner: `0xD77982DFA1Cb0fC3e22e2d353dbE0e9B4f1D60D9` (EOA)
- Fee receiver: `0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23` (EOA)
- Permit2: `0x000000000022D473030F116dDEE9F6B43aC78BA3`; WETH
  `0x4200000000000000000000000000000000000006` (allowlisted target)
- Held balances: router 77.871075336120266330 WLD (`0x2cFc...3003`, 18 dp) + 24.368866 USDC.e
  (`0x79A0...24d1`, 6 dp); legacy router `0x297eea7f0E6216AEed83651804D091B65C3A8e9C` 739 raw USDC.e
  + 162,017,002,035 wei ETH (owner-only)
- Explorer: https://worldscan.org/address/0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0

## Files
- `script/HoldstationZeroFeeDemo.s.sol` — preflight; dry-run by default; broadcast branch calls
  `fillQuoteEthToToken(WETH, WETH, deposit(), 0, 0)` with 0.001 ETH only when both
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO` and `PRIVATE_KEY` are set.
- `foundry.toml` — solc 0.8.28, no dependencies.
- `run.sh` — chain/impl/code-size/owner/feeReceiver/allowlist preflight; dry-run default; explicit
  broadcast path.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST`, `PRIVATE_KEY`, and `RPC_URL` are all provided.
- `tx_unsigned.json` — unsigned illustrative template (not signed, not broadcast).

## Exact commands
```bash
cd execution-campaign/reports/EX-223-holdstation-wallet-miniapp-fee-bypass/broadcast
export RPC_URL="https://worldchain-mainnet.g.alchemy.com/public"  # or trusted RPC
bash run.sh                                   # DRY-RUN preflight + simulation by default; sends nothing
# Only to reproduce the loss/neutral wrap demo:
export PRIVATE_KEY="<from your own env>"      # never commit; never echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `DEMO_AMOUNT_WEI`.

## Expected output (dry-run)
Print preflight line (chain=480, proxy 806 B, impl 10,002 B, held residual WLD/USDC) and console log
`DRY_RUN: preflight OK ... VERDICT NO-GO`; no tx broadcast. The demo wrap returns WETH equal to
msg.value minus 0 (fee=0) — no profit, just wrapping your own ETH.

## Abort conditions
- chain id != 480; proxy code size != 806; impl size != 10,002; EIP-1967 slot != `0x7f0D...c0A2`;
  owner != `0xD779...60D9`; feeReceiver != `0x23e8...4e23`; WETH not allowlisted; `CONFIRM_BROADCAST`
  missing; `PRIVATE_KEY` missing for broadcast; any RPC/decode failure.

## Private mempool / ordering
- World Chain is an OP Stack L2 with a centralized sequencer and **no public pending-tx mempool and
  no documented Flashbots/MEV-Blocker/builder private relay**. Submit through a trusted RPC
  (`RPC_URL`; own node or Alchemy/QuickNode endpoint) after dry-run; ordering is sequencer FIFO /
  priority-fee. No bundle API is documented for World Chain. Mitigation: atomic single tx,
  `minOut`/slippage guards inside the external venue calldata, preflight simulation, split size.
- Copycat risk: the call is a self-funded swap with output sent to `msg.sender`; a copier cannot take
  your output. The only value is avoiding the 0.6% fee on your own trade, so there is no profitable
  MEV opportunity to steal. A sandwich on the DEX leg remains possible if calldata has no min-out.

## Rollback / exit plan
- The demo wrap is a single atomic tx (ETH → WETH to sender). If it reverts, no state change. If it
  lands, the sender simply holds WETH; unwrap via WETH.withdraw if desired. No allowance, lock, or
  maturity; revoke nothing because fillQuoteEthToToken with WETH deposit uses no Permit2/token pull.
- For a token-to-token call, Permit2 nonce is consumed on success; if it fails, nonce is not consumed.
  Never reuse a signed Permit2 permit across chains.
