import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0';
import {buildHandler} from './handler.ts';
const secret='a'.repeat(64), id='00000000-0000-0000-0000-000000000001';
function setup(deny=false) {
 const calls:unknown[]=[];
 const admin={rpc:async(name:string,params:unknown)=>{calls.push([name,params]);return {data:deny?null:'approved-user-id',error:deny?{message:'not approved'}:null}},
 auth:{admin:{getUserById:async(uid:string)=>{calls.push(['user',uid]);return {data:{user:{email:'owner@example.com'}},error:null}},
 generateLink:async(params:unknown)=>{calls.push(['link',params]);return {data:{properties:{hashed_token:'one-use-token'}},error:null}}}}};
 return {calls,handler:buildHandler(admin as unknown as SupabaseClient)};
}
const request=(data:unknown)=>new Request('https://example.invalid',{method:'POST',body:JSON.stringify(data)});
Deno.test('No emite credenciales sin consumir autorización del servidor',async()=>{
 const {handler,calls}=setup(true);const response=await handler(request({action:'redeem',id,secret}));
 if(response.status!==409||calls.length!==1)throw Error('Se intentó emitir una sesión sin autorización');
 const body=await response.json();if(body.token_hash)throw Error('Se filtró una credencial');
});
Deno.test('La cuenta de la sesión procede de la autorización, no del cliente',async()=>{
 const {handler,calls}=setup();const response=await handler(request({action:'redeem',id,secret,email:'attacker@example.com',usuario_id:'attacker'}));
 const body=await response.json();
 if(response.status!==200||body.token_hash!=='one-use-token')throw Error('No se emitió el canje esperado');
 if(JSON.stringify(calls[1])!==JSON.stringify(['user','approved-user-id']))throw Error('Se usó una identidad del cliente');
 if(JSON.stringify(calls[2])!==JSON.stringify(['link',{type:'magiclink',email:'owner@example.com'}]))throw Error('El enlace se emitió para otro usuario');
 if(body.refresh_token||body.access_token)throw Error('No se debe compartir la sesión del celular');
});
Deno.test('Rechaza secretos cortos y acciones arbitrarias antes de tocar la BD',async()=>{
 const {handler,calls}=setup();
 for(const payload of [{action:'redeem',id,secret:'guess'},{action:'grant_admin',id,secret}]) {
   if((await handler(request(payload))).status!==400)throw Error('Solicitud inválida aceptada');
 }
 if(calls.length)throw Error('Se consultó la base sin una solicitud válida');
});
