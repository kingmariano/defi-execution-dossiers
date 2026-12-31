import FixesTradablePool from 0xd2abb5dbf5e08666

// Read-only preflight state for one Fixes active bonding curve pool.
// Returns [flowInFlowVault, circulatingSupply, tokenBalanceInPool, localActive(bool)].
access(all) fun main(poolAddr: Address): [AnyStruct] {
    let p = FixesTradablePool.borrowTradablePool(poolAddr)!
    return [
        p.getFlowBalanceInPool(),
        p.getTradablePoolCirculatingSupply(),
        p.getTokenBalanceInPool(),
        p.isLocalActive(),
        p.getSymbol()
    ]
}
