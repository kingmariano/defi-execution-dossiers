import FlowToken from 0x1654653399040a61
import FungibleToken from 0xf233dcee88fe0abe

// Test-only helper used by the fork dry-run; never used for broadcast.
transaction(amount: UFix64, to: Address) {
    prepare(signer: auth(BorrowValue) &Account) {
        let vault = signer.storage.borrow<auth(FungibleToken.Withdraw) &FlowToken.Vault>(from: /storage/flowTokenVault)!
        let receiver = getAccount(to).capabilities.borrow<&{FungibleToken.Receiver}>(/public/flowTokenReceiver)!
        receiver.deposit(from: <- vault.withdraw(amount: amount))
    }
}
