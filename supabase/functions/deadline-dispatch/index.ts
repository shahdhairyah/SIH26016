import {createClient} from 'npm:@supabase/supabase-js@2';
const reply=(b:unknown,s=200)=>new Response(JSON.stringify(b),{status:s,headers:{'Content-Type':'application/json'}});
type Job={id:string;channel:'email'|'sms';destination:string;body:string};
async function send(job:Job){
 if(job.channel==='email'){
 const key=Deno.env.get('RESEND_API_KEY'),from=Deno.env.get('EMAIL_FROM');if(!key||!from)throw new Error('Email not configured');
 const res=await fetch('https://api.resend.com/emails',{method:'POST',headers:{Authorization:'Bearer '+key,'Content-Type':'application/json','Idempotency-Key':job.id},body:JSON.stringify({from,to:[job.destination],subject:'BHU-NEXA deadline reminder',text:job.body}),signal:AbortSignal.timeout(12000)});if(!res.ok)throw new Error('Provider rejected email');
 }else{
 const sid=Deno.env.get('TWILIO_ACCOUNT_SID'),token=Deno.env.get('TWILIO_AUTH_TOKEN'),from=Deno.env.get('TWILIO_FROM');if(!sid||!token||!from||!/^AC[0-9a-fA-F]{32}$/.test(sid))throw new Error('SMS not configured');
 const res=await fetch('https://api.twilio.com/2010-04-01/Accounts/'+sid+'/Messages.json',{method:'POST',headers:{Authorization:'Basic '+btoa(sid+':'+token),'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({To:job.destination,From:from,Body:job.body}),signal:AbortSignal.timeout(12000)});if(!res.ok)throw new Error('Provider rejected SMS');
 }
}
Deno.serve(async req=>{
 if(req.method!=='POST')return reply({error:'Method not allowed'},405);
 const secret=Deno.env.get('DISPATCH_SECRET');if(!secret||secret.length<32||req.headers.get('x-dispatch-secret')!==secret)return reply({error:'Unauthorized'},401);
 const client=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
 const queued=await client.rpc('queue_deadline_notifications');if(queued.error)return reply({error:'Queue operation failed'},500);
 const jobs=await client.rpc('claim_deadline_notifications');if(jobs.error)return reply({error:'Claim operation failed'},500);
 let sent=0,failed=0,unrecorded=0;
 for(const job of (jobs.data??[]) as Job[]){
 let status='sent';try{await send(job);sent++}catch{status='failed';failed++}
 const updated=await client.from('notification_outbox').update({status,updated_at:new Date().toISOString()}).eq('id',job.id).eq('status','processing');if(updated.error)unrecorded++;
 }
 return reply({queued:queued.data,providerAccepted:sent,failed,unrecorded});
});
