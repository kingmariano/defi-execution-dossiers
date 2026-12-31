# EX-61 UNVERIFIED / limitations

1. **Current V1.5 source not verified on explorers.** Base/Ethereum/Arbitrum
   `WEDXManager`, `WEDXTreasury`, factories, runtimes have no verified source on
   Etherscan/Blockscout/Sourcify (dossier and live check). Behavior was re-derived
   from deployed bytecode via heimdall 0.9.2 (`treasury_decompiled.sol`,
   `treasury_abi.json`, `treasury_selectors.txt`), live RPC state, and fork
   execution of deployed bytecode. The decompiler output is incomplete for some
   branches; exact mint formula was confirmed by fork tests (mint > msg.value, 0.9×X×score/T
   ratio matches to within 3 wei at top-ranked test).
2. **Vault withdrawal/timelock of the 1 USDC seed** was not exhaustively tested; the
   `Vault` deposit path is verified to work and charges an ETH-denominated fee routed
   to treasury (~$0.001), but whether the 1 USDC principal can be fully withdrawn
   immediately was not needed for the NO-GO (gas alone exceeds gross). Treat 1 USDC
   as at-risk capital in worst case.
3. **EIP-7702 delegate implementation `0x63c0c19a282a1b52b07dd5a65b58948a07dae32b`**
   at ranked account `0x6ffd...AC31c` was identified as a standard smart-account
   delegate from fetched source (EntryPoint `0x0000000071727De22E5E9d8BAf0edAc6f37da032`,
   signature/userOp validation); we did not exhaustively audit every selector for a
   permissionless self-call. It is one ranked account with score 169,972;
   even if compromised/misconfigured, its extractable value is ≤ ~$0.001 on Base
   because its score share is only 169,972/1,358,715 of the over-mint (~$0.002 gross).
   The top-ranked EOA `0xCe70...45e3` is plain code-less EOA.
4. **Foundation/other wallet relationships** between ranked EOAs were not investigated;
   none has public code or public portfolio transfer authority; all 7 ranked addresses
   are EOA/delegated EOA and cannot be called as `msg.sender` by an attacker without a key.
5. **Historical archive state at exact dossier pin** was re-read from publicnode at
   block 73,400,320; current Base reads at 73,555,784/head 73,564,653 from publicnode
   and verified across base.drpc.org/mainnet.base.org for treasury balance. Base
   `eth_getLogs` over 73,400,320..73,555,784 returned 2 logs (general fee deposit);
   event coverage for all WEDT interactions outside treasury address was not scanned.
6. **Relay bridge quotes** are live unsigned quotes from 2026-12-22T01:20Z; not executed.
   Minimums/slippage can change. They are well above profit and only support the NO-GO.
7. **Dossier PoC `test_knownPositiveControl`** failed in the dossier's deterministic log
   at pin (EvmError: Revert) but passed in its fuzz log; our independent fixed-1:1 mock
   negative control passes and unranked-caller negative control passes. No impact on
   the live vulnerability finding.
8. **Exact USD conversion** uses Base Chainlink ETH/USD answer 147,892,807,070 (1e8)
   at pinned block / latest feed at check; ETH price moves; at $1,478.93 the
   conclusions are insensitive to price by orders of magnitude.
