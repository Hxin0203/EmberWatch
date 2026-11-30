import * as T from 'three'
import type { World } from '../sim/world'
import { BUILDINGS, CELL_SIZE, GRID_SIZE, type BuildType } from '../data/buildings'
import { cellCenter, footprintCenter } from '../sim/grid'
import { random, surfaceHeight } from '../data/world'
import { buildingModel } from './buildingModels'
import { image } from './materials'

export type Cell = { gx:number; gz:number }

function makeGrid(w:World){
 const lines:number[]=[]
 for(let gz=0;gz<GRID_SIZE;gz++)for(let gx=0;gx<GRID_SIZE;gx++){
   if(w.grid.terrain(gx,gz)!=='BUILDABLE')continue
   const {x,z}=cellCenter(gx,gz),y=.036,half=CELL_SIZE/2
   const west=x-half,east=x+half,north=z-half,south=z+half
   lines.push(west,y,north,east,y,north,west,y,north,west,y,south)
   if(w.grid.terrain(gx+1,gz)!=='BUILDABLE') lines.push(east,y,north,east,y,south)
   if(w.grid.terrain(gx,gz+1)!=='BUILDABLE') lines.push(west,y,south,east,y,south)
 }
 const geom=new T.BufferGeometry().setAttribute('position',new T.Float32BufferAttribute(lines,3))
 return new T.LineSegments(geom,new T.LineBasicMaterial({color:'#d2edc3',transparent:true,opacity:.43,depthWrite:false}))
}

function blueprintMaterial(){
 return new T.ShaderMaterial({
   uniforms:{ tint:{value:new T.Color('#70ffa9')}, pulse:{value:1} },
   vertexShader:`varying float lighting;
     void main(){
       vec3 direction=normalize(mat3(modelMatrix)*normal);
       lighting=.27+.73*max(dot(direction,normalize(vec3(-.48,.87,.38))),0.);
       gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
     }`,
   fragmentShader:`uniform vec3 tint; uniform float pulse; varying float lighting;
     void main(){
       gl_FragColor=vec4(tint*(.35+1.1*lighting), (.23+.19*lighting)*pulse);
     }`,
   transparent:true,depthWrite:false,
 })
}

function footprintMaterial(){
 return new T.ShaderMaterial({
   uniforms:{ tint:{value:new T.Color()}, size:{value:new T.Vector2(1,1)}, invalid:{value:0} },
   vertexShader:`varying vec2 coord;
     void main(){coord=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
   fragmentShader:`varying vec2 coord; uniform vec3 tint; uniform vec2 size; uniform float invalid;
     void main(){
       vec2 toEdge=min(coord,1.-coord)*size;
       float edge=min(toEdge.x,toEdge.y);
       bool corner=max(toEdge.x,toEdge.y)<.38;
       float alpha=edge<(corner?.105:.045) ? (corner?.98:.72) : .085;
       if(invalid>.5 && edge>.10 && edge<.23 && fract((coord.x*size.x+coord.y*size.y)*2.5)<.5) alpha=.72;
       gl_FragColor=vec4(tint*1.45,alpha);
     }`,
   transparent:true,depthWrite:false,depthTest:false,
 })
}

export function createBuildings(scene:T.Scene,w:World){
 const grid=makeGrid(w)
 grid.visible=false;scene.add(grid)
 const previewMat=blueprintMaterial()
 const good=new T.Color('#70ffa9'), bad=new T.Color('#ff544e')
 const outline=footprintMaterial()
 const footprint=new T.Mesh(new T.PlaneGeometry(1,1),outline)
 footprint.renderOrder=2
 footprint.rotation.x=-Math.PI/2;scene.add(footprint);footprint.visible=false
 let ghost:T.Group|undefined, ghostKey='', revision=-1
 const nodes=new Map<number,{obj:T.Group;mask:number;born:number;flame?:T.Mesh}>()
 const flameMat=new T.MeshBasicMaterial({map:image('hearth_flame',true),color:new T.Color(2.25,1.68,.96),alphaTest:.55,side:T.DoubleSide})
 const flameGeo=new T.PlaneGeometry(4,4);flameGeo.translate(0,2,0)
 const fireLight=new T.PointLight(0xff883b,12,12,1.45);scene.add(fireLight)
 const motes=new T.BufferGeometry(), sparks=new Float32Array(38*3)
 motes.setAttribute('position',new T.BufferAttribute(sparks,3))
 const emberDots=new T.Points(motes,new T.PointsMaterial({color:new T.Color(2.6,1.1,.21),size:.07,depthWrite:false}));emberDots.frustumCulled=false;scene.add(emberDots)
 const pieces=new T.InstancedMesh(new T.BoxGeometry(.095,.08,.09),new T.MeshBasicMaterial({color:'#cab28b'}),64)
 pieces.count=0;pieces.frustumCulled=false;scene.add(pieces)
 const particles:{x:number;y:number;z:number;vx:number;vz:number;vy:number;born:number}[]=[]
 const rng=random(294), dummy=new T.Object3D()

 function setBuildPreview(type:BuildType|null,cell:Cell|null,valid:boolean){
   grid.visible=type!==null
   const mask=type==='wall'&&cell?w.grid.wallMask(cell.gx,cell.gz):0
   const key=type&&cell?type+'-'+mask:''
   if(key!==ghostKey){
     if(ghost)scene.remove(ghost)
     ghost=type&&cell?buildingModel(type,mask):undefined
     if(ghost){
       ghost.traverse(o=>{if(o instanceof T.Mesh){o.material=previewMat;o.castShadow=o.receiveShadow=false;o.renderOrder=3}})
       scene.add(ghost)
     }
     ghostKey=key
   }
   footprint.visible=Boolean(type&&cell)
   if(!ghost||!type||!cell)return
   const p=footprintCenter(type,cell.gx,cell.gz),h=surfaceHeight(p.x,p.z)
   ghost.position.set(p.x,h+.03,p.z)
   const width=BUILDINGS[type].width*CELL_SIZE, depth=BUILDINGS[type].depth*CELL_SIZE
   footprint.position.set(p.x,h+.052,p.z);footprint.scale.set(width,depth,1)
   outline.uniforms.size.value.set(width,depth)
   outline.uniforms.invalid.value=valid?0:1
   outline.uniforms.tint.value.copy(valid?good:bad)
   previewMat.uniforms.tint.value.copy(valid?good:bad)
 }

 function sync(){
   if(w.grid.revision===revision)return
   for(const [id,node] of nodes)if(!w.grid.buildings.has(id)){scene.remove(node.obj);nodes.delete(id)}
   for(const b of w.grid.buildings.values()){
     const mask=b.type==='wall'?w.grid.wallMask(b.gx,b.gz):0,prev=nodes.get(b.id)
     if(prev?.mask===mask)continue
     if(prev)scene.remove(prev.obj)
     const obj=buildingModel(b.type,mask)
     obj.position.set(b.x,surfaceHeight(b.x,b.z),b.z);scene.add(obj)
     const born=prev?.born??(revision===-1?-10:w.time)
     let flame:T.Mesh|undefined
     if(b.type==='hearth'||b.type==='ember_mortar'){
       flame=new T.Mesh(flameGeo,flameMat)
       flame.position.y=b.type==='hearth'?2.57:2.27
       obj.add(flame)
     }
     if(!prev&&revision!==-1){
       const extentX=BUILDINGS[b.type].width*CELL_SIZE*.42
       const extentZ=BUILDINGS[b.type].depth*CELL_SIZE*.42
       for(let i=0;i<16;i++){
         const a=(i+rng()*.55)*Math.PI/8, dx=Math.cos(a), dz=Math.sin(a)
         const v=.6+rng()*1.7, edge=Math.max(Math.abs(dx),Math.abs(dz))
         const x=b.x+dx*extentX/edge, z=b.z+dz*extentZ/edge
         particles.push({x,y:surfaceHeight(x,z),z,vx:dx*v,vz:dz*v,vy:1+rng()*1.8,born:w.time})
       }
       if(particles.length>64)particles.splice(0,particles.length-64)
     }
     nodes.set(b.id,{obj,mask,born,flame})
   }
   revision=w.grid.revision
 }
 function draw(camera:T.Camera){
   sync()
   const t=w.time
   let nearest=Infinity,flames=0
   for(const node of nodes.values()){
     const elapsed=t-node.born
     if(elapsed<.55){
       const spring=Math.cos(elapsed*21)*Math.exp(-elapsed*8)
       node.obj.scale.set(1+.18*spring,1-.76*spring,1+.18*spring)
     }else if(node.obj.scale.y!==1)node.obj.scale.setScalar(1)
     if(node.flame){
       const core=node.flame.position.y>2.5
       const {x,y,z}=node.obj.position
       node.flame.rotation.y=Math.atan2(camera.position.x-x,camera.position.z-z)
       const scale=core?.90:.67
       node.flame.scale.set(scale*(1+.035*Math.sin(t*9+x)),scale*(1+.067*Math.sin(t*11+x)),1)
       if(!core){
        const dist=Math.hypot(w.x-x,w.z-z)
        if(dist<nearest){nearest=dist;fireLight.position.set(x,y+2.85,z)}
       }
       // Reserve the first half of the buffer for the beacon, the rest for a nearby brazier.
       if(core||flames<2){
         const start=core?0:19
         for(let i=0;i<19;i++){
           const h=(t*(.5+i%4*.09)+i*.411)%1.8
           sparks.set([x+Math.sin(i*131+t*.7)*.36+h*.14,y+node.flame.position.y+scale*1.5+h,z+Math.cos(i*53+t)*.32],(start+i)*3)
         }
         flames++
       }
     }
   }
   if(nearest===Infinity)motes.setDrawRange(0,19);else motes.setDrawRange(0,38)
   fireLight.intensity=nearest===Infinity?0:(8+4*Math.max(0,w.light-1)+Math.sin(t*8))
   motes.attributes.position.needsUpdate=true
   let count=0
   while(particles.length&&t-particles[0].born>.66)particles.shift()
   for(const p of particles){
     const age=t-p.born
     dummy.position.set(p.x+p.vx*age,p.y+Math.max(.035,.12+p.vy*age-4.5*age*age),p.z+p.vz*age)
     dummy.scale.setScalar(Math.max(.05,1-age/.66));dummy.rotation.y=age*2;dummy.updateMatrix()
     pieces.setMatrixAt(count++,dummy.matrix)
   }
   pieces.count=count;if(count)pieces.instanceMatrix.needsUpdate=true
   previewMat.uniforms.pulse.value=outline.uniforms.invalid.value===1?.88+.20*Math.sin(t*7):1
 }
 return {setBuildPreview,draw}
}
