# EX-408 Namoshi Name Service cross-TLD takeover — guarded broadcast package

**Verdict: NO-GO (`no_go`).** The coupled-state bug is live at Citrea block **17252598**
(hash `0x90697b9e340b34c36821285cdb12197eada82403357f2430683fbbb42fafaa16`) and a fresh fork
reproduces the full takeover of `unique.citrea`. However, Namoshi name control has **no
observable exit market** (no DEX pair, no marketplace orderbook/bid, no resale price found;
the Goldsky subgraph shows 144 `.citrea` registrations, 0 `.btc`, 151 wrapped domains, and
only wrap/mint transfers). Live registration costs **$12.00** (6-char; `unique`) or **$50.00**
(3-char; `xai`) in cBTC plus ~$0.08 gas and ~$1.00 modeled funding, while realizable value is
**$0**. Do not broadcast unless an independent buyer pays > cost + $5.

## Addresses (Citrea mainnet, chain id 4114)

| Role | Address | Code hash (keccak) |
|---|---|---|
| Namoshi Registry | `0x9fA2e2370dF8014EE485172bF79d10D6756034A8` | `0x061689d7...c5d` |
| Base Registrar | `0xDB814a8C706e040F6615F37509ae3a38721577e8` | `0x05d099e8...d70` |
| ETH Registrar Controller | `0xa08728ca65b6b980059dB463AD2714dfffa848cf` | `0x34bf9a7e...354` |
| Name Wrapper (ERC-1155) | `0xd141a197c8A68D9175C201229ae3bf5a7972e8b1` | `0xe034baeb...688` |
| Public Resolver | `0x716342C3231A50B55522F16f55ed76B5Bf29df76` | `0x71a21579...69f` |
| Price Oracle | `0x6eb37645602835CEAd80a34d17B00029369d7C0d` | `0xd523a0dd...7a0` |
| USD Oracle | `0xc555c100db24df36d406243642c169cc5a937f09` | `0x4d9be648...83e` |

Explorer: https://explorer.mainnet.citrea.xyz/address/0x9fA2e2370dF8014EE485172bF79d10D6756034A8

Pinned victim state (`../evidence/live_state_raw.json`, `../evidence/namewrapper_resolver_raw.json`):
- `Registry.owner(unique.citrea) = NameWrapper 0xd141...`, resolver `0x7163...`; `owner(unique.btc)=0`.
- `BaseRegistrar.ownerOf(keccak("unique")) = NameWrapper`; `nameExpires(label,false)=1810004269`
  (2027-05-11T02:57:49Z), `nameExpires(label,true)=0`; `available(...,false)=false`, `available(...,true)=true`.
- `NameWrapper.balanceOf(0x0994...8ee5, namehash(unique.citrea))=1`; `getData` fuses `0x30000`, expiry `1817780269`.
- `Resolver.addr(unique.citrea) = 0x0994...8ee5` (victim identity).
- `minCommitmentAge=10s`, `maxCommitmentAge=86400s`, `MIN_REGISTRATION_DURATION=2419200s`.
- `rentPrice("unique",365d,true) = 247,601,668,339,927 wei = 0.000247601668339927 cBTC = $12.00`
  at USD oracle BTC/USD `48,464.94`; `"xai"` = `1,031,673,618,083,356 wei = $50.00`;
  4-char `"test"` = `$25.00`.

## Files

- `src/NamoshiCrossTld.s.sol` — Foundry script. `PHASE=dryrun` (default when `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX408`)
  simulates commit, `vm.warp(+20s)`, register, unwrap selector `0x0222b979`, reclaim selector
  `0xaacbefce`, and asserts target Registry owner becomes the attacker. Broadcast reads
  `PRIVATE_KEY` only from env and supports two phases (`commit`, then after >=10s `execute`).
- `test/NamoshiCrossTld_fresh.t.sol` — pinned fresh-fork exploit + negative controls (copied from
  the dossier harness with pin updated to 17252598; PASS log in `../evidence/fork/`).
- `run.sh` — preflight (chain id, code hashes, victim state, Oracle price) + dry-run default;
  `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX408` and
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX408_NO_MARKET`, plus `PRIVATE_KEY`, `SECRET_HASH`.
- `submit.sh` — explicit broadcast wrapper.
- `unsigned_txs.json` — unsigned 4-step transaction template (demo attacker/secret; never broadcast).
- `build_unsigned_txs.py` — regenerates `unsigned_txs.json` for a chosen label/attacker/secret.
- `foundry.toml` — solc 0.8.20, optimizer 200, via_ir.

## Env vars (names only; never paste values into files)

| Env | Purpose |
|---|---|
| `RPC_URL` | Citrea mainnet read RPC (chain id 4114) |
| `FORK_BLOCK` | Optional fork block, default pinned `17252598` |
| `LABEL` | Target label, default `unique` (run preflight checks `unique.citrea`) |
| `ATTACKER` | Dry-run simulation address, default `0x...dEaD` |
| `PRIVATE_KEY` | Broadcast only; 0x-prefixed EOA key; read from env |
| `SECRET_HASH` | Broadcast only; fresh 32-byte decimal/hex secret for commitment |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX408` |
| `ACKNOWLEDGE_NO_GO` | Must equal `YES_I_UNDERSTAND_EX408_NO_MARKET` |

## Exact commands

```bash
cd execution-campaign/reports/EX-408-namoshi-name-service-cross-tld-reclaim/broadcast

# 1) Dry-run (no key, no tx): preflight + local fork simulation at pinned block
RPC_URL="<Citrea mainnet RPC>" ./run.sh --dry-run

# 2) Broadcast (NO-GO: do not run without an independent verified buyer)
export PRIVATE_KEY="<from secure env/keystore; never paste into files>"
export SECRET_HASH="<fresh random 32-byte integer from cast keccak>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX408
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX408_NO_MARKET
RPC_URL="<Citrea mainnet RPC>" ./submit.sh
```

Direct Forge equivalent:

```bash
RPC_URL="<Citrea RPC>" forge script src/NamoshiCrossTld.s.sol:NamoshiCrossTld \
  --fork-url "$RPC_URL" --fork-block-number 17252598 -vvvv   # simulation, no --broadcast
```

## Preflight checks / abort conditions (hard-coded in `run.sh`)

1. `eth_chainId` must be `4114`; all six code hashes must match the pinned values.
2. `Registry.owner(unique.citrea)==NameWrapper`, resolver `0x7163...`, `owner(unique.btc)==0`,
   `BaseRegistrar.ownerOf(labelhash)==NameWrapper`, `nameExpires(citrea)>0`, `nameExpires(btc)==0`,
   `available(citrea)==false`, `available(btc)==true`, NameWrapper balance of victim `==1`.
3. `minCommitmentAge` and live `rentPrice` are read and printed; dry-run simulates the full path at
   block 17252598 and must end with `target_registry_owner_after == attacker` and script success.
4. Broadcast double-gated; abort if any of `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, `PRIVATE_KEY`,
   `SECRET_HASH` missing/incorrect; waits 15s between commit and execute.

Expected dry-run tail:

```
  rentPrice(unique,365d,btc)=247601668339927 wei ... = $12.00 at oracle BTC/USD $48464.94
  ... nameWrapper.balanceOf(victim,node_citrea)=1 minCommitmentAge=10s
  ECONOMICS: protocol fee $12.00 ... realizable exit = $0 (no Namoshi DEX/marketplace bid).
  resolved ... target_registry_owner_after: 0x...dEaD
DRY-RUN complete. No transaction broadcast.
```

## Private mempool / ordering (Citrea)

- No Flashbots Protect/MEV Blocker/builder relay verified on Citrea. Citrea is a ZK rollup
  with a sequencer and Reth-based public mempool; submit directly to the official sequencer RPC
  `https://rpc.mainnet.citrea.xyz` (or your own full node) with a modest priority fee. Do not
  advertise the label/commitment preimage before the commit tx is included.
- Copycat analysis: the commit tx reveals only `commitment` (hash of label, owner, secret,
  resolver, data, fuses, isBTC); after 10s the register tx reveals the preimage, but the
  commitment binds `owner=attacker`, and `msg.sender` cannot change owner. A copycat who copies
  `register` pays the protocol fee for the attacker's name; after register, the shared ERC-721
  is owned via the attacker's unwrap/reclaim and `reclaim` requires ERC-721 owner/approval.
  Front-running the commit itself requires finding a collision or guessing the secret. Ordering
  risk is therefore low; use direct sequencer/private submission anyway.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Citrea:** swap ETH→USDC or WBTC on Ethereum (Uniswap V3 / CEX), then Bridge Hub
  `https://mainnet.citrea.xyz/bridge` LayerZero route (USDC→USDC.e, WBTC→WBTC.e 1:1, optional
  `Refuel Gas` delivering native cBTC to the Citrea address). Alternatives from official Citrea
  docs: Squid Router Ethereum↔Citrea; Hyperlane+Swaps USDC/USDT→ctUSD (no gas refuel); Stargate
  Bridge by LayerZero with destination gas drop; or CEX ETH→BTC then Symbiosis/Atomiq BTC→cBTC
  (small amounts) or Clementine (fixed **10 BTC** per deposit, not economical here). Exact
  Bridge Hub/Squid quote, minimum and fee could not be fetched without a connected wallet/API
  (`UNVERIFIED`); modeled overhead $1.00. Minimum spend to execute: 0.0002476 cBTC ($12.00)
  + ~$0.08 gas + ~$1.00 funding ≈ **$13.08**; all-in < $500.
- **Gas token (cBTC):** delivered via LayerZero gas refuel, or swap bridged USDC.e/WBTC.e to
  cBTC on Satsuma/JuiceSwap via Fibrous; fallback: bridge BTC from Bitcoin via Symbiosis.
- **Citrea → ETH (any hypothetical proceeds):** there is no name market, so nothing to
  repatriate. For any cBTC: swap cBTC→USDC.e/WBTC.e on Satsuma/JuiceSwap/Fibrous, then LayerZero
  Bridge Hub back to Ethereum USDC/WBTC and swap to ETH; or withdraw cBTC via Clementine
  (10 cBTC fixed, optimistic payout ~12h, 9.9999976 BTC per 10 cBTC) then sell BTC for ETH;
  smaller cBTC via Symbiosis/Atomiq. Failure modes: bridge/LayerZero message failure, gas
  refuel unavailable for non-same-asset route, shallow Citrea pools, CEX KYC/minimums.
  Fallback: CEX BTC sale or Rango/Fibrous route. Net repatriated value: **$0** (no exit).

## Rollback / exit plan

There is no on-chain rollback. After a successful `reclaim`, the attacker controls the
`.citrea` Registry node (and the shared BaseRegistrar ERC-721) while the victim still holds
the wrapped ERC-1155 token; the victim loses resolution control. If the first/any step reverts,
no state changes beyond gas. Because there is no observable buyer, the only safe exit is not to
broadcast; if you already did, you can set the victim's resolver back / transfer Registry
ownership back to NameWrapper at your discretion, or hold the non-fungible control with $0
observable cash value. Do not demand a ransom (legal/regulatory risk).
