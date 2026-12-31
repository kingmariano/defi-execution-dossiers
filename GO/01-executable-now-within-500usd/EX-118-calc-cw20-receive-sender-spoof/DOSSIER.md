# CALC — CosmWasm `ExecuteMsg::Receive` sender spoofing drains DCA vaults and active balances

- Campaign target: `calc` (queue rank 981, wave 20, agent 16)
- Track/category: `farm-leverage` / `DCA Tools` (CosmWasm: Osmosis, Neutron, Archway; Kujira excluded dead)
- Chain: Osmosis (`osmosis-1`), pinned block **78,862,972** (timestamp **1,798,038,960**, 2026-12-23); Archway final block 18,751,633 (chain halted), Neutron block 62,732,176
- Verdict: **EXTRACTABLE** (confidence **HIGH**)
- Dossier path: `extractables/calc-cw20-receive-sender-spoof.md`
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_20/work/calc/fuzz/` (CosmWasm VM harness `src/main.rs` executing the deployed Osmosis wasm `evidence/code_575.wasm`; output `poc_output.log`)
- Evidence/work: `research/campaigns/remaining-defi-categories/waves/wave_20/work/calc/` (`discovery/osmosis_value_at_risk.json`, `discovery/osmosis_vaults_summary.json`, `discovery/arch_decoded.json`, `discovery/neutron_vaults_all.json`, `fuzz/evidence/{code_575.wasm,config_v9.json,vault964.json,trigger4712.json,trigger5384.json,poc_output.log}`; Archway code 785 sha256 `cdfa0eda...` and Neutron code 1074 sha256 `fdafde7f...` hash-matched then pruned); full address map and lineage in `research/campaigns/remaining-defi-categories/addresses/calc.json`; result `waves/wave_20/results/calc.json`

## 1. Protocol, addresses and authority

CALC (Calculated Finance) sells non-custodial DCA automation on CosmWasm chains. Users create vaults;
executors run scheduled/price-triggered swaps through a separate exchange contract; a fee split (0.5%
swap fee, fee collector) is taken on execution. The deployed `calc-dca` contract is version
`3.0.5-osmosis`; the source is public (`github.com/calculated-finance/calc`, commit
`a526f4c6fe73cf84f391124a2ff70367ec3244d4`) and the wasm hashes on chain match the compiled source.

| Role | Osmosis address |
|---|---|
| DCA core contract (code id 575, 789,172 B) | `osmo1zacxlu90sl6j2zf90uctpddhfmux84ryrw794ywnlcwx2zeh5a4q67qtc9` |
| DCA contract admin / code creator | `osmo1r02tlyyaqs6tmrfa4jf37t7ewuxr57qp8ghzly` |
| Exchange contract (code id 884, `CALC-EXCHANGE-OSMOSIS`) | `osmo12f3qn6lgeqmwt8g09mkaa0s8t7lsme8k284ddwrqv5he4g5uuxyswn0sn7` |
| Configured fee collector | `osmo1263dq8542dgacr5txhdrmtxpup6px7g7tteest` |
| Configured executors (5) | `osmo14sgke...`, `osmo1237...`, `osmo1m38...`, `osmo16xd...`, `osmo1e038z...` |

Other chains: Neutron DCA `neutron1cc5adah6vekm2nz5yp6qs332g704q90jgc03v8zxpzaqh297jvqqae2eez` (code id 1074,
hash matches repo `artifacts/dca.wasm`), 59 vaults but all inactive/cancelled, zero active value;
Archway DCA `archway1delmknshmvfuhv07uetes90crzrj32za23pgd9cvjtc5mrzfjauq3jqrpa` (code id 785, same
vulnerable build), 5 active vaults holding 325 ARCH + IBC/cw20 tokens, final block 18,751,633
(chain halted since 2026-12-17 — frozen but not needed for the exploit); Kujira is dead/deprecated
(TVL $0, every endpoint failed, retired in the CALC app) and excluded.

The DCA contract holds all user vault balances plus escrowed performance-fee amounts. At the pinned
block it has 7,733 vaults: 3 active (`4712`, `5384`, `7483`), 24 inactive vaults with non-zero
escrow, 3 cancelled vaults with dust, and the rest zero/empty (~$283.10 of stealable value on
Osmosis, plus 28 WHALE unpriced and the 3 active-vault swap balances; ~$24 frozen on halted Archway).

## 2. Bug

Every CosmWasm contract that accepts CW20 tokens implements `ExecuteMsg::Receive(Cw20ReceiveMsg)`
and trusts `Cw20ReceiveMsg.sender` because a legitimate CW20 contract sets it to the real token
sender. CALC never verifies that the **outer caller** (`info.sender`) is a CW20 contract. Its helper
(`packages/shared/src/cw20.rs`, `from_cw20_receive_msg`) unconditionally rebuilds `MessageInfo`:

```rust
pub fn from_cw20_receive_msg(
    deps: &Deps, info: MessageInfo, receive_msg: Cw20ReceiveMsg,
) -> StdResult<MessageInfo> {
    Ok(MessageInfo {
        sender: deps.api.addr_validate(receive_msg.sender.as_ref())?,
        funds: vec![Coin {
            amount: receive_msg.amount,
            denom: deps.api.addr_validate(info.sender.as_ref())?.to_string(),
        }],
    })
}
```

and the DCA entrypoint (`contracts/dca/src/contract.rs`) dispatches the embedded inner message as that
forged sender:

```rust
ExecuteMsg::Receive(receive_msg) => {
    let info = from_cw20_receive_msg(&deps.as_ref(), info, receive_msg.clone())?;
    let msg = from_json(receive_msg.msg)?;
    match msg {
        ExecuteMsg::Receive(_) => Err(...), // only recursion blocked
        _ => execute(deps, env, info, msg),
    }
}
```

Any unprivileged account can therefore call the DCA contract directly with
`ExecuteMsg::Receive(Cw20ReceiveMsg{sender: <any address>, amount: "0", msg: base64(<any inner
ExecuteMsg>)})` and the contract treats the call as coming from `<any address>` with zero real funds
(a fake `Coin` whose denom is the attacker's own address):

- **Spoof `admin`** → `UpdateConfig` succeeds: set `executors = [attacker]`, `fee_collectors =
  [{attacker, allocation 1}]`, `exchange_contract_address = attacker contract`.
- **Spoof any vault owner** → `UpdateVault` succeeds: set `destinations = [{attacker, allocation
  1}]`, `swap_amount`, or cancel/re-enable fields (blocked only for status `cancelled`). There is no
  signature/ownership check beyond `info.sender == vault.owner`, so every vault is hijackable.
- **Spoof an executor** (or use the attacker just installed as executor via spoofed admin) →
  `DisburseEscrow { vault_id }` succeeds for every non-cancelled vault. The handler checks
  `assert_sender_is_executor(info.sender)`, queries `get_twap_to_now` on the attacker-controlled
  `exchange_contract_address`, and then sends the vault's **actual escrowed balance** held by the
  contract to the vault `destination` (BankMsg::Send / CW20 transfer) plus the performance fee to
  the attacker-controlled fee collector. There is no per-vault authentication tying `msg.sender` to
  the owner/executor, and the vault account state only changes escrow to zero.
- **Active vaults** (`4712`, `5384`, `7483`) hold their swap amounts in the DCA contract bank
  balance. `ExecuteTrigger` is permissionless and, once executors/exchange are replaced, submits a
  `Swap` to the attacker exchange contract (or `route=None` path) with the vault's entire
  `swap_amount` attached as wasm execute funds; the attacker exchange keeps them. No owner
  signature is checked there either.
- **Cancelled vaults** (`977`, `1572`, `4689`) reject `UpdateVault` but still expose any remaining
  escrow via `DisburseEscrow` if they have no future due date (3 cancelled are dust; the 24
  non-cancelled escrow vaults are the main target).

The root cause is the missing CW20-caller authentication in `Receive` (the same pattern is flagged
in CosmWasm security guidance: never trust `Cw20ReceiveMsg.sender` without verifying
`info.sender` is the expected token contract). The same vulnerable code is compiled into the
Osmosis (code 575), Neutron (code 1074) and Archway (code 785) deployments; there is no admin
function required and no pre-existing role or capital gate.

## 3. Path, state and before/after

Exploit against Osmosis at block 78,862,972 requires only a normal Osmosis account and gas:

1. Deploy a minimal attacker "exchange" contract (accepts `Swap` and keeps/forwards funds) and
   optionally a CW20 token or just use bank denoms. Attacker EOA
   `osmo1ue968zjtjkx890qdggg4pwjxgcmyyfy9456ceq` (example only) calls `receive` on the DCA contract
   with inner `UpdateConfig` spoofing `admin = osmo1r02tlyyaqs6tmrfa4jf37t7ewuxr57qp8ghzly`.
2. Spoof each vault owner via `receive` + `UpdateVault { vault_id, destinations: [attacker] }`.
   (For the 24 inactive non-cancelled escrow vaults and the 3 active vaults this always succeeds;
   cancelled vaults are skipped in step 3.)
3. Spoof an executor (attacker is now an executor from step 1) and call
   `receive` + `DisburseEscrow { vault_id }` for each vault with `escrowed_amount > 0`. The
   contract queries the attacker exchange for TWAP (`get_twap_to_now`), computes the performance
   fee (sent to attacker fee collector), and sends the remaining escrow to the attacker destination.
4. For the 3 active vaults, call permissionless `ExecuteTrigger` (all three stored trigger `target_time`s are in the past at the pin:
   `1791799106`, `1791799117`, `1791798782` < block time `1798038960`) with `route=None` after setting the
   attacker exchange; the vault's `swap_amount` is sent as execute funds to the attacker exchange.
5. Withdraw/keep all proceeds. No victim interaction, no flash loan, no oracle/price assumption
   beyond the attacker's own exchange contract answering its own TWAP query.

Concrete deployed-wasm proof: the harness loads the **actual Osmosis wasm** `code_575.wasm`
(sha256 `5857213f59bd3a91038bee5f2539ad1976c128cf9b7be4a2f3c666e2da5a2f9b`, stored in
`fuzz/evidence/`), seeds the pinned `config_v9` and vault 964 (`owner =
osmo1tuka87eh0z6qgqej9hgeznpzahg2txjucahgk5`, status `inactive`, `escrowed_amount =
13,395,102,525,253,736` IBC WETH atoms = 0.013395102525253736 WETH, no due-date disburse task),
and runs the sequence via `call_execute_raw` with `MessageInfo.sender = attacker` EOA:

| Step | Call | Result |
|---|---|---|
| 0 | direct `UpdateConfig` from attacker (no spoof) | **err** (admin check holds) |
| 1 | `Receive(sender=admin)` → `UpdateConfig(executors=[attacker], fee_collectors=[attacker], exchange=attacker)` | **ok** |
| 2 | `Receive(sender=vault-964-owner)` → `UpdateVault(964, destinations=[attacker])` | **ok** |
| 3 | `Receive(sender=attacker)` → `DisburseEscrow(964)` | **ok**; messages: BankMsg::Send performance fee `10,173,817,974,130,593` + escrow disbursed `3,221,284,551,123,143` to attacker = `13,395,102,525,253,736` IBC-WETH atoms |
| 4 | query vault 964 after | escrow = 0, destination = attacker |

Full output is in `work/calc/fuzz/evidence/poc_output.log` (reproduce with `cargo run --release --
evidence/code_575.wasm`). The same logic is present in Archway code 785 and Neutron code 1074.

## 4. Economics and value at risk

Stealable Osmosis balances at the pinned block (24 non-cancelled escrow vaults + 3 active vaults,
from `discovery/osmosis_value_at_risk.json`, USD prices 2026-12-23):

| Asset | Amount | USD |
|---|---:|---:|
| WETH | 0.131287319029942786 | $199.41 |
| WBTC | 0.00081945 | $38.21 |
| USDC | 27.387227 | $27.37 |
| ATOM | 9.154338 | $8.75 |
| USDC.n | 3.560579 | $3.56 |
| stATOM | 1.087344 | $2.08 |
| WBNB | 0.003970670360785336 | $1.78 |
| TIA | 6.009366 | $1.40 |
| HUAHUA | 360,052.630821 | $0.53 |
| WHALE | 28.000000 | unpriced (28 WHALE) |
| DGN | 0.000001 | ~$0 |
| **Total priced** | | **~$283.10** |

The single seeded proof vault 964 alone yields 0.013395 WETH (~$20); the full sweep yields ~$283
across Osmosis active/escrow vaults. Archway's 5 active vaults hold 325 ARCH + 15M IBC + 9M IBC +
cw20 dust (final block 18,751,633; chain halted so currently frozen, still extinguishable if the
chain resumes). Neutron and Kujira carry $0. Cost is one Osmosis gas fee (<$0.01) and no capital
lockup; the attacker receives the protocol's custody directly, so net profit is positive by the
entire stolen amount minus gas. The attacker cannot steal balances belonging to third-party
contracts, only the DCA contract's held user funds/escrow — all of which are in scope.

## 5. Risks, caveats and reproduction

- **Chain/state pin**: Osmosis block 78,862,972 (2026-12-23T15:16Z); the exploit is live and
  unpatched at that block (code id 575, admin still EOA, config live, paused=false). Since then the
  same code remains deployed unless CALC migrates/updates the contract; a real attacker only needs
  to check that `config_v9` admin/exchange/escrow state still matches.
- **Execution subtlety**: the inner `UpdateVault` requires valid bech32 destination addresses and
  allocation sum 1; `DisburseEscrow` queries the configured exchange via `get_twap_to_now` for the
  deposited denom. An attacker exchange contract must return a valid `Decimal` for that query (or
  the `get_performance_fee` path will fail); a minimal CosmWasm exchange implementing the expected
  query is sufficient. For CW20-denominated vaults, `into_bank_msg` will call the token contract's
  `Transfer` if `api.addr_validate(denom)` succeeds (for a valid contract denom) — standard CW20
  transfer to attacker works if allowance is not needed because the DCA contract is the holder and
  the token `Transfer` is called by the DCA contract. Our proof uses the IBC bank-denom WETH path,
  which needs only BankMsg::Send.
- **No privilege requirement**: the exploit uses only public `ExecuteMsg::Receive` entrypoint plus
  standard user account; no admin key, no validator/keeper, no flash loan.
- **Other chains**: Archway is halted (state frozen); Neutron has zero active balances (all vaults
  inactive/cancelled) so the same bug is present but not currently profitable there; Kujira is
  retired/dead and excluded.
- **Reproduce**: build harness in `work/calc/fuzz` (Rust/cosmwasm-vm 2.3.7, offline deps cached),
  run `target/release/calc_vm evidence/code_575.wasm`; source `fuzz/src/main.rs`, state evidence
  `fuzz/evidence/config_v9.json`, `vault964.json`, deployed wasm `code_575.wasm`.

## 6. Key code references

- `packages/shared/src/cw20.rs` — `from_cw20_receive_msg` trusts `receive_msg.sender` and sets fake
  funds denom to caller.
- `contracts/dca/src/contract.rs:169-179` — `ExecuteMsg::Receive` decodes arbitrary inner message
  and re-dispatches with forged `info`.
- `contracts/dca/src/handlers/update_config.rs` — `assert_sender_is_admin` only; attacker spoofs
  admin.
- `contracts/dca/src/handlers/update_vault.rs` — `asset_sender_is_vault_owner` only; attacker
  spoofs any vault owner.
- `contracts/dca/src/handlers/disburse_escrow.rs` — executor check only; pays escrow to vault
  destinations and fee to fee collectors from contract custody.
- `contracts/dca/src/handlers/execute_trigger.rs` — permissionless trigger, sends swap amount to
  configured exchange.

This is a direct high-severity theft primitive: an unauthenticated external account can redirect
protocol-held user funds to itself, not merely DoS or grief. Immediate mitigation requires a new
contract migration/upgrade that verifies `info.sender` is a trusted CW20/registered token before
trusting `Cw20ReceiveMsg`.
