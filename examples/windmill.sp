# A windmill from a file made in Blender. Its sails turn and its cap follows the wind. Drag to look round.
import three

struct Hill { world: three.World, cap: int, sails: int }

fn start() -> Hill {
  let w = three.world()
  three.sky(w, 0x5b8fcf, 0xf3e3cf, 0x6d7a4d)
  three.film(w, 0.85)
  three.eye(w, 7.0, 3.4, 11.6)
  three.look_at(w, 0.0, 3.1, 0.0)
  three.wide(w, 1.0)
  let sun = three.sun(w, 0xffe6c4, 3.4, 5.0, 6.0, 7.0)
  three.shadows(w, sun, 11.0)

  # what's in the file goes into the scene as one group; its parts have the names that they had in Blender
  let mill = three.model(w, embed_bytes("windmill.glb"))
  let grass = three.paint(w, 0x7f9a4a)
  let hill = three.mesh(w, three.sphere(w, 40.0, 96, 48), grass)
  three.place(w, hill, 0.0, -40.0, 0.0)
  Hill { world: w, cap: three.part(w, mill, "cap"), sails: three.part(w, mill, "sails") }
}

fn frame(s: Hill, time: float, dt: float) {
  three.orbit(s.world)
  three.turn(s.world, s.cap, 0.0, 0.35 + 0.25 * sin(time * 0.3), 0.0)
  three.turn(s.world, s.sails, 0.0, 0.0, time * 0.9)
}
