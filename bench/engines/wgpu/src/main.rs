// The kinds of work of bench/ by hand in Rust, straight on wgpu 30. wgpu has no scene: it's the layer that hands work to the graphics driver, and Bevy and Kiss3d draw with it.
// So the program works out a matrix for each thing with glam, writes them into the memory that wgpu lends for that, and draws all things of a shape at once.
// It doesn't look what's in view, and wgpu has no shapes and no rays: `shapes` is the program's own.
//   wgpubench THINGS FRAMES KIND
use glam::{EulerRot, Mat4, Quat, Vec3, Vec4};
use std::{hint::black_box, num::NonZeroU64, time::Instant};
use wgpu::*;

fn turned(time: f32, i: usize) -> Quat { Quat::from_euler(EulerRot::XYZ, time + i as f32, time * 0.5, 0.0) }
fn place(i: usize) -> Vec3 { Vec3::new((i % 100) as f32 * 2.0 - 100.0, (i / 100 % 50) as f32 * 2.0 - 50.0, -((i / 5000) as f32) * 2.0) }
fn small(i: usize) -> Vec3 { Vec3::new((i % 7) as f32 - 3.0, (i % 5) as f32 - 2.0, (i % 3) as f32 - 1.0) }
fn waved(time: f32, i: usize) -> Vec3 { let (x, z) = ((i % 250) as f32 - 124.5, (i / 250) as f32 - 99.5); Vec3::new(x, ((x * x + z * z).sqrt() * 0.35 - time * 2.0).sin() * 1.6, z) }

const SHADER: &str = "
@group(0) @binding(0) var<uniform> see: mat4x4f;
struct Out { @builtin(position) at: vec4f, @location(0) out: vec3f }
@vertex fn vs(@location(0) p: vec3f, @location(1) n: vec3f, @location(2) a: vec4f, @location(3) b: vec4f, @location(4) c: vec4f, @location(5) d: vec4f) -> Out {
  let m = mat4x4f(a, b, c, d); return Out(see * m * vec4f(p, 1.0), (m * vec4f(n, 0.0)).xyz);
}
@fragment fn fs(o: Out) -> @location(0) vec4f { return vec4f(vec3f(max(dot(normalize(o.out), vec3f(0.6, 0.7, 0.4)), 0.1)), 1.0); }";

struct Card { device: Device, queue: Queue, pipe: RenderPipeline, bind: BindGroup, see: Buffer, view: TextureView, depth: TextureView }
struct Shape { points: Buffer, sides: Buffer, many: u32 }

fn card() -> Card {
    let mut how = InstanceDescriptor::new_without_display_handle(); how.backends = Backends::NOOP; how.backend_options.noop.enable = true;
    let adapter = pollster::block_on(Instance::new(how).request_adapter(&RequestAdapterOptions::default())).unwrap();
    let (device, queue) = pollster::block_on(adapter.request_device(&DeviceDescriptor::default())).unwrap();
    let texture = |format| device.create_texture(&TextureDescriptor { label: None, size: Extent3d { width: 1500, height: 1000, depth_or_array_layers: 1 }, mip_level_count: 1, sample_count: 1, dimension: TextureDimension::D2, format, usage: TextureUsages::RENDER_ATTACHMENT, view_formats: &[] }).create_view(&Default::default());
    let (view, depth) = (texture(TextureFormat::Rgba8Unorm), texture(TextureFormat::Depth32Float));
    let module = device.create_shader_module(ShaderModuleDescriptor { label: None, source: ShaderSource::Wgsl(SHADER.into()) });
    let row = vertex_attr_array![2 => Float32x4, 3 => Float32x4, 4 => Float32x4, 5 => Float32x4]; let point = vertex_attr_array![0 => Float32x3, 1 => Float32x3];
    let pipe = device.create_render_pipeline(&RenderPipelineDescriptor {
        label: None, layout: None, primitive: PrimitiveState { cull_mode: Some(Face::Back), ..Default::default() }, multisample: Default::default(), multiview_mask: None, cache: None,
        vertex: VertexState { module: &module, entry_point: None, compilation_options: Default::default(), buffers: &[
            Some(VertexBufferLayout { array_stride: 24, step_mode: VertexStepMode::Vertex, attributes: &point }), Some(VertexBufferLayout { array_stride: 64, step_mode: VertexStepMode::Instance, attributes: &row })] },
        depth_stencil: Some(DepthStencilState { format: TextureFormat::Depth32Float, depth_write_enabled: Some(true), depth_compare: Some(CompareFunction::Less), stencil: Default::default(), bias: Default::default() }),
        fragment: Some(FragmentState { module: &module, entry_point: None, compilation_options: Default::default(), targets: &[Some(TextureFormat::Rgba8Unorm.into())] }),
    });
    let see = device.create_buffer(&BufferDescriptor { label: None, size: 64, usage: BufferUsages::UNIFORM | BufferUsages::COPY_DST, mapped_at_creation: false });
    let bind = device.create_bind_group(&BindGroupDescriptor { label: None, layout: &pipe.get_bind_group_layout(0), entries: &[BindGroupEntry { binding: 0, resource: see.as_entire_binding() }] });
    Card { device, queue, pipe, bind, see, view, depth }
}
impl Card {
    fn buffer(&self, bytes: &[u8], usage: BufferUsages) -> Buffer {
        let b = self.device.create_buffer(&BufferDescriptor { label: None, size: bytes.len() as u64, usage, mapped_at_creation: true }); b.slice(..).get_mapped_range_mut().unwrap().copy_from_slice(bytes); b.unmap(); b
    }
    fn shape(&self, x: f32, y: f32, z: f32) -> Shape {
        let (mut points, mut sides) = (vec![], vec![]);
        for k in 0..6 { let (axis, way) = (k / 2, if k % 2 == 0 { 1.0 } else { -1.0 }); let first = points.len() as u16 / 2;
            for (u, v) in [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)] { let mut p = [0.0f32; 3]; p[axis] = 0.5 * way; p[(axis + 1) % 3] = u * way; p[(axis + 2) % 3] = v; let mut n = [0.0f32; 3]; n[axis] = way; points.push([p[0] * x, p[1] * y, p[2] * z]); points.push(n); }
            sides.extend([0, 1, 2, 0, 2, 3].map(|c| first + c)); }
        Shape { points: self.buffer(bytemuck::cast_slice(&points), BufferUsages::VERTEX), sides: self.buffer(bytemuck::cast_slice(&sides), BufferUsages::INDEX), many: 36 }
    }
    fn rows(&self, n: usize) -> Buffer { self.device.create_buffer(&BufferDescriptor { label: None, size: (n * 64) as u64, usage: BufferUsages::VERTEX | BufferUsages::COPY_DST, mapped_at_creation: false }) }
    // writes a matrix for each of them straight into the memory that wgpu lends
    fn fill(&self, rows: &Buffer, from: usize, n: usize, of: impl Fn(usize) -> Mat4) {
        let mut lent = self.queue.write_buffer_with(rows, from as u64 * 64, NonZeroU64::new(n as u64 * 64).unwrap()).unwrap(); let (all, _) = lent.slice(..).into_chunks::<64>();
        for (i, row) in all.into_iter().enumerate() { row.write(bytemuck::cast(of(i))); }
    }
    fn draw(&self, eye: Vec3, rows: &Buffer, shapes: &[Shape], each: usize) {
        let m = Mat4::perspective_rh(50f32.to_radians(), 1.5, 0.1, 1000.0) * Mat4::look_at_rh(eye, Vec3::ZERO, Vec3::Y); self.queue.write_buffer(&self.see, 0, bytemuck::bytes_of(&m));
        let mut e = self.device.create_command_encoder(&Default::default());
        { let mut p = e.begin_render_pass(&RenderPassDescriptor { label: None, timestamp_writes: None, occlusion_query_set: None, multiview_mask: None,
            color_attachments: &[Some(RenderPassColorAttachment { view: &self.view, depth_slice: None, resolve_target: None, ops: Operations { load: LoadOp::Clear(Color::BLACK), store: StoreOp::Store } })],
            depth_stencil_attachment: Some(RenderPassDepthStencilAttachment { view: &self.depth, depth_ops: Some(Operations { load: LoadOp::Clear(1.0), store: StoreOp::Discard }), stencil_ops: None }) });
          p.set_pipeline(&self.pipe); p.set_bind_group(0, &self.bind, &[]); p.set_vertex_buffer(1, rows.slice(..));
          for (k, s) in shapes.iter().enumerate() { p.set_vertex_buffer(0, s.points.slice(..)); p.set_index_buffer(s.sides.slice(..), IndexFormat::Uint16); p.draw_indexed(0..s.many, 0, (k * each) as u32..((k + 1) * each) as u32); } }
        self.queue.submit([e.finish()]);
    }
}
// corners as the graphics card takes them: place, which way it points, where in the picture
type Corner = [f32; 8];
fn knot(radius: f32, tube: f32, along: u32, around: u32, p: f32, q: f32) -> (Vec<Corner>, Vec<u32>) {
    let at = |u: f32| { let (cu, su, cs, sn) = (u.cos(), u.sin(), (q / p * u).cos(), (q / p * u).sin()); Vec3::new(radius * (2.0 + cs) * 0.5 * cu, radius * (2.0 + cs) * su * 0.5, radius * sn * 0.5) };
    let (mut all, mut ind) = (Vec::with_capacity(((along + 1) * (around + 1)) as usize), Vec::with_capacity((along * around * 6) as usize));
    let ring: Vec<(f32, f32)> = (0..=around).map(|j| { let v = j as f32 / around as f32 * std::f32::consts::TAU; (-tube * v.cos(), tube * v.sin()) }).collect();
    for i in 0..=along {
        let u = i as f32 / along as f32 * p * std::f32::consts::TAU; let (p1, p2) = (at(u), at(u + 0.01)); let (t, n) = (p2 - p1, p2 + p1); let b = t.cross(n).normalize(); let n = b.cross(t).normalize();
        for (j, (cx, cy)) in ring.iter().enumerate() { let out = *cx * n + *cy * b; let (x, o) = (p1 + out, out.normalize()); all.push([x.x, x.y, x.z, o.x, o.y, o.z, i as f32 / along as f32, j as f32 / around as f32]); }
    }
    for j in 1..=along { for i in 1..=around { let (a, b, c, d) = ((around + 1) * (j - 1) + (i - 1), (around + 1) * j + (i - 1), (around + 1) * j + i, (around + 1) * (j - 1) + i); ind.extend([a, b, d, b, c, d]); } } (all, ind)
}
fn ball(radius: f32, w: u32, h: u32) -> (Vec<Corner>, Vec<u32>) {
    let (mut all, mut ind) = (Vec::with_capacity(((w + 1) * (h + 1)) as usize), Vec::with_capacity((w * h * 6) as usize)); let ring: Vec<(f32, f32)> = (0..=w).map(|x| (x as f32 / w as f32 * std::f32::consts::TAU).sin_cos()).collect();
    for y in 0..=h { let v = y as f32 / h as f32; let (st, ct) = (v * std::f32::consts::PI).sin_cos(); for (x, (s, c)) in ring.iter().enumerate() { let o = Vec3::new(-c * st, ct, s * st); all.push([o.x * radius, o.y * radius, o.z * radius, o.x, o.y, o.z, x as f32 / w as f32, 1.0 - v]); } }
    for y in 0..h { for x in 0..w { let (a, b, c, d) = (y * (w + 1) + x + 1, y * (w + 1) + x, (y + 1) * (w + 1) + x, (y + 1) * (w + 1) + x + 1); if y != 0 { ind.extend([a, b, d]); } if y != h - 1 { ind.extend([b, c, d]); } } } (all, ind)
}

fn main() {
    let a: Vec<String> = std::env::args().collect(); let get = |i: usize, d: &str| a.get(i).cloned().unwrap_or(d.into());
    let (n, frames, kind) = (get(1, "50000").parse::<usize>().unwrap(), get(2, "60").parse::<usize>().unwrap(), get(3, "turn")); let many = if matches!(kind.as_str(), "make" | "shapes") { frames / 5 + 1 } else { frames };
    let card = card(); let shapes = if kind == "wave" { vec![card.shape(1.0, 1.0, 1.0), card.shape(0.7, 0.7, 0.7), card.shape(0.5, 2.0, 0.5), card.shape(0.9, 0.9, 0.9)] } else { vec![card.shape(1.0, 1.0, 1.0)] };
    let (rows, each) = (card.rows(n), n / shapes.len()); card.fill(&rows, 0, n, |i| Mat4::from_translation(place(i))); let far = Vec3::new(0.0, 0.0, 120.0); card.draw(far, &rows, &shapes, each);
    let (mut ms, mut time) = (vec![], 0.0f32);
    for _ in 0..many {
        time += 0.016; let t = Instant::now();
        match kind.as_str() {
            "turn" => { card.fill(&rows, 0, n, |i| Mat4::from_rotation_translation(turned(time, i), place(i))); card.draw(far, &rows, &shapes, each); }
            "wave" => { for k in 0..4 { card.fill(&rows, k * each, each, |i| Mat4::from_translation(waved(time, 4 * i + k))); } card.draw(Vec3::new(0.0, 40.0, 90.0), &rows, &shapes, each); }
            "groups" => { for g in 0..n / 50 { let m = Mat4::from_rotation_translation(turned(time, 50 * g), place(50 * g)); card.fill(&rows, 49 * g, 49, |i| { let mut x = m; x.w_axis = m * Vec4::from((small(50 * g + 1 + i), 1.0)); x }); } card.draw(far, &rows, &shapes, n / 50 * 49); }
            "look" => card.draw(Vec3::new(time.sin() * 120.0, 20.0, time.cos() * 120.0), &rows, &shapes, each),
            "make" => { let s = [card.shape(1.0, 1.0, 1.0)]; let r = card.rows(n); card.fill(&r, 0, n, |i| Mat4::from_translation(place(i))); card.draw(far, &r, &s, n); }
            "shapes" => { let (k, b) = (knot(1.0, 0.3, 1024, 64, 2.0, 3.0), ball(1.0, 256, 128)); black_box((&k, &b)); }
            _ => { println!("wgpu doesn't do {kind}"); return; }
        }
        ms.push(t.elapsed().as_secs_f64() * 1000.0);
    }
    ms.sort_by(f64::total_cmp); println!("{kind} {:.4} {:.4}", ms[0], ms[many / 2]);
}
