transaction(code: String) {
    prepare(signer: auth(AddContract) &Account) {
        signer.contracts.add(name: "ReentrantSeller", code: code.utf8)
    }
}
