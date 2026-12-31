import FixesTradablePool from 0xd2abb5dbf5e08666
access(all) fun main(addr: Address): UFix64 {
    let p = FixesTradablePool.borrowTradablePool(addr)!
    return p.getFlowBalanceInPool()
}
