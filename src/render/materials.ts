import * as T from 'three'
import { resolveAsset } from '../data/assetUrl'

export const TEXELS_PER_UNIT = 32
export const TILE_PIXELS = 128
const loader = new T.TextureLoader()
const images = new Map<string,T.Texture>()

export function image(name:string, sprite=false, data=false) {
  const path = 'assets/' + (sprite ? 'sprites/' : 'textures/') + name + '.png'
  let result = images.get(path)
  if (!result) {
    result = loader.load(resolveAsset(path))
    result.colorSpace = data ? T.NoColorSpace : T.SRGBColorSpace
    result.magFilter = result.minFilter = T.NearestFilter
    result.generateMipmaps = false
    result.wrapS = result.wrapT = sprite ? T.ClampToEdgeWrapping : T.RepeatWrapping
    images.set(path,result)
  }
  return result
}

export type Finish = 'grass'|'dirt'|'cobble'|'water'|'stone'|'wood'|'roof'|'canvas'|'iron'|'brass'|'needles'|'gem'|'ember'|'scarlet'|'shadow'
const sources:Record<Finish,string> = {
  grass:'ground_grass', dirt:'ground_dirt', cobble:'ground_cobble', water:'water_stream',
  stone:'stone_masonry', wood:'wall_wood_stone', roof:'roof_slate', canvas:'tent_canvas',
  iron:'wrought_iron', brass:'burnished_brass', needles:'ground_grass', gem:'roof_slate',
  ember:'stone_masonry', scarlet:'tent_canvas', shadow:'stone_masonry'
}
const finishes = new Map<Finish,T.MeshStandardMaterial>()

export function finish(name:Finish) {
  let mat = finishes.get(name)
  if (mat) return mat
  const source = sources[name]
  mat = new T.MeshStandardMaterial({
    map:image(source), normalMap:image(source+'_normal',false,true),
    roughnessMap:image(source+'_roughness',false,true), roughness:0.93,
    normalScale:new T.Vector2(.58,.58), flatShading:true, vertexColors:true
  })
  if(name==='wood') mat.color.set('#ecce9d')
  if(name==='iron') { mat.metalness=.48 }
  if(name==='brass') { mat.metalness=.42; mat.emissive.set('#513014'); mat.emissiveIntensity=.35 }
  if(name==='scarlet') mat.color.set('#bc4741')
  if(name==='gem') {mat.color.set('#90edff');mat.emissive.set('#226d80');mat.emissiveIntensity=.95;mat.metalness=.28}
  if(name==='ember') {mat.emissive.set('#ff620b');mat.emissiveIntensity=2.15;mat.color.set('#ffc959')}
  if(name==='needles') mat.color.set('#8bb0aa')
  if(name==='shadow') mat.color.set('#20282c')
  finishes.set(name,mat)
  return mat
}
