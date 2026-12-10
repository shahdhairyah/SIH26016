import {authenticate,cors,reply} from '../_shared/http.ts';
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return reply({error:'Method not allowed'},405);
 try{if(!await authenticate(req))return reply({error:'Unauthorized'},401);
 const {service,reference}=await req.json();if(!['land-records','cadastral','financial'].includes(service)||typeof reference!=='string'||!/^DEMO-[A-Za-z0-9-]{1,40}$/.test(reference))return reply({error:'Synthetic DEMO reference required'},400);
 return reply({mode:'sandbox',service,reference,verified:false,provider:null,notice:'Synthetic contract only; no government request made.'});
 }catch{return reply({error:'Invalid request'},400)}
});
