import * as T from 'three'
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js'
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js'
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js'
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js'
import { surfaceHeight } from '../data/world'
import { worldToCell } from '../sim/grid'
import type { World } from '../sim/world'
import { createBuildings } from './buildSite'
import { image, TEXELS_PER_UNIT, TILE_PIXELS } from './materials'
import { makeTerrain } from './terrain'

function createKeeper(scene: T.Scene) {
  const frames = new Map<string, T.MeshStandardMaterial>()
  for (const direction of ['north', 'side', 'south']) {
    for (const stride of ['', '_walk']) {
      const name = 'hero_' + direction + stride
      frames.set(name, new T.MeshStandardMaterial({
        map: image(name, true), normalMap: image(name + '_normal', true, true),
        roughnessMap: image(name + '_roughness', true, true), normalScale: new T.Vector2(.32, .32),
        alphaTest: .5, side: T.DoubleSide, emissive: '#48332a', emissiveIntensity: .2,
      }))
    }
  }
  const size = TILE_PIXELS / TEXELS_PER_UNIT
  const plane = new T.PlaneGeometry(size, size)
  plane.translate(0, size / 2, 0)
  const body = new T.Mesh(plane, frames.get('hero_south'))
  body.castShadow = body.receiveShadow = true
  const silhouette = new T.ShaderMaterial({
    uniforms: { mask: { value: body.material.map } },
    vertexShader: `varying vec2 coord;
      void main(){coord=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
    fragmentShader: `varying vec2 coord;
      uniform sampler2D mask;
      void main(){
        float a=texture2D(mask,coord).a;
        vec2 px=vec2(2./128.,0.);
        float inner=min(min(texture2D(mask,coord+px).a,texture2D(mask,coord-px).a),
                        min(texture2D(mask,coord+px.yx).a,texture2D(mask,coord-px.yx).a));
        if(a<.5) discard;
        gl_FragColor=vec4(mix(vec3(2.5,1.5,.36),vec3(1.2,.59,.12),inner), mix(.95,.27,inner));
      }`,
    depthFunc: T.GreaterDepth, transparent: true, depthWrite: false, side: T.DoubleSide,
  })
  const outline = new T.Mesh(plane, silhouette)
  outline.renderOrder = 4
  body.add(outline)
  scene.add(body)
  return (w: World, yaw: number) => {
    const side = w.direction === 'east' || w.direction === 'west'
    const stride = w.moving && Math.floor(w.time * 7) % 2 ? '_walk' : ''
    body.material = frames.get('hero_' + (side ? 'side' : w.direction) + stride)!
    silhouette.uniforms.mask.value = body.material.map
    const bob = w.moving ? .035 * Math.abs(Math.sin(w.time * 22)) : 0
    body.position.set(w.x, surfaceHeight(w.x, w.z) + .015 + bob, w.z)
    body.rotation.y = yaw
    body.scale.x = w.direction === 'west' ? -1 : 1
  }
}

export function createScene(host: HTMLElement, w: World) {
  const renderer = new T.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' })
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = T.PCFShadowMap
  renderer.toneMapping = T.ACESFilmicToneMapping
  host.prepend(renderer.domElement)

  const scene = new T.Scene(), cam = new T.PerspectiveCamera(32, 1, .2, 160)
  const fog = new T.FogExp2('#94aaa1', .01)
  scene.fog = fog
  scene.background = new T.Color()
  const sky = new T.HemisphereLight('#e3f2ff', '#99836d', 1.45)
  const sun = new T.DirectionalLight('#d8e6f3', 2.5)
  scene.add(sky, sun, sun.target)
  sun.castShadow = true
  sun.shadow.mapSize.set(2048, 2048)
  Object.assign(sun.shadow.camera, { left:-36, right:36, top:36, bottom:-36, near:.5, far:120 })
  sun.shadow.camera.updateProjectionMatrix()
  sun.shadow.bias = -.00035
  sun.shadow.normalBias = .024

  const terrain = makeTerrain(scene)
  const buildings = createBuildings(scene, w)
  const updateKeeper = createKeeper(scene)
  const beacon = new T.PointLight(0xff942e, 26, 15, 1.5)
  const lantern = new T.PointLight(0xffc15c, 5, 5.5, 1.45)
  beacon.position.set(0, 3.75, .20)
  scene.add(beacon, lantern)

  const comp = new EffectComposer(renderer)
  comp.addPass(new RenderPass(scene, cam))
  comp.addPass(new UnrealBloomPass(new T.Vector2(1,1), .42, .32, .94))
  comp.addPass(new OutputPass())

  const aim = new T.Vector3(), target = new T.Vector3(0, 0, .3)
  const offset = new T.Vector3(), hit = new T.Vector3(), pointer = new T.Vector2()
  const caster = new T.Raycaster()
  const yaw = .14, pitch = T.MathUtils.degToRad(41)
  const sunColors = ['#fff1d2','#ff8c42','#b4cbff'].map(x => new T.Color(x))
  const mist = ['#a9b6a8','#b5907a','#182238'].map(x => new T.Color(x))
  function resize() {
    const {clientWidth: width, clientHeight: height} = host
    renderer.setPixelRatio(Math.min(devicePixelRatio, 1.4))
    renderer.setSize(width, height)
    comp.setPixelRatio(renderer.getPixelRatio())
    comp.setSize(width, height)
    cam.aspect = width / Math.max(1, height)
    cam.updateProjectionMatrix()
  }
  new ResizeObserver(resize).observe(host)
  resize()

  function draw(dt: number) {
    const v = w.light, i = Math.min(1, Math.floor(v)), mix = v-i, night = Math.max(0,v-1)
    sun.color.copy(sunColors[i]).lerp(sunColors[i+1],mix)
    fog.color.copy(mist[i]).lerp(mist[i+1],mix)
    ;(scene.background as T.Color).copy(fog.color)
    sky.intensity = 1.22 - .71 * night
    sky.color.setRGB(1-.54*night,1-.34*night,1)
    sun.intensity = 2.55 - .50*v - .94*night
    fog.density = .008 + .002*v + .009*night
    sun.position.set(-17-8*v,29-13*Math.min(1,v)+7*night,-13+16*v)
    aim.set(w.x*.90+w.vx*.48,0,w.z*.86-3.9+w.vz*.48)
    target.lerp(aim, 1-Math.exp(-dt*4))
    const distance = cam.aspect < 1 ? 32 : 40
    offset.set(Math.sin(yaw)*Math.cos(pitch), Math.sin(pitch), Math.cos(yaw)*Math.cos(pitch))
    cam.position.copy(target).addScaledVector(offset,distance)
    cam.lookAt(target)
    cam.updateMatrixWorld()
    updateKeeper(w, yaw)
    lantern.position.set(w.x+(w.direction==='west'?-.42:.42),surfaceHeight(w.x,w.z)+1.14,w.z+.18)
    lantern.intensity = 2+5*night
    beacon.intensity = (15+1.5*Math.sin(w.time*8))*(1+1.15*night)
    buildings.draw(cam)
    terrain.animate(w.time)
    document.documentElement.style.setProperty('--mist',String(.15+.3*v))
    comp.render()
  }
  function pick(x: number, y: number) {
    const r = renderer.domElement.getBoundingClientRect()
    pointer.set((x-r.left)/r.width*2-1,1-(y-r.top)/r.height*2)
    caster.setFromCamera(pointer,cam)
    const intersect = caster.intersectObjects(terrain.pickSurfaces,false)[0]
    return intersect ? worldToCell(intersect.point.x, intersect.point.z) : null
  }
  function project(x: number, z: number) {
    const r = renderer.domElement.getBoundingClientRect()
    hit.set(x, surfaceHeight(x,z), z).project(cam)
    return {x:r.left+(hit.x+1)*r.width/2,y:r.top+(1-hit.y)*r.height/2}
  }
  return { draw, pick, project, setBuildPreview: buildings.setBuildPreview }
}
