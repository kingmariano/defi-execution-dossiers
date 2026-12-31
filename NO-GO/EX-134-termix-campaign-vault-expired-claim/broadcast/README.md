# EX-134 broadcast package — TermiX CampaignVault post-expiry claim (Base, chain id 8453)

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> At fresh pin block **74,757,991** (2026-12-24T19:52:53Z) the Base CampaignVault holds exactly
> **0.31 USDC** (310,000 raw): three expired 0.1-USDC committed slots + 0.01-USDC dust campaign.
> The expiry guard is still missing in deployed implementation `0x8e245...`, but:
> - **Fresh permissionless path** (campaign `0xd27c...`, 1000 slots at 10 raw = 0.00001 USDC each):
>   one slot pays **$0.00001** vs measured gas **$0.003644** (net −$0.003634); all 1000 slots
>   pay **$0.01** vs measured gas **$2.6213** (net −$2.6113). Block gas limit also caps batching.
> - **Bound-provider path** (3 slots at 0.098 USDC net each = **$0.294 gross**, ~$0.289 net after
>   gas): only the 3 existing bound-provider EOAs (`0x80d3...`, `0x482F...`, `0x610A...`) can
>   receive the payouts. A fresh attacker cannot impersonate them; `claimSubmittedSlotAfterTimeout`
>   and `releaseSlot` pay the hardcoded bound provider only.
> - **Dossier omission:** deployed source also exposes permissionless `reclaimAbandonedSlot`,
>   which lets anyone refund a still-`Claimed` expired slot to the brand. At the fresh pin both
>   `0x5661` and `0xcf68` are still `Claimed(4)`, so the 0.098-USDC provider claims are raceable/
>   griefable by any caller (or the brand) before the provider submits. The dossier's claim that
>   the 0.294 USDC is unconditionally extractable by bound providers is therefore overstated.
> This package is supplied so the path is auditable/reproducible; broadcast is double-gated and
> explicitly discouraged.

## Addresses (Base mainnet, chain ID 8453)

| Role | Address |
|---|---|
| CampaignVault USDC proxy | `0x97d14D248d956148a34E4fe636CDdBa8BB80E551` |
| CampaignVault implementation | `0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f` (codehash `0x8bd0defc...`, 17,762 bytes; lacks `CampaignExpired` selector `0x8320b483`) |
| CampaignVault USDT proxy (same impl, 0 balance) | `0x911d5c2a20dDA9bE9daE53fE3AD9183e5b583D7f` |
| IdentityRegistry (permissionless `register()`) | `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432` |
| USDC (Base native, 6 dec) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| USDT (Base, 6 dec) | `0xfde4C96c8593536E31F229EA8f37b2ADa2699bb2` |
| Chainlink ETH/USD (Base) | `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70` |
| GasPriceOracle (Base L1 fee) | `0x420000000000000000000000000000000000000F` |
| L2StandardBridge (Base) | `0x4200000000000000000000000000000000000010` |
| Base L1StandardBridge (Ethereum) | `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` |
| Base OptimismPortal (Ethereum) | `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` |
| CCTP TokenMessengerV2 (Ethereum/Base) | `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` |
| deBridge DlnSource (Ethereum/Base/BSC) | `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` |
| Uniswap V3 USDC/WETH 0.05% pool (Base) | `0xd0b53D9277642d899DF5C87A3966A349A798F224` |
| Uniswap V3 USDC/WETH 0.05% pool (Ethereum) | `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` |

Campaigns at fresh pin (all still `Funded(1)`, no logs after dossier pin 74,115,000 → 74,757,991):

| Campaign ID | reward/slot | committed | expiredAt (UTC) | slot state | bound provider | slotKey (from original claimSlot tx input) |
|---|---:|---:|---|---|---|---|
| `0x5661...8eae` | 100,000 raw (0.1 USDC) | 1/1 | 2026-08-13 00:00:00 | Claimed(4) | `0x80d3A05D7A82aF3dB1d2F4Eb53C367c0B26D2b7b` | `0x2bb9df5f...4a13f5` |
| `0xcf68...e588` | 100,000 raw | 1/1 | 2026-09-10 08:56:37 | Claimed(4) | `0x482F6d9E7933a9C45CB2DDEA789C48746Aa842fD` | `0x2ae69c67...077cd` |
| `0x2fdf...56e1` | 100,000 raw | 1/1 | 2026-09-10 08:56:58 | Submitted(5) | `0x610A2d8d9cf26B27d243e0c44202e6389565ac52` | `0xdd977a15...c4b5` |
| `0xd27c...fdfd` | 10 raw (0.00001 USDC) | 0/1000 | 2026-09-14 00:00:00 | None | any fresh agent (stake=0, bond lock skipped) | fresh |
| `0xe407...81e3` | 1,000,000 raw | 1/1 | 2026-08-07 00:00:00 | Released(1) already paid | `0x8d58...` | n/a |

Explorer links:
- Vault: https://basescan.org/address/0x97d14D248d956148a34E4fe636CDdBa8BB80E551
- Implementation: https://basescan.org/address/0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f
- IdentityRegistry: https://basescan.org/address/0x8004A169FB4a3325136EB29fA0ceB6D2e539a432

## Files

- `script/EX134TermixClaim.s.sol` — no-dependency Foundry script:
  - `BOUND_MODE=0` (default, fresh attacker dust): dry-run pranks fresh EOA
    `0x...bEEF`, registers a new agent, claims a fresh slot on `0xd27c`, submits an arbitrary
    delivery hash, calls `claimSubmittedSlotAfterTimeout`, emits `ClaimRun` with delta 10 raw
    USDC. Broadcast sends 4 txs from the signer EOA.
  - `BOUND_MODE=1`, `BOUND_CAMPAIGN=0|1|2`: targets `0x5661`, `0xcf68`, or `0x2fdf` using the
    bound provider (dry-run pranks provider; broadcast requires signer == provider). For
    Claimed slots calls `submitSlot` then `claimSubmittedSlotAfterTimeout`; for Submitted
    `0x2fdf` calls only `claimSubmittedSlotAfterTimeout`. Emits delta 98,000 raw USDC.
- `run.sh` — preflight + dry-run default + chain-id/codehash checks + broadcast gates.
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned example calldata (register/claimSlot/submitSlot/claim) and bound-provider
  campaign metadata for Base chain id 8453.
- `foundry.toml` — solc 0.8.24, cancun, via_ir, optimizer 200.

## Environment variables (names only)

```
RPC_URL               # required Base mainnet read RPC (chain id 8453)
BOUND_MODE            # optional 0 (default fresh dust) or 1 (bound-provider path)
BOUND_CAMPAIGN        # optional 0=0x5661, 1=0xcf68, 2=0x2fdf (only BOUND_MODE=1)
PRIVATE_KEY           # broadcast only; never set for dry-run; never commit/paste
CONFIRM_BROADCAST     # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO     # must equal YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER for --broadcast
```

No key, mnemonic or key-bearing URL is stored in this package. Load secrets locally with
`set -a; . ./.env; set +a` and export `RPC_URL`; never paste keys into commands/files.

## Exact commands (from this `broadcast/` directory)

```bash
export RPC_URL="<base-mainnet-rpc>"     # not stored; any Base RPC chain id 8453

# 1. Dry-run fresh dust path (default; no key; no broadcast)
./run.sh --dry-run

# 1b. Dry-run bound-provider path (fork impersonation only; no key; no broadcast)
BOUND_MODE=1 BOUND_CAMPAIGN=0 ./run.sh --dry-run    # 0x5661, delta 98,000 raw USDC

# 2. Broadcast — NOT RECOMMENDED (NO-GO). Requires explicit double acknowledgement:
export PRIVATE_KEY="<signer-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER"
./run.sh --broadcast
```

Expected dry-run output (live state at block 74,757,991):
```
EX-134 preflight (NO-GO)
  chain_id=8453 block=...
  vault=0x97d14D24... impl=0x8e245c47... implSlot=0x000...8e245...
  codehash vault=0x864cc9ad... impl=0x8bd0defc... identity=0xd0e45b1d...
  vault_USDC_balance_raw=310000 (0.31 USDC = 3x0.1 committed + 0.01 dust)
  staking=0x000...000 (zero => providerBond lock skipped)
  ... ClaimRun(actor: 0x...bEEF, campaignId: 0xd27c..., rewardPaidRaw: 10, dryRun: true)
DRY-RUN complete. No transaction broadcast.
```

Bound-mode dry-run at fresh pin emits `ClaimRun(... rewardPaidRaw: 98000 ...)` for `0x5661`
and `0x2fdf` (see `evidence/ex134_bound_dryrun.log`).

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 8453.
2. Runtime codehash mismatch on vault `0x864cc9ad...`, implementation `0x8bd0defc...`, or
   IdentityRegistry `0xd0e45b1d...`; EIP-1967 implementation slot differs from `0x8e245...`.
3. Vault balance/config changed (script re-reads campaign `0xd27c` params/reward/expiry; bound
   flow re-reads `slotBoundProvider` and requires slot state Claimed(4) or Submitted(5)).
4. Fresh slot `keccak256("ex134-fresh-slot-1")` already used → script reverts `fresh slot already used`.
5. In `--broadcast`: missing `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, or
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER` → abort.
6. Bound mode broadcast: signer must equal the campaign's `slotBoundProvider`; otherwise abort.
7. Campaign already Closed/Reclaimed or slot Refunded/Released → script reverts.

## Private mempool / ordering (Base)

- Base is an OP Stack L2 with a **centralized sequencer and no public pending-tx mempool**.
  Flashbots Protect / MEV Blocker are Ethereum-mainnet services and do not serve Base.
  Submit directly to the Base sequencer RPC (`https://mainnet.base.org`) or a private
  provider/own node; there is no public mempool front-running surface, but the sequencer
  and RPC operator see submissions and order transactions. For fresh multi-tx path, the
  only competing action is both trivial (10 raw USDC reward) and copyable; a copycat taking
  our claimed slot would itself pay gas for 0.00001 USDC (net loss). For bound path, any
  third party can call `reclaimAbandonedSlot` to refund the brand and block the provider
  (griefing, not theft): mitigate by submitting in one atomic tx (a custom executor
  contract could call submitSlot+claimSubmittedSlotAfterTimeout atomically; the supplied
  EOA script is two sequential txs for Claimed slots, leaving a small race window).
- Copycat/front-run bound: fresh path value ceiling is $0.01 gross; bound path 0.098–0.294
  USDC gross is bounded and only payable to hardcoded provider addresses, so a copycat
  cannot redirect it — worst case is griefing via `reclaimAbandonedSlot` (brand gets
  refund, attacker spends gas, provider loses expected 0.098).

## Rollback / exit plan

- Fresh path: if `register`/`claimSlot` lands but `submitSlot` fails, attacker holds a
  Claimed dust slot (no USDC spent beyond gas); brand/anyone can `reclaimAbandonedSlot`
  after expiry, or attacker can retry `submitSlot`+claim. No principal at risk; gas only
  (~$0.0036 per slot).
- Bound provider path: if `submitSlot` lands, `claimSubmittedSlotAfterTimeout` is
  permissionless and can be called by anyone (pays provider 0.098 USDC); if `submitSlot`
  lands and someone calls `reclaimAbandonedSlot` first on another slot, that slot is
  refunded to the brand and the provider claim is blocked. No principal at risk beyond gas.
- No lock/maturity after expiry: all target campaigns have `expiredAt` in the past
  (Aug–Sep 2026), block.timestamp at pin 1,798,141,973 > all expiries. Fresh campaign
  `0xd27c` still has 1000 uncommitted slots.

## Expected economics (why NO-GO)

| Path | Reward | Gas (Base @6e6 wei, ETH $1533.35) | Net | Accessible? |
|---|---:|---:|---:|---|
| Fresh 1 slot (`0xd27c`) | 0.00001 USDC | $0.003644 (396,080 gas incl register) | **−$0.003634** | yes, but net negative |
| Fresh all 1000 slots | 0.01 USDC | $2.62131 (284,922,269 gas) | **−$2.61131** | yes, net negative |
| Bound provider `0x5661`/`0xcf68` (Claimed) | 0.098 USDC | ~$0.00152 (164,903 gas) | ~+$0.0965 | only existing provider key; raceable/griefable |
| Bound provider `0x2fdf` (Submitted) | 0.098 USDC | ~$0.0010 (claim only) | ~+$0.097 | only existing provider key |
| All 3 bound slots | 0.294 USDC | ≤$0.00455 (upper 3×164,903 gas) | ≤+$0.2895 | only existing keys; 2 slots griefable |

Cross-chain: Base uses ETH as native gas token, so ETH treasury → Base via canonical
`L1StandardBridge.depositETH` (Ethereum `0x3154...`; ~$0.019 L1 gas + L2 gas at pin) or
CCTP TokenMessengerV2 `0x28b5...` for USDC (std fee 0, ~13–19 min; fast ~20s with fee).
Base → Ethereum canonical `L2StandardBridge.withdraw` requires 7-day challenge + prove/
finalize (not economic); fast USDC repatriation is CCTP V2 Base→Ethereum then Uniswap V3
USDC/WETH pool `0xd0b53...` (fee 0.05%). Even for bound-provider 0.29 USDC, exit cost
~$0.037 leaves ~$0.25; for fresh path max $0.01 gross, exit cost > gross → realizable at
ETH treasury $0. deBridge DLN flat fee is 0.001 ETH (~$1.537) + 4 bps + solver margin at pin.
