# EX-83 ION DAO all-abstain treasury drain — guarded broadcast package (Osmosis `osmosis-1`)

**Status: NO-GO.** The bug is live and reproducible, but the required **738.614282 ION** cannot be
acquired on the live Osmosis DEX (all GAMM+CL uion pool reserves = **734.386434 ION**, below the
738.114282 ION minimum stake alone), no ION CEX market exists, nominal capital > $500, realizable
exit liquidity for the 1,931.931671 ION treasury is capped at **~$668.97**, and the vote locks
capital for **7 days** (>24 h). This package is complete and guarded so it can be run read-only now
or reused if live state flips (e.g. verified OTC supply + deep exit liquidity).

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.**
The user must broadcast from their own machine with their own key; this package is read-only by default.

## Addresses (Osmosis `osmosis-1`, verified at pinned height 78714025, 2026-12-22T01:38:18Z)

| Role | Address / value |
|---|---|
| ION DAO contract (`code_id` 1900, admin empty, hash `37BB9845…8F3E`) | `osmo1k8re7jwz6rnnwrktnejdwkwnncte7ek7gt29gvnl3sdrg9mtnqkse6nmqm` |
| ION staking contract (`code_id` 2, admin = DAO, hash `9306B0CE…749A`) | `osmo1yg8930mj8pk288lmkjex0qz85mj8wgtns5uzwyn2hs25pwdnw42sf745wc` |
| Gov / gas denoms | `uion` (6 dp) / `uosmo` (6 dp) |
| DAO uion treasury | `1,931,931,671 uion` = `1,931.931671 ION` |
| Stake `total_value` / `total_power` | `1,722,266,657` / `1,722,266,657 uion` (1:1 shares) |
| Threshold / quorum / veto | `0.5` / `0.3` / `0.3` |
| Voting period / deposit | `604800 s` (7 days) / `500,000 uion` (`0.5 ION`) |
| Minimum stake `ceil(3*S/7)` | `738,114,282 uion` = `738.114282 ION` |
| Required total (stake + deposit) | `738,614,282 uion` = `738.614282 ION` |
| Unstaking duration (initial) | `1,209,600 s` (14 days), removable by passed proposal `UpdateConfig` |

Explorer links:
- DAO contract: https://www.mintscan.io/osmosis/contracts/osmo1k8re7jwz6rnnwrktnejdwkwnncte7ek7gt29gvnl3sdrg9mtnqkse6nmqm
- Staking contract: https://www.mintscan.io/osmosis/contracts/osmo1yg8930mj8pk288lmkjex0qz85mj8wgtns5uzwyn2hs25pwdnw42sf745wc
- Tx template: `https://www.mintscan.io/osmosis/tx/<txhash>` (also https://celatone.osmosis.zone/osmosis-1/contracts/osmo1k8re7jwz6rnnwrktnejdwkwnncte7ek7gt29gvnl3sdrg9mtnqkse6nmqm)
- ION asset: https://app.osmosis.zone/assets/uion

## Files

| File | Purpose |
|---|---|
| `tx.cjs` | Chain-native CosmJS helper: read-only preflight/liquidity scan/plan/simulate; execute messages only with `--broadcast` + env gates. No key material inside. |
| `run.sh` | Guarded wrapper: defaults to `--dry-run`; enforces `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, `OSMOSIS_MNEMONIC` for broadcast. |
| `package.json` | CosmJS dependency manifest (install outside repo). |
| `messages.json` | Unsigned ExecuteMsg templates at the pinned state (attacker address placeholder; proposal_id 40 = next). |

## Install dependencies (outside repo)

```bash
npm install --prefix /tmp/ex83-tx \
  @cosmjs/cosmwasm-stargate@0.39.0 @cosmjs/stargate@0.39.0 \
  @cosmjs/proto-signing@0.39.0 @cosmjs/encoding@0.39.0
```

## Exact commands

```bash
# Read-only preflight (chain id/genesis network, code hashes, config, stake supply, DAO balance, full DEX liquidity scan)
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh preflight

# Read-only execution plan (unsigned messages, fees, maturity)
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh plan

# Default dry-run (preflight + plan; optional read-only simulation if mnemonic is present)
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh --dry-run

# Optional read-only simulation of one step (requires funded sender env; never broadcasts)
OSMOSIS_ADDRESS=osmo1... OSMOSIS_MNEMONIC='<env only>' \
  NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh simulate stake

# DANGER: broadcast (NOT recommended; NO-GO). Wrapper aborts without all gates.
# Step order: stake -> propose -> vote -> execute -> claim_deposit -> unstake
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES \
OSMOSIS_MNEMONIC='<env only>' OSMOSIS_ADDRESS=osmo1... \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast stake

CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast propose
# after propose lands, record the returned proposal id (expected 40) and wait 7 days after vote
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' PROPOSAL_ID=40 \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast vote       # VOTE_OPTION=abstain (default) or yes
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' PROPOSAL_ID=40 \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast execute
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' PROPOSAL_ID=40 \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast claim_deposit
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast unstake
# fallback only if unstaking_duration was not set to null by the passed proposal:
# wait 14 days, then:
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES OSMOSIS_MNEMONIC='<env only>' \
NODE_PATH=/tmp/ex83-tx/node_modules ./run.sh broadcast claim
```

Env vars (names only; values never committed): `OSMOSIS_RPC_URL`, `OSMOSIS_LCD_URL`, `OSMOSIS_MNEMONIC`,
`OSMOSIS_ADDRESS`, `STAKE_UION`, `PROPOSAL_ID`, `VOTE_OPTION`, `OSMOSIS_FEE_UOSMO`, `OSMOSIS_GAS_LIMIT`,
`CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE`, `NODE_PATH`.
Defaults: RPC `https://osmosis-rpc.publicnode.com`, LCD `https://osmosis-rest.publicnode.com`,
fee `30000 uosmo` (0.03 OSMO ≈ $0.00064 per tx, gas 600,000), `VOTE_OPTION=abstain`,
`STAKE_UION` = live computed `738,114,282` (must be ≥ live `ceil(3*S/7)`).

## What each transaction does

1. `stake`: `ExecuteMsg::Stake {}` on the staking contract with `738,114,282 uion` (keep `500,000 uion` for the deposit). Voting power is snapshotted at `propose` block height.
2. `propose`: `ExecuteMsg::Propose` on the DAO with exactly `500,000 uion` and two messages: (a) `BankMsg::Send` the DAO's entire `uion` balance to the proposer; (b) `WasmMsg::Execute` on the staking contract `{"update_config":{"admin":null,"duration":null}}` — the DAO is stake admin, so this removes the 14-day unbonding delay. Voting opens immediately.
3. `vote`: `ExecuteMsg::Vote {proposal_id, vote:"abstain"}` (or `"yes"`; both satisfy quorum=30% with the same stake; `abstain` demonstrates the zero-opinions bug). One No vote defeats abstain-only; a Yes vote survives a tiny No.
4. Wait `604800 s` (7 days) from the propose block time. `execute` is permissionless at/after `vote_ends_at` and requires computed status `passed`.
5. `execute`: transfers the treasury uion to the proposer and applies `update_config`; status becomes `executed`.
6. `claim_deposit`: refunds the proposer's `500,000 uion` deposit (`deposit_claimable=true` after execute).
7. `unstake`: since `unstaking_duration=None`, the staking contract immediately sends the principal (`738,114,282 uion` at 1:1 share price). If `unstaking_duration` is still non-null, the fallback is wait 14 days then `claim`.

## Preflight checks, expected output, abort conditions

Preflight checks (any failure exits non-zero before any broadcast):
- RPC `getChainId() == osmosis-1`, LCD node network `== osmosis-1`, block header chainId `== osmosis-1`;
- `code_id` 1900 DAO data_hash and downloaded wasm SHA-256 `37bb9845…f3e`; `code_id` 2 stake hash `9306b0ce…49a`;
- DAO admin empty; stake admin `== IO DAO`; `dao_paused` raw storage `null`;
- config threshold/quorum/veto `0.5/0.3/0.3`, voting period `604800 s`, deposit `500000`, cutoff `66198261 < height`, gov token `uion`, staking contract matches;
- stake denom `uion`, `total_value == total_power` (1:1), last proposal not `open`/`passed`, DAO uion balance > 0;
- liquidity scan of all GAMM+CL pools: prints `dex_uion_reserves_raw` / `dex_uion_reserves_ion` and `liquidity_sufficient_for_stake_plus_deposit`;
- if `OSMOSIS_ADDRESS`/mnemonic present: sender uion ≥ stake+deposit, sender uosmo ≥ `8 * fee`.
Broadcast-only additional checks: `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, mnemonic present,
`PROPOSAL_ID` present for vote/execute/claim_deposit, proposal status `open` for vote / `passed` for execute /
`deposit_claimable=true` for claim_deposit, signer balances, and a second fresh preflight.

Expected output at live state is in `../evidence/broadcast_preflight.log`, `../evidence/broadcast_plan.log`,
`../evidence/broadcast_dryrun.log`:
- `code_hash_dao_match: true`, `code_hash_stake_match: true`, chain `osmosis-1`, height ~78714376;
- `min_stake_uion: 738114282`, `required_total_uion: 738614282`;
- `dex_uion_reserves_raw: 734386434` (`dex_uion_reserves_ion: 734.386434`),
  `liquidity_sufficient_for_min_stake: false`, `liquidity_sufficient_for_stake_plus_deposit: false`,
  `no_go: true` and `NO_GO_WARNING`; broadcast would abort without `CONFIRM_NO_GO_OVERRIDE=YES`.
- `run.sh --dry-run` ends with `SIMULATE_SKIPPED: OSMOSIS_MNEMONIC not set (read-only dry-run plan only; no broadcast)`.

Abort conditions (script-enforced unless noted): wrong chain/genesis; code hash/id change; admin change;
DAO pause; config/period/deposit change; last proposal open/passed; DAO treasury zero; stake share ratio ≠ 1:1;
`STAKE_UION < live minimum`; insufficient uion/uosmo; missing confirmation env; missing mnemonic;
precondition status mismatch; 7-day vote not ended; **NO-GO liquidity cap**.

## Cross-chain routes (ETH treasury -> Osmosis -> ETH)

**ETH -> Osmosis (live, Binance public API at 2026-12-22T01:40Z):**
1. Send ETH on Ethereum to Binance ETH deposit (simple transfer gas 21,000 × 0.0605 gwei ≈ `$0.00188`; min dust 0.0000003 ETH).
2. Sell ETH/USDT -> buy **OSMO** (0.1% taker ≈ 0.1% of principal). Binance lists `OSMOUSDT`; it does **not** list ION (`IONUSDT` absent; CoinGecko shows only two Osmosis UION/UOSMO tickers).
3. Withdraw **OSMO on the Osmosis network** (`OSMO`: deposit enabled, withdraw enabled, busy false, fee `0.6 OSMO ≈ $0.01289`, min `5 OSMO ≈ $0.1074`, minConfirm 1) to the attacker's `osmo1...` address; ~5–20 min total. This supplies the OSMO gas token (8 txs × 0.03 OSMO ≈ 0.24 OSMO ≈ `$0.005`).
4. Swap OSMO -> ION on Osmosis (blocked at size: total all-pool uion reserves 734.386434 ION < 738.614282 needed; see `../evidence/liquidity_scan.json`).
- **Fallback A (CEX ATOM):** Binance withdraw ATOM on Cosmos (fee `0.02 ATOM ≈ $0.0179`, min `0.04 ATOM`, minConfirm 10, enabled), IBC Cosmos Hub -> Osmosis (`channel-0`, uatom), swap ATOM/USDC -> OSMO/ION on Osmosis.
- **Fallback B (on-chain USDC):** Ethereum USDC -> Noble via Circle CCTP (Ethereum gas only for approve+depositForBurn; CCTP protocol fee 0; attestation ~2–15 min, exact live CCTP fee/time UNVERIFIED) -> IBC Noble `channel-1` -> Osmosis `channel-750` (`STATE_OPEN`, USDC.noble `ibc/498A0751…6E4`) -> swap USDC -> OSMO/ION. Channel/denom verified in `../evidence/pinned_state.json`; CCTP live API not queried.
- Failure modes: Binance maintenance/KYC/region/account freeze; OSMO network disable; ATOM/Cosmos congestion; IBC channel close; Osmosis pool slippage (dominant pool 2 is 400 ION / 17,698 OSMO; even $500 of buys cannot approach 738 ION).

**Osmosis -> ETH:**
1. Sell ION on Osmosis DEX for OSMO or USDC.noble. Live-liquidity cap: dumping the full `1,931.931671 ION` treasury into all uion pools returns at most **$668.97** (pool paired reserves: GAMM #2 $380, CL #1100 $171, GAMM #1013 $108, others ~$10; CL #2252's LAB side is only exit-able for ~$0.77 via GAMM #1658).
2. Send OSMO/USDC to Binance: OSMO deposit on Osmosis network enabled (1 conf, no deposit fee); sell OSMO -> USDT -> ETH; withdraw ETH on Ethereum (`fee 0.00015 ETH ≈ $0.2216`, `min 0.001 ETH ≈ $1.4775`, 6 conf, enabled) or USDC on Ethereum (`fee 0.7 USDC`, `min 3 USDC`, 6 conf, enabled); ~5–30 min.
3. **Fallback:** (a) IBC Osmosis `channel-750` -> Noble -> CCTP to Ethereum USDC (attestation + ETH gas); (b) IBC Osmosis `channel-0` -> Cosmos Hub ATOM -> Binance ATOM deposit (fee 0.02 ATOM, min 0.04) -> sell; (c) hold USDC.noble/OSMO on Osmosis if CEX unavailable.
- Net at live state: impossible acquisition; if acquired at nominal spot `$2,635.23`, dump of all ION (treasury+principal+deposit) ≈ `$668.97` before bridge gas/withdraw fee ⇒ deeply negative (~`-$1,982` incl nominal fees). Repatriating `$668.97` via Binance USDC (fee $0.70) or ETH (fee $0.2216) works size-wise but cannot fix negative P&L.

## Private mempool / MEV route (non-EVM)

**No private mempool exists on Osmosis.** It is a Cosmos SDK chain (`osmosisd v33.0.0`, CometBFT); transactions
gossip through validator mempools and are publicly visible before inclusion. There is no Flashbots Protect,
MEV Blocker, bloXroute, Merkle or Titan private endpoint for Cosmos. `OSMOSIS_RPC_URL` is a submission route
only, not a private orderflow channel.
Mitigation: sign offline, submit directly to your own or a trusted validator RPC (not public LCD), keep the
initial `stake`/`propose` low-profile and single-shot, vote immediately, and submit `execute` as soon as
`vote_ends_at` passes. **Copycat/front-run analysis:** the proposal is public for 7 days and any staker can
vote; with abstain-only a single `No` vote (even 1 uion) sets `opinions>0` and defeats it, while voting `yes`
with the same stake only loses to a `No` coalition > attacker stake (~738.1M uion) or a ≥30% `Veto`. A copycat
cannot redirect the treasury (messages hardcode the proposer's address) and cannot replay the proposal; it
could only replicate the attack with another ≥738.6 ION, which is impossible on DEX. The main adversarial risk
is existing ION whales noticing and defeating the vote, not tx-level MEV/sandwiching.

## Rollback / exit plan if a tx lands but a later step fails

- **Stake lands, propose fails:** call `unstake` on the staking contract; with the current 14-day duration this creates a claim (wait 14 days then `claim`) and preserves principal. Retry propose only after fixing the failure.
- **Propose lands, vote fails / is defeated:** no treasury movement. Wait for `close`/vote end; proposer may recover deposit only if rejected without veto (`deposit_claimable` after close); unstake and recover principal after 14 days (the update_config message only runs if the proposal executes).
- **Proposal passed but execute reverts:** all messages revert atomically; status remains `passed`; re-run preflight and retry `execute` (permissionless) before `vote_ends_at` expiry logic changes; if update_config somehow fails, execute reverts with it, so no partial state.
- **Execute succeeds:** treasury is sent to the proposer address inside the proposal; there is no on-chain rollback. `claim_deposit` then `unstake`; if `unstaking_duration` was not nulled, wait 14 days and `claim`. If a transfer is misdirected, the only recovery is the proposer address's own key — verify `OSMOSIS_ADDRESS`/mnemonic before signing.
- **Any preflight mismatch (code hash, chain id, pause, config, proposal state):** abort and do not broadcast; re-run preflight at fresh head.
