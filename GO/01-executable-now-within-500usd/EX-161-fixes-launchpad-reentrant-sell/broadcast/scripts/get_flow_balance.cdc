import FungibleToken from 0xf233dcee88fe0abe
access(all) fun main(addr: Address): UFix64 {
    return getAccount(addr).capabilities.borrow<&{FungibleToken.Balance}>(/public/flowTokenBalance)?.balance ?? 0.0
}
