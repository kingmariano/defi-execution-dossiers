# Hashflow — Deprecated V0 Router `0x0031b016` Arbitrary `transferFrom` Residual Drain (EXTRACTABLE, HIGH)

- Protocol: Hashflow (multi-chain RFQ DEX; this finding is in the deprecated V0 router family, not the live V2 Router/Factory/Pool contracts)
- Chain: BNB Smart Chain (BSC), chain id `56`; Ethereum primary audit pin `26678308`; exploit/verification pin BSC `140643990` (state rechecked at `140644433`)
- Vulnerable contract: deprecated Hashflow V0 router `0x375E05F6e12028e933ce598Ad1BEd7f1194aB071` (12,580 bytes; runtime code hash `0xd9d407ddf87ae49e0d15c57a670819c37c08ecfa9f6e50607fcf0cfed088d9a6`, identical to Ethereum `0x79cdFd7Bc46D577b95ed92bcdc8abAba1844Af0c`, Arbitrum `0x36c543B8bb76b330ecB66A13c1C1377f889f1919`, Avalanche `0x43B4bf8758CAE65E6b8242D2669E0E5E20Ff693A`, Polygon `0xACfaAa9Da11e66a8Cc8AF8E3D844673968FFf63f`)
- Address set / lineage: `addresses/hashflow.json` (24 verified deployment rows; V2 Router/Factory/Pool/Wormhole messenger, SwapFacade/Executor, V1/V0 pools/routers, staking vaults, HFT; deployers `0xE8bc44AE4bA6EDDB88C8c087fD9b479Dff729850` and `0xAC6A83B29E5ff66Fd558171Ead7ed9D619b055d0`; factory `0xdE828fdc3F497F16416D1bB645261C7C6a62DAb5`; runtime code-hash clusters record the five-chain V0 router family)
- History: the work folder records the public June-14-2023 Hashflow V0-router approval exploit (`0xdedda493272b6b35660b9cc9070d2ea32ee61279b821184ff837e0a5752f4042`, attack contract `0xDDb19a1Bd22C53dac894EE4E2FBfdB0A06769216`). Most approvals were drained or revoked after 2023, but BSC still has three live funded residual approvals to the same immutable, permissionless V0 router.

## Bug

The deprecated V0 router is an unverified bytecode contract whose selector `0x0031b016` takes a custom `0x200`-byte payload. The historical white-hat attack contract `OhNo` (`0xDDb19a1Bd22C53dac894EE4E2FBfdB0A06769216`, Etherscan-verified source `contracts/xmonKill.sol`) shows the exact construction: `abi.encodePacked(bytes4(0x0031b016), payload)` where the 16 payload words encode `(0x20, 1, 1, 9, recipient, 0, victim, token, 0x7ceb23fd6bc0add59e62ac25578270cff1b9f619, amount, 0, 0, 99999999999999999, 0, 0, 0)`.

On-chain fork tracing at BSC block `140643990` shows the router:

1. calls `token.transferFrom(victim, recipient, amount)`, spending any existing `victim -> router` allowance; the victim's BUSD/USDT is transferred to the attacker's helper contract;
2. then calls `recipient.tradeLz(...)` (selector `0x2068dd30`) with the same payload values.

A direct EOA call therefore fails at the callback (non-contract recipient), but an unprivileged attacker can deploy a tiny helper contract whose `fallback()` returns a 32-byte non-zero value (as the original `OhNo` contract did). The helper accepts the `tradeLz` callback and then transfers the drained tokens to the attacker. No owner role, signature, whitelist, or protocol privilege is checked for selector `0x0031b016`.

## Path (PoC, unprivileged)

1. Deploy `BscDrainer` from an arbitrary EOA; it has `drain(victim, token)`, `sweep(token, to)`, and a payable `fallback()` returning `uint256(1)`.
2. For each funded victim/token pair, call `drain`: the helper reads `amount = token.balanceOf(victim)`, builds the exact `0x200`-byte `0x0031b016` payload with `recipient = address(this)`, `victim`, `token`, and `amount`, and calls the old BSC router. The router calls `transferFrom(victim, helper, amount)` and then the helper's fallback returns `1` for `tradeLz`.
3. Call `sweep(token, attacker)` to move the drained BUSD/USDT to the attacker EOA.
4. Gas used in the fork test: **674,778 gas** for contract deployment, three drains, and two sweeps. No flash loan, capital, or protocol role is required; only a small BNB gas balance.

The historical Ethereum exploit replay is independently reproduced as a known-positive control in `work/hashflow/fuzz/test/Hashflow.t.sol` (`test_knownPositiveControl_historicalOldRouterDrain`, fork block `17478993`) and the same `OhNo` calldata layout is used in the BSC PoC.

## Before / after state (BSC fork pinned block 140643990)

Three live BSC funded approvals existed to the deprecated router at the pin (each allowance is ~`1.15e77` wei, far above the victim balance):

| Victim owner | Token | Balance before (wei) | Allowance before (wei) | Balance after (wei) |
|---|---|---|---:|---:|
| `0xCaA6FC52ef7B8Ad621823c4188c676974AfeC5CB` | BSC BUSD `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` | `78,459,730,484,853,209` (0.078459730484853209 BUSD) | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,320,680,582,642,973,642,743` | `0` |
| `0xC670D73B27537F2aa8Ad823D413A7BA7E8015C38` | BSC USDT `0x55d398326f99059fF775485246999027B3197955` | `21,812,066,293,846,564` (0.021812066293846564 USDT) | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,376,236,596,245,108,935,260` | `0` |
| `0x061F7BFeA41bF6c4Db938f090Be9354901C704FD` | BSC BUSD `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` | `100,000,000,000,000` (0.0001 BUSD) | `115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,210,346,492,241,254,408,879` | `0` |

Attacker received `78,559,730,484,853,209` wei BUSD + `21,812,066,293,846,564` wei USDT. The same three victim balances/allowances were still live when re-read at BSC block `140644433` (`eth_call` `allowance` and `balanceOf`; both canonical BSC tokens). The PoC test passes with `test_drainBscFundedAllowancesViaHelper()` and `bsc_poc.log` records the trace of each `transferFrom`, the `tradeLz` callback, and the final sweeps.

## Economics

Using DefiLlama prices at the pin/check time (`BUSD = $0.9943201565654022`, `USDT = $0.999465004782603`, `BNB = $438.6049`) and BSC `eth_gasPrice = 50,000,000 wei = 0.05 gwei`:

- Gross: `0.078559730484853209 BUSD * $0.9943201565654022 + 0.021812066293846564 USDT * $0.999465004782603` = **$0.09991392045813287**.
- Gas: `674,778 gas * 50,000,000 wei` = `33,738,900,000,000 wei` = **0.0000337389 BNB** = **$0.01479804686061**.
- Net after gas: **$0.08511587359752287** (positive). Even a conservative `1,000,000 gas` cost is `$0.021930245` and remains positive at `$0.0779836755` net.
- The profit is dust in absolute terms; it is included because the campaign requires a positive-net secondary finding to be promoted to EXTRACTABLE rather than waived. The exploit is one-time per still-funded approval; no recurring or protocol-owned funds are claimed.

Scope note: the BSC log scan was performed from router deployment block `16,748,904` through block `40,034,773` in 481 `50,000`-block chunks (57,753 raw Approval logs; 991 (token, owner) pairs; 335 nonzero latest approval events) and found these three funded pairs. The scan was stopped after a live positive was proven; later BSC blocks were not fully enumerated, so the three listed approvals are proven live/drainable and additional residual dust may exist. Other chains' V0 routers were checked separately where public log APIs allowed; active V2 Hashflow contracts are not affected and remain out of this finding's path.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_7/work/hashflow/fuzz
forge test --fork-url https://bsc-rpc.publicnode.com \
  --fork-block-number 140643990 \
  --match-contract BscDrainTest -vvv
# PASS test_drainBscFundedAllowancesViaHelper (gas: 753436)
```

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_7/work/hashflow/fuzz/test/BscDrain.t.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_7/work/hashflow/fuzz/bsc_poc.log`
- Evidence / lineage: `research/campaigns/remaining-defi-categories/addresses/hashflow.json` and `waves/wave_7/work/hashflow/` (recon dumps, pinned state, decompiled old router ABI/source)
- Result: `research/campaigns/remaining-defi-categories/waves/wave_7/results/hashflow.json`

## Risks / caveats

- The finding is in the knowingly deprecated V0 router (same bytecode on five chains), not in the active V2 contracts; the original June-2023 exploit is public history. This dossier documents that residual BSC approvals are still live and economically extractable now.
- The vulnerable recipient must be a contract that returns non-reverting data from `tradeLz` (the helper `fallback` does this). A direct EOA call reverts at `tradeLz`; the helper deployment is included in the gas accounting.
- The extracted value is only about `$0.10` gross / `$0.085` net at the current gas price, and the BSC scan was partial after the positive was found. If gas prices rise materially (roughly above `0.3 gwei` for the measured gas), this specific dust extraction would become non-profitable; it is live and positive at the pinned block and current gas price.
- No mainnet transactions, private keys, or broadcasts were used; all proof is read-only state plus local fork execution (`forge test --fork-url`).
