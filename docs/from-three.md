# From three.js

`w` is the world (`let w = three.world()`): scene, camera and renderer in one. Shapes, paints, lights and things are numbers.

| three.js | three.spr |
|---|---|
| `new THREE.Scene()`, `new THREE.WebGLRenderer()` | `three.world()`; the page is made by `build.js` |
| `new THREE.PerspectiveCamera(50, a, 0.1, 100)` | `three.lens(w, 50.0, 0.1, 100.0)` |
| `new THREE.OrthographicCamera(...)` | `three.flat_lens(w, high, 0.1, 100.0)` |
| `camera.position.set(x, y, z)` | `three.eye(w, x, y, z)` |
| `camera.lookAt(x, y, z)` | `three.look_at(w, x, y, z)` |
| `new OrbitControls(camera, dom)` | `three.orbit(w)` in `frame` |
| `renderer.setAnimationLoop(f)` | `fn frame(w: three.World, time: float, dt: float)` |
| `new THREE.BoxGeometry(1, 2, 3)` | `three.box(w, 1.0, 2.0, 3.0)` |
| `new THREE.SphereGeometry(1, 32, 16)` | `three.sphere(w, 1.0, 32, 16)` |
| `new THREE.BufferGeometry()` | `three.custom(w, points, sides)` |
| `new THREE.MeshStandardMaterial({ color })` | `three.paint(w, color)`, then `rough`, `metal`, `glow`, `solid` |
| `new THREE.MeshLambertMaterial({ color })` | `three.matt(w, color)` |
| `new THREE.MeshBasicMaterial({ color })` | `three.unlit(w, color)` |
| `side: THREE.DoubleSide` | `three.both_sides(w, paint)` |
| `transparent: true, opacity: 0.5` | `three.solid(w, paint, 0.5)` |
| `new THREE.TextureLoader().load("wood.jpg")` | `three.photo(w, embed_bytes("wood.jpg"))`: the file becomes part of the page |
| `map: texture`, `texture.repeat.set(2, 3)` | `three.wrap(w, paint, picture, 2.0, 3.0)` |
| `texture.offset`, `texture.rotation` | `three.slide(w, paint, 0.5, 0.0, angle)`, for all pictures of a paint |
| `normalMap`, `normalScale` | `three.bumps(w, paint, picture, 1.0)` |
| `roughnessMap`, `metalnessMap` | `three.rough_by(w, paint, picture)`: one picture for both |
| `emissiveMap` | `three.glow_by(w, paint, picture)` |
| `aoMap`, `aoMapIntensity` | `three.shade_by(w, paint, picture, 1.0)` |
| `alphaTest: 0.5` | `three.cut_out(w, paint, 0.5)` |
| `new GLTFLoader().load("car.glb", (g) => scene.add(g.scene))` | `let m = three.model(w, embed_bytes("car.glb"))`: there's nothing to wait for |
| `gltf.scene.getObjectByName("wheel")` | `three.part(w, m, "wheel")` |
| `new THREE.Mesh(shape, paint)`, `scene.add(mesh)` | `let m = three.mesh(w, shape, paint)` |
| `new THREE.InstancedMesh(...)` | not needed: things with the same shape and paint are drawn in one go |
| `mesh.setColorAt(i, color)` | `three.tint(w, m, color)` |
| `new THREE.Group()`, `group.add(mesh)` | `let g = three.group(w)`, `three.put(w, g, m)` |
| `mesh.position.set(x, y, z)` | `three.place(w, m, x, y, z)`; `three.move` adds to it |
| `mesh.rotation.set(x, y, z)` | `three.turn(w, m, x, y, z)` |
| `mesh.rotateOnAxis(axis, angle)` | `three.spin(w, m, three.v3(0.0, 1.0, 0.0), angle)` |
| `mesh.scale.set(x, y, z)` | `three.size(w, m, x, y, z)` |
| `mesh.visible = false` | `three.show(w, m, false)` |
| `mesh.lookAt(x, y, z)` | `three.face(w, m, x, y, z)` |
| `mesh.getWorldPosition(v)` | `three.where(w, m)` |
| `mesh.matrixWorld` | `three.matrix_of(w, m)`: 12 numbers, without the row that never changes |
| `new THREE.DirectionalLight(color, 3)` | `three.sun(w, color, 3.0, x, y, z)` |
| `sun.castShadow = true` | `three.shadows(w, sun, reach)` |
| `new THREE.PointLight(color, 5)` | `three.lamp(w, color, 5.0, x, y, z, reach)` |
| `new THREE.SpotLight(...)` | `three.spot(w, color, 5.0, from, to, angle, soft)` |
| `new THREE.HemisphereLight(above, below, 1)` | `three.hemisphere(w, above, below, 1.0)` |
| `scene.background`, `scene.fog` | `three.background`, `three.sky`, `three.fog` |
| `renderer.toneMapping = THREE.ACESFilmicToneMapping` | `three.film(w, 1.0)` |
| `new HDRLoader().load("harbour.hdr", ...)`, `scene.environment`, `scene.background` | `three.panorama(w, embed_bytes("harbour.hdr"), 1.0)`; `background` after it leaves only the light |
| `new RoomEnvironment()`, `PMREMGenerator` | `three.studio(w, 1.0)` |
| `scene.environmentRotation`, `scene.backgroundBlurriness` | `three.around(w, angle, 0.3)` |
| `new THREE.MeshPhysicalMaterial({ clearcoat: 1 })` | `three.lacquer(w, paint, 1.0, 0.0)` |
| `texture.anisotropy = 8` | not needed: pictures are always sharp at a slant |
| `raycaster.intersectObject(scene, true)[0]` | `three.pick(w, x, y)`; it also finds things that are sheared (turned, in a group that's stretched one way), which three.js can miss |
| `q.slerp(r, t)` | `three.between(q, r, t)` |

Two things are different. A shape or a paint is made once and can't be thrown away, so make them in `start`, not in `frame`. And
a thing can't be taken out of the world: hide it with `show`, and use it again for the next one.

## What isn't there yet

three.js has been growing since 2010. This is what it, or the examples that come with it, can do and three.spr can't, in the order in which it's planned:

1. **Things that move by themselves**: animation clips from files, bones, shapes that turn into others.
2. **Effects over the whole picture**: glow round bright places, darker corners, blur by distance, smoother edges, changed colours, outlines.
3. **More light and shadow**: shadows from lamps and spotlights (now one sun throws them), more than 8 lights, light from areas, light worked out in advance.
4. **More kinds of paint**: glass that bends light, velvet, soap bubbles, brushed metal, cartoon looks.
5. **More to draw**: points, particles, thick and dashed lines, text, tubes and pressed-out shapes, curves, less detail far away.
6. **More files**: OBJ, STL, PLY, FBX, models packed with Draco or meshopt, packed pictures (KTX2), colours in the corners of a model, films as pictures.
7. **More ways to move the camera**: walking, flying, maps, dragging things about.
8. **Mirrors, water, a sky worked out from the sun's place, clouds of splats.**
9. **Your own shaders**, WebGPU, VR, sound, several views at once, saving a scene as a file, throwing things away.
10. **Physics**: three.js leaves that to other libraries, and so does three.spr so far.
