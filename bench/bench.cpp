// The same eight kinds of work as bench.c, as C++ is written today: classes, operators, std::vector. See bench.c for what's what.
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <memory>
#include <numbers>
#include <string_view>
#include <utility>
#include <vector>

struct Vec3 {
  float x = 0, y = 0, z = 0;
  constexpr Vec3 operator+(Vec3 o) const { return { x + o.x, y + o.y, z + o.z }; }
  constexpr Vec3 operator-(Vec3 o) const { return { x - o.x, y - o.y, z - o.z }; }
  constexpr Vec3 operator*(float k) const { return { x * k, y * k, z * k }; }
  constexpr Vec3 operator-() const { return { -x, -y, -z }; }
};
constexpr float dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
constexpr Vec3 cross(Vec3 a, Vec3 b) { return { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x }; }
inline Vec3 unit(Vec3 a) { float d = std::sqrt(dot(a, a)); return d == 0 ? a : a * (1 / d); }
struct Quat { float x = 0, y = 0, z = 0, w = 1; };
struct Mat {      // three columns, then the place
  Vec3 a, b, c, p;
  Mat() = default;
  constexpr Mat(Vec3 a, Vec3 b, Vec3 c, Vec3 p) : a(a), b(b), c(c), p(p) {}
  constexpr Mat(Vec3 p, Quat q, Vec3 s) :
    a{ (1 - 2 * (q.y * q.y + q.z * q.z)) * s.x, 2 * (q.x * q.y + q.w * q.z) * s.x, 2 * (q.x * q.z - q.w * q.y) * s.x }, b{ 2 * (q.x * q.y - q.w * q.z) * s.y, (1 - 2 * (q.x * q.x + q.z * q.z)) * s.y, 2 * (q.y * q.z + q.w * q.x) * s.y },
    c{ 2 * (q.x * q.z + q.w * q.y) * s.z, 2 * (q.y * q.z - q.w * q.x) * s.z, (1 - 2 * (q.x * q.x + q.y * q.y)) * s.z }, p(p) {}
  constexpr Vec3 dir(Vec3 v) const { return a * v.x + b * v.y + c * v.z; }
  constexpr Vec3 operator*(Vec3 v) const { return dir(v) + p; }
  constexpr Mat operator*(const Mat &m) const { return { dir(m.a), dir(m.b), dir(m.c), *this * m.p }; }
  float grows() const { return std::sqrt(std::max({ dot(a, a), dot(b, b), dot(c, c) })); }
};
struct Row { Mat m; Vec3 tint; float none; };
struct Corner { Vec3 at, out; float u, v; };
struct Shape { Vec3 mid; float r; int from, count; };
struct Paint { Vec3 color; float solid; };
struct Kind { int shape, paint; };
struct Run { int first, count, paint, from, many, when; };
struct Deep { uint32_t key; int id; };
struct Plane { Vec3 n; float d; };
struct Hit { int thing = -1; float far = std::numeric_limits<float>::infinity(); Vec3 place; };

class World {
  std::vector<int> parent, kind, order; std::vector<uint8_t> shown, seen, stale; std::vector<Vec3> pos, size, tint; std::vector<Quat> spin; std::vector<Mat> matrix;
  std::vector<Paint> paints; std::vector<Kind> kinds; std::vector<int> starts, counts; std::vector<Deep> clear, clear2;
  bool unsorted = false, grouped = false; float angle = 50, near = 0.1f, far = 1000, aspect = 1.5f; std::array<float, 16> view{}, proj{}; std::array<Plane, 6> planes{}; size_t room = 0; int out = 0;

  int thing(int k) {
    int i = (int)parent.size();
    parent.push_back(-1); kind.push_back(k); order.push_back(i); shown.push_back(1); seen.push_back(1); stale.push_back(1); pos.push_back({}); size.push_back({ 1, 1, 1 }); tint.push_back({ 1, 1, 1 }); spin.push_back({}); matrix.emplace_back();
    return i;
  }
  int kind_of(int shape, int paint) {
    for (int k = (int)kinds.size() - 1; k >= 0; k--) if (kinds[k].shape == shape && kinds[k].paint == paint) return k;
    kinds.push_back({ shape, paint }); starts.push_back(0); counts.push_back(0); return (int)kinds.size() - 1;
  }
  void corner(Vec3 at, Vec3 out, float u, float v) { corners.push_back({ at, out, u, v }); }
  void tri(uint32_t a, uint32_t b, uint32_t c) { tris.push_back(a); tris.push_back(b); tris.push_back(c); }
  int shape(size_t first, size_t from) {
    constexpr float inf = std::numeric_limits<float>::infinity(); Vec3 lo{ inf, inf, inf }, hi{ -inf, -inf, -inf }; float far = 0;
    for (size_t i = first; i < corners.size(); i++) { Vec3 p = corners[i].at; lo = { std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z) }; hi = { std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z) }; }
    Vec3 c = (lo + hi) * 0.5f;
    for (size_t i = first; i < corners.size(); i++) { Vec3 d = corners[i].at - c; far = std::max(far, dot(d, d)); }
    shapes.push_back({ c, std::sqrt(far), (int)from, (int)(tris.size() - from) }); return (int)shapes.size() - 1;
  }
  void sheet(int first, int across, int up) {
    int row = across + 1;
    for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) { int a = first + x + row * y; tri(a, a + row, a + 1); tri(a + row, a + row + 1, a + 1); }
  }
  void arrange() {      // groups before what's in them
    int n = (int)parent.size(), most = 0; std::vector<int> deep(n, -1);
    for (int i = 0; i < n; i++) {
      int d = 0, j; for (j = i; j >= 0 && deep[j] < 0; j = parent[j]) d++;
      d += j < 0 ? -1 : deep[j];
      for (j = i; j >= 0 && deep[j] < 0; j = parent[j]) deep[j] = d--;
      most = std::max(most, deep[i]);
    }
    std::vector<int> at(most + 2); for (int d : deep) at[d + 1]++; for (int d = 0; d <= most; d++) at[d + 1] += at[d];
    for (int i = 0; i < n; i++) order[at[deep[i]]++] = i;
    unsorted = false;
  }
  void aim() {
    Vec3 f = unit(target - eye), r = unit(cross(f, { 0, 1, 0 })), u = cross(r, f), e = eye;
    float half = angle * std::numbers::pi_v<float> / 360, t = std::cos(half) / std::sin(half), n = near, l = far; std::array<float, 16> m;
    view = { r.x, u.x, -f.x, 0, r.y, u.y, -f.y, 0, r.z, u.z, -f.z, 0, -dot(r, e), -dot(u, e), dot(f, e), 1 }; proj = { t / aspect, 0, 0, 0, 0, t, 0, 0, 0, 0, -(l + n) / (l - n), -1, 0, 0, -2 * l * n / (l - n), 0 };
    for (int c = 0; c < 4; c++) for (int k = 0; k < 4; k++) m[4 * c + k] = proj[k] * view[4 * c] + proj[4 + k] * view[4 * c + 1] + proj[8 + k] * view[4 * c + 2] + proj[12 + k] * view[4 * c + 3];
    for (int i = 0; i < 6; i++) { int k = i / 2; float s = i % 2 ? -1 : 1; Vec3 v{ m[3] + s * m[k], m[7] + s * m[4 + k], m[11] + s * m[8 + k] }; float d = 1 / std::sqrt(dot(v, v)); planes[i] = { v * d, (m[15] + s * m[12 + k]) * d }; }
  }
  void run(int k, int from, int many, int when) { const Shape &s = shapes[kinds[k].shape]; runs.push_back({ s.from, s.count, kinds[k].paint, from, many, when }); }
  void sort_clear() {   // the furthest first: two rounds of a radix sort, 12 of the 24 bits each
    std::array<uint32_t, 4096> low{}, high{}; uint32_t l = 0, h = 0; clear2.resize(clear.size());
    for (const Deep &d : clear) { low[d.key & 4095]++; high[d.key >> 12]++; }
    for (int i = 0; i < 4096; i++) { l += std::exchange(low[i], l); h += std::exchange(high[i], h); }
    for (const Deep &d : clear) clear2[low[d.key & 4095]++] = d;
    for (const Deep &d : clear2) clear[high[d.key >> 12]++] = d;
  }

public:
  Vec3 eye{ 0, 0, 5 }, target; std::vector<Corner> corners; std::vector<uint32_t> tris; std::vector<Shape> shapes; std::unique_ptr<Row[]> drawn; std::vector<Run> runs;

  int mesh(int shape, int paint) { return thing(kind_of(shape, paint)); }
  int group() { return thing(-1); }
  void put(int into, int id) { parent[id] = into; stale[id] = 1; unsorted = grouped = true; }
  void place(int id, Vec3 p) { pos[id] = p; stale[id] = 1; }
  void turn(int id, float x, float y, float z) {
    float c1 = std::cos(x / 2), c2 = std::cos(y / 2), c3 = std::cos(z / 2), s1 = std::sin(x / 2), s2 = std::sin(y / 2), s3 = std::sin(z / 2);
    spin[id] = { s1 * c2 * c3 + c1 * s2 * s3, c1 * s2 * c3 - s1 * c2 * s3, c1 * c2 * s3 + s1 * s2 * c3, c1 * c2 * c3 - s1 * s2 * s3 }; stale[id] = 1;
  }
  int paint(Vec3 color, float solid) { paints.push_back({ color, solid }); return (int)paints.size() - 1; }

  int box(Vec3 s) {
    static constexpr Vec3 side[6][3] = { { { 0, 0, -1 }, { 0, -1, 0 }, { 1, 0, 0 } }, { { 0, 0, 1 }, { 0, -1, 0 }, { -1, 0, 0 } }, { { 1, 0, 0 }, { 0, 0, 1 }, { 0, 1, 0 } }, { { 1, 0, 0 }, { 0, 0, -1 }, { 0, -1, 0 } }, { { 1, 0, 0 }, { 0, -1, 0 }, { 0, 0, 1 } }, { { -1, 0, 0 }, { 0, -1, 0 }, { 0, 0, -1 } } };
    size_t first = corners.size(), from = tris.size();
    for (auto [u, v, n] : side) {
      int at = (int)corners.size();
      for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) { Vec3 q = u * (x - 0.5f) + v * (y - 0.5f) + n * 0.5f; corner({ q.x * s.x, q.y * s.y, q.z * s.z }, n, x, 1 - y); }
      sheet(at, 1, 1);
    }
    return shape(first, from);
  }
  int sphere(float r, int across, int up) {
    size_t first = corners.size(), from = tris.size(); constexpr float pi = std::numbers::pi_v<float>; int row = across + 1;
    for (int y = 0; y <= up; y++) {
      float v = (float)y / up, st = std::sin(v * pi), ct = std::cos(v * pi), shift = y == 0 ? 0.5f / across : y == up ? -0.5f / across : 0;
      for (int x = 0; x <= across; x++) { float u = (float)x / across, a = u * pi * 2; Vec3 n{ -std::cos(a) * st, ct, std::sin(a) * st }; corner(n * r, n, u + shift, 1 - v); }
    }
    for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) {
      int b = (int)first + x + row * y, a = b + 1, c = b + row, d = c + 1;
      if (y != 0) tri(a, b, d);
      if (y != up - 1) tri(b, c, d);
    }
    return shape(first, from);
  }
  int torus_knot(float radius, float tube, int along, int around, int p, int q) {
    size_t first = corners.size(), from = tris.size(); float k = (float)q / p; constexpr float pi = std::numbers::pi_v<float>;
    auto knot = [&](float u) { float c = 2 + std::cos(k * u); return Vec3{ radius * c * 0.5f * std::cos(u), radius * c * std::sin(u) * 0.5f, radius * std::sin(k * u) * 0.5f }; };
    for (int i = 0; i <= along; i++) {
      float u = (float)i / along * p * pi * 2; Vec3 here = knot(u), there = knot(u + 0.01f), t = there - here, b = cross(t, there + here), nb = unit(b), nn = unit(cross(b, t));
      for (int j = 0; j <= around; j++) { float v = (float)j / around * pi * 2; Vec3 c = here + (nn * (-tube * std::cos(v)) + nb * (tube * std::sin(v))); corner(c, unit(c - here), (float)i / along, (float)j / around); }
    }
    sheet((int)first, around, along); return shape(first, from);
  }

  void prepare() {
    if (unsorted) arrange();
    aim(); runs.clear(); clear.clear(); out = 0;
    int n = (int)parent.size(), solid = 0;
    if (room < 2 * (size_t)n) { room = 2 * (size_t)n; drawn.reset(); drawn = std::make_unique_for_overwrite<Row[]>(room); clear.reserve(n); }
    // every kind has a part of the list to itself, as long as if all its things were in view
    std::fill(counts.begin(), counts.end(), 0);
    for (int k : kind) if (k >= 0) counts[k]++;
    for (size_t k = 0; k < kinds.size(); k++) { starts[k] = solid; if (paints[kinds[k].paint].solid >= 1) solid += counts[k]; counts[k] = 0; }
    // (everything under a name of its own: the compiler can't know that writing to one list doesn't change where the others are)
    const int *__restrict ord = grouped ? order.data() : nullptr, *__restrict par = parent.data(), *__restrict knd = kind.data(), *__restrict sta = starts.data(); int *__restrict cnt = counts.data(); const Quat *__restrict spn = spin.data();
    uint8_t *__restrict see = seen.data(), *__restrict old = stale.data(); const uint8_t *__restrict shw = shown.data(); Mat *__restrict mat = matrix.data(); const Vec3 *__restrict ps = pos.data(), *__restrict sz = size.data(), *__restrict tn = tint.data();
    Row *__restrict rows = drawn.get(); const auto pl = planes; const Vec3 back{ view[2], view[6], view[10] }; const float back_d = view[14], reach = 1 / far; int gone = 0;
    for (int j = 0; j < n; j++) {
      int i = ord ? ord[j] : j, up = par[i], k = knd[i]; bool on = shw[i] && (up < 0 || see[up]); Mat m; see[i] = on;
      if (old[i] || (up >= 0 && old[up])) { m = Mat(ps[i], spn[i], sz[i]); if (up >= 0) m = mat[up] * m; mat[i] = m; old[i] = 1; } else m = mat[i];
      if (k < 0 || !on) continue;
      const Shape &s = shapes[kinds[k].shape]; Vec3 c = m * s.mid; float r = s.r * m.grows();
      if (std::any_of(pl.begin(), pl.end(), [&](const Plane &p) { return dot(p.n, c) + p.d < -r; })) { gone++; continue; }
      if (paints[kinds[k].paint].solid < 1) { float deep = -(dot(back, m.p) + back_d); clear.push_back({ (uint32_t)((1 - std::clamp(deep * reach, 0.0f, 1.0f)) * 16777215.0f), i }); continue; }
      rows[sta[k] + cnt[k]++] = { m, tn[i], 0 };
    }
    out = gone; std::fill(stale.begin(), stale.end(), 0);
    for (size_t k = 0; k < kinds.size(); k++) if (counts[k]) run((int)k, starts[k], counts[k], 1);
    if (!clear.empty()) {
      sort_clear(); int was = -1, start = solid, m = (int)clear.size();
      for (int j = 0; j < m; j++) { int i = clear[j].id, k = kind[i]; drawn[solid + j] = { matrix[i], tint[i], 0 }; if (k != was) { if (was >= 0) run(was, start, solid + j - start, 2); was = k; start = solid + j; } }
      run(was, start, solid + m - start, 2);
    }
  }

  Hit ray(Vec3 from, Vec3 along) const {
    Vec3 d = unit(along); Hit best;
    for (int i = 0; i < (int)parent.size(); i++) {
      int k = kind[i]; if (k < 0 || !seen[i]) continue;
      const Shape &s = shapes[kinds[k].shape]; const Mat &m = matrix[i]; Vec3 to = m * s.mid - from; float r = s.r * m.grows(), r2 = r * r, t = dot(to, d), t2 = dot(to, to);
      if (t2 - t * t > r2 * 1.000001f || (t < 0 && t2 > r2)) continue;
      Vec3 bc = cross(m.b, m.c), ca = cross(m.c, m.a), ab = cross(m.a, m.b); float det = dot(m.a, bc); if (det == 0) continue;
      Vec3 q = from - m.p, o{ dot(q, bc) / det, dot(q, ca) / det, dot(q, ab) / det }, e{ dot(d, bc) / det, dot(d, ca) / det, dot(d, ab) / det };
      float near = best.far; const uint32_t *ts = tris.data() + s.from; const Corner *cs = corners.data();
      for (int f = 0; f < s.count; f += 3) {
        Vec3 v0 = cs[ts[f]].at, e1 = cs[ts[f + 1]].at - v0, e2 = cs[ts[f + 2]].at - v0, h = cross(e, e2); float g = dot(e1, h); if (g <= 0) continue;
        Vec3 z = o - v0; float u = dot(z, h) / g; if (u < 0 || u > 1) continue;
        Vec3 y = cross(z, e1); float v = dot(e, y) / g; if (v < 0 || u + v > 1) continue;
        float l = dot(e2, y) / g; if (l > 0 && l < near) near = l;
      }
      if (near < best.far) best = { i, near, from + d * near };
    }
    return best;
  }
  Hit pick(float x, float y) const { Vec3 r{ view[0], view[4], view[8] }, u{ view[1], view[5], view[9] }, f{ -view[2], -view[6], -view[10] }; return ray(eye, f + (r * (x / proj[0]) + u * (y / proj[5]))); }
};

static std::unique_ptr<World> w; static int n = 50000; static double found;
static void rows(float solid) {
  w.reset(); w = std::make_unique<World>(); int b = w->box({ 1, 1, 1 }), p = w->paint({ 1, 1, 1 }, solid);
  for (int i = 0; i < n; i++) w->place(w->mesh(b, p), { i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f });
  w->eye = { 0, 0, 120 };
}
static void turn_frame(float time) { for (int i = 0; i < n; i++) w->turn(i, time + i, time * 0.5f, 0); w->prepare(); }
static void wave_start() {
  w = std::make_unique<World>(); std::array s{ w->box({ 1, 1, 1 }), w->sphere(0.5f, 16, 8), w->box({ 0.5f, 2, 0.5f }), w->sphere(0.7f, 8, 6) }; int p = w->paint({ 1, 1, 1 }, 1);
  for (int i = 0; i < n; i++) w->mesh(s[i % 4], p);
  w->eye = { 0, 40, 90 };
}
static void wave_frame(float time) {
  for (int i = 0; i < n; i++) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f, far = std::sqrt(x * x + z * z); w->place(i, { x, std::sin(far * 0.35f - time * 2) * 1.6f, z }); }
  w->prepare();
}
static void groups_start() {
  w = std::make_unique<World>(); int b = w->box({ 1, 1, 1 }), p = w->paint({ 1, 1, 1 }, 1), g = 0;
  for (int i = 0; i < n; i++) {
    if (i % 50 == 0) { g = w->group(); w->place(g, { i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f }); }
    else { int id = w->mesh(b, p); w->place(id, { i % 7 - 3.0f, i % 5 - 2.0f, i % 3 - 1.0f }); w->put(g, id); }
  }
  w->eye = { 0, 0, 120 };
}
static void groups_frame(float time) { for (int i = 0; i < n; i += 50) w->turn(i, time + i, time * 0.5f, 0); w->prepare(); }
static void look_frame(float time) { w->eye = { std::sin(time) * 120, 20, std::cos(time) * 120 }; w->prepare(); }
static void shapes_frame(float) { w.reset(); w = std::make_unique<World>(); w->torus_knot(1, 0.3f, 1024, 64, 2, 3); w->sphere(1, 256, 128); }
static void pick_start() {
  w = std::make_unique<World>(); int k = w->torus_knot(0.6f, 0.2f, 64, 8, 2, 3), p = w->paint({ 1, 1, 1 }, 1);
  for (int i = 0; i < 1000; i++) { int id = w->mesh(k, p); w->place(id, { i % 10 * 2 - 9.0f, i / 10 % 10 * 2 - 9.0f, -(i / 100) * 2.0f }); w->turn(id, i, i * 0.5f, 0); }
  w->eye = { 0, 0, 25 }; w->prepare();
}
static void pick_frame(float) { found = 0; for (int i = 0; i < 100; i++) { Hit h = w->pick((i % 10 - 4.5f) * 0.12f, (i / 10 - 4.5f) * 0.15f); if (h.thing >= 0) found += h.thing + h.far; } }

static double drawn() {
  double s = 0;
  for (const Run &r : w->runs) for (int j = 0; j < r.many; j++) { std::array<float, 16> f; std::memcpy(&f, &w->drawn[r.from + j], 64); double t = 0; for (int k = 0; k < 16; k++) t += f[k] * (k + 1); s += t * (1 + j % 7); }
  return s;
}
static double corners() { double s = 0; for (const Corner &c : w->corners) s += c.at.x + 2 * c.at.y + 3 * c.at.z + 4 * c.out.x + 5 * c.out.y + 6 * c.out.z + 7 * c.u + 8 * c.v; for (uint32_t t : w->tris) s += t % 1000; return s + w->shapes[0].r; }

int main(int argc, char **argv) {
  struct Work { std::string_view name; void (*start)(); void (*frame)(float); double (*answer)(); int share; };
  static const Work work[] = { { "turn", [] { rows(1); }, turn_frame, drawn, 1 }, { "wave", wave_start, wave_frame, drawn, 1 }, { "groups", groups_start, groups_frame, drawn, 1 }, { "look", [] { rows(1); w->prepare(); }, look_frame, drawn, 1 },
    { "glass", [] { rows(0.5f); w->prepare(); }, look_frame, drawn, 1 }, { "make", [] {}, [](float) { rows(1); w->prepare(); }, drawn, 5 }, { "shapes", [] {}, shapes_frame, corners, 5 }, { "pick", pick_start, pick_frame, [] { return found; }, 5 } };
  if (argc > 1) n = std::atoi(argv[1]);
  int frames = argc > 2 ? std::atoi(argv[2]) : 200;
  for (const Work &k : work) {
    if (argc > 3 && k.name != argv[3]) continue;
    std::vector<double> ms; k.start(); float time = 0;
    for (int f = 0; f < std::min(frames, frames / k.share + 1); f++) { time += 0.016f; auto t = std::chrono::steady_clock::now(); k.frame(time); ms.push_back(std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count()); }
    std::sort(ms.begin(), ms.end()); std::printf("%s %.4f %.4f %.7g\n", k.name.data(), ms[0], ms[ms.size() / 2], k.answer());
  }
}
