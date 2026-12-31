import FixesTradablePool from 0xd2abb5dbf5e08666
import FungibleToken from 0xf233dcee88fe0abe
access(all) fun main(poolAddr: Address, owner: Address): UFix64 {
    let p = FixesTradablePool.borrowTradablePool(poolAddr)!
    let vd = p.getTokenVaultData()
    return getAccount(owner).capabilities.borrow<&{FungibleToken.Balance}>(vd.metadataPath)?.balance ?? 0.0
}
