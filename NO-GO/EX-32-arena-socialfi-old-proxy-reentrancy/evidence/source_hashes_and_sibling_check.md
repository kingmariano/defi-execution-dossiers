# Code hashes, selectors and sibling / duplicate check (EX-32)

## Pinned code (Avalanche block 103755248, 2026-12-22T00:25:48Z)
| Contract | Address | Size | Runtime keccak256 | Role |
|---|---|---:|---|---|
| Victim proxy | `0x7aacf52EA985a98220D395DD162194521704bd82` | 2227 | (proxy code hash in `live_state.json`) | TransparentUpgradeableProxy; EIP-1967 impl `0xef2e...`; admin `0x87A6...`; owner `0xA2A9...` |
| Victim impl | `0xef2E3887bC063375078cb9F5D92F81D504F81875` | 15170 | `0xea68251336e794b13a55b867d4c1266cf7210573acd3a3cb415089dca5dfac49` | old StarsArena lineage; has setWeights `0x5632b2e4` |
| Active proxy | `0xC605C2cf66ee98eA925B1bb4FeA584b71C00cC4C` | 2227 | same proxy family | holds 15,942.225214959401169684 AVAX at pin |
| Active impl | `0x478eebc8c643992246788c2df5debc0a3b43a86b` | 17780 | `0x7e1581f569d9b49e00942c428df40521ded7d13cab2e5d9732660672e2723bb6` | fixed constants + nonReentrant; no weight setter selector |
| Legacy 0xa481 impl | `0x44c383235a71ee4bc68501bfff10bb3c29f995b9` | 15335 | (see live_state) | has selector `0x5632b2e4`, but both buy entries revert `Ownable: caller is not the owner` when called by non-owner |
| Legacy 0x1b59/0x8b9d impl | `0xd97a1c636cec1c1fdd061e31fffe9dd68a97eabb` | 6687 | — | no weight setter selector (`0x5632b2e4` absent) |
| Legacy 0x1fe1 impl | `0x7a74d4de606b783f535072c277b98b9432b25f0f` | 12862 | — | no weight setter selector (`0x5632b2e4` absent) |

Exact selector lists: `implementation_selectors.txt`.
Raw live reads (code, balance, slots, fee params, getBuyPrice): `live_state.json`.

## Live decoded fee/price storage at pin
- `owner()` = `0xA2A951B2ed1b4020a931BdeBcEC1f7c4358CCcC4`
- `initialPrice()` = `0.1 AVAX` (`1e17` wei)
- `protocolFeePercent()` = `4%` (`0x8e1bc9bf040000`); `subjectFeePercent()` = `5%` (`0xb1a2bc2ec50000`); `referralFeePercent()` = `1%` (`0x2386f26fc10000`)
- `getBuyPrice(attacker,1)` = `0.15 AVAX`; total buy payment with 10% fees = `0.165 AVAX`.
- Note: the dossier text described the active/newer fee template 2%/7%/1%; the legacy proxy actually has **4%/5%/1%**. The PoC numbers are still reproduced exactly because the score was measured on the deployed bytecode; the difference changes fee routing only.

## Sibling table (live at pin)
| Target | Chain | Address | Live native balance | Impl / vuln status | Estimated net extractable |
|---|---|---|---:|---|---:|
| EX-32 victim old proxy | Avalanche 43114 | `0x7aac...bd82` | 0.81 AVAX | impl `0xef2e`; weight setter + callback bug; live exploitable | max gross 0.7655998 AVAX; net after gas 0.7607062 AVAX = $4.34 |
| Old proxy 0xa481 | Avalanche | `0xa481b139a1a654ca19d2074f174f17d7534e8cec` | 0.01277 AVAX | impl `0x44c3`; setter selector present but buy entries owner-gated (reverts \"Ownable: caller is not the owner\") | $0 (not exploitable) |
| Old proxy 0x1b59 | Avalanche | `0x1b59355e4a9dd923a29f09cff74908f706b7e336` | 0.48728 AVAX | impl `0xd97a`; no weight setter selector; fair curve, no unprivileged path | $0 (not exploitable) |
| Old proxy 0x1fe1 | Avalanche | `0x1fe12f036a9c3bab5e85ac5d9f4a190f4c7abc3c` | 0.15625 AVAX | impl `0x7a74`; no weight setter selector; fair curve, no unprivileged path | $0 (not exploitable) |
| Old proxy 0xa481 | Avalanche | `0xa481...8cec` | 0.01277 AVAX | as above | $0 |
| Helpers 0x4cee / 0x9948 | Avalanche | `0x4ceeaea5992ac3ef5d98ffd8e5463d92c29245df`, `0x9948d9b918e49c7f2aae2d237dd8601dce6dda7f` | 0.265776 / 0.086016 AVAX | decompiled `withdrawMoney` hard-coded owner/executor only (`0x66122c...`); no unprivileged path | $0 |
| Active main proxy | Avalanche | `0xC605C2cf66ee98eA925B1bb4FeA584b71C00cC4C` | 15,942.225215 AVAX | impl `0x478e`; fixed constants + nonReentrant; no weight setter; prior wave-9 fuzz 1000 runs no unprivileged profit | $0 |
| Impl contract dust | Avalanche | `0x478e...` | 50 wei | no entrypoint to extract | $0 |

Sum of non-target legacy native balances is 1.008 AVAX, all non-drainable by unprivileged callers;
only the 0.81 AVAX target is vulnerable. Duplicate check:
- `extractables/README.md`, `pocs/INDEX.csv`, `extractables/executable_now/` contain only EX-32 for
  Arena SocialFi/StarsArena/0x7aacf52e; no other EX dossier references these addresses.
- Search of `execution-campaign/reports/` found no prior report for this address.
- Cross-chain siblings: DefiLlama adapter (StarsArena/StarsAres lineage) and deployer lineage are
  Avalanche-only; no deployment on Base/Ethereum/other chains in the inventory or docs.
