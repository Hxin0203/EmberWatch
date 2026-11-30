import * as T from 'three'
import { bridge, creek, groundHeight, platform, random, scenery, stream } from '../data/world'
import { MeshKit } from './meshKit'
import { finish, image } from './materials'

function groundMaterial(){
  const mat=finish('grass').clone()
  mat.vertexColors=false
  mat.onBeforeCompile=shader=>{
    shader.uniforms.dirt={value:image('ground_dirt')}
    shader.uniforms.dirtNormal={value:image('ground_dirt_normal',false,true)}
    shader.uniforms.cobble={value:image('ground_cobble')}
    shader.uniforms.cobbleNormal={value:image('ground_cobble_normal',false,true)}
    shader.uniforms.dirtRoughness={value:image('ground_dirt_roughness',false,true)}
    shader.uniforms.cobbleRoughness={value:image('ground_cobble_roughness',false,true)}
    shader.vertexShader='varying vec3 land;\n'+shader.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nland=position;')
    shader.fragmentShader=`varying vec3 land;
      uniform sampler2D dirt, dirtNormal, cobble, cobbleNormal;
      uniform sampler2D dirtRoughness, cobbleRoughness;
      float hash(vec2 p){return fract(sin(dot(p,vec2(41.78,17.13)))*43758.5);}
      float noise(vec2 p){vec2 a=floor(p),b=fract(p);b=b*b*(3.-2.*b);
        return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);}
      vec2 terrainMix(vec2 p) {
        float edge=noise(p*.87)*.55+noise(p*3.)*.23;
        float road=min(abs(p.y-sin(.17*p.x)*.68),abs(p.x-sin(.15*p.y)*.75)) - 1.37;
        float yard=length(p*vec2(.85,1.09))-6.4 + noise(p*.32)*1.1;
        float route=1.-smoothstep(.03,.35,min(yard,road)-edge);
        float paving=1.-smoothstep(.03,.36,length(p*vec2(.96,1.06))-4.95-edge);
        return vec2(route,paving);
      }
    `+shader.fragmentShader.replace('#include <map_fragment>',`
      #include <map_fragment>
      vec2 blend=terrainMix(land.xz);
      vec3 grassy=diffuseColor.rgb*mix(vec3(.66,.78,.66),vec3(1.08,1.04,.88),noise(land.xz*.22));
      diffuseColor.rgb=mix(grassy,texture2D(dirt,vMapUv).rgb*vec3(.87,.84,.77),blend.x);
      diffuseColor.rgb=mix(diffuseColor.rgb,texture2D(cobble,vMapUv).rgb,blend.y);
      diffuseColor.rgb*=mix(vec3(.55,.68,.73),vec3(1),smoothstep(-.4,.0,land.y));
    `).replace('#include <roughnessmap_fragment>',`
      float surfaceRoughness=mix(texture2D(roughnessMap,vRoughnessMapUv).g,
                                 texture2D(dirtRoughness,vRoughnessMapUv).g,blend.x);
      float roughnessFactor=roughness*mix(surfaceRoughness,texture2D(cobbleRoughness,vRoughnessMapUv).g,blend.y);
    `).replace('#include <normal_fragment_maps>',`
      vec3 mapN=mix(texture2D(normalMap,vNormalMapUv).xyz,texture2D(dirtNormal,vNormalMapUv).xyz,blend.x);
      mapN=mix(mapN,texture2D(cobbleNormal,vNormalMapUv).xyz,blend.y)*2.-1.;
      mapN.xy*=normalScale;normal=normalize(tbn*mapN);
    `)
  }
  return mat
}

function strip(water:boolean){
  const pos:number[]=[],uv:number[]=[],ix:number[]=[]
  const xs=water?[-stream.waterHalfWidth,stream.waterHalfWidth]:[-90,-stream.bankHalfWidth,-stream.waterHalfWidth,-.82,.82,stream.waterHalfWidth,stream.bankHalfWidth,90]
  for(let j=0;j<=240;j++){
    const z=-60+j*.5
    xs.forEach((dx,i)=>{
      const x=creek(z)+dx, y=water?stream.waterHeight+.014:groundHeight(x,z)
      pos.push(x,y,z);uv.push(x/4,-z/4)
      if(i&&j){const a=j*xs.length+i;ix.push(a,a-xs.length,a-1,a-1,a-xs.length,a-xs.length-1)}
    })
  }
  const geo=new T.BufferGeometry().setAttribute('position',new T.Float32BufferAttribute(pos,3))
  geo.setAttribute('uv',new T.Float32BufferAttribute(uv,2));geo.setIndex(ix);geo.computeVertexNormals()
  return geo
}

function timberBridge(kit:MeshKit){
  const {x,z,length,width,deckHeight}=bridge
  const planks=19, step=length/planks
  for(let i=0;i<planks;i++){
    const px=x-length/2+(i+.5)*step
    kit.block('wood',px,deckHeight-.08,z,step-.025,.16,width,i%3?'#e0c4a0':'#c8ab87')
  }
  for(const side of [-1,1]){
    const edge=z+side*width/2
    kit.block('wood',x,-.05,edge-.20*side,length,.24,.22)
    for(const y of [.58,1.10])kit.block('wood',x,y,edge,length,.10,.13,'#dac09c')
    for(let i=0;i<5;i++){
      const px=x-length/2+.12+i*(length-.24)/4
      kit.block('wood',px,.48,edge,.19,1.58,.20,'#dbc39e')
      kit.block('iron',px,1.26,edge,.23,.08,.23)
    }
  }
}

function pine(k:MeshKit,h:number,seed:number){
  const rng=random(seed)
  k.drum('wood',0,h*.23,0,h*.032,h*.077,h*.46,7,'#c19a77')
  const tint=['#637961','#839377','#9ea987','#b8bb99']
  for(let t=0;t<4;t++){
    const y=h*(.23+t*.16),r=h*(.285-t*.054),phase=t*1.24
    // Scalloped branch tips alternate with recessed folds along each lower rim.
    const points:number[][]=[]
    for(let j=0;j<14;j++){
      const a=j*Math.PI/7+phase, length=r*(j%2?.66:1)*(.93+.13*rng())
      points.push([Math.sin(a)*length,y+(j%2?.08:-.015)*h,Math.cos(a)*length])
    }
    const apex=[.018*h*Math.sin(phase),Math.min(h,y+h*(.35-t*.018)),0]
    for(let j=0;j<14;j++){
      const a=points[j],b=points[(j+1)%14]
      k.polygon('needles',[...a,...b,...apex],tint[t])
      k.polygon('needles',[...a,0,y-.035*h,0,...b],tint[t])
    }
  }
}

function addScenery(k:MeshKit){
  for(const [index,s] of scenery.entries()){
    k.at(s.x,groundHeight(s.x,s.z),s.z,s.rotation,1,()=>{
      const h=s.size
      if(s.kind==='pine'){pine(k,h,index+310);return}
      if(s.kind==='ore'||s.kind==='rock'){
        const rng=random(index+221)
        for(let i=0;i<4;i++){
          const x=(rng()-.5)*h*.65,z=(rng()-.5)*h*.65,r=h*(.19+rng()*.25)
          k.drum('stone',x,r*.40,z,r*.72,r,r*.80,5,'#9aada9',i)
          k.drum('stone',x,r*.94,z,r*.30,r*.72,r*.28,5,'#abb9b0',i)
          if(s.kind==='ore'){
            k.drum('gem',x,r*1.36,z,r*.32,r*.42,r*.92,5,'#a8f1eb',i)
            k.drum('gem',x,r*2.03,z,.005,r*.32,r*.42,5,'#d0f6df',i)
          }
        }
      } else if(s.kind==='crate'){
        k.block('wood',0,h*.45,0,h,h*.9,h)
        for(const sx of [-1,1])for(const sz of [-1,1])
          k.block('iron',sx*h*.44,h*.45,sz*h*.44,h*.16,h*.96,h*.16)
        for(const sz of [-1,1])k.beam('wood',[-h*.43,h*.11,sz*h*.51],[h*.43,h*.80,sz*h*.51],h*.14,h*.065,'#f2d2a0')
      } else if(s.kind==='flag'){
        k.drum('wood',0,h/2,0,.06,.09,h,8)
        k.block('brass',0,h*.99,0,.16,.18,.16)
        k.block('wood',.40,h*.92,0,.98,.10,.095)
        k.block('scarlet',.47,h*.70,0,.74,h*.42,.07)
        k.block('brass',.47,h*.70,.05,.24,.24,.05,'#ffdfad',0,0,.78)
      } else {
        k.drum('stone',0,.22,0,.28,.35,.44,6)
        k.drum('wood',0,h*.43,0,.095,.12,h*.66,6)
        k.block('iron',0,h*.73,0,.40,.14,.40)
        k.block('ember',0,h*.84,0,.27,.37,.27)
        for(const sx of [-1,1])for(const sz of [-1,1])k.block('iron',sx*.17,h*.84,sz*.17,.05,.45,.05)
        k.drum('iron',0,h*.97,0,.08,.33,.22,4,'#efdbb7',Math.PI/4)
      }
    })
  }
}

function copingStones(kit:MeshKit, apothem:number, height:number){
  const halfSide=apothem*Math.tan(Math.PI/8)
  const depth=.25
  const innerHalf=(apothem-depth)*Math.tan(Math.PI/8)
  for(let face=0;face<8;face++){
    kit.at(0,0,0,face*Math.PI/4,1,()=>{
      for(let i=0;i<4;i++){
        const start=-1+i*.5+.009, end=start+.482
        const outer=apothem+.012, inner=apothem-depth
        const top=height, bevel=.032, lip=outer-bevel
        const a=[start*halfSide,top,lip], b=[end*halfSide,top,lip]
        const c=[end*innerHalf,top,inner], d=[start*innerHalf,top,inner]
        const e=[start*halfSide,top-bevel,outer], f=[end*halfSide,top-bevel,outer]
        const g=[start*halfSide,top-.10,outer], h=[end*halfSide,top-.10,outer]
        const tint=['#e9dfc5','#dad1bb','#f4e8cb'][(face+i)%3]
        kit.polygon('stone',[...a,...b,...c,...a,...c,...d,
          ...e,...f,...b,...e,...b,...a,...g,...h,...f,...g,...f,...e],tint)
      }
    })
  }
}

export function makeTerrain(scene:T.Scene){
 const land=new T.Mesh(strip(false),groundMaterial());land.receiveShadow=true;scene.add(land)
 const waterMat=finish('water').clone()
 waterMat.vertexColors=false;waterMat.transparent=true;waterMat.opacity=.80
 waterMat.depthWrite=false;waterMat.roughness=.35;waterMat.color.set('#c3e7df')
 const water=new T.Mesh(strip(true),waterMat);water.receiveShadow=true;scene.add(water)
 const platforms=new MeshKit()
 timberBridge(platforms)
 for(const t of platform.tiers){
   const r=t.apothem/Math.cos(Math.PI/8)
   const bed=t.height-.018
   platforms.drum('cobble',0,bed/2,0,r,r,bed,8,'#ded4bc',Math.PI/8)
   copingStones(platforms,t.apothem,t.height)
 }
 const structures=platforms.bake()
 scene.add(structures)
 const sceneryKit=new MeshKit()
 addScenery(sceneryKit)
 scene.add(sceneryKit.bake())
 return {pickSurfaces:[land,water,...structures.children],animate(t:number){
   waterMat.map!.offset.y=Math.floor(t*3)/128
   waterMat.normalMap!.offset.y=waterMat.roughnessMap!.offset.y=waterMat.map!.offset.y
 }}
}
