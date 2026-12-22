'use strict';
const $=id=>document.getElementById(id);
const symbols={stack:'M2 7l10-5 10 5-10 5zM2 12l10 5 10-5M2 17l10 5 10-5',signal:'M5 9a4 4 0 010 6M9 6a8 8 0 010 12M13 3a12 12 0 010 18M17 1a15 15 0 010 22',photo:'M3 4h18v16H3zM3 16l5-5 5 5 3-3 5 5M15 8h1v1h-1z',back:'M15 5l-7 7 7 7',chevron:'M9 5l7 7-7 7',bookmark:'M5 3h14v18l-7-5-7 5z',crop:'M4 2v16h18M2 6h16v16',rotate:'M20 10a8 8 0 10-2 8M20 4v6h-6',share:'M12 15V2m-4 4 4-4 4 4M7 9H4v12h16V9h-3',download:'M12 3v12m-5-5 5 5 5-5M3 16v5h18v-5',plus:'M12 4v16M4 12h16',lock:'M5 10h14v11H5zM8 10V7a4 4 0 018 0v3',trash:'M4 6h16M6 6l1 15h10l1-15M9 6V3h6v3'};
function icon(k){return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+symbols[k]+'"/></svg>'}
document.querySelectorAll('i').forEach(el=>el.innerHTML=icon(el.dataset.i));
function ink(data,n,mono){
 let p=[[30,32,30],[248,244,226],[199,46,31],[250,198,48]].slice(0,mono?2:4),f=Float32Array.from(data);
 for(let i=0;i<f.length;i+=4){
 let best,score=Infinity;
 for(let color of p){let d=0;for(let k=0;k<3;k++)d+=(f[i+k]-color[k])**2*[.3,.55,.15][k];if(d<score){score=d;best=color}}
 let col=i/4%n;
 for(let k=0;k<3;k++){let j=i+k,e=(f[j]-best[k])/16;data[j]=best[k];if(col<n-1)f[j+4]+=7*e;if(i+4*n<f.length){if(col)f[j+4*n-4]+=3*e;f[j+4*n]+=5*e;if(col<n-1)f[j+4*n+4]+=e}}
 }}
const canvas=$('frame'),ctx=canvas.getContext('2d'),caption=$('caption');
let source,x=0,y=0,drag,fit=false,timer,output,serial=0;
function notify(msg){$('toast').textContent=msg;$('toast').hidden=false;clearTimeout(timer);timer=setTimeout(()=>$('toast').hidden=true,2600)}
function page(name){$('studio').hidden=name==='saved';$('saved').hidden=name!=='saved';window.scrollTo(0,0)}
function layout(name){
 page('studio');$('studio').className=name==='start'?'sample':name==='ready'?'finished':'';
 for(let id of ['start','edit','ready'])$(id).hidden=id!==name;
 caption.readOnly=name!=='edit';caption.placeholder=name==='edit'?'Add a caption':'';
 canvas.tabIndex=name==='edit'?0:-1;shrink()
}
function shrink(){caption.style.fontSize=Math.min(7,142/Math.max(1,Array.from(caption.value).length))+'cqw'}
caption.oninput=shrink;caption.onkeydown=e=>{if(e.key==='Enter')caption.blur()};
function draw(){
 let w=source.width,h=source.height,n=1080,s=n/(fit?Math.max(w,h):Math.min(w,h));
 function clamp(v,d){const range=Math.max(0,(d*s/n-1)/2);return Math.min(range,Math.max(-range,v))}
 x=clamp(x,w);y=clamp(y,h);
 ctx.fillStyle='#faf9f5';ctx.fillRect(0,0,n,n);ctx.imageSmoothingQuality='high';
 ctx.drawImage(source,(n-w*s)/2+n*x,(n-h*s)/2+n*y,w*s,h*s);
 $('fit').textContent=fit?'Fill frame':'Fit whole photo'
}
function setPhoto(img,name,text=''){
 source=img;fit=false;x=y=0;caption.value=text;output=null;layout(name);draw()
}
async function load(url,kind='edit',record){
 const id=++serial;
 try{
 const img=new Image();img.src=url;await img.decode();if(id!==serial)return;
 if(kind==='ready'&&record?.framed){
  caption.value=record.caption;ctx.drawImage(img,60,60,1080,1080,0,0,1080,1080);output=record.blob;layout('ready')
 }else{setPhoto(img,kind,kind==='start'?'Pacific Coast':'' );if(kind==='ready')output=await render()}
 }catch{notify('Couldn’t open photo. Try a JPEG or PNG.')}finally{if(url.startsWith('blob:'))URL.revokeObjectURL(url)}
}
$('home').onclick=()=>load('coast.jpg','start');
$('return').onclick=()=>page('studio');
$('choose').onclick=$('replace').onclick=$('again').onclick=$('add').onclick=()=>$('file').click();
$('demo').onclick=()=>{if(source)setPhoto(source,'edit','Pacific Coast')};
$('file').onchange=e=>{const f=e.target.files[0];if(f)load(URL.createObjectURL(f));e.target.value=''};
$('fit').onclick=()=>{fit=!fit;x=y=0;draw()};
canvas.onpointerdown=e=>{if(caption.readOnly)return;canvas.setPointerCapture(e.pointerId);drag=[e.clientX,e.clientY,x,y]};
canvas.onpointermove=e=>{if(!drag||!canvas.hasPointerCapture(e.pointerId)||fit)return;x=drag[2]+(e.clientX-drag[0])/canvas.clientWidth;y=drag[3]+(e.clientY-drag[1])/canvas.clientWidth;draw()};
canvas.onkeydown=e=>{if(caption.readOnly)return;let v={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[e.key];if(v){e.preventDefault();x+=v[0]*.03;y+=v[1]*.03;draw()}};
function render(){
 const print=document.createElement('canvas');print.width=1200;print.height=1380;
 const g=print.getContext('2d');g.fillStyle='#fcfbf8';g.fillRect(0,0,1200,1380);g.drawImage(canvas,60,60);
 g.fillStyle='#292a2d';g.textAlign='center';g.textBaseline='middle';g.font='italic '+Math.min(84,1704/Math.max(1,Array.from(caption.value).length))+'px "Bradley Hand","Segoe Print",Georgia,serif';
 g.fillText(caption.value,600,1260,1060);
 return new Promise((ok,no)=>print.toBlob(b=>b?ok(b):no(Error()),'image/png'))
}
$('make').onclick=async()=>{
 caption.blur();$('make').disabled=true;
 try{$('history').disabled=true;const text=caption.value;layout('ready');$('studio').classList.add('develop');const id=serial;
 const blob=await render();if(serial===id)output=blob;
 try{await storePrint('add',{framed:true,caption:text,blob});notify('Saved to My prints')}catch{notify('Storage unavailable. Download your print instead.')}}
 catch{layout('edit');notify('Couldn’t make the print. Try again.')}finally{$('history').disabled=false;$('make').disabled=false}
};
$('ink').onclick=()=>{const g=$('sim').getContext('2d');g.drawImage(canvas,0,0,240,240);let im=g.getImageData(0,0,240,240);ink(im.data,240,false);g.putImageData(im,0,0);$('proof').showModal()};
$('closeProof').onclick=()=>$('proof').close();
$('details').onclick=()=>$('info').showModal();$('closeInfo').onclick=()=>$('info').close();
const png=async()=>output||render();
async function send(share){try{
 const file=new File([await png()],'Scotty-Print.png',{type:'image/png'});
 if(share&&navigator.canShare?.({files:[file]})){await navigator.share({files:[file]});return}
 let a=document.createElement('a');a.href=URL.createObjectURL(file);a.download=file.name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),30000);
 if(share)notify('Sharing unavailable here. Attach the downloaded PNG.')
}catch(e){if(e.name!=='AbortError')notify('Couldn’t share. Try the download button.')}}
$('share').onclick=()=>send(true);$('download').onclick=()=>send(false);
function storePrint(method,value){return new Promise((ok,fail)=>{
 let req=indexedDB.open('LittlePrintV2',1);
 req.onupgradeneeded=()=>req.result.createObjectStore('prints',{autoIncrement:true});
 req.onerror=()=>fail(req.error);req.onsuccess=()=>{const db=req.result,tx=db.transaction('prints','readwrite'),table=tx.objectStore('prints'),cmd=method==='all'?table.getAll():table[method](value),keys=table.getAllKeys();tx.oncomplete=()=>{db.close();ok(method==='all'?cmd.result.map((v,j)=>[keys.result[j],v]):cmd.result)};tx.onabort=()=>{db.close();fail(tx.error)}}
})}
let urls=[];
async function list(){
 try{
 const rows=(await storePrint('all')).reverse();
 let previous=[];
 try{previous=JSON.parse(localStorage.getItem('prints')||'[]');for(let i=0;i<previous.length;i++){
 const uri=previous[i].src;if(!/^data:image\/(png|jpeg);base64,/.test(uri))continue;
 rows.push(['old'+i,new Blob([Uint8Array.from(atob(uri.split(',')[1]),c=>c.charCodeAt(0))],{type:uri.split(';')[0].slice(5)})])
 }}catch{}
 urls.forEach(u=>URL.revokeObjectURL(u));urls=[];
 $('grid').replaceChildren();$('empty').hidden=rows.length>0;
 for(let [id,record] of rows){let b=record.blob||record;let wrap=document.createElement('div'),open=document.createElement('button'),del=document.createElement('button'),img=new Image();img.src=URL.createObjectURL(b);img.alt='Open print '+id;urls.push(img.src);open.append(img);open.onclick=()=>load(URL.createObjectURL(b),'ready',record);del.innerHTML='<i>'+icon('trash')+'</i>';del.setAttribute('aria-label','Delete print '+id);del.onclick=()=>{$('remove').showModal();$('confirmDelete').onclick=async()=>{$('remove').close();try{if(typeof id==='string'){previous.splice(Number(id.slice(3)),1);localStorage.setItem('prints',JSON.stringify(previous))}else await storePrint('delete',id);list()}catch{notify('Couldn’t delete this print.')}}};wrap.append(open,del);$('grid').append(wrap)}
 page('saved')
 }catch{notify('Local storage unavailable.')}
}
$('history').onclick=list;$('cancel').onclick=()=>$('remove').close();
layout('start');load('coast.jpg','start');
