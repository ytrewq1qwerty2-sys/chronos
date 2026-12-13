import * as T from 'three'
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'

type Triple = [number, number, number]
const pi = Math.PI
function texture(size: number, draw: (c: CanvasRenderingContext2D) => void) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = size
  draw(canvas.getContext('2d')!)
  const map = new T.CanvasTexture(canvas)
  map.colorSpace = T.SRGBColorSpace
  return map
}

export async function createWorld(scene: T.Scene, high: boolean) {
  let seed = 25032018
  const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const points = [
    new T.Vector3(0, 1.08, 2.1),
    new T.Vector3(-7, 1.98, -2),
    new T.Vector3(8, 3.05, -9),
    new T.Vector3(0, 3.2, -8),
  ]
  const views: Triple[] = [
    [0.6, 1.35, 5],
    [-4.5, 1.55, 2.2],
    [2.7, 1.65, -1],
    [1.65, 1.6, -0.5],
  ]
  const blocks: Triple[] = []
  const block = (x: number, z: number, r: number) => blocks.push([x, z, (r + 0.27) ** 2])
  const walk = (x: number, z: number) =>
    Math.abs(x) < 9.82 && Math.abs(z) < 17 && blocks.every(([u, v, r]) => (x - u) ** 2 + (z - v) ** 2 > r)
  const chapel = (
    await new GLTFLoader()
      .setMeshoptDecoder(MeshoptDecoder)
      .loadAsync(import.meta.env.BASE_URL + 'world/chapel.glb')
  ).scene
  chapel.position.z = -10
  chapel.traverse((m) => {
    if (m instanceof T.Mesh) {
      m.castShadow = m.receiveShadow = true
      if (m.material.name === 'Light') m.material = new T.MeshBasicMaterial({ color: 0xffcc79 })
    }
  })
  scene.add(chapel)
  block(0, -10, 2.57)
  const fill = new T.HemisphereLight(0xcfe3ff, 0xa69282, 1.45)
  const key = new T.DirectionalLight(0xffd5a5, 2)
  key.position.set(13, 11, 6)
  key.castShadow = high
  Object.assign(key.shadow.camera, { left: -19, right: 19, bottom: -19, top: 19, near: 0.1, far: 55 })
  key.shadow.normalBias = 0.027
  key.shadow.mapSize.set(1536, 1536)
  const fog = (scene.fog = new T.FogExp2(0xf4ddc4, 0.041))
  const glow = texture(128, (c) => {
    const g = c.createRadialGradient(64, 64, 0, 64, 64, 64)
    g.addColorStop(0, 'white')
    g.addColorStop(0.24, '#ffffff50')
    g.addColorStop(1, '#ffffff00')
    c.fillStyle = g
    c.fillRect(0, 0, 128, 128)
  })
  const skyMaterial = new T.ShaderMaterial({
    side: T.BackSide,
    depthWrite: false,
    uniforms: { horizon: { value: fog.color }, zenith: { value: new T.Color() } },
    vertexShader: `varying vec3 dir;
    void main(){dir=position;gl_Position=projectionMatrix*viewMatrix*vec4(position+cameraPosition,1.);}`,
    fragmentShader: `uniform vec3 horizon,zenith; varying vec3 dir;
    void main(){vec3 v=normalize(dir);float sun=max(0.,dot(v,normalize(vec3(.44,.27,-.8))));
    vec3 sky=mix(horizon,zenith,smoothstep(.04,.77,v.y));
    gl_FragColor=vec4(sky+vec3(1.,.61,.27)*(.72*pow(sun,15.)+.62*pow(sun,230.)+3.*smoothstep(.9996,.9997,sun)),1.);
    #include <colorspace_fragment>
    }`,
  })
  const sky = new T.Mesh(new T.SphereGeometry(77, 32, 20), skyMaterial)
  sky.frustumCulled = false
  scene.add(sky, key, fill)

  // Combine repeated details by geometry and material, including per-instance tint.
  const cube = new T.BoxGeometry(),
    cylinder = new T.CylinderGeometry(0.5, 0.5, 1, 16),
    sheet = new T.PlaneGeometry()
  const ball = new T.IcosahedronGeometry(0.5, 1)
  const matte = new T.MeshLambertMaterial(),
    lit = new T.MeshBasicMaterial()
  const pose = new T.Object3D()
  const batches = new Map<
    string,
    { geo: T.BufferGeometry; mat: T.Material; poses: T.Matrix4[]; colors: T.Color[] }
  >()
  function place(
    geo: T.BufferGeometry,
    mat: T.Material,
    color: number,
    x: number,
    y: number,
    z: number,
    w: number,
    h: number,
    d: number,
    rx = 0,
    ry = 0,
    rz = 0,
  ) {
    const id = geo.uuid + mat.uuid
    if (!batches.has(id)) batches.set(id, { geo, mat, poses: [], colors: [] })
    const batch = batches.get(id)!
    pose.position.set(x, y, z)
    pose.scale.set(w, h, d)
    pose.rotation.set(rx, ry, rz, 'YXZ')
    pose.updateMatrix()
    batch.poses.push(pose.matrix.clone())
    batch.colors.push(new T.Color(color))
  }
  const shade = new T.MeshBasicMaterial({ map: glow, transparent: true, opacity: 0.8, depthWrite: false })
  const ao = (x: number, z: number, w: number, h = w) =>
    place(sheet, shade, 0x100c0d, x, 0.012, z, w, h, 1, -pi / 2)
  ao(0, -10, 11)
  const tile = texture(512, (c) => {
    c.fillStyle = '#565555'
    c.fillRect(0, 0, 512, 512)
    for (let i = 0; i < 8; i++)
      for (let j = -1; j < 4; j++) {
        const v = 135 + rand() * 39
        c.fillStyle = 'rgb(' + v + ',' + (v - 4) + ',' + (v - 8) + ')'
        c.fillRect(j * 128 + (i % 2) * 64, i * 64, 126, 62)
      }
    const pixels = c.getImageData(0, 0, 512, 512)
    for (let i = 0; i < pixels.data.length; i += 4) {
      const noise = rand() * 37 - 18
      for (let j = 0; j < 3; j++) pixels.data[i + j] += noise
    }
    c.putImageData(pixels, 0, 0)
  })
  tile.wrapS = tile.wrapT = T.RepeatWrapping
  tile.repeat.set(28, 28)
  tile.anisotropy = 4
  const paving = new T.MeshStandardMaterial({ map: tile, bumpMap: tile, bumpScale: 0.015, roughness: 0.72 })
  const floor = new T.Mesh(new T.PlaneGeometry(72, 72), paving)
  floor.rotation.x = -pi / 2
  floor.receiveShadow = true
  scene.add(floor)
  const leafTexture = texture(128, (c) => {
    c.fillStyle = '#6b6b6b'
    c.fillRect(0, 0, 128, 128)
    for (let i = 0; i < 1800; i++) {
      const v = 90 + rand() * 165
      c.fillStyle = 'rgb(' + v + ',' + v + ',' + v + ')'
      c.beginPath()
      c.ellipse(rand() * 128, rand() * 128, 1, 3, rand() * pi, 0, pi * 2)
      c.fill()
    }
  })
  const bush = new T.MeshLambertMaterial({ map: leafTexture })
  const lawn = new T.MeshLambertMaterial()
  for (const s of [-1, 1]) {
    place(cube, lawn, 0xffffff, s * 15, 0.015, 0, 10, 0.03, 45)
    place(cube, matte, 0x877b6b, s * 10, 0.04, 0, 0.24, 0.08, 45)
    for (const z of [-6, 6, 12]) {
      const x = s * 8
      for (let i = 0; i < 6; i++)
        place(cube, matte, 0x895032, x, 0.48, z + (i - 2.5) * 0.11, 2.35, 0.055, 0.098)
      for (let i = 0; i < 4; i++)
        place(cube, matte, 0x9e6643, x, 0.62 + i * 0.102, z - 0.32 - i * 0.015, 2.35, 0.093, 0.05, -0.13)
      for (const side of [-0.88, 0.88]) {
        place(cube, matte, 0x302e2b, x + side, 0.23, z, 0.09, 0.46, 0.59)
        place(cube, matte, 0x302e2b, x + side, 0.68, z - 0.39, 0.07, 0.53, 0.06, -0.13)
        block(x + side, z, 0.46)
      }
      block(x, z, 0.49)
      ao(x, z, 4, 2)
    }
    for (const z of [-13, -4, 5, 14]) {
      const x = s * 9.56
      place(cylinder, matte, 0x333333, x, 1.66, z, 0.105, 3.32, 0.105)
      place(cylinder, matte, 0x393834, x, 3.33, z, 0.56, 0.07, 0.56)
      place(cylinder, lit, 0xffdb9c, x, 3.25, z, 0.42, 0.092, 0.42)
      const lamp = new T.Sprite(
        new T.SpriteMaterial({ map: glow, color: 0xffbb60, blending: T.AdditiveBlending, depthWrite: false }),
      )
      lamp.position.set(x, 3.25, z)
      lamp.scale.setScalar(2.4)
      scene.add(lamp)
      ao(x, z, 1.4)
      block(x, z, 0.13)
    }
  }

  // Draw branching needle clusters once. Crossed cutouts preserve a full crown from every direction.
  const pine = texture(512, (c) => {
    for (let i = 0; i < 86; i++) {
      const y = 476 - i * 5.42
      const length = (rand() * 0.84 + 0.15) * (35 + Math.sqrt(y) * 10) * (i % 2 === 0 ? -1 : 1)
      const slope = (rand() - 0.6) * 0.41
      c.strokeStyle = '#49392d'
      c.lineWidth = 2
      c.beginPath()
      c.moveTo(256, y)
      c.lineTo(256 + length, y + slope * length)
      c.stroke()
      for (let j = 0; j < 70; j++) {
        const f = rand(),
          u = 256 + length * f,
          v = y + slope * length * f
        c.fillStyle = ['#192e29', '#283b28', '#3d5132', '#5a6b45', '#68774b'][Math.floor(rand() * 3 + f * 2)]!
        for (let k = 0; k < 10; k++) {
          c.beginPath()
          c.ellipse(u + rand() * 22 - 11, v - rand() * 14, 1.35, rand() * 8 + 2, rand() * 3, 0, 2 * pi)
          c.fill()
        }
      }
    }
  })
  const needles = new T.MeshLambertMaterial({ map: pine, alphaTest: 0.42, side: T.DoubleSide })
  const bark = new T.CylinderGeometry(0.06, 0.17, 1, 8)
  for (let i = 0; i < 60; i++) {
    const side = i % 2 === 0 ? -1 : 1
    const x = i === 0 ? 8 : i === 1 ? -6 : i < 42 ? side * (11 + rand() * 7) : rand() * 21 - 10.5
    const z = i === 0 ? -9 : i === 1 ? -10 : i < 42 ? i - 22 + rand() : side * (16 + rand() * 4)
    const h = 7 + rand() * 5,
      w = 3.4 + rand() * 2.2
    place(bark, matte, 0x634736, x, h / 2, z, 1, h, 1)
    const count = Math.hypot(x, z) < 14 && high ? 5 : 3
    for (let j = 0; j < count; j++)
      place(
        sheet,
        needles,
        0xffffff,
        x,
        h * 0.71,
        z,
        w,
        h * 0.62,
        1,
        0,
        rand() * 0.33 + (pi * j) / count,
        (rand() - 0.5) * 0.24,
      )
    ao(x, z, 4)
    block(x, z, 0.18)
  }
  const windows = texture(256, (c) => {
    c.fillStyle = '#a5a199'
    c.fillRect(0, 0, 256, 256)
    for (let i = 0; i < 4; i++)
      for (let j = 0; j < 7; j++) {
        c.fillStyle = rand() < 0.23 ? '#ffeead' : '#383d45'
        c.fillRect(12 + i * 64, j * 36 + 6, 32, 20)
        c.fillStyle = '#ab9a8b'
        c.fillRect(26 + i * 64, j * 36 + 6, 3, 20)
        c.fillStyle = '#656360'
        c.fillRect(0, j * 36, 256, 3)
      }
  })
  const city = new T.MeshLambertMaterial({ map: windows })
  for (let i = 0; i < 36; i++) {
    const a = (pi * i) / 18,
      h = 6 + rand() * 12
    place(cube, city, 0xffffff, Math.cos(a) * 35, h / 2, Math.sin(a) * 35, 9, h, 7, 0, -a)
  }
  // Low plantings and wooden tree supports along the promenade.
  for (const s of [-1, 1]) {
    for (let i = 0; i < 62; i++) {
      const x = s * (10.65 + rand() * 1.1),
        z = i * 0.58 - 18
      place(ball, bush, rand() > 0.5 ? 0x5e6e3c : 0x859245, x, 0.2, z, 1.4, 0.51 + rand() * 0.63, 1.26)
      ao(x, z, 3)
    }
    for (let i = 0; i < 33; i++) {
      const x = i - 16,
        z = s * (18 + rand() * 2)
      place(ball, bush, rand() > 0.5 ? 0x506334 : 0x84864d, x, 0.45, z, 2.8, 1 + rand() * 2, 2.2)
      ao(x, z, 4)
    }
    for (const [x, z] of [
      [8, -9],
      [-6, -10],
    ]) {
      for (const d of [-1, 1]) {
        place(cube, matte, 0xb38a5e, x + 0.52 * s, 0.65, z + 0.52 * d, 0.075, 1.3, 0.075)
        block(x + 0.52 * s, z + 0.52 * d, 0.08)
      }
      place(cube, matte, 0xc8a27a, x + 0.52 * s, 1.3, z, 0.088, 0.09, 1.13)
      place(cube, matte, 0xc8a27a, x, 1.3, z + 0.52 * s, 1.13, 0.09, 0.088)
    }
  }
  // Museum plinth and half-mast flag. All four exhibits coexist, regardless of the period selected.
  const engraving = texture(512, (c) => {
    c.fillStyle = '#25262a'
    c.fillRect(0, 0, 512, 512)
    for (let i = 0; i < 5000; i++) {
      c.fillStyle = rand() < 0.5 ? '#ffffff19' : '#0000001e'
      c.fillRect(rand() * 512, rand() * 512, 1, 1)
    }
    c.fillStyle = '#e7d5b7'
    c.textAlign = 'center'
    c.font = '30px Georgia'
    c.fillText('К Е М Е Р О В О', 256, 155)
    c.font = '54px Georgia'
    c.fillText('28 марта', 256, 252)
    c.font = '32px Georgia'
    c.fillText('2 0 1 8', 256, 315)
    c.font = '21px Georgia'
    c.fillText('Д Е Н Ь    Т Р А У Р А', 256, 410)
  })
  place(cube, matte, 0x353435, -7, 0.88, -2, 1.52, 1.76, 0.36, 0, 0.47)
  place(
    sheet,
    new T.MeshLambertMaterial({ map: engraving }),
    0xffffff,
    -6.916,
    0.99,
    -1.834,
    1.5,
    1.5,
    1,
    0,
    0.47,
  )
  place(cylinder, matte, 0xb7b4af, -7.75, 3, -2.5, 0.075, 6, 0.075)
  place(ball, matte, 0xffc763, -7.75, 6, -2.5, 0.14, 0.14, 0.14)
  const tricolor = texture(96, (c) => {
    ;['white', '#1649a8', '#bd1826'].forEach((v, i) => {
      c.fillStyle = v
      c.fillRect(0, i * 32, 96, 32)
    })
  })
  const flag = new T.Mesh(
    new T.PlaneGeometry(1.65, 1.1, 18, 3),
    new T.MeshLambertMaterial({ map: tricolor, side: T.DoubleSide }),
  )
  flag.position.set(-6.925, 3.54, -2.5)
  scene.add(flag)
  block(-7, -2, 0.84)
  block(-7.75, -2.5, 0.1)
  ao(-7, -2, 3)

  place(cube, matte, 0x464344, 0, 0.245, 2, 2.88, 0.49, 1.18)
  place(cube, matte, 0x777471, 0, 0.53, 2, 3, 0.08, 1.28)
  for (const x of [-1, 0, 1]) block(x, 2, 0.77)
  ao(0, 2, 6, 3)
  const flames = new T.MeshBasicMaterial({ color: 0xfff3a4 })
  const flare = new T.MeshBasicMaterial({
    map: glow,
    transparent: true,
    depthWrite: false,
    blending: T.AdditiveBlending,
  })
  for (let i = 0; i < 24; i++) {
    const x = ((i % 12) - 5.5) * 0.213 + rand() * 0.04
    const z = 2.19 + Math.floor(i / 12) * 0.26 + rand() * 0.07
    const h = 0.085 + rand() * 0.115
    place(cylinder, matte, i % 3 ? 0xae2625 : 0xf9dfaa, x, 0.57 + h / 2, z, 0.122, h, 0.122)
    place(cylinder, lit, 0xffb54a, x, 0.571 + h, z, 0.105, 0.004, 0.105)
    place(ball, flames, 0xffffff, x, 0.61 + h, z, 0.026, 0.076, 0.026)
    place(sheet, flare, 0xff802f, x, 0.61 + h, z, 0.43, 0.43, 1)
  }
  const fire = new T.PointLight(0xff913c, 1.5, 2)
  fire.position.set(0, 1.04, 2.26)
  scene.add(fire)
  const petal = new T.SphereGeometry(0.5, 6, 4)
  const bud = new T.IcosahedronGeometry(0.5)
  const flowers = new T.LOD()
  flowers.position.set(0, 0.84, 2)
  scene.add(flowers)
  for (let i = 0; i < 52; i++) {
    const x = (rand() - 0.5) * 2.65,
      z = 1.5 + rand() * 0.52,
      h = 0.21 + rand() * 0.4
    const tint = i % 5 === 0 ? 0xffeee5 : i % 3 === 0 ? 0xe34c46 : 0xb20824
    place(cylinder, matte, 0x475724, x, 0.57 + h / 2, z, 0.012, h, 0.012)
    place(petal, matte, 0x405737, x, 0.63 + h / 2, z, 0.04, 0.22, 0.025, 0.42, rand() * 6, 0.58)
    place(bud, matte, tint, x, 0.58 + h, z, 0.16, 0.12, 0.16)
    for (let k = 0; k < 8; k++) {
      const a = k * 2.4,
        r = k * 0.008
      place(
        petal,
        matte,
        tint,
        x + r * Math.sin(a),
        0.58 + h,
        z + r * Math.cos(a),
        0.091,
        0.108,
        0.036,
        k * 0.13,
        a,
      )
    }
  }

  for (const { geo, mat, poses, colors } of batches.values()) {
    const mesh = new T.InstancedMesh(geo, mat, poses.length)
    mesh.castShadow = mesh.receiveShadow = high && mat instanceof T.MeshLambertMaterial && mat !== lawn
    poses.forEach((p, i) => {
      mesh.setMatrixAt(i, p)
      mesh.setColorAt(i, colors[i]!)
    })
    if (geo === bud || geo === petal) {
      mesh.position.copy(flowers.position).negate()
      flowers.addLevel(mesh, geo === bud ? (high ? 10 : 6) : 0, 0.08)
    } else scene.add(mesh)
  }
  const snowGeometry = new T.BufferGeometry()
  const flakes = new Float32Array((high ? 1800 : 780) * 3)
  for (let i = 0; i < flakes.length; i++) flakes[i] = (rand() - 0.5) * 30
  snowGeometry.setAttribute('position', new T.BufferAttribute(flakes, 3))
  const snow = new T.Points(
    snowGeometry,
    new T.PointsMaterial({ color: 0xffffff, map: glow, transparent: true, size: 0.118, depthWrite: false }),
  )
  scene.add(snow)
  const palettes = [
    [0x788598, 0x20344c, 0xa9bbc4, 1.17, 0.43, 0.052],
    [0xc2cbd0, 0x657586, 0xbac7cd, 1.54, 0.8, 0.059],
    [0xffeddb, 0x68a2d0, 0x8c954a, 1.75, 2.3, 0.034],
    [0xe0b496, 0x435677, 0x696e39, 1.29, 1.86, 0.043],
  ] as const
  let current = -1
  function update(chapter: number, t: number, elapsed: number) {
    if (chapter !== current) {
      current = chapter
      const [horizon, zenith, grass, ambient, power, density] = palettes[chapter]!
      fog.color.setHex(horizon)
      fog.density = density
      skyMaterial.uniforms.zenith!.value.setHex(zenith)
      lawn.color.setHex(grass)
      fill.intensity = ambient
      key.intensity = power
      paving.color.setHex(chapter < 2 ? 0xa9b8cb : 0xffffff)
      snow.visible = chapter < 2
    }
    const p = flag.geometry.attributes.position!
    for (let i = 0; i < p.count; i++) {
      const u = p.getX(i) + 0.825
      p.setZ(i, u * 0.123 * Math.sin(u * 5 - elapsed * 2.15 + p.getY(i)))
    }
    p.needsUpdate = true
    flag.geometry.computeVertexNormals()
    const flicker = 0.86 + 0.1 * Math.sin(elapsed * 8) + 0.06 * Math.sin(elapsed * 13)
    fire.intensity = (chapter === 0 ? 2.45 : 0.86) * flicker
    flare.opacity = flicker
    snow.position.y = 8 - t * 16
    snow.position.x = Math.sin(elapsed * 0.53) * 1.24
  }
  update(0, 0, 0)
  return { points, views, walk, update }
}
