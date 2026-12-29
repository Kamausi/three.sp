// The eight kinds of work of bench/, for Bevy: entities with a Transform and a mesh, systems that change them, and Bevy's own systems that
// work out where everything is and what the camera sees. What its renderer would do after that (hand things over to its own world, sort and
// write them for the graphics card) isn't in it, so Bevy has less to do here than three.spr.
//   bevybench THINGS FRAMES KIND THREADS
use bevy_app::{prelude::*, TaskPoolOptions, TaskPoolPlugin};
use bevy_asset::{AssetPlugin, Assets, Handle};
use bevy_camera::{visibility::{ViewVisibility, VisibleEntities}, Camera, CameraPlugin, PerspectiveProjection, Projection, primitives::Frustum};
use bevy_ecs::{prelude::*, schedule::{Schedules, SingleThreadedExecutor}, system::SystemState};
use bevy_math::prelude::*;
use bevy_mesh::{Indices, Mesh, Mesh3d, MeshPlugin, Meshable, PrimitiveTopology};
use bevy_picking::mesh_picking::ray_cast::{MeshRayCast, MeshRayCastSettings, RayCastVisibility};
use bevy_shape::{Cuboid, Ray3d, Sphere};
use bevy_transform::{prelude::*, TransformPlugin};
use std::{hint::black_box, time::Instant};

#[derive(Component)] struct Thing(u32);
#[derive(Component)] struct Group(u32);
#[derive(Resource)] struct Clock(f32);
#[derive(Resource, Clone, Copy, PartialEq)] enum Kind { Turn, Wave, Groups, Look, Make }

fn turned(time: f32, i: u32) -> Quat { Quat::from_euler(EulerRot::XYZ, time + i as f32, time * 0.5, 0.0) }
fn turn(time: Res<Clock>, mut q: Query<(&Thing, &mut Transform)>) { q.par_iter_mut().for_each(|(i, mut t)| t.rotation = turned(time.0, i.0)); }
fn turn_groups(time: Res<Clock>, mut q: Query<(&Group, &mut Transform)>) { q.par_iter_mut().for_each(|(i, mut t)| t.rotation = turned(time.0, i.0)); }
fn wave(time: Res<Clock>, mut q: Query<(&Thing, &mut Transform)>) {
    q.par_iter_mut().for_each(|(i, mut t)| {
        let (x, z) = ((i.0 % 250) as f32 - 124.5, (i.0 / 250) as f32 - 99.5); let far = (x * x + z * z).sqrt();
        t.translation = Vec3::new(x, (far * 0.35 - time.0 * 2.0).sin() * 1.6, z);
    });
}
fn look(time: Res<Clock>, mut q: Query<&mut Transform, With<Camera>>) { for mut t in &mut q { *t = Transform::from_xyz(time.0.sin() * 120.0, 20.0, time.0.cos() * 120.0).looking_at(Vec3::ZERO, Vec3::Y); } }

fn place(i: u32) -> Vec3 { Vec3::new((i % 100) as f32 * 2.0 - 100.0, (i / 100 % 50) as f32 * 2.0 - 50.0, -((i / 5000) as f32) * 2.0) }
fn camera(w: &mut World, x: f32, y: f32, z: f32) {
    w.spawn((Camera::default(), Projection::Perspective(PerspectiveProjection { fov: 50f32.to_radians(), aspect_ratio: 1.5, near: 0.1, far: 1000.0, ..Default::default() }), Frustum::default(), VisibleEntities::default(), Transform::from_xyz(x, y, z).looking_at(Vec3::ZERO, Vec3::Y)));
}
fn boxes(w: &mut World, n: u32) { let m = w.resource_mut::<Assets<Mesh>>().add(Cuboid::new(1.0, 1.0, 1.0)); w.spawn_batch((0..n).map(move |i| (Thing(i), Mesh3d(m.clone()), Transform::from_translation(place(i))))); }

// a torus knot, as three.js makes it (Bevy has none)
fn knot(radius: f32, tube: f32, along: u32, around: u32, p: f32, q: f32) -> Mesh {
    let at = |u: f32| { let (cu, su, v) = (u.cos(), u.sin(), q / p * u); let cs = v.cos(); Vec3::new(radius * (2.0 + cs) * 0.5 * cu, radius * (2.0 + cs) * su * 0.5, radius * v.sin() * 0.5) };
    let (mut pos, mut nor, mut uv, mut ind) = (vec![], vec![], vec![], vec![]);
    for i in 0..=along {
        let u = i as f32 / along as f32 * p * std::f32::consts::TAU; let (p1, p2) = (at(u), at(u + 0.01)); let t = p2 - p1; let n = p2 + p1; let b = t.cross(n).normalize(); let n = b.cross(t).normalize();
        for j in 0..=around { let v = j as f32 / around as f32 * std::f32::consts::TAU; let (cx, cy) = (-tube * v.cos(), tube * v.sin()); let x = p1 + cx * n + cy * b; pos.push(x.to_array()); nor.push((x - p1).normalize().to_array()); uv.push([i as f32 / along as f32, j as f32 / around as f32]); }
    }
    for j in 1..=along { for i in 1..=around { let (a, b, c, d) = ((around + 1) * (j - 1) + (i - 1), (around + 1) * j + (i - 1), (around + 1) * j + i, (around + 1) * (j - 1) + i); ind.extend([a, b, d, b, c, d]); } }
    Mesh::new(PrimitiveTopology::TriangleList, Default::default()).with_inserted_attribute(Mesh::ATTRIBUTE_POSITION, pos).with_inserted_attribute(Mesh::ATTRIBUTE_NORMAL, nor).with_inserted_attribute(Mesh::ATTRIBUTE_UV_0, uv).with_inserted_indices(Indices::U32(ind))
}

fn app(kind: Kind, threads: usize) -> App {
    let mut a = App::new();
    a.add_plugins((TaskPoolPlugin { task_pool_options: TaskPoolOptions::with_num_threads(threads) }, TransformPlugin, AssetPlugin::default(), MeshPlugin, CameraPlugin)).insert_resource(Clock(0.0)).insert_resource(kind);
    let on = |k: Kind| move |x: Res<Kind>| *x == k;
    a.add_systems(Update, (turn.run_if(on(Kind::Turn)), wave.run_if(on(Kind::Wave)), turn_groups.run_if(on(Kind::Groups)), look.run_if(on(Kind::Look))));
    if threads == 1 { for (_, s) in a.world_mut().resource_mut::<Schedules>().iter_mut() { s.set_executor(SingleThreadedExecutor::new()); } }
    a.finish(); a.cleanup(); a
}
fn start(kind: Kind, n: u32, threads: usize) -> App {
    let mut a = app(kind, threads); let w = a.world_mut();
    match kind {
        Kind::Wave => {
            let mut m = w.resource_mut::<Assets<Mesh>>();
            let shapes = [m.add(Cuboid::new(1.0, 1.0, 1.0)), m.add(Sphere::new(0.5).mesh().uv(16, 8)), m.add(Cuboid::new(0.5, 2.0, 0.5)), m.add(Sphere::new(0.7).mesh().uv(8, 6))];
            w.spawn_batch((0..n).map(move |i| (Thing(i), Mesh3d(shapes[i as usize % 4].clone()), Transform::default()))); camera(w, 0.0, 40.0, 90.0);
        }
        Kind::Groups => {
            let m = w.resource_mut::<Assets<Mesh>>().add(Cuboid::new(1.0, 1.0, 1.0));
            for g in 0..n / 50 {
                let first = g * 50; let group = w.spawn((Group(first), bevy_camera::visibility::Visibility::default(), Transform::from_translation(place(first)))).id();
                w.spawn_batch((first + 1..first + 50).map(|i| (Thing(i), Mesh3d(m.clone()), ChildOf(group), Transform::from_xyz((i % 7) as f32 - 3.0, (i % 5) as f32 - 2.0, (i % 3) as f32 - 1.0))).collect::<Vec<_>>());
            }
            camera(w, 0.0, 0.0, 120.0);
        }
        _ => { boxes(w, n); camera(w, 0.0, 0.0, 120.0); }
    }
    a.update(); a.update(); a
}
// all world matrices added up, so that it's plain that they were worked out, and how many things are in view
fn answer(a: &mut App) -> (f64, usize) {
    let w = a.world_mut(); let mut s = 0.0; for t in w.query_filtered::<&GlobalTransform, With<Mesh3d>>().iter(w) { for (k, x) in t.to_matrix().to_cols_array().iter().enumerate() { s += *x as f64 * (k + 1) as f64; } }
    (s, w.query::<&ViewVisibility>().iter(w).filter(|v| v.get()).count())
}

fn main() {
    let args: Vec<String> = std::env::args().collect(); let get = |i: usize, d: &str| args.get(i).cloned().unwrap_or(d.into());
    let (n, frames, only, threads) = (get(1, "50000").parse::<u32>().unwrap(), get(2, "200").parse::<usize>().unwrap(), get(3, ""), get(4, "1").parse::<usize>().unwrap());
    for name in ["turn", "wave", "groups", "look", "make", "shapes", "pick"] {
        if !only.is_empty() && only != name { continue; }
        let many = if matches!(name, "make" | "shapes" | "pick") { frames.min(frames / 5 + 1) } else { frames }; let (mut ms, mut time, mut said) = (Vec::new(), 0.0f32, (0.0, 0));
        match name {
            "make" => for _ in 0..many { let mut a = app(Kind::Make, threads); a.update(); let t = Instant::now(); boxes(a.world_mut(), n); camera(a.world_mut(), 0.0, 0.0, 120.0); a.update(); ms.push(t.elapsed().as_secs_f64() * 1000.0); said = answer(&mut a); },
            "shapes" => for _ in 0..many { let t = Instant::now(); let k = knot(1.0, 0.3, 1024, 64, 2.0, 3.0); let b = Sphere::new(1.0).mesh().uv(256, 128); ms.push(t.elapsed().as_secs_f64() * 1000.0); said = (black_box(&k).count_vertices() as f64, black_box(&b).count_vertices()); },
            "pick" => {
                let mut a = app(Kind::Make, threads); let w = a.world_mut(); let m: Handle<Mesh> = w.resource_mut::<Assets<Mesh>>().add(knot(0.6, 0.2, 64, 8, 2.0, 3.0));
                for i in 0..1000u32 { w.spawn((Thing(i), Mesh3d(m.clone()), Transform::from_xyz((i % 10 * 2) as f32 - 9.0, (i / 10 % 10 * 2) as f32 - 9.0, -((i / 100 * 2) as f32)).with_rotation(Quat::from_euler(EulerRot::XYZ, i as f32, i as f32 * 0.5, 0.0)))); }
                camera(w, 0.0, 0.0, 25.0); a.update(); a.update();
                let mut state: SystemState<(MeshRayCast, Query<&Thing>)> = SystemState::new(a.world_mut()); let half = (25f32.to_radians()).tan();
                for _ in 0..many {
                    let t = Instant::now(); let (mut cast, things) = state.get_mut(a.world_mut()).unwrap(); let (mut found, mut hits) = (0.0f64, 0);
                    for i in 0..100 {
                        let (x, y) = (((i % 10) as f32 - 4.5) * 0.12, ((i / 10) as f32 - 4.5) * 0.15); let ray = Ray3d::new(Vec3::new(0.0, 0.0, 25.0), Dir3::new(Vec3::new(x * half * 1.5, y * half, -1.0)).unwrap());
                        if let Some((e, h)) = cast.cast_ray(ray, &MeshRayCastSettings { visibility: RayCastVisibility::Any, ..Default::default() }).first() { found += things.get(*e).unwrap().0 as f64 + h.distance as f64; hits += 1; }
                    }
                    ms.push(t.elapsed().as_secs_f64() * 1000.0); said = (found, hits);
                }
            }
            _ => {
                let mut a = start(match name { "turn" => Kind::Turn, "wave" => Kind::Wave, "groups" => Kind::Groups, _ => Kind::Look }, n, threads);
                for _ in 0..many { time += 0.016; let t = Instant::now(); a.world_mut().resource_mut::<Clock>().0 = time; a.update(); ms.push(t.elapsed().as_secs_f64() * 1000.0); } said = answer(&mut a);
            }
        }
        ms.sort_by(f64::total_cmp); println!("{name} {:.3} {:.3} {} {}", ms[0], ms[many / 2], said.0, said.1);
    }
}
