import * as T from 'three'
import {finish, TEXELS_PER_UNIT, TILE_PIXELS, type Finish} from './materials'

type Triple = [number,number,number]
type Batch = { positions:number[]; normals:number[]; colors:number[]; uvs:number[] }
const box = new T.BoxGeometry(1,1,1)
const up = new T.Vector3(0,1,0), east = new T.Vector3(1,0,0)
const p = [new T.Vector3(), new T.Vector3(), new T.Vector3()]
const edge = new T.Vector3(), n = new T.Vector3(), u = new T.Vector3(), v = new T.Vector3()
const density = TEXELS_PER_UNIT / TILE_PIXELS

/** Bake metric UVs after sizing each face. Shared coplanar triangles retain identical UV axes. */
export class MeshKit {
  private batches = new Map<Finish,Batch>()
  private model = new T.Matrix4()
  private stamp(geometry:T.BufferGeometry, material:Finish, position:Triple, scale:Triple,
    rotation:T.Quaternion, tint:string) {
    let buf=this.batches.get(material)
    if(!buf){ buf={positions:[],normals:[],colors:[],uvs:[]};this.batches.set(material,buf) }
    const mat=new T.Matrix4().compose(new T.Vector3(...position),rotation,new T.Vector3(...scale)).premultiply(this.model)
    const vertices=geometry.attributes.position, indices=geometry.index, color=new T.Color(tint)
    const count=indices?.count??vertices.count
    for(let i=0;i<count;i+=3){
      for(let j=0;j<3;j++)p[j].fromBufferAttribute(vertices,indices?indices.getX(i+j):i+j).applyMatrix4(mat)
      n.crossVectors(edge.subVectors(p[1],p[0]),v.subVectors(p[2],p[0])).normalize()
      if(n.lengthSq()<.5) continue
      if(Math.abs(n.y)>.999) u.copy(east)
      else u.crossVectors(up,n).normalize()
      v.crossVectors(n,u)
      for(const pt of p){
        buf.positions.push(pt.x,pt.y,pt.z)
        buf.normals.push(n.x,n.y,n.z)
        buf.colors.push(color.r,color.g,color.b)
        buf.uvs.push(pt.dot(u)*density,pt.dot(v)*density)
      }
    }
  }

  block(material:Finish,x:number,y:number,z:number,w:number,h:number,d:number,
    tint='#ffffff',rx=0,ry=0,rz=0){
    this.stamp(box,material,[x,y,z],[w,h,d],new T.Quaternion().setFromEuler(new T.Euler(rx,ry,rz)),tint)
  }
  drum(material:Finish,x:number,y:number,z:number,top:number,bottom:number,h:number,sides:number,
    tint='#ffffff',yaw=0){
    const geo=new T.CylinderGeometry(top,bottom,h,sides,1,false,yaw)
    this.stamp(geo,material,[x,y,z],[1,1,1],new T.Quaternion(),tint)
    geo.dispose()
  }
  beam(material:Finish,a:Triple,b:Triple,width:number,depth=width,tint='#ffffff'){
    const va=new T.Vector3(...a),vb=new T.Vector3(...b),axis=vb.clone().sub(va)
    const center=va.add(vb).multiplyScalar(.5)
    const length=axis.length()
    this.stamp(box,material,[center.x,center.y,center.z],[width,length,depth],
      new T.Quaternion().setFromUnitVectors(up,axis.normalize()),tint)
  }
  polygon(material:Finish, vertices:number[], tint='#ffffff'){
    const geo=new T.BufferGeometry().setAttribute('position',new T.Float32BufferAttribute(vertices,3))
    this.stamp(geo,material,[0,0,0],[1,1,1],new T.Quaternion(),tint)
    geo.dispose()
  }
  at(x:number,y:number,z:number,yaw:number,scale:number,build:()=>void){
    const parent=this.model
    this.model=new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(scale,scale,scale))
      .setPosition(x,y,z).premultiply(parent)
    build()
    this.model=parent
  }
  bake(){
    const group=new T.Group()
    for(const [name,b] of this.batches){
      const g=new T.BufferGeometry()
      g.setAttribute('position',new T.Float32BufferAttribute(b.positions,3))
      g.setAttribute('normal',new T.Float32BufferAttribute(b.normals,3))
      g.setAttribute('uv',new T.Float32BufferAttribute(b.uvs,2))
      g.setAttribute('color',new T.Float32BufferAttribute(b.colors,3))
      g.computeBoundingSphere()
      const mesh=new T.Mesh(g,finish(name))
      mesh.name=name;mesh.castShadow=true;mesh.receiveShadow=true;group.add(mesh)
    }
    return group
  }
}
