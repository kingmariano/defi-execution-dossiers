// Read-only fresh Dusk mainnet probe for EX-397. Run from repo root.
import fs from 'node:fs'
import { pathToFileURL } from 'node:url'
const W='research/campaigns/remaining-defi-categories/waves/wave_56/work/dusk-domains/'
const { makeDriver, callContract } = await import(pathToFileURL(process.cwd()+'/'+W+'evidence/driver_client.mjs').href)
const node='https://nodes.dusk.network'
const ids={
  directory:'e6cea1e703a0bda45f96575db3009e69be5446d43a593ab8a381520b8dc6ba18',
  policy:'338f0e85593d75df128fe17bde2c4c6b391133c8b920d7e8c7e38902bf3abad2',
  vault:'aaaefaf86e0df54e6cc6680d49b7abb934f3252deb4d6383d393f8dacb2c814f',
  store:'33bd9ec8c70425f1a60c8a9e2fc860f15b822a3fcd2cf72b02b515a926de2b50',
  resolver:'30f9078d7b27a4060d5c9a59840de4b6d4eb0ec0b5f0db9de22e4e1f817f0869',
  marketplace:'d8c003e0788548cb78ae029f0d7cfeb91aebc992a9ab200b31ac8967e35842b8',
  lens:'461cc0b23e275f3971710b02367942f80f4542c772b069bd84848e4eb836a388',
}
const files={
  directory:'recon/site_dusk-domains-directory.fc8327e02ca0fe43c0701d5ed0ce1d8a16833d8ecf6ad9ca0c15640fabfca2bf.data-driver.wasm',
  policy:'recon/site_dusk-domains-policy.586bc1d4a2905f984c997ed6329c89e5f9607efe1c4f262aaa3570a08c17967f.data-driver.wasm',
  vault:'recon/site_dusk-domains-vault.6bc3c7d8bd84d293b1025afcd08f71efa0553661f9de5a5c6ceec93d0257b239.data-driver.wasm',
  store:'recon/site_dusk-domains-store.d04cca5830918ba130b1296057c1830292c8d5a94ae2e773390a4beb9704a7bf.data-driver.wasm',
  resolver:'recon/site_dusk-domains-frozen-resolver.bafca75234d2ef74949503f99b2a8b9020e5af25c0c579d0ec83c8e8ca9d9399.data-driver.wasm',
  marketplace:'recon/site_dusk-domains-marketplace-v1.b8408dded3b5f6a01cde070491bc798f9f6cdf709851b3526d83cd05c78c38d0.data-driver.wasm',
  lens:'recon/site_dusk-domains-lens.63198ec4b085d2c97b571adf77eecf9f49a2a5663dd4470d0c0e96a3ec8779ad.data-driver.wasm',
}
const drivers={}
for (const [k,p] of Object.entries(files)) drivers[k]=makeDriver(W+p)
async function rd(role, method, args=null){
  const r=await callContract(node, ids[role], drivers[role], method, args)
  return { decoded:r.decoded, height:r.height, bytes:r.bytes.length }
}
const out={fetched_at_utc:new Date().toISOString(), node, ids, block:null, reads:{}, orders:{}, errors:{}}
out.block=await (await fetch(node+'/graphql',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({query:'{ block(height:-1){ header { height hash timestamp gasLimit } fees gasSpent } }'})})).json()
const methods=[
  ['directory','config'],['directory','registration_context'],['directory','renewal_schedule'],['directory','roles'],['directory','operator_payout_key'],['directory','allocation'],['directory','capacity'],['directory','controllers'],['directory','binding'],['directory','interface_version'],
  ['policy','config'],['policy','binding'],
  ['vault','read_state'],['vault','read_balance'],['vault','binding'],
  ['store','stats'],['store','home'],['store','binding'],['store','interface_version'],
  ['resolver','stats'],['resolver','binding'],
  ['marketplace','config'],['marketplace','wind_down_state'],['marketplace','binding'],['marketplace','order_api_version'],
  ['lens','lens_interface'],['lens','binding'],
]
for(const [role,m] of methods){
  try{ out.reads[`${role}.${m}`]=await rd(role,m) }
  catch(e){ out.errors[`${role}.${m}`]=String(e.message).slice(0,300) }
}
for(let i=0;i<20;i++){
  try{ const r=await rd('marketplace','read_order',{id:i}); out.orders[String(i)]=r.decoded }
  catch(e){ out.orders[String(i)]={error:String(e.message).slice(0,200)} }
}
out.gas_price=await (await fetch(node+'/on/blocks/gas-price',{method:'POST',body:new Uint8Array()})).json().catch(e=>({error:String(e)}))
out.tx_count=await (await fetch(node+'/on/stats/tx_count',{method:'POST',body:new Uint8Array()})).json().catch(e=>({error:String(e)}))
out.contract_metadata={}
out.contract_balance={}
for(const [role,id] of Object.entries(ids)){
  try{ out.contract_metadata[role]=await (await fetch(node+'/on/contract:'+id+'/metadata',{method:'POST',body:new Uint8Array(),headers:{Accept:'application/json'}})).json() }catch(e){ out.contract_metadata[role]={error:String(e).slice(0,200)} }
}
const transfer='0100000000000000000000000000000000000000000000000000000000000000'
for(const [role,id] of Object.entries(ids)){
  try{
    const r=await fetch(node+'/on/contracts:'+transfer+'/contract_balance',{method:'POST',body:JSON.stringify(id),headers:{'Content-Type':'application/json'}})
    out.contract_balance[role]={status:r.status, body:await r.text()}
  }catch(e){ out.contract_balance[role]={error:String(e).slice(0,200)} }
}
fs.writeFileSync('execution-campaign/reports/EX-397-dusk-domains-offer-payout/evidence/fresh_dusk_live_state.json', JSON.stringify(out,null,1))
// indexer API raw responses
const api={fetched_at_utc:new Date().toISOString(), base:'https://dusk.domains/api', responses:{}}
for(const p of ['/health','/marketplace/config','/marketplace/offers?limit=50','/marketplace/fixed-sales?limit=50','/marketplace/auctions?limit=50','/treasury']){
  try{ const r=await fetch('https://dusk.domains/api'+p); api.responses[p]={status:r.status, body:await r.json()} }
  catch(e){ api.responses[p]={error:String(e).slice(0,200)} }
}
fs.writeFileSync('execution-campaign/reports/EX-397-dusk-domains-offer-payout/evidence/fresh_dusk_indexer_api.json', JSON.stringify(api,null,1))
console.log(JSON.stringify({fetched_at_utc:out.fetched_at_utc, block:out.block, marketplace_config:out.reads['marketplace.config'], gas_price:out.gas_price, tx_count:out.tx_count, orders_status:Object.fromEntries(Object.entries(out.orders).map(([k,v])=>[k, v&&v.status ? v.status : v])), errors:out.errors, metadata_errors:Object.entries(out.contract_metadata).filter(([k,v])=>v.error).length, api_offers:api.responses['/marketplace/offers?limit=50']?.body?.offers?.length, api_health:api.responses['/health']?.body}, null, 1).slice(0,4000))
