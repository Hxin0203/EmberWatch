import * as THREE from 'three'
import { random } from '../data/world'

function canvas(w=48,h=w){const c=document.createElement('canvas');c.width=w;c.height=h;return c}
export function texture(c:HTMLCanvasElement,color=true){
 const t=new THREE.CanvasTexture(c);t.magFilter=t.minFilter=THREE.NearestFilter;t.generateMipmaps=false
 if(color)t.colorSpace=THREE.SRGBColorSpace
 return t
}
function sobel(c:HTMLCanvasElement){
 const {width:w,height:h}=c, a=c.getContext('2d')!.getImageData(0,0,w,h).data
 const n=canvas(w,h),ctx=n.getContext('2d')!,out=ctx.createImageData(w,h)
 const l=(x:number,y:number)=>{const i=(Math.min(h-1,Math.max(0,y))*w+Math.min(w-1,Math.max(0,x)))*4;return (a[i]*.3+a[i+1]*.59+a[i+2]*.11)/255}
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const dx=l(x+1,y-1)+2*l(x+1,y)+l(x+1,y+1)-l(x-1,y-1)-2*l(x-1,y)-l(x-1,y+1)
 const dy=l(x-1,y+1)+2*l(x,y+1)+l(x+1,y+1)-l(x-1,y-1)-2*l(x,y-1)-l(x+1,y-1)
 const len=Math.hypot(dx,dy,1),i=(y*w+x)*4
 out.data.set([127.5-127*dx/len,127.5+127*dy/len,127.5+127/len,255],i)
 }
 ctx.putImageData(out,0,0);return texture(n,false)
}
export function paint(kind:string){
 const c=canvas(),b=c.getContext('2d',{willReadFrequently:true})!,rng=random(314+kind.length)
 const rect=(x:number,y:number,w:number,h:number,col:string)=>{b.fillStyle=col;b.fillRect(x,y,w,h)}
 const poly=(col:string,...p:number[])=>{ // scanline fill keeps every silhouette on the pixel grid
 for(let y=Math.min(...p.filter((_,i)=>i%2));y<Math.max(...p.filter((_,i)=>i%2));y++){
 const xs:number[]=[];for(let j=0;j<p.length;j+=2){const k=(j+2)%p.length;if((p[j+1]>y+.5)!==(p[k+1]>y+.5))xs.push(p[j]+(y+.5-p[j+1])*(p[k]-p[j])/(p[k+1]-p[j+1]))}
 xs.sort((a,b)=>a-b);for(let i=0;i+1<xs.length;i+=2)rect(Math.round(xs[i]),y,Math.round(xs[i+1])-Math.round(xs[i]),1,col)
 }}
 const ink='#242b30',iron='#444b52',steel='#889493',hi='#bbc4ad',wood='#815334',oak='#b2824d',dark='#513a31',brass='#d7a556',red='#a33e3c'
 const flame=(x:number,y:number,s:number)=>{b.save();b.translate(x,y);b.scale(s,s);poly('#ef6225',0,13,-6,10,-8,3,-5,5,-5,-3,-2,0,1,-11,3,-5,3,-2,6,-5,5,1,8,4,5,11);poly('#ffbf3e',-3,10,-5,5,-2,5,0,-4,2,1,3,5,5,3,4,9,1,12);poly('#fff1ac',-2,9,0,3,1,6,3,5,2,10,0,11);b.restore()}
 const masonry=(x:number,y:number,w:number,h:number)=>{rect(x,y,w,h,ink);for(let r=0;r<h;r+=4)for(let q=(r%8?-4:0);q<w;q+=8){const a=Math.max(0,q),end=Math.min(w,q+7);if(end>a){rect(x+a,y+r,end-a,3,rng()>.42?iron:'#596162');rect(x+a,y+r,end-a,1,'#7c817a')}}}
 const log=(x:number,y:number,h:number)=>{rect(x,y+2,4,h-2,dark);rect(x,y,2,h-1,wood);rect(x,y+3,1,h-5,oak)}
 if(kind.startsWith('pine')){
  const cold=kind==='pine2',shade=cold?'#1d4245':'#203e39',mid=cold?'#396462':'#395a42',light=cold?'#638783':'#68825a'
  log(22,29,18);rect(25,37,2,9,dark)
  for(let j=4;j>=0;j--){const top=j*6,wide=4+j*3
   poly(shade,24,top,25+wide,top+12,22+wide,top+12,26+wide,top+15,28,top+16,25,top+18,15,top+15,21-wide,top+16,24-wide,top+13,20-wide,top+14)
   poly(mid,24,top,25,top+7,23,top+8,27,top+12,19,top+11,21,top+13,23-wide,top+14)
   poly(light,24,top,22,top+6,19,top+8,21,top+8,23-wide,top+13,23-wide,top+11)
   for(let i=0;i<8;i++){const x=24+Math.floor((rng()-.5)*wide*1.2),y=top+8+Math.floor(rng()*5);rect(x,y,2,1,rng()>.5?mid:shade)}
  }
 } else if(kind==='core'){
  masonry(8,38,32,7);rect(5,44,38,3,iron);rect(6,44,35,1,hi)
  poly(ink,10,39,14,30,16,18,33,18,35,31,39,39);poly(iron,12,38,17,30,19,19,24,19,21,33,19,38)
  poly(steel,12,38,16,30,18,19,20,19,18,32,16,38);poly('#6a5444',26,34,29,20,32,20,33,33,36,38,30,38)
  rect(20,23,8,14,'#613927');rect(22,25,4,9,'#ffa83f');rect(23,24,1,10,'#ffe9a4')
  poly(ink,8,13,40,13,38,19,31,24,17,24,11,19);poly('#9a7249',9,15,39,15,36,19,13,19);rect(11,15,26,2,brass);rect(15,21,18,2,oak)
  flame(24,8,.95);poly(ink,9,16,6,7,10,10,13,16);poly(iron,36,16,41,6,41,13,39,17)
  rect(9,38,30,2,steel);rect(14,42,20,2,'#514a48')
 } else if(kind==='tower'||kind==='mortar'){
  masonry(10,39,27,7);for(const x of [13,28]){log(x,18,23);rect(x-1,32,6,2,iron)}
  poly(wood,13,22,17,21,32,37,28,38);poly(oak,15,37,29,21,33,21,19,38)
  rect(8,18,32,5,dark);rect(8,18,32,2,oak)
  if(kind==='tower'){for(const x of [12,31])log(x,9,10);poly(ink,5,12,22,1,27,1,42,12,42,15,5,15);poly('#66777a',7,11,22,1,26,1,20,12);rect(7,12,33,2,'#8e9690');rect(16,15,13,4,'#342d29');rect(27,21,6,10,red);rect(28,21,1,8,brass)}
  else{poly(ink,9,12,39,12,34,22,14,22);flame(24,8,.72);rect(9,14,29,3,brass)}
 } else if(kind==='supplies'){
  for(const [x,y] of [[4,31],[19,28],[13,18]]){
   rect(x,y,16,14,dark);rect(x+2,y+2,12,10,wood);rect(x,y,16,2,oak)
   poly(oak,x+1,y+10,x+12,y+2,x+15,y+2,x+2,y+13)
   rect(x+2,y+1,2,12,oak);rect(x+12,y+1,2,12,oak)
  }
  poly(dark,31,31,41,30,44,33,44,41,42,44,31,44,28,40,28,34)
  rect(31,32,10,11,wood);rect(32,32,2,10,oak);rect(29,34,14,2,steel);rect(29,40,14,2,iron)
 } else if(kind==='lantern'){
  masonry(15,40,18,6);log(22,17,25);rect(18,15,13,3,dark);rect(28,16,2,6,iron);rect(25,21,8,10,ink);rect(26,23,6,6,'#ffbc53');rect(28,23,2,6,'#fff3b1')
 } else if(kind==='tent'){
  poly(dark,2,42,15,16,31,10,46,38,32,45);poly('#a96a46',2,41,15,16,31,10,18,39)
  poly('#ca905c',7,39,16,17,29,12,17,37);poly('#7d493c',18,39,31,10,43,37,33,42)
  poly('#322e30',23,39,30,20,34,41);poly('#b47a50',31,13,37,30,42,37,39,38);rect(29,8,2,5,oak)
  poly('#e0ac74',3,40,15,16,16,16,5,40);poly('#d29c68',16,17,30,11,30,12,16,19)
  poly('#875236',8,39,18,18,19,18,10,38);poly('#b88359',31,14,43,38,41,38)
  rect(3,40,3,4,wood);rect(42,37,2,6,wood)
 } else if(kind==='wall'){for(let i=0;i<8;i++){const x=1+i*6,y=19+Math.floor(rng()*4);log(x+1,y,45-y);poly(oak,x,y+3,x+2,y-3,x+5,y+3)}rect(1,29,45,3,wood);rect(1,38,45,3,dark)}
 else if(kind==='flag'){log(11,3,42);rect(9,3,28,2,brass);poly(red,16,5,35,5,33,23,24,20,16,26);rect(17,5,2,18,brass);poly('#e1bb75',25,8,29,13,25,18,22,13)}
 else if(kind==='ore'||kind==='rock'){
 for(let i=0;i<6;i++){const x=3+i*6,y=37+Math.floor(rng()*5),h=7+Math.floor(rng()*17)
 poly('#364449',x,y,x-2,y-6,x+3,y-h,x+8,y-h+2,x+12,y-4,x+7,y+2)
 poly(kind==='ore'?'#739c9d':'#84918b',x-1,y-6,x+3,y-h,x+7,y-h+2,x+4,y-4)
 poly(kind==='ore'?'#527a82':'#68736f',x+4,y-4,x+7,y-h+2,x+11,y-5,x+8,y)
 if(kind==='ore')rect(x+3,y-h+2,2,5,'#ace5d4')
 }
 } else if(kind==='hero'){
  rect(18,35,4,9,dark);rect(26,35,4,8,ink);rect(16,42,7,3,ink);rect(26,42,7,3,ink)
  poly(ink,17,17,28,16,31,20,32,33,27,38,16,36,12,33);poly(red,17,18,26,18,24,31,26,35,17,34,11,32)
  poly('#d7624a',17,18,21,18,18,28,14,31);rect(23,25,7,7,wood);rect(22,29,8,2,brass)
  poly(ink,15,17,17,7,23,3,30,7,33,16,29,20,20,20);poly(red,16,15,18,8,23,4,28,7,31,11,22,12)
  rect(23,13,7,4,'#a87551');rect(28,13,2,2,'#ffe0aa');rect(20,18,10,3,'#bc4e40')
  rect(29,23,6,3,oak);rect(33,24,4,4,iron);rect(32,28,6,8,ink);rect(33,29,4,5,'#ffc75a');rect(34,30,2,3,'#fff4be')
 } else {const big=kind==='ram';poly(ink,3,35,9,24,16,big?9:19,28,18,38,24,43,33,37,38,28,35,23,40,16,36,8,40);rect(33,28,5,2,'#ff774e');if(kind==='carrier')flame(22,21,.5)}
 return c
}
export function spriteMaterial(kind:string){
 const c=paint(kind),mat=new THREE.MeshStandardMaterial({map:texture(c),normalMap:sobel(c),normalScale:new THREE.Vector2(.38,.38),roughness:1,side:THREE.DoubleSide,alphaTest:.5})
 const mask=canvas(c.width,c.height),ctx=mask.getContext('2d')!,pixels=c.getContext('2d')!.getImageData(0,0,c.width,c.height)
 for(let i=0;i<pixels.data.length;i+=4)if(pixels.data[i]<238||pixels.data[i+1]<93)pixels.data.fill(0,i,i+3)
 ctx.putImageData(pixels,0,0);mat.emissiveMap=texture(mask);mat.emissive.set('#ffffff');mat.emissiveIntensity=2
 const overrides=(window as Window & {EMBER_SPRITES?:string[]}).EMBER_SPRITES??[]
 if(overrides.includes(kind)){const img=new Image();img.onload=()=>{const cc=canvas(img.width,img.height);cc.getContext('2d')!.drawImage(img,0,0);mat.map?.dispose();mat.normalMap?.dispose();mat.emissiveMap?.dispose();mat.emissiveMap=null;mat.emissive.set(0);mat.map=texture(cc);mat.normalMap=sobel(cc);mat.needsUpdate=true};img.src='./assets/sprites/'+kind+'.png'}
 return mat
}
