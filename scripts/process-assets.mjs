import sharp from 'sharp'
import {readFile, mkdir, writeFile} from 'node:fs/promises'
import path from 'node:path'
import {fileURLToPath, pathToFileURL} from 'node:url'

export const root = fileURLToPath(new URL('../', import.meta.url))
export const manifest = JSON.parse(await readFile(path.join(root,'src/data/assetManifest.json'), 'utf8'))
const colors = manifest.palette.map(hex => [1,3,5].map(i => parseInt(hex.slice(i,i+2),16)))
const n = manifest.outputSize
const raw = {width:n, height:n, channels:4}
const nearest = {kernel:'nearest',fit:'fill'}

function quantize(data) {
  const cache = new Map()
  for (let i=0; i<data.length; i+=4) {
    if (!data[i+3]) {data.fill(0,i,i+4); continue}
    const key = data.readUIntBE(i,3)
    let color = cache.get(key)
    if (!color) {
      let distance = Infinity
      for (const c of colors) {
        const d = .30*(data[i]-c[0])**2 + .55*(data[i+1]-c[1])**2 + .15*(data[i+2]-c[2])**2
        if (d < distance) {distance=d; color=c}
      }
      cache.set(key,color)
    }
    data.set(color,i)
  }
}

// Feather paired texels along each border. Last and first texels agree exactly.
function sew(data) {
  const band = 10
  for (const vertical of [false,true]) {
    for(let j=0;j<n;j++) for(let k=0;k<band;k++) {
      const low=4*(vertical ? k*n+j : j*n+k)
      const high=4*(vertical ? (n-1-k)*n+j : j*n+n-1-k)
      const weight=.5*(1-k/band)**2
      for(let c=0;c<3;c++) {
        const a=data[low+c], b=data[high+c]
        data[low+c]=Math.round(a+(b-a)*weight)
        data[high+c]=Math.round(b+(a-b)*weight)
      }
    }
  }
}

async function keyedSprite(pixels,width,height,displayHeight) {
  // Keep real alpha and also accept the chroma plate requested of RGB providers.
  let left=width,top=height,right=-1,bottom=-1
  for(let i=0;i<width*height;i++) {
    const k=4*i
    const chroma=pixels[k]>145 && pixels[k+2]>140 && pixels[k+1]<Math.min(pixels[k],pixels[k+2])*.64
    const opaque=pixels[k+3]>=160 && !chroma
    pixels[k+3]=opaque ? 255 : 0
    if(opaque) {const x=i%width, y=Math.floor(i/width);left=Math.min(left,x);top=Math.min(top,y);right=Math.max(right,x);bottom=Math.max(bottom,y)}
  }
  if(right<left) throw new Error('Empty sprite in source atlas')
  const h=bottom-top+1,w=right-left+1, scale=Math.min(displayHeight/h,(n-4)/w)
  const target={width:Math.max(1,Math.round(w*scale)),height:Math.max(1,Math.round(h*scale))}
  const image = await sharp(pixels,{raw:{width,height,channels:4}}).extract({left,top,width:w,height:h})
    .resize(target.width,target.height,nearest).raw().toBuffer()
  const result=Buffer.alloc(n*n*4)
  const x=Math.floor((n-target.width)/2),y=n-target.height
  for(let j=0;j<target.height;j++) {
    image.copy(result,4*((y+j)*n+x),j*target.width*4,(j+1)*target.width*4)
  }
  return result
}

function pbr(data, asset, wrap) {
  const normals=Buffer.alloc(data.length),roughness=Buffer.alloc(data.length)
  const light = i => (.2126*data[i]+.7152*data[i+1]+.0722*data[i+2])/255
  for(let y=0;y<n;y++) for(let x=0;x<n;x++) {
    const i=4*(y*n+x),center=light(i)
    const sample=(dx,dy)=>{
      let u=x+dx,v=y+dy
      if(wrap){u=(u+n)%n;v=(v+n)%n}
      if(u<0||v<0||u>=n||v>=n)return center
      const j=4*(v*n+u)
      return data[j+3] ? light(j) : center
    }
    const nx=(sample(-1,0)-sample(1,0))*asset.relief
    const ny=(sample(0,1)-sample(0,-1))*asset.relief
    const len=Math.hypot(nx,ny,1)
    normals.set([128+Math.round(127*nx/len),128+Math.round(127*ny/len),128+Math.round(127/len),data[i+3]],i)
    const rough=Math.max(0,Math.min(255,Math.round(255*(asset.roughness+(.5-center)*.13))))
    roughness.set([rough,rough,rough,data[i+3]],i)
  }
  return [normals,roughness]
}

export async function processAssets(sourceDir=path.join(root,'art/sources'), output=path.join(root,'public/assets')) {
  for (const [id,group] of Object.entries(manifest.groups)) {
    const source=path.join(sourceDir,id+'.png'), atlas=sharp(source)
    const {width,height}=await atlas.metadata()
    const columns = group.atlasColumns ?? manifest.atlasColumns
    const rows = group.atlasRows ?? manifest.atlasRows
    const dir=path.join(output,group.folder)
    await mkdir(dir,{recursive:true})
    for (const asset of group.assets) {
      if (!Number.isInteger(asset.cell) || asset.cell < 0 || asset.cell >= rows * columns) {
        throw new Error(`Invalid cell for ${asset.name} in the ${columns} × ${rows} atlas`)
      }
      const col=asset.cell%columns,row=Math.floor(asset.cell/columns)
      const left=Math.round(col*width/columns),top=Math.round(row*height/rows)
      const w=Math.round((col+1)*width/columns)-left,h=Math.round((row+1)*height/rows)-top
      const crop=atlas.clone().extract({left,top,width:w,height:h}).ensureAlpha()
      const data=group.alpha ? await keyedSprite(await crop.raw().toBuffer(),w,h,asset.visibleHeight) : await crop.resize(n,n,nearest).raw().toBuffer()
      if(!group.alpha) sew(data)
      quantize(data)
      const maps=[data,...pbr(data,asset,!group.alpha)]
      await Promise.all(['','_normal','_roughness'].map(async (suffix,i) => {
        const target = path.join(dir,asset.name+suffix+'.png')
        const bytes = await sharp(maps[i],{raw}).png({compressionLevel:9}).toBuffer()
        const existing = await readFile(target).catch(error => {
          if (error.code !== 'ENOENT') throw error
        })
        if (!existing?.equals(bytes)) await writeFile(target,bytes)
      }))
    }
    console.log(id+': '+group.assets.length+' × 3 maps at '+n+'px')
  }
}
if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) await processAssets()
