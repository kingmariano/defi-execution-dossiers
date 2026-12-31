# EX-315 Metastrike — guarded broadcast package (BSC 56)

**Verdict: NO-GO / no_go.** The missing access control in `MetastrikeBoxV3Operator.govMint` /
`govMintBatch` is live and fork-proven (anyone can mint the remaining 29,830 paid BoxV3
ERC-1155 boxes for 0 USDT), **but there is no observable exit**: BoxV3 is not allowed on
MetaMarketplace, has zero PancakeSwap V2/V3 pairs, has no public open/redeem path, and the
original game site is now a repurposed casino-spam page. Realizable value = **$0.00**; gas is
$0.007. This package is complete for audit/reproduction only; everything defaults to **dry-run**.

## Addresses (BSC mainnet, chain id 56)
- MetastrikeBoxV3Operator (vulnerable): `0xc81C42411c65eD25FE70dc2661D7b0374E51b1a7`
- MetastrikeBoxV3 (ERC-1155, operator holds MINTER_ROLE): `0xA80baC5965c4b2393a20Df13E99646159cBDaCAA`
- USDT: `0x55d398326f99059fF775485246999027B3197955` (not needed; exploit pulls 0)
- MetaMarketplace (BoxV3 not allowed): `0x5AFeD82daEdc7Fb94FF3Bc3fC81D46dd2F65D5E9`
- Explorer: https://bscscan.com/address/0xc81C42411c65eD25FE70dc2661D7b0374E51b1a7

Pinned check state: block **142305078** (2026-12-30T04:38:03Z) — `boxTypes` minted
`[103,33,34]` of supply `10000` each; remaining `[9897,9967,9966]` = 29,830 boxes; nominal
list value `756,723.70 USDT`; `maxAmount=10`; `paused=false`; operator has MINTER_ROLE and
BURNER_ROLE; operator USDT 837.1179 (admin-only `govWithdraw`).

## Files
- `script/Exploit.s.sol` — preflight state checks, then calls
  `govMintBatch(attacker,[0,1,2],[supply-minted...])` to mint all remaining boxes in one tx.
  Reads `PRIVATE_KEY`/`CONFIRM_BROADCAST` from env; if no key, dry-run simulates from
  `ATTACKER_ADDRESS` (default `0xBEEF`).
- `run.sh` — default dry-run (`forge script`, no `--broadcast`); broadcast requires
  `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` + `RPC_URL`.
- `submit.sh` / `unsigned_tx.json` — guarded raw-tx template for the same
  `govMintBatch` call (chainId 56, to operator, data pre-encoded for 0xBEEF at this state,
  gas 213,272, gasPrice 50,000,000 wei). Default dry-run.
- `lib/forge-std/` — vendored Foundry dependency (not authored, not listed in verdict.json).

## Exact commands (dry-run first)
```bash
cd execution-campaign/reports/EX-315-metastrike-govmint-free-boxes/broadcast
RPC_URL=https://bsc-dataseed.bnbchain.org ./run.sh          # simulation only, no broadcast
RPC_URL=https://bsc-dataseed.bnbchain.org ./submit.sh       # prints raw template, no send
```
Expected dry-run logs: `chainId 56`, `attacker 0x...bEEF`, `totalMintedFree 29830`,
`operatorUSDTBefore 837117900000000000000`, `USDT spent 0`, `boxBalance` = 9897 / 9967 / 9966.

## Broadcast (NOT recommended; NO-GO)
```bash
CONFIRM_BROADCAST=YES PRIVATE_KEY="${PRIVATE_KEY}" RPC_URL="${RPC_URL}" ./run.sh --broadcast
# or guarded raw send:
CONFIRM_BROADCAST=YES PRIVATE_KEY="${PRIVATE_KEY}" RPC_URL="${RPC_URL}" ./submit.sh --broadcast unsigned_tx.json
```
Env vars only: `PRIVATE_KEY`, `RPC_URL`, `ATTACKER_ADDRESS`, `CONFIRM_BROADCAST`. No key or
key-bearing URL is stored in this package.

## Preflight / abort conditions
- Abort if any code is missing, operator paused, `maxAmount != 10`, any box supply != 10000,
  any box inactive/non-USDT/zero price, or inventory already exhausted.
- Dry-run verifies attacker USDT balance is unchanged and operator USDT is unchanged.
- At state change (e.g. inventory already minted by someone else), `totalMintedFree == 0` or
  `minted == supply` aborts; do not reuse the pre-encoded unsigned_tx.json if minted != [103,33,34].
- Second independent check: `cast estimate` at pinned block gives `govMint=94,897` and
  `govMintBatch=213,272` gas; total 308,169 gas = 0.00001540845 BNB = **$0.0070** at 50,000,000 wei.

## Expected output / economics
- Mint 29,830 boxes (9,897 Donate + 9,967 Genesis + 9,966 Beginner) for 0 USDT.
- Nominal protocol list value $756,723.70 is **not realizable**: MetaMarketplace
  `nfts(BoxV3)=(false,false)`, zero PancakeSwap pairs, no BoxV3 open/redeem function, legacy
  MetaStrikeBox `randomRegistry=0` reverts, game site repurposed. Expected net now = **$0.00**
  (if executed, net = -$0.007 gas).
- Secondary govRenew bug (`0xD087...e93D`, no role on `govRenew`) is live too and confirmed by
  fork, but grants only a soulbound battle-pass entitlement (no direct USD value).

## Private mempool / ordering
BSC has a public mempool and the call is copy-cattable: any searcher sees a pending
`govMintBatch` and can replay it for themselves first (inventory is first-come). Use a BSC
private submission route:
- 48Club Privacy RPC: `https://rpc.48.club` (submit via `cast send --rpc-url https://rpc.48.club ...`),
  or builder endpoint `https://puissant-builder.48.club/` with
  `eth_sendPrivateTransaction["0x<signed_raw_tx>"]`.
- Merkle free BSC private RPC `https://bsc.merkle.io` or bloXroute `bsc_private_tx`
  (`https://api.blxrbdn.com`, Cloud API auth needed; `mev_builders:["all"]`).
The tx is one-shot and atomic; a copycat can only steal the free-mint inventory (not your funds),
but since realizable value is $0 there is no profit to protect. Build/send only from a private
route; never submit to the public mempool if inventory value ever returns.

## Rollback / exit plan
If the tx lands, the attacker holds 29,830 ERC-1155 boxes; there is no redemption or exit at
pin. No approvals are needed; no external contracts are touched beyond the operator and BoxV3.
If the tx is front-run/reverts, attacker loses only gas (~$0.007). If MetaMarketplace later
enables BoxV3 or a buyer appears, re-evaluate and sell/transfer boxes; otherwise abandon.
