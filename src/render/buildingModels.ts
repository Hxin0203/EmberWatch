import * as T from 'three'
import { MeshKit } from './meshKit'
import type { BuildingType } from '../data/buildings'

const corners=[-1,1]
const oct=Math.PI/8

function hearth(k:MeshKit){
  k.drum('stone',0,.23,0,2.20,2.38,.46,8,'#e2d8bd',oct)
  k.drum('stone',0,.52,0,1.85,2.03,.24,8,'#fff1d9',oct)
  k.drum('iron',0,.72,0,1.60,1.70,.21,8,'#b7b5aa',oct)
  k.drum('stone',0,1.11,0,1.12,1.38,.63,8,'#e6d9c1',oct)
  k.drum('brass',0,1.46,0,1.22,1.18,.10,8,'#fff7c4',oct)
  k.drum('iron',0,1.75,0,1.04,1.16,.52,8,'#d5d6cc',oct)
  k.drum('iron',0,2.23,0,1.38,.94,.49,8,'#e6dfce',oct)
  k.drum('brass',0,2.52,0,1.49,1.41,.12,8,'#fff3bf',oct)
  k.drum('ember',0,2.59,0,1.26,1.26,.08,12)
  for(const sx of corners)for(const sz of corners){
    const x=sx*1.21,z=sz*1.21
    k.block('stone',x,.74,z,.61,.51,.61,'#dbd4c2')
    k.block('iron',x,1.07,z,.48,.30,.48)
    k.beam('iron',[x,1.1,z],[x*.84,2.55,z*.84],.31,.31,'#d5d6cc')
    k.block('brass',x*.86,2.53,z*.86,.38,.16,.38)
    k.beam('iron',[x*.86,2.58,z*.86],[x*.99,3.82,z*.99],.18,.21)
    k.drum('brass',x*.99,4.00,z*.99,.04,.20,.46,4,'#ffdb9f',Math.PI/4)
  }
  for(let i=0;i<8;i++){
    const a=i*Math.PI/4
    k.at(Math.sin(a)*1.30,1.03,Math.cos(a)*1.30,a,1,()=>{
      k.block('brass',0,0,.025,.14,.27,.075,'#ffe2a9',0,0,Math.PI/4)
    })
  }
}
function watchtower(k:MeshKit){
  for(const sx of corners)for(const sz of corners){
    const x=sx*1.14,z=sz*1.12
    k.block('stone',x,.26,z,.59,.52,.59,'#c8c9ba')
    k.beam('wood',[x,.43,z],[x*.91,3.11,z*.91],.30,.30,'#ddcfb6')
    for(const y of [.62,2.47])k.block('iron',x*(y>2?.93:1),y,z*(y>2?.93:1),.34,.11,.34)
    k.block('wood',x*.96,3.95,z*.96,.18,1.68,.18,'#d8c297')
  }
  for(const s of corners){
    k.beam('wood',[-1.12,.62,s*1.10],[1.06,2.8,s*1.05],.15,.20)
    k.beam('wood',[1.12,.62,s*1.10],[-1.06,2.8,s*1.05],.15,.19,'#c9b69b')
    k.beam('wood',[s*1.12,.62,-1.1],[s*1.05,2.8,1.06],.15,.18)
    k.block('wood',0,2.83,s*1.20,3.14,.24,.27)
    k.block('wood',s*1.25,2.97,0,.22,.23,3.10)
    k.block('wood',0,3.63,s*1.28,2.79,.10,.15,'#e0cba5')
    k.block('wood',s*1.30,3.64,0,.14,.10,2.64,'#c9b48c')
  }
  for(let i=-4;i<=4;i++)k.block('wood',i*.33,3.08,0,.31,.16,2.99,i%2?'#f0ddc5':'#dac8a9')
  k.block('stone',0,3.29,-1.25,2.76,.23,.20)
  // A deep gabled slate roof. Both sloping faces and the overhanging eave have thickness.
  for(const s of corners){
    k.block('wood',s*.87,4.80,0,2.09,.21,3.77,'#bd9f76',0,0,-s*.53)
    k.block('roof',s*.86,4.95,0,2.10,.18,3.80,'#ecf1ff',0,0,-s*.53)
    k.block('brass',s*1.76,4.42,0,.10,.10,3.83,'#d5b577')
    for(const z of [-1.83,1.83])k.beam('wood',[s*1.75,4.41,z],[0,5.48,z],.16,.19)
  }
  k.block('iron',0,5.53,0,.25,.19,3.91)
  for(const z of [-1.65,1.65])k.drum('brass',0,5.76,z,.01,.13,.37,4,'#f4d293')
  k.block('scarlet',-.61,3.28,1.39,.61,.82,.055)
  k.block('brass',-.61,3.28,1.43,.18,.18,.045,'#ffdf9c',0,0,Math.PI/4)
  // Ladder leans against the side platform.
  for(const x of [-.29,.29])k.beam('wood',[x,.03,1.66],[x,3.12,1.17],.085)
  for(let i=0;i<9;i++)k.block('wood',0,.24+i*.32,1.63-i*.051,.72,.065,.09)
}

function mortar(k:MeshKit){
  k.drum('stone',0,.19,0,1.62,1.74,.38,8,'#d5cec2',oct)
  k.drum('stone',0,.64,0,1.22,1.39,.56,8,'#dbd9c7',oct)
  k.drum('iron',0,.98,0,1.33,1.31,.15,8,'#c6c7bc',oct)
  k.drum('stone',0,1.33,0,.89,1.02,.56,8,'#c0b8a3',oct)
  k.drum('iron',0,1.90,0,1.20,.65,.55,8,'#e0dcc9',oct)
  k.drum('brass',0,2.22,0,1.28,1.22,.12,8,'#ffd196',oct)
  k.drum('ember',0,2.29,0,1.09,1.05,.07,8)
  for(let i=0;i<6;i++){
    const a=i*Math.PI/3, x=Math.sin(a),z=Math.cos(a)
    k.beam('iron',[x*.81,.76,z*.81],[x*1.27,2.70,z*1.27],.15,.17)
    k.drum('brass',x*1.27,2.76,z*1.27,.03,.13,.22,4)
  }
}

function barracks(k:MeshKit){
  k.block('wood',0,.13,0,3.50,.26,3.52,'#c8b594')
  k.block('canvas',0,.72,0,2.97,1.03,2.89,'#d8c59f')
  const peak=2.94, eave=.96, half=1.69, slope=Math.atan2(peak-eave,half)
  for(const s of corners){
    k.block('canvas',s*half/2,(peak+eave)/2,0,Math.hypot(half,peak-eave),.12,3.34,'#efe4ce',0,0,-s*slope)
    for(const z of [-1.52,1.52])k.beam('wood',[s*half,eave,z],[0,peak,z],.11,.11)
    k.block('wood',s*half,.65,0,.12,.91,.12)
    k.beam('wood',[s*half,.98,1.35],[s*1.91,.07,1.77],.048)
  }
  for(const z of [-1.60,1.60]){
    if(z<0)k.polygon('canvas',[-half,eave,z,0,peak,z,half,eave,z])
    else{
      k.polygon('canvas',[-half,eave,z,-.38,eave,z,0,peak,z, .38,eave,z,half,eave,z,0,peak,z])
      k.block('shadow',0,.80,z-.02,.80,1.12,.07)
      k.block('scarlet',-.55,.92,z+.03,.22,1.26,.15,'#dcab94',0,0,-.10)
      k.block('scarlet',.55,.92,z+.03,.22,1.26,.15,'#dcab94',0,0,.10)
    }
    k.drum('wood',0,1.6,z,.075,.09,3.2,6)
  }
  k.block('scarlet',0,peak+.08,0,.18,.1,3.59)
}

function wall(k:MeshKit,mask:number){
  // End pieces keep their outward half wall, so adding a neighbour never shortens a curtain.
  const eastWest = (mask & 10) !== 0
  const northSouth = (mask & 5) !== 0
  const junction = eastWest && northSouth
  const directions = junction ? mask : northSouth ? 5 : 10
  const pierWidth = junction ? .84 : .70
  const timberTop = junction ? 1.91 : 1.68

  k.block('stone', 0, .19, 0, pierWidth + .12, .38, pierWidth + .12, '#c1c6b8')
  k.block('stone', 0, .55, 0, pierWidth, .34, pierWidth, '#f2e7cd')
  k.block('stone', 0, .78, 0, pierWidth + .10, .12, pierWidth + .10, '#fff2d1')
  k.block('wood', 0, (.84 + timberTop) / 2, 0, .38, timberTop - .84, .38, '#efd2a0')
  k.block('iron', 0, timberTop - .18, 0, .42, .13, .42)
  k.drum('wood', 0, timberTop + .12, 0, .03, .29, .24, 4, '#ffe3ad', Math.PI / 4)
  for(let direction=0; direction<4; direction++){
    if (!(directions & (1 << direction))) continue
    k.at(0, 0, 0, Math.PI - direction * Math.PI / 2, 1, ()=>{
      const start = pierWidth / 2
      const length = 1 - start
      const center = (1 + start) / 2
      k.block('stone', 0, .15, center, .70, .30, length, '#c4c8b9')
      // The half-cell courses meet exactly at the boundary; shallow joints catch raking light.
      k.block('stone', 0, .41, center, .60, .22, length, '#e3dfc8')
      for (const z of [center - length / 4, center + length / 4])
        k.block('stone', 0, .63, z, .64, .21, length / 2 - .014, '#efead3')
      for (const [z, top] of [[.46, 1.49], [.78, 1.36]]) {
        k.block('wood', 0, (.73 + top) / 2, z, .27, top - .73, .28, '#e5c49a')
        k.drum('wood', 0, top + .12, z, .015, .195, .24, 4, '#ffe9bd', Math.PI / 4)
      }
      for (const side of corners) k.block('wood', side * .19, 1.01, .57, .115, .18, .86, '#c3a17e')
    })
  }
}
export function buildingKit(k:MeshKit,type:BuildingType,mask=0){
  switch(type){
    case 'hearth':return hearth(k)
    case 'watchtower':return watchtower(k)
    case 'ember_mortar':return mortar(k)
    case 'barracks':return barracks(k)
    case 'wall':return wall(k,mask)
  }
}
const templates = new Map<string,T.Group>()
export function buildingModel(type:BuildingType,mask=0){
  const key=type+'-'+mask
  let model=templates.get(key)
  if(!model){const k=new MeshKit();buildingKit(k,type,mask);model=k.bake();templates.set(key,model)}
  return model.clone()
}
