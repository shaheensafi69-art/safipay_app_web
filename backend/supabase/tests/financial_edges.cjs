// Node 24. Execute the actual handler bodies with only local fixture services.
const test = require('node:test');
const assert = require('node:assert/strict');
const {stripTypeScriptTypes} = require('node:module');
const fs = require('node:fs');
const vm = require('node:vm');

function fixture(name) {
  const env = {SUPABASE_SERVICE_ROLE_KEY:'server'};
  const tables = {
    users_profile:{kyc_status:'APPROVED'},
    user_wallets:{available_balance:'100'},
    platform_settings:{visa_direct_deposit_fee_percent:0}
  };
  const calls = [];
  let handler;
  const client = {
    auth:{getUser:async token=>({data:{user:token==='fake'?{id:'sender'}:null}})},
    from:table=>({
      select(){return this}, eq(){return this}, single(){return {data:tables[table]}}
    }),
    rpc:async (name,args)=>{
      calls.push({name,args});
      return {data:{success:true}};
    }
  };
  const src = fs.readFileSync(__dirname+'/../functions/'+name+'/index.ts','utf8').replace(/^import .*$/gm,'');
  vm.runInNewContext(stripTypeScriptTypes(src),{
    Deno:{env:{get:key=>env[key]}}, serve:f=>handler=f, Response, crypto, createClient:()=>client
  });
  const post = (body,key='fake')=>handler(new Request('https://fixture.invalid',{
    method:'POST', headers:{Authorization:key?'Bearer '+key:''}, body:JSON.stringify(body)
  }));
  return {post,client,tables,calls,env};
}

test('Visa only simulates and never debits',async()=>{
  const {post,tables,env,calls}=fixture('visa-direct-transfer');
  const body={recipientName:'Fixture',destinationCardNumber:'4111111111111111',amountUsd:100};
  assert.equal((await post(body)).status,503);
  env.SAFIPAY_VISA_SANDBOX='true';
  const data=await (await post(body)).json();
  assert.equal(data.status,'SIMULATED');
  assert.equal(data.totalDebited,0);
  assert.equal(data.newWalletBalance,100);
  assert.equal(data.feeUsd,0);
  for(const change of [{currency:'EUR'},{amountUsd:5.001},{amountUsd:4},{amountUsd:'5'},{recipientName:''}]){
    assert.equal((await post({...body,...change})).status,400);
  }
  tables.platform_settings.visa_direct_deposit_fee_percent=3;
  assert.equal((await post(body)).status,400);
  tables.user_wallets.available_balance='NaN';
  assert.equal((await post(body)).status,400);
  tables.users_profile.is_account_frozen=true;
  assert.equal((await post(body)).status,403);
  tables.users_profile={kyc_status:'PENDING'};
  assert.equal((await post(body)).status,403);
  assert.equal(calls.length,0);
});

test('deposit requires trusted settlement and handles conflicts',async()=>{
  const {post,calls,client}=fixture('crypto-deposit-hook');
  const body={userId:'fixture',txHash:'abc',network:'trc20',tokenSymbol:'usdt',grossAmountUsd:25};
  assert.equal((await post(body)).status,403);
  for(const grossAmountUsd of [0,-1,'1',null]){
    assert.equal((await post({...body,grossAmountUsd},'server')).status,400);
  }
  assert.equal(calls.length,0);
  assert.equal((await post(body,'server')).status,200);
  assert.equal(calls[0].name,'post_confirmed_crypto_deposit');
  assert.equal(calls[0].args.p_network,'TRC20');
  assert.equal(calls[0].args.p_amount,25);
  client.rpc=async()=>({error:{code:'P0001'}});
  assert.equal((await post(body,'server')).status,409);
  client.rpc=async()=>({data:null});
  assert.equal((await post(body,'server')).status,500);
});

test('P2P binds sender to session and protects errors',async()=>{
  const {post,calls,client}=fixture('p2p-transfer');
  const good={amountUsd:10.01,recipientIdentifier:'test',idempotencyKey:crypto.randomUUID()};
  assert.equal((await post(good,'')).status,401);
  assert.equal((await post(good,'no')).status,401);
  for(const amountUsd of [0,-5,1.005,'10',1e16])assert.equal((await post({...good,amountUsd})).status,400);
  assert.equal((await post({...good,requestId:'bad'})).status,400);
  assert.equal(calls.length,0);
  assert.equal((await post({...good,sender:'other'})).status,200);
  assert.equal(calls[0].args.p_sender,'sender');assert.equal(calls[0].args.p_key,good.idempotencyKey);
  assert.equal(calls[0].name,'safipay_transfer_usd');
  client.rpc=async()=>({error:{message:'private db details'}});const res=await post(good);assert.equal(res.status,500);
  assert.ok(!(await res.text()).includes('private db details'));
});
