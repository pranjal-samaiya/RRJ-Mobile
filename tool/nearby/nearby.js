import qr from 'qrcode';
import scan from 'jsqr';
import {deflate,inflate} from 'pako';
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const limit=48*1024*1024;
let session;
function stop(s){
 clearTimeout(s.timer);s.stream?.getTracks().forEach(t=>t.stop());s.pc?.close();s.dead=true;
}
window.rrjNearby=(read,merge)=>new Promise(resolve=>{
 const dialog=document.createElement('dialog');
 dialog.style.cssText='background:#faf9f6;color:#172d32;border:0;border-radius:18px;padding:22px;width:min(350px,82vw);box-sizing:border-box;text-align:left;font:16px/1.4 system-ui;max-height:92dvh';
 dialog.innerHTML='<style>dialog::backdrop{background:#14282ade}dialog button{display:block;border:0;font:600 16px system-ui;border-radius:12px;min-height:48px;margin:10px 0;width:100%;background:#172d32;color:white}dialog button:last-child{color:#172d32;background:#e7eceb}dialog canvas,dialog video{width:100%;display:block;max-height:43dvh;object-fit:contain}</style><b>RRJ · Local Wi-Fi</b><h2 style="margin:12px 0 6px"></h2><div></div><p></p><footer></footer>';
 document.body.append(dialog);dialog.showModal();
 const el=tag=>dialog.querySelector(tag);
 let s,finished=false;
 function end(){if(finished)return;finished=true;if(!s?.connected&&s)stop(s);if(s)s.active=false;dialog.close();dialog.remove();resolve();}
 dialog.oncancel=e=>{e.preventDefault();if(!s?.busy)end()};
 function screen(title,text,actions={}){
 if(finished)return;
 el('h2').textContent=title;el('p').textContent=text;el('div').replaceChildren();el('footer').replaceChildren();
 for(const [name,fn] of Object.entries({...actions,...(s?.busy?{}:{Close:end})})){
 const b=document.createElement('button');b.textContent=name;b.onclick=()=>Promise.resolve().then(fn).catch(fail);el('footer').append(b);}
 }
 function fail(e){
 if(s?.dead)return;
 if(s){s.busy=false;stop(s)}
 screen('Sync interrupted',e?.message?.startsWith('RRJ:')?e.message.slice(4):'Check camera access and Wi-Fi. Pair again or use the LocalSend file option. Check both phones before retrying.');
 }
 function timer(ms=90000){clearTimeout(s.timer);s.timer=setTimeout(()=>fail(new Error('RRJ:Connection timed out. Keep both phones open on the same Wi-Fi.')),ms)}
 function connected(msg='Both phones must have this panel open. Rates and drafts stay local.'){
 clearTimeout(s.timer);s.connected=true;s.busy=false;
 screen('Paired',msg,{'Sync now':start,'Disconnect':()=>{stop(s);end()}});
 }
 async function send(text){
 const ch=s.ch;
 const bytes=new TextEncoder().encode(text);
 if(bytes.length>limit)throw Error('RRJ:File exceeds 48 MB. Use LocalSend.');
 for(let i=0;i<bytes.length;i+=12000){
 while(ch.bufferedAmount>256000){if(s.dead)throw Error();await wait(25)}
 ch.send(bytes.subarray(i,i+12000));
 }
 ch.send('end');
 }
 function start(){
 if(s.busy)return;
 if(!s.host){s.ch.send('please');timer(15000);return}
 s.busy=true;timer();screen('Syncing…','Keep both phones open.');s.ch.send('request');
 }
 function channel(ch){
 s.ch=ch;ch.binaryType='arraybuffer';
 ch.onopen=()=>s.connectedUI();
 ch.onclose=()=>{if(!s.dead)s.fail(Error())};
 let parts=[],length=0;
 ch.onmessage=async event=>{
 try{
 const d=event.data;
 if(!s.active){if(d==='request'||d==='please')ch.send('away');return;}
 if(d==='away'){s.connectedUI('Open Nearby sync on the other phone and try again.');return}
 if(d==='please'&&s.host){s.start();return}
 if(d==='request'&&!s.host&&!s.busy){
 s.busy=true;s.timerUI();s.screen('Syncing…','Keep both phones open.');await send(s.read());return}
 if(!s.busy)return;
 if(d==='done'&&s.host){s.success();return}
 if(d instanceof ArrayBuffer){length+=d.byteLength;if(length>limit)throw Error();parts.push(d);return}
 if(d!=='end')throw Error();
 const data=await new Blob(parts).text();parts=[];length=0;
 const snapshot=s.read();
 const result=await s.merge(data);
 if(result!=='ok')throw Error('RRJ:Could not merge the records. Check for conflicting edits or insufficient storage.');
 if(s.host)await send(snapshot);
 else{ch.send('done');s.success()}
 }catch(e){s.fail(e)}
 };
 }
 function attach(){
 Object.assign(s,{active:true,read,merge,screen,start,connectedUI:connected,fail,timerUI:timer,success:()=>connected('Sync complete. Both phones saved the exchange. Rates and drafts stay local.')});
 }
 async function scanCode(role){
 screen('Scan '+role,'Point your camera at the other phone’s QR code.');
 const v=document.createElement('video');v.playsInline=true;v.muted=true;el('div').append(v);
 const stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:{ideal:'environment'}}});
 if(s.dead){stream.getTracks().forEach(t=>t.stop());throw Error()}
 s.stream=stream;v.srcObject=stream;await v.play();
 const canvas=document.createElement('canvas'),ctx=canvas.getContext('2d',{willReadFrequently:true});
 while(!s.dead){
 await wait(140);if(!v.videoWidth)continue;
 canvas.width=v.videoWidth;canvas.height=v.videoHeight;ctx.drawImage(v,0,0);
 const found=scan(ctx.getImageData(0,0,canvas.width,canvas.height).data,canvas.width,canvas.height);
 if(!found?.data.startsWith('RRJ1:'+role+':'))continue;
 stream.getTracks().forEach(t=>t.stop());
 const sdp=inflate(Uint8Array.from(atob(found.data.split(':')[2]),c=>c.charCodeAt(0)),{to:'string'});
 if(!sdp.includes('m=application')||/m=(audio|video)|a=candidate:.* typ (?!host)/.test(sdp))throw Error();
 return {type:role,sdp};
 }
 throw Error();
 }
 async function pair(host){
 s=session={host};attach();timer();
 const pc=s.pc=new RTCPeerConnection({iceServers:[]});
 if(host){screen('Preparing code…','Keep both phones on the same Wi-Fi.');channel(pc.createDataChannel('rrj'))}
 else{pc.ondatachannel=e=>{channel(e.channel);if(e.channel.readyState==='open')connected()};await pc.setRemoteDescription(await scanCode('offer'))}
 await pc.setLocalDescription(host?await pc.createOffer():await pc.createAnswer());
 for(let n=0;n<50&&pc.iceGatheringState!=='complete';n++)await wait(100);
 const {type,sdp}=pc.localDescription;
 if(!sdp.includes('a=candidate:'))throw Error('RRJ:No local connection available. Allow local network access or use LocalSend.');
 const code='RRJ1:'+type+':'+btoa(String.fromCharCode(...deflate(sdp)));
 screen(host?'Show this code':'Show the reply',host?'On the other phone choose Scan code. Then scan its reply.':'On the first phone tap Scan reply and scan this code.',host?{'Scan reply':async()=>{const reply=await scanCode('answer');screen('Connecting…','Keep both phones open.');await pc.setRemoteDescription(reply)}}:{});
 const canvas=document.createElement('canvas');el('div').append(canvas);await qr.toCanvas(canvas,code,{width:720,margin:4,errorCorrectionLevel:'L'});canvas.style.width='100%';canvas.style.height='auto';
 }
 if(session?.connected&&!session.dead&&session.ch.readyState==='open'){s=session;attach();connected()}
 else screen('Pair two phones','Only pair trusted shop phones. Both can send and receive silver records, photos, pricing rules, saved quotes and sales. No internet needed.',{'Show code':()=>pair(true),'Scan code':()=>pair(false)});
});
