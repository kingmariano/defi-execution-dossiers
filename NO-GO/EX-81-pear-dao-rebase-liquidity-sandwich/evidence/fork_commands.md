# EX-81 fork reproduction commands (read-only; no broadcast)

BSC archive RPC used for state reads: `https://bsc-mainnet.public.blastapi.io` (public, no key). Pinned block `140744900` (`0x86398c4`, hash `0x2ed86b9b7e79138625cae9e8755e0c02993c91599f79005373d4733d102f3127`, timestamp 1797902920 = 2026-12-22T01:28:40Z).

```sh
# Main live-state + exploit + negative-control fork suite (7 tests)
cd /tmp/pear_fork   # scratch copy; authored test saved at evidence/PearLive.t.sol
forge test --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 140744900 -vv

# Broadcast helper contract fork suite (2 tests)
cd /tmp/pear_broadcast_fork  # scratch copy; test saved at evidence/BroadcastContractFork.t.sol
forge test --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 140744900 -vv
```

No transaction was broadcast, signed, approved, or moved funds. `vm.store` was used only in test/fork to provision attacker PEX test inventory at the PEX balance slot `keccak256(abi.encode(attacker, 3))`; protocol state (Mine balance/allowance, Vault WBNB/PEX/LP, pair reserves) was left at the pinned block.
