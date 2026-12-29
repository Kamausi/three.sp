// The kinds of work of bench/ with bgfx. It has no scene: it's the layer between a program and the graphics driver, with maths of its own (bx).
// `way` 1 does as its example 05-instancing: a matrix for each thing goes straight into memory that bgfx lends, and all things of a shape are drawn at once. `way` 0 hands over
// every thing by itself, as 01-cubes does; that's also how bgfx sorts what's see-through (`glass`). Its renderer is the one that does nothing, and it runs on one thread.
// It doesn't look what's in view, and has no shapes and no rays.
//   ./bgfxbench things frames kind way
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <vector>
#include <bgfx/bgfx.h>
#include <bgfx/platform.h>
#include <bx/math.h>
static double now() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
struct Vec { float x, y, z; };
static Vec at(int i) { return { float(i % 100 * 2 - 100), float(i / 100 % 50 * 2 - 50), float(-(i / 5000) * 2) }; }
static Vec small(int i) { return { float(i % 7 - 3), float(i % 5 - 2), float(i % 3 - 1) }; }
static Vec waved(float t, int i) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f; return { x, bx::sin(bx::sqrt(x * x + z * z) * 0.35f - t * 2) * 1.6f, z }; }
static void set(float *m, Vec p) { m[12] = p.x; m[13] = p.y; m[14] = p.z; }
static void placed(float *m, Vec p) { bx::mtxIdentity(m); set(m, p); }
static void turned(float *m, float t, int i, Vec p) { bx::mtxRotateXY(m, t + i, t * 0.5f); set(m, p); }

struct Corner { float x, y, z; uint32_t color; };
static bgfx::VertexLayout layout; static bgfx::ProgramHandle program; static const uint64_t solid = BGFX_STATE_DEFAULT;
struct Shape { bgfx::VertexBufferHandle points; bgfx::IndexBufferHandle sides; };
static Shape box(float x, float y, float z) {
  Corner c[8]; for (int i = 0; i < 8; i++) c[i] = { (i & 1 ? .5f : -.5f) * x, (i & 2 ? .5f : -.5f) * y, (i & 4 ? .5f : -.5f) * z, 0xffffffff };
  static const uint16_t s[36] = { 0,2,1, 1,2,3, 4,5,6, 5,7,6, 0,1,4, 1,5,4, 2,6,3, 3,6,7, 0,4,2, 2,4,6, 1,3,5, 3,7,5 };
  return { bgfx::createVertexBuffer(bgfx::copy(c, sizeof c), layout), bgfx::createIndexBuffer(bgfx::copy(s, sizeof s)) };
}
static void draw(const Shape &s, const bgfx::InstanceDataBuffer &rows) { bgfx::setVertexBuffer(0, s.points); bgfx::setIndexBuffer(s.sides); bgfx::setInstanceDataBuffer(&rows); bgfx::setState(solid); bgfx::submit(0, program); }
// one matrix for each of n things, 64 bytes, and one draw for all
template <class F> static void many(const Shape &s, int n, F each) { bgfx::InstanceDataBuffer rows; bgfx::allocInstanceDataBuffer(&rows, n, 64); float *m = (float *)rows.data; for (int i = 0; i < n; i++, m += 16) each(m, i); draw(s, rows); }
static void single(const Shape &s, const float *m, uint64_t state = solid, uint32_t depth = 0) { bgfx::setTransform(m); bgfx::setVertexBuffer(0, s.points); bgfx::setIndexBuffer(s.sides); bgfx::setState(state); bgfx::submit(0, program, depth); }

int main(int c, char **v) {
  int n = c > 1 ? atoi(v[1]) : 50000, frames = c > 2 ? atoi(v[2]) : 60, way = c > 4 ? atoi(v[4]) : 1; const char *kind = c > 3 ? v[3] : "turn"; auto is = [&](const char *k) { return !strcmp(kind, k); };
  bgfx::renderFrame();   // (called first: no thread of its own for the drawing)
  bgfx::Init init; init.type = bgfx::RendererType::Noop; init.resolution.width = 1500; init.resolution.height = 1000; init.limits.transientVbSize = 16 << 20; if (!bgfx::init(init)) { puts("bgfx doesn't start"); return 1; }
  layout.begin().add(bgfx::Attrib::Position, 3, bgfx::AttribType::Float).add(bgfx::Attrib::Color0, 4, bgfx::AttribType::Uint8, true).end();
  static const uint8_t vs[] = "VSH\x5\x0\x0\x0\x0\x0\x0", fs[] = "FSH\x5\x0\x0\x0\x0\x0\x0"; program = bgfx::createProgram(bgfx::createShader(bgfx::copy(vs, 10)), bgfx::createShader(bgfx::copy(fs, 10)), true);
  if (!bgfx::isValid(program)) { puts("no program"); return 1; }
  Shape shapes[4] = { box(1, 1, 1), box(.7f, .7f, .7f), box(.5f, 2, .5f), box(.9f, .9f, .9f) }; bgfx::setViewRect(0, 0, 0, 1500, 1000); bgfx::setViewClear(0, BGFX_CLEAR_COLOR | BGFX_CLEAR_DEPTH, 0x000000ffu, 1.0f, 0);
  if (is("glass")) bgfx::setViewMode(0, bgfx::ViewMode::DepthDescending);
  int count = is("make") ? frames / 5 + 1 : frames; std::vector<double> ms; double t = 0; float proj[16]; bx::mtxProj(proj, 50, 1.5f, .1f, 1000, bgfx::getCaps()->homogeneousDepth, bx::Handedness::Right);
  std::vector<float> kept(size_t(n) * 16); for (int i = 0; i < n; i++) placed(&kept[size_t(i) * 16], at(i));
  // (for `look` with instances: the matrices are with the graphics card already, only the camera is new)
  bgfx::VertexLayout row; row.begin().add(bgfx::Attrib::TexCoord7, 4, bgfx::AttribType::Float).add(bgfx::Attrib::TexCoord6, 4, bgfx::AttribType::Float).add(bgfx::Attrib::TexCoord5, 4, bgfx::AttribType::Float).add(bgfx::Attrib::TexCoord4, 4, bgfx::AttribType::Float).end();
  bgfx::VertexBufferHandle still = bgfx::createVertexBuffer(bgfx::copy(kept.data(), uint32_t(kept.size() * 4)), row); float m[16], o[16], r[16]; bgfx::frame(); bgfx::frame();
  for (int f = 0; f < count; f++) {
    t += 0.016; float s = float(t); double a = now(); bool round = is("look") || is("glass"); bx::Vec3 eye = is("wave") ? bx::Vec3(0, 40, 90) : round ? bx::Vec3(bx::sin(s) * 120, 20, bx::cos(s) * 120) : bx::Vec3(0, 0, 120);
    float view[16]; bx::mtxLookAt(view, eye, { 0, 0, 0 }, { 0, 1, 0 }, bx::Handedness::Right); bgfx::setViewTransform(0, view, proj);
    if (is("turn")) { if (way) many(shapes[0], n, [&](float *x, int i) { turned(x, s + i, i, at(i)); }); else for (int i = 0; i < n; i++) { turned(m, s, i, at(i)); single(shapes[0], m); } }
    else if (is("wave")) { if (way) for (int k = 0; k < 4; k++) many(shapes[k], n / 4, [&](float *x, int i) { placed(x, waved(s, 4 * i + k)); }); else for (int i = 0; i < n; i++) { placed(m, waved(s, i)); single(shapes[i & 3], m); } }
    else if (is("groups")) {
      bgfx::InstanceDataBuffer rows; float *x = r; if (way) { bgfx::allocInstanceDataBuffer(&rows, n / 50 * 49, 64); x = (float *)rows.data; }
      for (int g = 0; g < n / 50; g++) { turned(o, s, 50 * g, at(50 * g)); for (int j = 1; j < 50; j++) { placed(m, small(50 * g + j)); bx::mtxMul(x, m, o); if (way) x += 16; else single(shapes[0], x); } }
      if (way) draw(shapes[0], rows);
    } else if (is("look")) { if (way) { bgfx::setVertexBuffer(0, shapes[0].points); bgfx::setIndexBuffer(shapes[0].sides); bgfx::setInstanceDataBuffer(still, 0, n); bgfx::setState(solid); bgfx::submit(0, program); } else for (int i = 0; i < n; i++) single(shapes[0], &kept[size_t(i) * 16]); }
    else if (is("glass")) for (int i = 0; i < n; i++) { Vec p = at(i); float far = bx::length(bx::sub(bx::Vec3(p.x, p.y, p.z), eye)); single(shapes[0], &kept[size_t(i) * 16], solid | BGFX_STATE_BLEND_ALPHA, uint32_t(far * 1000)); }
    else if (is("make")) {      // (the matrices go into memory that the graphics card keeps, as `look` needs it)
      if (!way) { puts("bgfx keeps no things"); return 1; }
      bgfx::destroy(shapes[0].points); bgfx::destroy(shapes[0].sides); bgfx::destroy(still); shapes[0] = box(1, 1, 1); const bgfx::Memory *all = bgfx::alloc(uint32_t(n) * 64); float *x = (float *)all->data; for (int i = 0; i < n; i++, x += 16) placed(x, at(i));
      still = bgfx::createVertexBuffer(all, row); bgfx::setVertexBuffer(0, shapes[0].points); bgfx::setIndexBuffer(shapes[0].sides); bgfx::setInstanceDataBuffer(still, 0, n); bgfx::setState(solid); bgfx::submit(0, program);
    }
    else { printf("bgfx doesn't do %s\n", kind); return 1; }
    bgfx::frame(); ms.push_back(now() - a);
  }
  std::sort(ms.begin(), ms.end()); printf("%s %.4f %.4f (%u drawn)\n", kind, ms[0], ms[count / 2], bgfx::getStats()->numDraw); bgfx::shutdown(); return 0;
}
