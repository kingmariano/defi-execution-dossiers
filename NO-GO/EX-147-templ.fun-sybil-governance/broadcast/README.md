# EX-147 — templ.fun sproto-studio Democracy Sybil governance — Base broadcast package

**Verdict: NO-GO · no_go · Base mainnet (chainId 8453) · pinned block 74786291 (2026-12-24T21:27:13Z)**
**Expected net at current state: $2.22 (guaranteed 4-membership path) · max theoretical apathy upper bound $2.86 · minimum capital $3.44 · maturity 3 days**
This package reproduces the governance flaw on a fork and can broadcast it only with explicit confirmation. It remains **NO-GO** because net extractable value is below the $5 threshold even before the 3-day voting lock and the live proposal-2 race; do not broadcast without re-deriving economics.

## Files
- src/SybilOrchestrator.sol — owner-controlled orchestrator that deploys 4 SybilVoter member contracts, joins all 4 with self-referral, proposes Treasury.execute(BITCOIN,0,transfer(owner,drainable)), votes 4x FOR, and after the 3-day voting period executes, claims MemberPool rewards, and sweeps all BITCOIN to owner. All-or-nothing calls revert on failure.
- script/Exploit.s.sol — two-phase guarded Foundry script. PHASE=1 requires owner to hold >= 432.7875 BITCOIN, deploys SybilOrchestrator, funds it, joins/proposes/votes. PHASE=2 reads ORCHESTRATOR env address, requires block.timestamp >= createdAt + 259200, then executes/claims/sweeps. Reads PRIVATE_KEY from env only.
- test/DryRunProof.t.sol — fork proof at pin 74786291; proves orchestrator drains treasury to 0 and pays owner 729.737175 BITCOIN gross before funding cost.
- run.sh — default read-only fork dry-run (no key); broadcast gated by CONFIRM_BROADCAST=YES_BROADCAST_EX-147 + PRIVATE_KEY + PHASE + --broadcast.
- submit.sh — optional submitter for an externally signed raw tx (no signing/keys).
- unsigned_tx.json — unsigned contract-creation tx template for SybilOrchestrator (chainId 8453, value 0, gasLimit 5,000,000, gasPrice 6,050,654 wei). No from/nonce/signature.
- foundry.toml — solc 0.8.26, no external libs.

## Addresses (Base, chainId 8453, pinned block 74786291)
| Role | Address |
|---|---|
| Templ (sproto-studio) | 0xFF031AbA4aCEa7ad14cF963194AaB3E9b77415F5 |
| Treasury (holds 402.6 BITCOIN) | 0x43b39Ab02AB44ff48Fcd5946aD564c1f469089Bd |
| MemberPool (holds 20.05 BITCOIN) | 0x98A1F6eB5AE951bc2DC62e127157e109A59267c7 |
| Democracy governance | 0xFc2D3D067196E9D743cF06AA8898fa7d66CfF3d8 |
| BITCOIN token (8 decimals) | 0x2a06A17CBC6d0032Cac2c6696DA90f29D39a1a29 |
| Live Succeeded proposal 2 (pays 0xCe700... 377.35 BITCOIN) | governance proposal id 2, proposer 0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3 |
| Best acquisition/exit pool (Aerodrome Slipstream BITCOIN/WETH) | 0xfD22D75b2FB405EE185155D57B0277b9DB2F8E29 |
| Dossier-cited Uniswap V3 1% BITCOIN/USDC pair (only 12.34 USDC side) | 0xE966fBC4694f91D7798139775E319C0592169466 |
| Explorer | https://basescan.org/address/0xFF031AbA4aCEa7ad14cF963194AaB3E9b77415F5 |

## Env vars (names only; never store values in files)
- RPC_URL — Base RPC (dry-run default https://base-rpc.publicnode.com; broadcast use your own/private RPC).
- PIN_BLOCK — optional dry-run pin (default 74786291).
- PRIVATE_KEY — broadcast only; read from env by the Foundry script, never echoed.
- CONFIRM_BROADCAST — must equal YES_BROADCAST_EX-147 for --broadcast.
- PHASE — 1 (deploy/fund/join/propose/vote) or 2 (execute/claim after 3 days).
- ORCHESTRATOR — PHASE=2 only: deployed SybilOrchestrator address from PHASE=1 output/event.
- Owner EOA must hold >= 432.7875 BITCOIN for PHASE=1 (and Base ETH for gas).

## Commands (copy-pasteable)
Dry-run (default, fork only, no key):
```bash
cd execution-campaign/reports/EX-147-templ.fun-sybil-governance/broadcast
export RPC_URL="https://base-rpc.publicnode.com"
./run.sh --dry-run
```
Expected output:
- `chain=8453 templ=0xFF03... memberCount=3 entryFee=10100000000 treasury_btc=40260000000 proposal2_state=2`
- `drainAmount: 71327850000`, `owner_btc_gain: 72973717500`, `treasury_final: 0`
- `=== EX-147 DRY RUN COMPLETE: no transaction signed or broadcast; verdict remains NO-GO ===`

Broadcast (NOT recommended at current economics; two explicit phases):
```bash
cd execution-campaign/reports/EX-147-templ.fun-sybil-governance/broadcast
export RPC_URL="<your Base RPC>"
export PRIVATE_KEY="<from secret manager; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-147
PHASE=1 ./run.sh --broadcast
# record emitted SybilOrchestrator address (also printed by Foundry broadcast trace)
export ORCHESTRATOR="<deployed SybilOrchestrator>"
# wait until createdAt + 259200s (3 days) has elapsed
PHASE=2 ./run.sh --broadcast
```
After success owner receives 713.2785 BITCOIN from Treasury plus 7.65075 referral + 8.807925 MemberPool claims = 729.737175 BITCOIN gross; owner spent 432.7875 BITCOIN to fund orchestrator, net +296.949675 BITCOIN (~$2.25 before swap/gas). Sell via Slipstream pool 0xfD22...: buy cost for 432.7875 BTC was 0.002202169 WETH and sale of 729.737175 BTC yields 0.003660333 WETH at pin -> net $2.22 after gas.

## Abort conditions
- Chain id != 8453; memberCount != 3; entryFee != 10100000000; Treasury BITCOIN balance != 40260000000; proposal 2 state != 2 (script only warns for state; re-derive).
- PHASE=1: owner BITCOIN balance < 432.7875; any join/propose/vote reverts; insufficient funds for proposal fee; wrong referral/non-member state.
- PHASE=2: block.timestamp < createdAt + 259200 reverts TooEarly; proposal cancelled/executed; Treasury balance insufficient because live proposal 2 executed first (Treasury would have 25.25 BITCOIN; execute reverts); ORCHESTRATOR has no code.
- Economics abort: current modeled net < $5; DO NOT broadcast on this package without a new live re-derivation showing >= $5 and resolution of proposal-2 race.

## Private mempool / MEV route
Base has no public peer-to-peer mempool (sequencer-private queue, priority-fee ordering); no canonical Flashbots/MEV-Blocker relay. Submit through a private/trusted Base RPC (e.g., https://base.merkle.io) or direct sequencer endpoint https://mainnet-sequencer.base.org. The attack is not atomic across 3 days; proposal is public for 3 days and any existing member can vote AGAINST. A copycat can also buy 4 memberships and race the same treasury; they cannot redirect this proposal's hardcoded recipient (owner), but live proposal 2 can be executed by anyone first and destroys the economics. Worst-case race loss: -80.400325 BITCOIN (-$0.63) if adjusted after proposal 2, or -416.328825 BITCOIN (-$3.27) locked if optimistic proposal executes after proposal 2.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Base:** official Base L1StandardBridge on Ethereum 0x3154Cf16ccdb4C6d922629664174b904d80F2C35 depositETH (L1 gas only ~60k gas = ~$0.002 at 76.5 gwei; ~1-3 min; no fee). Fallback Relay: 0.0025 ETH -> 0.002485175 ETH on Base (fees ~0.0000199 ETH total, ~$0.03, 1-4 min; live quote ../evidence/bridge_quotes_relay.json).
- **Base -> ETH:** Relay native ETH 0.003660333 ETH -> 0.003642103 ETH (relayer fee ~0.00001823 ETH = $0.028, ~1-4 min; live quote ../evidence/relay_exact_exit_quote.json). Fallback official Base L2StandardBridge 0x4200000000000000000000000000000000000010 + OptimismPortal withdrawal with 7-day challenge (not economic for $2 profit), or CEX USDC on Base (swap BITCOIN->WETH->USDC; Binance USDC Base withdrawal fee 0.2, min 5).
- **Gas token:** ETH is native on Base; bridge ETH covers gas and acquisition.
- **Token acquisition/exit:** buy BITCOIN on Aerodrome Slipstream pool 0xfD22... (quote in evidence/swap_fork.log); sell net holdings on same pool. The Uniswap V3 1% pair 0xE966... has only 12.33972 USDC on the quote side; QuoterV2 quote for selling 280–432 BTC returns only 1.019153 USDC (and buying 432.7875 costs 4.104546 USDC), so dossier liquidity claim was overstated and this pair is not a usable exit.

## Rollback / exit plan
- PHASE=1 failure reverts the transaction; if orchestrator deployed but later step fails, funds remain in orchestrator under owner-only recovery? Orchestrator has no arbitrary token rescue except executeAndClaim (only after proposal) and sweep via voters; owner can re-run failed join/propose if state allows. No private key is stored.
- PHASE=2 failure reverts; proposal remains Succeeded and can be retried later if Treasury still has funds. If proposal 2 executed first, attacker's 4 memberships/proposal fee are sunk (unless re-propose for the remaining 335.9285 BITCOIN treasury, yielding net -80.400325 BITCOIN).
- Because verdict is NO-GO, the recommended rollback is **do not broadcast**; keep funds in ETH treasury.
