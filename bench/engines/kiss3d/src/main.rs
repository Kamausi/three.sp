// The kinds of work of bench/ with Kiss3d 0.47: nodes in a scene (`way` 0), or one node with many instances, for which the program works out every matrix itself (`way` 1).
// It draws without a window, through wgpu's backend that does nothing. Kiss3d doesn't leave out what isn't in view, and has no way to ask what a ray meets.
//   kissbench THINGS FRAMES KIND WAY
use kiss3d::{glamx, prelude::*, procedural::{IndexBuffer, RenderMesh}};
use std::{hint::black_box, time::Instant};

fn turned(time: f32, i: usize) -> Quat { Quat::from_euler(glamx::EulerRot::XYZ, time + i as f32, time * 0.5, 0.0) }
fn place(i: usize) -> Vec3 { Vec3::new((i % 100) as f32 * 2.0 - 100.0, (i / 100 % 50) as f32 * 2.0 - 50.0, -((i / 5000) as f32) * 2.0) }
fn small(i: usize) -> Vec3 { Vec3::new((i % 7) as f32 - 3.0, (i % 5) as f32 - 2.0, (i % 3) as f32 - 1.0) }
fn waved(time: f32, i: usize) -> Vec3 { let (x, z) = ((i % 250) as f32 - 124.5, (i / 250) as f32 - 99.5); Vec3::new(x, ((x * x + z * z).sqrt() * 0.35 - time * 2.0).sin() * 1.6, z) }
fn one(p: Vec3, q: Quat) -> InstanceData3d { InstanceData3d { position: p, deformation: Mat3::from_quat(q), ..Default::default() } }

// a graphics card that takes everything and does nothing
fn card() {
    let mut how = wgpu::InstanceDescriptor::new_without_display_handle(); how.backends = wgpu::Backends::NOOP; how.backend_options.noop.enable = true;
    how.backend_options.noop.limits = Some(wgpu::Limits { max_bind_groups: 8, max_storage_buffers_per_shader_stage: 16, max_sampled_textures_per_shader_stage: 48, ..Default::default() });
    let instance = wgpu::Instance::new(how);
    let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions::default())).unwrap();
    let (device, queue) = pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor { required_limits: adapter.limits(), ..Default::default() })).unwrap();
    Context::init(instance, device, queue, adapter, wgpu::TextureFormat::Rgba8Unorm);
}

// a torus knot, as three.js makes it (Kiss3d has none)
fn knot(radius: f32, tube: f32, along: u32, around: u32, p: f32, q: f32) -> RenderMesh {
    let at = |u: f32| { let (cu, su, cs, sn) = (u.cos(), u.sin(), (q / p * u).cos(), (q / p * u).sin()); Vec3::new(radius * (2.0 + cs) * 0.5 * cu, radius * (2.0 + cs) * su * 0.5, radius * sn * 0.5) };
    let (mut pos, mut nor, mut uv, mut ind) = (vec![], vec![], vec![], vec![]);
    for i in 0..=along {
        let u = i as f32 / along as f32 * p * std::f32::consts::TAU; let (p1, p2) = (at(u), at(u + 0.01)); let (t, n) = (p2 - p1, p2 + p1); let b = t.cross(n).normalize(); let n = b.cross(t).normalize();
        for j in 0..=around { let v = j as f32 / around as f32 * std::f32::consts::TAU; let x = p1 - tube * v.cos() * n + tube * v.sin() * b; pos.push(x); nor.push((x - p1).normalize()); uv.push(Vec2::new(i as f32 / along as f32, j as f32 / around as f32)); }
    }
    for j in 1..=along { for i in 1..=around { let (a, b, c, d) = ((around + 1) * (j - 1) + (i - 1), (around + 1) * j + (i - 1), (around + 1) * j + i, (around + 1) * (j - 1) + i); ind.push([a, b, d]); ind.push([b, c, d]); } }
    RenderMesh::new(pos, Some(nor), Some(uv), Some(IndexBuffer::Unified(ind)))
}

fn boxes(n: usize, way: usize) -> (SceneNode3d, Vec<SceneNode3d>) {
    let mut scene = SceneNode3d::empty();
    if way == 1 { let mut c = scene.add_cube(1.0, 1.0, 1.0); c.set_instances(&(0..n).map(|i| one(place(i), Quat::IDENTITY)).collect::<Vec<_>>()); return (scene, vec![c]); }
    let all = (0..n).map(|i| { let mut c = scene.add_cube(1.0, 1.0, 1.0); c.set_position(place(i)); c }).collect(); (scene, all)
}

fn main() {
    let a: Vec<String> = std::env::args().collect(); let get = |i: usize, d: &str| a.get(i).cloned().unwrap_or(d.into());
    let (n, frames, kind, way) = (get(1, "50000").parse::<usize>().unwrap(), get(2, "60").parse::<usize>().unwrap(), get(3, "turn"), get(4, "0").parse::<usize>().unwrap());
    let few = matches!(kind.as_str(), "make" | "shapes"); let many = if few { frames / 5 + 1 } else { frames };
    card(); let mut page = pollster::block_on(OffscreenSurface::new(1500, 1000)); page.set_shadows_enabled(false);
    let mut eye = FirstPersonCamera3d::new_with_frustum(50f32.to_radians(), 0.1, 1000.0, if kind == "wave" { Vec3::new(0.0, 40.0, 90.0) } else { Vec3::new(0.0, 0.0, 120.0) }, Vec3::ZERO);
    let (mut scene, mut all) = (SceneNode3d::empty(), vec![]); let (mut ms, mut time) = (vec![], 0.0f32);
    match kind.as_str() {
        "turn" | "look" => (scene, all) = boxes(n, way),
        "wave" => if way == 1 { all = vec![scene.add_cube(1.0, 1.0, 1.0), scene.add_sphere_with_subdiv(0.5, 16, 8), scene.add_cube(0.5, 2.0, 0.5), scene.add_sphere_with_subdiv(0.7, 8, 6)]; }
                  else { for i in 0..n { all.push(match i % 4 { 0 => scene.add_cube(1.0, 1.0, 1.0), 1 => scene.add_sphere_with_subdiv(0.5, 16, 8), 2 => scene.add_cube(0.5, 2.0, 0.5), _ => scene.add_sphere_with_subdiv(0.7, 8, 6) }); } },
        "groups" => if way == 1 { all = vec![scene.add_cube(1.0, 1.0, 1.0)]; }
                    else { for g in 0..n / 50 { let mut up = scene.add_group(); up.set_position(place(50 * g)); for i in 50 * g + 1..50 * g + 50 { up.add_cube(1.0, 1.0, 1.0).set_position(small(i)); } all.push(up); } },
        "make" | "shapes" => {}
        _ => { println!("Kiss3d doesn't do {kind}"); return; }
    }
    let mut list: Vec<InstanceData3d> = Vec::with_capacity(n);
    pollster::block_on(page.render_3d(&mut scene, &mut eye));
    for _ in 0..many {
        time += 0.016; let t = Instant::now();
        match (kind.as_str(), way) {
            ("turn", 0) => for (i, c) in all.iter_mut().enumerate() { c.set_rotation(turned(time, i)); },
            ("turn", _) => { list.clear(); list.extend((0..n).map(|i| one(place(i), turned(time, i)))); all[0].set_instances(&list); }
            ("wave", 0) => for (i, c) in all.iter_mut().enumerate() { c.set_position(waved(time, i)); },
            ("wave", _) => for k in 0..4 { list.clear(); list.extend((k..n).step_by(4).map(|i| one(waved(time, i), Quat::IDENTITY))); all[k].set_instances(&list); },
            ("groups", 0) => for (g, c) in all.iter_mut().enumerate() { c.set_rotation(turned(time, 50 * g)); },
            ("groups", _) => { list.clear(); for g in 0..n / 50 { let (q, p) = (turned(time, 50 * g), place(50 * g)); let m = Mat3::from_quat(q); list.extend((50 * g + 1..50 * g + 50).map(|i| InstanceData3d { position: p + m * small(i), deformation: m, ..Default::default() })); } all[0].set_instances(&list); }
            ("look", _) => eye.look_at(Vec3::new(time.sin() * 120.0, 20.0, time.cos() * 120.0), Vec3::ZERO),
            ("make", _) => (scene, all) = boxes(n, way),
            _ => { let k = GpuMesh3d::from_render_mesh(knot(1.0, 0.3, 1024, 64, 2.0, 3.0), false); let b = GpuMesh3d::from_render_mesh(kiss3d::procedural::unit_sphere(256, 128, true), false); black_box((&k, &b)); }
        }
        if kind != "shapes" { pollster::block_on(page.render_3d(&mut scene, &mut eye)); }
        ms.push(t.elapsed().as_secs_f64() * 1000.0);
    }
    let sum: f64 = if way == 0 { all.iter().map(|c| { let p = c.world_pose().translation; (p.x + p.y + p.z) as f64 }).sum() } else { list.iter().map(|x| (x.position.x + x.position.y + x.position.z) as f64).sum() };
    ms.sort_by(f64::total_cmp); println!("{kind} {:.3} {:.3} {sum:.1}", ms[0], ms[many / 2]);
}
