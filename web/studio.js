'use strict';

const $ = (id) => document.getElementById(id);
const EINK_PALETTES = {
  bw: [
    [30, 32, 30],     // Black
    [248, 244, 226],  // Warm white
  ],
  bwr: [
    [30, 32, 30],
    [248, 244, 226],
    [199, 46, 31],    // Oxide red
  ],
  bwry: [
    [30, 32, 30],
    [248, 244, 226],
    [250, 198, 48],   // Mustard yellow
    [199, 46, 31],    // Oxide red
  ],
  spectra6: [
    [25, 25, 25],
    [244, 242, 236],
    [242, 202, 42],
    [196, 42, 30],
    [36, 78, 168],
    [46, 128, 68],
  ],
};
function clampByte(v) {
  return v < 0 ? 0 : v > 255 ? 255 : v;
}

/**
 * Clamped serpentine Floyd-Steinberg dithering for BW, BWR, BWRY, or Spectra 6 e-ink palettes.
 * Accepts boolean `mono` or palette ID string ('bw', 'bwr', 'bwry', 'spectra6').
 */
function ditherEInk(data, width, height, paletteOrMono) {
  const paletteKey = typeof paletteOrMono === 'string'
    ? (EINK_PALETTES[paletteOrMono] ? paletteOrMono : 'bwry')
    : (paletteOrMono ? 'bw' : 'bwry');
  const palette = EINK_PALETTES[paletteKey];
  const work = Float32Array.from(data);
  const damping = 0.85;

  for (let y = 0; y < height; y++) {
    const leftToRight = (y & 1) === 0;
    const xStart = leftToRight ? 0 : width - 1;
    const xEnd = leftToRight ? width : -1;
    const step = leftToRight ? 1 : -1;

    for (let x = xStart; x !== xEnd; x += step) {
      const idx = (y * width + x) * 4;
      const r = clampByte(work[idx]);
      const g = clampByte(work[idx + 1]);
      const b = clampByte(work[idx + 2]);

      let best = palette[0];
      let bestDist = Infinity;
      for (let p = 0; p < palette.length; p++) {
        const c = palette[p];
        const dr = r - c[0];
        const dg = g - c[1];
        const db = b - c[2];
        const dist = dr * dr * 0.3 + dg * dg * 0.55 + db * db * 0.15;
        if (dist < bestDist) {
          bestDist = dist;
          best = c;
        }
      }

      data[idx] = best[0];
      data[idx + 1] = best[1];
      data[idx + 2] = best[2];
      data[idx + 3] = 255;

      const er = ((r - best[0]) * damping) / 16;
      const eg = ((g - best[1]) * damping) / 16;
      const eb = ((b - best[2]) * damping) / 16;

      const distribute = (nx, ny, weight) => {
        if (nx < 0 || nx >= width || ny >= height) return;
        const nIdx = (ny * width + nx) * 4;
        work[nIdx] = clampByte(work[nIdx] + er * weight);
        work[nIdx + 1] = clampByte(work[nIdx + 1] + eg * weight);
        work[nIdx + 2] = clampByte(work[nIdx + 2] + eb * weight);
      };

      distribute(x + step, y, 7);
      distribute(x - step, y + 1, 3);
      distribute(x, y + 1, 5);
      distribute(x + step, y + 1, 1);
    }
  }
}
function storePrint(method, value) {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open('LittlePrintV2', 1);
    req.onupgradeneeded = () => req.result.createObjectStore('prints', { autoIncrement: true });
    req.onerror = () => reject(req.error);
    req.onsuccess = () => {
      const db = req.result;
      const mode = method === 'all' ? 'readonly' : 'readwrite';
      const tx = db.transaction('prints', mode);
      const table = tx.objectStore('prints');
      const cmd = method === 'all' ? table.getAll() : table[method](value);
      const keys = method === 'all' ? table.getAllKeys() : null;
      tx.oncomplete = () => {
        db.close();
        if (method === 'all') {
          resolve(cmd.result.map((v, i) => [keys.result[i], v]));
        } else {
          resolve(cmd.result);
        }
      };
      tx.onabort = () => {
        db.close();
        reject(tx.error);
      };
    };
  });
}


const canvas=$('photo'), ctx=canvas.getContext('2d'), points=new Map();
let img, mode, x=0, y=0, zoom=1, request=0;
function draw(){
  if(!img)return;
  const s=canvas.width=canvas.height=mode==='proof'?400:1080;
  const k=s*zoom/Math.min(img.width,img.height), w=k*img.width,h=k*img.height;
  const clamp=(v,max)=>Math.max(-max,Math.min(max,v));
  x=clamp(x,(w/s-1)/2); y=clamp(y,(h/s-1)/2);
  ctx.drawImage(img,(s-w)/2+x*s,(s-h)/2+y*s,w,h);
  if(mode==='proof'){
    const frame=ctx.getImageData(0,0,s,s);
    ditherEInk(frame.data,s,s,'bwry');
    ctx.putImageData(frame,0,0);
  }
}
function show(next){
  points.clear(); mode=next;
  if(next==='start')delete document.body.dataset.mode;
  else document.body.dataset.mode=next;
  const [primary,secondary,hint]={
    start:['Choose a photo','Try sample photo',''],
    edit:['Preview e-ink','Change photo',matchMedia('(pointer:coarse)').matches?'Drag to move · Pinch to zoom':'Drag to move · Scroll to zoom'],
    proof:['Save preview','Adjust crop','Four-color preview · Send from the iPhone app']
  }[mode];
  $('primary').textContent=primary; $('secondary').textContent=secondary;
  $('hint').textContent=hint; draw();
}
async function load(url,next='edit'){
  const token=++request, source=new Image();
  try{
    source.src=url; await source.decode();
    if(token!==request)return;
    img=source; x=y=0;zoom=1;show(next);
  }catch{if(token===request)$('hint').textContent='Couldn’t open this photo. Try a JPEG or PNG.'}
  finally{if(url.startsWith('blob:'))URL.revokeObjectURL(url)}
}
function home(){load('coast.jpg','start')}
$('home').onclick=home;
$('file').onchange=e=>{
  const file=e.target.files[0];
  if(file)load(URL.createObjectURL(file));
  e.target.value='';
};
$('primary').onclick=()=>{
  if(mode==='start')return $('file').click();
  if(mode==='edit')return show('proof');
  const a=document.createElement('a');
  a.download='Scotty-Prints.png';a.href=canvas.toDataURL();a.click();
  canvas.toBlob(async blob=>{
    if(!blob)return;
    try{await storePrint('add',{blob});if(mode==='proof')$('hint').textContent='Preview saved in this browser.'}
    catch{if(mode==='proof')$('hint').textContent='Browser storage unavailable.'}
  });
};
$('secondary').onclick=()=>{
  if(mode==='edit')return $('file').click();
  if(img)show('edit');
};
const distance=()=>{
  const [a,b]=points.values();
  return b?Math.hypot(a.clientX-b.clientX,a.clientY-b.clientY):0;
};
function scale(factor){
  const next=Math.max(1,Math.min(3,zoom*factor));
  x*=next/zoom;y*=next/zoom;zoom=next;draw();
}
canvas.onpointerdown=e=>{
  if(mode!=='edit'||points.size>=2)return;
  canvas.setPointerCapture(e.pointerId);points.set(e.pointerId,e);
};
canvas.onpointermove=e=>{
  const p=points.get(e.pointerId);if(!p)return;
  const d=distance();points.set(e.pointerId,e);
  if(d)return scale(distance()/d);
  x+=(e.clientX-p.clientX)/canvas.clientWidth;y+=(e.clientY-p.clientY)/canvas.clientWidth;draw();
};
canvas.onlostpointercapture=canvas.onpointerup=canvas.onpointercancel=e=>points.delete(e.pointerId);
canvas.onwheel=e=>{if(mode==='edit'){e.preventDefault();scale(Math.exp(-e.deltaY*.002))}};
canvas.onkeydown=e=>{
  if(mode!=='edit')return;
  if(['+','=','-'].includes(e.key))return scale(e.key==='-'?.9:1.1);
  const step={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[e.key];
  if(step){e.preventDefault();x+=step[0]*.02;y+=step[1]*.02;draw()}
};
const dialog=document.querySelector('dialog');
let urls=[];
dialog.onclose=()=>{urls.forEach(u=>URL.revokeObjectURL(u));urls=[]};
$('history').onclick=async()=>{
  const grid=$('grid');grid.textContent='';dialog.showModal();
  try{
    const rows=await storePrint('all');if(!dialog.open)return;
    for(const [key,value] of rows.reverse()){
      const blob=value.blob||value;if(!(blob instanceof Blob))continue;
      const image=new Image(),button=document.createElement('button'),del=document.createElement('button'),item=document.createElement('div');
      image.src=URL.createObjectURL(blob);urls.push(image.src);image.alt='Open photo';
      button.append(image);button.onclick=()=>{dialog.close();load(URL.createObjectURL(blob))};
      del.textContent='Delete';del.onclick=async()=>{
        if(confirm('Delete this saved photo?')){await storePrint('delete',key);item.remove()}
      };
      item.append(button,del);grid.append(item);
    }
    if(!grid.childElementCount)grid.textContent='No saved photos yet.';
  }catch{grid.textContent='Browser storage unavailable.'}
};
home();
