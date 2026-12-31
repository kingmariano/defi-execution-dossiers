# EX-82 fork reproduction commands (read-only; no broadcast)

Arbitrum One archive RPC supplied via env var `ARB_ARCHIVE_RPC` (`INFURA_API_KEY` in `.env`; URL intentionally omitted). Pinned L2 block `535525500` (`0x1feb787c`, hash `0x479cdd400750b4a54f35b2d69675fa08f4b05290aecf7954d6452923f7700e1f`, timestamp 1797902901 = 2026-12-22T01:28:21Z).

```sh
# Main live-state + exploit + negative-control fork suite (5 tests)
# Note: in an Arbitrum Foundry fork, Solidity block.number shows the L1 block view (~26.68M);
# block.chainid asserts 42161 and state matches Arbitrum L2 pin 535525500.
cd /tmp/diamond_fork   # scratch copy; authored test saved at evidence/DiamondLive.t.sol
forge test --fork-url "$ARB_ARCHIVE_RPC" --fork-block-number 535525500 -vv

# Broadcast implementation contract fork suite (1 test)
cd /tmp/diamond_broadcast_fork  # scratch copy; test saved at evidence/BroadcastContractFork.t.sol
forge test --fork-url "$ARB_ARCHIVE_RPC" --fork-block-number 535525500 -vv
```

No transaction was broadcast, signed, approved, or moved funds. The public Hardhat key literal is intentionally not reproduced in any file; `vm.prank(ADMIN)` is used in tests.
