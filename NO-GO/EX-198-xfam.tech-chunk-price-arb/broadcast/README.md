# EX-198 — xfam.tech chunked-buy + self-subject fee rebate — guarded broadcast package

**Verdict: NO-GO (category `no_go`).** See `../REPORT.md` and `../verdict.json`.
The bug is live and simulated successfully, but gross profit is capped at
47,500,000,000,000 wei ETH ($0.0727); net after fee is ~$0.052, and L1 repatriation
gas alone is ≥ $0.043-$0.085. No key or key-bearing URL is stored here.

## Addresses (Starknet mainnet, SN_MAIN)

| Role | Address / class hash |
|---|---|
| xfam shares v1 (escrow) | `0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314` |
| class hash | `0x1c3042c09b3759f1a1475213653da0713533db2924666ce5f42ad26524a7080` |
| ETH (ERC20, 18 decimals) | `0x049d36570d4e46f48e99674bd3fcc84644ddd6b96f7c741b1562b82f9e004dc7` |
| STRK fee token | `0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d` |
| protocol fee destination | `0x7d80a3f9fc61a1a353a28c1bf9c98c6eb8ea2f99c7fd2f3a4601aa9440bf13c` |
| StarkGate ETH bridge L2 | `0x073314940630fd6dcda0d772d4c972c4e0a9946bef9dabf4ef84eda8ef542b82` |
| StarkGate ETH bridge L1 | `0xae0Ee0A63A2cE6BaeEFFE56e7714FB4EFE48D419` |

Explorer: https://voyager.online/contract/0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314

## Files

- `xfam_exploit.py` — chain-native Python script. Default `--dry-run`: read-only
  `starknet_simulateTransactions` at the latest block (no key, no broadcast). `--broadcast`:
  signs/sends the atomic 7-call multicall via `starknet-py` (Account.execute_v3 auto-estimate)
  only when `CONFIRM_BROADCAST=YES`, `STARKNET_PRIVATE_KEY`, `ATTACKER_ADDRESS`,
  `STARKNET_RPC`/`RPC_URL` are set in env.
- `run.sh` — dry-run default; `--broadcast` guard.
- `submit.sh` — guarded wrapper requiring `CONFIRM_BROADCAST=YES`.
- `unsigned_tx.json` — unsigned invoke-v3 template (from read-only simulation at block
  20021865; replace sender/nonce and every `shares_subject` with real attacker address).
- `requirements.txt` — `starknet-py==0.30.0` (only needed for broadcast; dry-run is stdlib).

## Exact commands

```bash
cd execution-campaign/reports/EX-198-xfam.tech-chunk-price-arb/broadcast

# Dry-run simulation (no key, no broadcast)
STARKNET_RPC="$STARKNET_RPC" ./run.sh --dry-run
# Expected lines:
#   preflight: escrow=164161782731936 fees={'protocol': 25000000000000000, 'subject': 50000000000000000, ...}
#   build: 7 calls, sum_required=2756250000000000 wei
#   simulate: reverted=False attacker_delta_wei=47500000000000 escrow_delta_wei=-151500000000000 fee_dest_delta_wei=104000000000000
#   fee: overall_fee_fri=~3.23e17 (~0.323 STARK); native fee ~0.0000137 ETH equiv

# Broadcast (only if user explicitly accepts NO-GO economics)
pip install -r requirements.txt   # in an isolated venv
export STARKNET_RPC="$STARKNET_RPC"
export STARKNET_PRIVATE_KEY="<private key>"
export ATTACKER_ADDRESS="0x<fresh account with 0 xfam shares for itself>"
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

No literal key in commands/files; key is read from env only. Required account:
a deployed Starknet account with ≥ 0.0027 ETH working capital and ≥ 0.4 STRK fee
(the exploit is one atomic multicall; if any call reverts the whole tx reverts
and only the L2 fee is lost).

## Preflight / abort conditions (enforced in script)

- `xfam` class hash == `0x1c3042...a7080`; protocol fee destination == `0x7d80...f13c`.
- Fees exactly protocol 2.5%, subject 5%, holder 5%, referral 20%.
- Escrow ETH balance ≥ 151,500,000,000,000 wei (sell payout requires this after buys).
- `get_shares_supply(ATTACKER_ADDRESS) == 0` (fresh subject; otherwise chunk prices differ).
- Broadcast: sender ETH ≥ 0.0027 ETH and STRK ≥ 0.4 STRK; abort on any preflight error.
- Dry-run aborts if attacker delta != 47,500,000,000,000 wei or simulation reverts.

## Private mempool / ordering

Starknet has **no public mempool**; transactions go to the sequencer/gateway via RPC and
are ordered by the sequencer (no Flashbots/MEV relay). Mitigation: the exploit is a single
atomic multicall (`approve + 5×buy_shares + sell_shares`) so there is no intermediate state
to front-run; submit via a reputable direct RPC/your own node and avoid announcing calldata.
A copycat can only race the same atomic tx; if it drains escrow first, your tx reverts and
you lose only the ~$0.02 L2 fee (no principal loss). Worst-case loss = fee ~$0.021.

## Rollback / exit

The tx is atomic: if the final `sell_shares` ETH transfer cannot be paid (escrow drained or
preflight stale), the entire multicall reverts. Nothing is left in a partial state. Profit is
already native ETH inside the attacker's Starknet account after the tx; exit to Ethereum L1
uses StarkGate ETH bridge L2 `0x0733...2b82` (`withdraw` burns ETH / sends message) and
StarkGate L1 `0xae0E...D419` claim after message finalization (hours; L1 claim gas at live
0.278 gwei = $0.0426-$0.0852 for 100k-200k gas), which exceeds the $0.052 profit — hence NO-GO.
Fallback: keep ETH on Starknet / swap via Ekubo to USDC and use a CEX/Layerswap route with KYC.
