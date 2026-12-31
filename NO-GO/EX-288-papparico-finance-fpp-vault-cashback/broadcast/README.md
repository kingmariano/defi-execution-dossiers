# EX-288 Papparico Finance FPP vault cashback — guarded broadcast package

**Verdict: NO-GO (`no_go`)** — the first-deposit bug is live and fork-proven at
Cronos block **114731770** (2026-12-30T01:35:20Z), but the maximum **all-in net**
is only **~$0.82 per sweep** after VVS exit + Cronos gas + ETH/Cronos bridge
round-trip (on-chain net ~$0.90; total value of *all* enabled cashback pools is
only $3.1726 gross even if gas were zero). This is far below the $5 GO floor.

**Hard rules:** never put a key in a file or command line history; never broadcast
from a public RPC if you can avoid it; this NO-GO package is complete for audit
and reproduction. The script reads `PRIVATE_KEY` only from env in broadcast mode.

## Pinned state

- Chain: **Cronos** (chain id **25**)
- Pinned block: **114731770** (`hash 0x80595f8236b6abfa3203320573f8e23fab3e139050dea91d4fd39fd4af4667e7`,
  timestamp **2026-12-30T01:35:20Z**)
- Bug: `PapparicoVaults.deposit(1 wei, V_TYPE=4 /*V_48M*/)` awards 5 FPP to every
  fresh address (no minimum deposit/anti-sybil). `PapparicoBullishPools.cashback`
  spends FPP 1:1 against ratios MERY 4,150e18, CORGIAI 55e18, PPFT 1,430e18,
  xPPFT 5e18 per FPP. 48 fresh CREATE2 children spend 5 FPP each → 47×20,750
  MERY + 1×(4,150 MERY + 220 CORGIAI).
- Live-pin result (fresh Foundry dry-run): 48 children, **979,400 MERY + 220
  CORGIAI** sold to **1.177985 USDC** (`usdc_out_units=1177985`), MERY pool left
  2,650 MERY, CORGIAI pool left 61,900 CORGIAI.

## Addresses (Cronos, chain id 25)

| Role | Address |
|---|---|
| `PapparicoVaults` | `0x828CC5D75594e4d0D072566cC07F64E863A0d11E` |
| `PapparicoFrequentPlayerPoints` (FPP) | `0x1E5BEdf6888981773E4B860d1e8c5B87F17282AA` |
| `PapparicoBullishPools` | `0xB1CF500235dA7DCd457AB5b803D6c94C1A87A234` |
| PPFT | `0x59BAfb7168972EcCA5e395F7dA88e71eCe47a260` |
| MERY | `0x3b41B27E74Dd366CE27cB389dc7877D4e1516d4d` |
| CORGIAI | `0x6b431B8a964BFcf28191b07c91189fF4403957D0` |
| xPPFT | `0x961105dD9bE34B64A27251d72B6D8F086847bc1c` |
| WCRO | `0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` |
| USDC (Cronos) | `0xc21223249CA28397B4B6541dfFaEcC539BfF0c59` |
| VVS Router | `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` |
| VVS Factory | `0x3B44B2a187a7b3824131F8db5a74194D0a42Fc15` |
| MERY/USDC VVS pair | `0xdD2B14Ab5e33A5668F26DaEB13618b7873d1652E` |
| CORGIAI/USDC VVS pair | `0x189291476338446C6E62c8A18Ef22d3c80Eb5F72` |

## Env vars (names only; never commit values)

| Env | Purpose |
|---|---|
| `RPC_URL` | Cronos RPC for read-only preflight/dry-run; default `https://evm.cronos.org` |
| `PRIVATE_KEY` | 0x-prefixed 32-byte Cronos signer key, **broadcast only**, read by Forge `vm.envUint` only when `DRY_RUN=false` |
| `PRIVATE_RPC_URL` | Private/own/validator Cronos RPC used for **broadcast**; chain id must be 25 |
| `CONFIRM_BROADCAST` | Must be exactly `YES_BROADCAST_EX-288` for `--broadcast` |

No key is ever printed; dry-run needs no key at all.

## Exact commands

```bash
cd execution-campaign/reports/EX-288-papparico-finance-fpp-vault-cashback/broadcast

# 1) Default dry-run (fork at pinned block 114731770; no key, no broadcast)
./submit.sh --dry-run
# equivalently:
DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
  --fork-url "https://evm.cronos.org" --fork-block-number 114731770 \
  --gas-limit 60000000 -vv

# 2) Broadcast only after reviewing the NO-GO result (env key only):
export RPC_URL="https://evm.cronos.org"
export PRIVATE_KEY="0x..."                 # never write this into a file
export PRIVATE_RPC_URL="https://your-cronos-validator-or-private-rpc"
export CONFIRM_BROADCAST="YES_BROADCAST_EX-288"
./submit.sh --broadcast
```

## Expected dry-run output (verified in `../evidence/broadcast_dryrun.log`)

```
EX288 chain_id: 25
EX288 block: 114731770
EX288 dry_run: true
EX288 sim_sender: 0x00000000000000000000000000000000000A11cE
EX288 sweeper: 0x6b182f1488E8EfEb2Eb298155ed5Bd7FF8A14042
EX288 spawned_children: 48
EX288 usdc_out_units: 1177985
EX288 usdc_balance_after_units: 1177985
EX288 mery_pool_left: 2650000000000000000000
EX288 corg_pool_left: 61900000000000000000000
```

`usdc_out_units=1177985` = **$1.177985**. At live pin gas 378.75 gwei and CRO
$0.031262, measured gas is ~23.6M → ~$0.2794; on-chain net ≈ **$0.8985**.
Relay ETH→Cronos funding quote (`0.0005 ETH` → 23.4842 CRO, fee $0.037) plus
USDC Cronos→Ethereum (2 USDC → 1.958611, fee ~$0.0378) brings ETH-treasury net to
**~$0.82**, before Ethereum L1 submission gas. Still far below $5.

## Preflight checks and abort conditions

1. `cast chain-id` on `RPC_URL` must be **25**; wrong chain aborts.
2. MERY pool balance must equal `982050000000000000000000` and CORGIAI pool
   balance `62120000000000000000000`; any change aborts because output changes.
3. `PapparicoVaults.idCounter() >= 384`; roles `SOURCE_BENEFIT`/`TARGET_BENEFIT`
   and pool ratios/enabled flags checked inside the script; any change aborts.
4. Script dry-run asserts 48 children, USDC out > 1,150,000 raw ($1.15), MERY
   residue 2,650e18 and CORGIAI residue 61,900e18; mismatch aborts.
5. Broadcast mode requires `CONFIRM_BROADCAST=true`, `PRIVATE_KEY`,
   `PRIVATE_RPC_URL` chain id 25, and sender balance ≥ 10 CRO for gas + 0.001 CRO
   swap.
6. Never run broadcast with a placeholder key; script never writes the key.

## Private mempool / ordering

Cronos has **no Flashbots Protect / MEV Blocker / public builder relay** comparable
to Ethereum L1. Transactions enter the Cronos validator/Tendermint mempool via the
RPC; there is no standard private bundle endpoint. Mitigation: submit through your
own/validator `PRIVATE_RPC_URL`, keep deploy + attack as one scripted sequence, and
accept that a copycat who sees the attack calldata can reproduce it once; the entire
extractable value is < $1 so MEV is not economically rational. If using a public
Cronos RPC, pending calldata may be visible to that operator/validators.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Cronos:** Relay quote at 2026-12-30: `0.0005 ETH` ($0.772619) →
  `23.484220476548887281 CRO` (out USD $0.735573, impact $0.037046, ETA ~1 min,
  chain 1→25). `0.01 ETH` → 482.0000 CRO. Fallback: Crypto.com/CEX ETH→CRO on
  Cronos network (KYC, fixed withdrawal fee), or Cronos Bridge web app (Crypto.com
  operated; bridge fee currently waived, only network gas); direct CEX route is
  slower/KYC-gated.
- **Gas token:** CRO native on Cronos; the 0.0005 ETH quote covers ~8.94 CRO gas
  + 0.001 CRO swap; ~14.54 CRO left over can be swapped to USDC.
- **Cronos → ETH:** sell MERY/CORGIAI→USDC on VVS then Relay `USDC Cronos →
  USDC Ethereum`: quote 2 USDC → 1.958611 (fee $0.0378), 10 USDC → 9.917073
  (fee $0.0651), ETA ~4 min. Fallback: Crypto.com/CEX USDC/CRO withdrawal to
  Ethereum (KYC + withdrawal fee > $0.82 profit), or Cronos Bridge USDC→Ethereum
  (official bridge; gas only, slow; exact USDC route UNVERIFIED).
- **Net repatriated value:** gross $1.177985 − gas $0.2794 − funding/return
  bridge cost ~$0.075 ≈ **$0.824** (before Ethereum L1 tx gas). Below $5 at all
  sizes; see `../evidence/calculations.json` and `../evidence/bridge_quotes_relay.json`.

## Rollback / exit plan

The attack contract holds no funds after `attack()` completes: tokens are sold to
USDC and sent to the sender; leftover PPFT is returned to the sender. If the second
transaction fails after deploy, no funds are locked in the sweeper (it holds no
tokens); you can call `attack` again or abandon the deployed empty contract. If
`attack` lands but a swap reverts inside it, the entire tx reverts atomically (no
partial loss). Worst-case loss is gas only: ~9 CRO ≈ $0.28 plus bridge funding if
imported from ETH. There is no lock/vesting on the 1 wei PPFT deposits beyond the
48-month vault term, but those are 48 wei of dust.

## Explorer links

- Cronos explorer: https://explorer.cronos.org/address/0x828CC5D75594e4d0D072566cC07F64E863A0d11E
- Bullish pools: https://explorer.cronos.org/address/0xB1CF500235dA7DCd457AB5b803D6c94C1A87A234
- FPP token: https://explorer.cronos.org/address/0x1E5BEdf6888981773E4B860d1e8c5B87F17282AA
- MERY/USDC pair: https://explorer.cronos.org/address/0xdD2B14Ab5e33A5668F26DaEB13618b7873d1652E
- CORGIAI/USDC pair: https://explorer.cronos.org/address/0x189291476338446C6E62c8A18Ef22d3c80Eb5F72
