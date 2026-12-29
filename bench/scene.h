// The part of three.spr that this test needs, in C: things in groups, what's in view, sorted by kind for the graphics card, shapes, and
// what's under the finger. Written to be fast: numbers of 32 bits, one pass over everything, nothing worked out that didn't change.
#define _GNU_SOURCE        // sincosf
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, z; } V3;
typedef struct { float x, y, z, w; } Quat;
typedef struct { V3 a, b, c, p; } Mat;                       // three columns, then the place
typedef struct { Mat m; V3 tint; float none; } Row;          // what the graphics card gets for one thing
typedef struct { V3 at, out; float u, v; } Corner;
typedef struct { V3 mid; float r; int from, count; } Shape;
typedef struct { V3 color; float solid; } Paint;
typedef struct { int shape, paint; } Kind;
typedef struct { int first, count, paint, from, many, when; } Run;
typedef struct { uint32_t key; int id; } Deep;
typedef struct { int thing; float far; V3 place; } Hit;

typedef struct {
  int n, room; int *parent, *kind, *order; uint8_t *shown, *seen, *stale; V3 *pos, *size, *tint; Quat *spin; Mat *matrix; int unsorted, grouped;
  int nshapes, npaints, nkinds, ncorners, corner_room, ntris, tri_room; Shape *shapes; Paint *paints; Kind *kinds; Corner *corners; uint32_t *tris;
  V3 eye, target; float angle, near, far, aspect, view[16], proj[16], planes[6][4];
  Row *drawn; int drawn_room, nruns, nclear, out; Run *runs; int *starts, *counts; Deep *clear, *clear2;
} World;

static inline V3 v3(float x, float y, float z) { return (V3){ x, y, z }; }
static inline V3 add(V3 a, V3 b) { return v3(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline V3 sub(V3 a, V3 b) { return v3(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline V3 scale(V3 a, float k) { return v3(a.x * k, a.y * k, a.z * k); }
static inline float dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 cross(V3 a, V3 b) { return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
static inline V3 unit(V3 a) { float d = sqrtf(dot(a, a)); return d == 0 ? a : scale(a, 1 / d); }
static inline float maxf(float a, float b) { return a > b ? a : b; }
static inline float minf(float a, float b) { return a < b ? a : b; }

#define GROW(p, n) ((p) = realloc(p, (size_t)(n) * sizeof *(p)))
static World *world(void) { World *w = calloc(1, sizeof *w); w->eye = v3(0, 0, 5); w->angle = 50; w->near = 0.1f; w->far = 1000; w->aspect = 1.5f; return w; }

static void done(World *w) {
  if (!w) return;
  void *all[] = { w->parent, w->kind, w->order, w->shown, w->seen, w->stale, w->pos, w->size, w->tint, w->spin, w->matrix, w->shapes, w->paints, w->kinds, w->corners, w->tris, w->drawn, w->runs, w->starts, w->counts, w->clear, w->clear2, w };
  for (unsigned i = 0; i < sizeof all / sizeof *all; i++) free(all[i]);
}

// ---- things ----
static int thing(World *w, int kind) {
  if (w->n == w->room) {
    int r = w->room = w->room ? 2 * w->room : 16;
    GROW(w->parent, r); GROW(w->kind, r); GROW(w->order, r); GROW(w->shown, r); GROW(w->seen, r); GROW(w->stale, r); GROW(w->pos, r); GROW(w->size, r); GROW(w->tint, r); GROW(w->spin, r); GROW(w->matrix, r);
  }
  int i = w->n++;
  w->parent[i] = -1; w->kind[i] = kind; w->order[i] = i; w->shown[i] = 1; w->seen[i] = 1; w->stale[i] = 1; w->pos[i] = v3(0, 0, 0); w->size[i] = w->tint[i] = v3(1, 1, 1); w->spin[i] = (Quat){ 0, 0, 0, 1 };
  return i;
}
static int kind_of(World *w, int shape, int paint) {
  for (int k = w->nkinds - 1; k >= 0; k--) if (w->kinds[k].shape == shape && w->kinds[k].paint == paint) return k;
  GROW(w->kinds, w->nkinds + 1); GROW(w->starts, w->nkinds + 1); GROW(w->counts, w->nkinds + 1); w->kinds[w->nkinds] = (Kind){ shape, paint }; return w->nkinds++;
}
static int mesh(World *w, int shape, int paint) { return thing(w, kind_of(w, shape, paint)); }
static int group(World *w) { return thing(w, -1); }
static void put(World *w, int into, int id) { w->parent[id] = into; w->stale[id] = 1; w->unsorted = 1; w->grouped = 1; }
static inline void place(World *w, int id, float x, float y, float z) { w->pos[id] = v3(x, y, z); w->stale[id] = 1; }
static inline void turn(World *w, int id, float x, float y, float z) {
  float c1, c2, c3, s1, s2, s3; sincosf(x / 2, &s1, &c1); sincosf(y / 2, &s2, &c2); sincosf(z / 2, &s3, &c3);
  w->spin[id] = (Quat){ s1 * c2 * c3 + c1 * s2 * s3, c1 * s2 * c3 - s1 * c2 * s3, c1 * c2 * s3 + s1 * s2 * c3, c1 * c2 * c3 - s1 * s2 * s3 }; w->stale[id] = 1;
}
static int paint(World *w, V3 color, float solid) { GROW(w->paints, w->npaints + 1); w->paints[w->npaints] = (Paint){ color, solid }; return w->npaints++; }

// ---- shapes ----
static inline void corner(World *w, V3 at, V3 out, float u, float v) {
  if (w->ncorners == w->corner_room) { w->corner_room = w->corner_room ? 2 * w->corner_room : 64; GROW(w->corners, w->corner_room); }
  w->corners[w->ncorners++] = (Corner){ at, out, u, v };
}
static inline void tri(World *w, uint32_t a, uint32_t b, uint32_t c) {
  if (w->ntris + 3 > w->tri_room) { w->tri_room = w->tri_room ? 2 * w->tri_room : 192; GROW(w->tris, w->tri_room); }
  uint32_t *t = w->tris + w->ntris; t[0] = a; t[1] = b; t[2] = c; w->ntris += 3;
}
static int shape(World *w, int first, int from) {
  V3 lo = v3(INFINITY, INFINITY, INFINITY), hi = v3(-INFINITY, -INFINITY, -INFINITY); float far = 0;
  for (int i = first; i < w->ncorners; i++) { V3 p = w->corners[i].at; lo = v3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z)); hi = v3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z)); }
  V3 c = scale(add(lo, hi), 0.5f);
  for (int i = first; i < w->ncorners; i++) { V3 d = sub(w->corners[i].at, c); far = maxf(far, dot(d, d)); }
  GROW(w->shapes, w->nshapes + 1); w->shapes[w->nshapes] = (Shape){ c, sqrtf(far), from, w->ntris - from }; return w->nshapes++;
}
static void sheet(World *w, int first, int across, int up) {
  int row = across + 1;
  for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) { int a = first + x + row * y; tri(w, a, a + row, a + 1); tri(w, a + row, a + row + 1, a + 1); }
}
static int box(World *w, float wide, float high, float deep) {
  static const float side[6][9] = { { 0, 0, -1, 0, -1, 0, 1, 0, 0 }, { 0, 0, 1, 0, -1, 0, -1, 0, 0 }, { 1, 0, 0, 0, 0, 1, 0, 1, 0 }, { 1, 0, 0, 0, 0, -1, 0, -1, 0 }, { 1, 0, 0, 0, -1, 0, 0, 0, 1 }, { -1, 0, 0, 0, -1, 0, 0, 0, -1 } };
  int first = w->ncorners, from = w->ntris;
  for (int s = 0; s < 6; s++) {
    const float *f = side[s]; int at = w->ncorners;
    for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) { V3 q = add(add(scale(v3(f[0], f[1], f[2]), x - 0.5f), scale(v3(f[3], f[4], f[5]), y - 0.5f)), scale(v3(f[6], f[7], f[8]), 0.5f)); corner(w, v3(q.x * wide, q.y * high, q.z * deep), v3(f[6], f[7], f[8]), x, 1 - y); }
    sheet(w, at, 1, 1);
  }
  return shape(w, first, from);
}
static int sphere(World *w, float r, int across, int up) {
  int first = w->ncorners, from = w->ntris; float pi = (float)M_PI;
  for (int y = 0; y <= up; y++) {
    float v = (float)y / up, st = sinf(v * pi), ct = cosf(v * pi), shift = y == 0 ? 0.5f / across : y == up ? -0.5f / across : 0;
    for (int x = 0; x <= across; x++) { float u = (float)x / across, a = u * pi * 2; V3 n = v3(-cosf(a) * st, ct, sinf(a) * st); corner(w, scale(n, r), n, u + shift, 1 - v); }
  }
  int row = across + 1;
  for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) {
    int b = first + x + row * y, a = b + 1, c = b + row, d = c + 1;
    if (y != 0) tri(w, a, b, d);
    if (y != up - 1) tri(w, b, c, d);
  }
  return shape(w, first, from);
}
static inline V3 knot(float u, float k, float radius) { float c = 2 + cosf(k * u); return v3(radius * c * 0.5f * cosf(u), radius * c * sinf(u) * 0.5f, radius * sinf(k * u) * 0.5f); }
static int torus_knot(World *w, float radius, float tube, int along, int around, int p, int q) {
  int first = w->ncorners, from = w->ntris; float k = (float)q / p, pi = (float)M_PI;
  for (int i = 0; i <= along; i++) {
    float u = (float)i / along * p * pi * 2; V3 here = knot(u, k, radius), there = knot(u + 0.01f, k, radius), t = sub(there, here), b = cross(t, add(there, here)), nb = unit(b), nn = unit(cross(b, t));
    for (int j = 0; j <= around; j++) {
      float v = (float)j / around * pi * 2; V3 c = add(here, add(scale(nn, -tube * cosf(v)), scale(nb, tube * sinf(v))));
      corner(w, c, unit(sub(c, here)), (float)i / along, (float)j / around);
    }
  }
  sheet(w, first, around, along); return shape(w, first, from);
}

// ---- a frame ----
static void times(float *m, const float *a, const float *b) {
  for (int c = 0; c < 4; c++) for (int r = 0; r < 4; r++) m[4 * c + r] = a[r] * b[4 * c] + a[4 + r] * b[4 * c + 1] + a[8 + r] * b[4 * c + 2] + a[12 + r] * b[4 * c + 3];
}
static void aim(World *w) {
  V3 f = unit(sub(w->target, w->eye)), r = unit(cross(f, v3(0, 1, 0))), u = cross(r, f), e = w->eye;
  float v[16] = { r.x, u.x, -f.x, 0, r.y, u.y, -f.y, 0, r.z, u.z, -f.z, 0, -dot(r, e), -dot(u, e), dot(f, e), 1 }, m[16];
  float half = w->angle * (float)M_PI / 360, t = cosf(half) / sinf(half), n = w->near, l = w->far;
  float p[16] = { t / w->aspect, 0, 0, 0, 0, t, 0, 0, 0, 0, -(l + n) / (l - n), -1, 0, 0, -2 * l * n / (l - n), 0 };
  memcpy(w->view, v, sizeof v); memcpy(w->proj, p, sizeof p); times(m, p, v);
  for (int i = 0; i < 6; i++) {
    int k = i / 2; float s = i % 2 ? -1 : 1, x = m[3] + s * m[k], y = m[7] + s * m[4 + k], z = m[11] + s * m[8 + k], d = 1 / sqrtf(x * x + y * y + z * z);
    w->planes[i][0] = x * d; w->planes[i][1] = y * d; w->planes[i][2] = z * d; w->planes[i][3] = (m[15] + s * m[12 + k]) * d;
  }
}
static void arrange(World *w) {      // groups before what's in them
  int n = w->n, most = 0, *deep = malloc(n * sizeof *deep), *starts; for (int i = 0; i < n; i++) deep[i] = -1;
  for (int i = 0; i < n; i++) {
    int d = 0, j; for (j = i; j >= 0 && deep[j] < 0; j = w->parent[j]) d++;
    d += j < 0 ? -1 : deep[j];
    for (j = i; j >= 0 && deep[j] < 0; j = w->parent[j]) deep[j] = d--;
    if (deep[i] > most) most = deep[i];
  }
  starts = calloc(most + 2, sizeof *starts); for (int i = 0; i < n; i++) starts[deep[i] + 1]++; for (int d = 0; d <= most; d++) starts[d + 1] += starts[d];
  for (int i = 0; i < n; i++) w->order[starts[deep[i]]++] = i;
  free(deep); free(starts); w->unsorted = 0;
}
static inline Mat matrix_of(V3 p, Quat q, V3 s) {
  float x = q.x, y = q.y, z = q.z, u = q.w;
  return (Mat){ { (1 - 2 * (y * y + z * z)) * s.x, 2 * (x * y + u * z) * s.x, 2 * (x * z - u * y) * s.x }, { 2 * (x * y - u * z) * s.y, (1 - 2 * (x * x + z * z)) * s.y, 2 * (y * z + u * x) * s.y },
    { 2 * (x * z + u * y) * s.z, 2 * (y * z - u * x) * s.z, (1 - 2 * (x * x + y * y)) * s.z }, p };
}
static inline V3 dir(const Mat *m, V3 v) { return add(add(scale(m->a, v.x), scale(m->b, v.y)), scale(m->c, v.z)); }
static inline Mat within(const Mat *g, Mat m) { return (Mat){ dir(g, m.a), dir(g, m.b), dir(g, m.c), add(dir(g, m.p), g->p) }; }
static void run(World *w, int k, int from, int many, int when) { Shape s = w->shapes[w->kinds[k].shape]; GROW(w->runs, w->nruns + 1); w->runs[w->nruns++] = (Run){ s.from, s.count, w->kinds[k].paint, from, many, when }; }
static void sort_clear(World *w) {    // the furthest first: two rounds of a radix sort, 12 of the 24 bits each (4,096 counters stay in the fastest memory)
  uint32_t low[4096] = { 0 }, high[4096] = { 0 }, l = 0, h = 0; int n = w->nclear; Deep *restrict a = w->clear, *restrict b = w->clear2;
  for (int i = 0; i < n; i++) { low[a[i].key & 4095]++; high[a[i].key >> 12]++; }
  for (int i = 0; i < 4096; i++) { uint32_t c = low[i], d = high[i]; low[i] = l; high[i] = h; l += c; h += d; }
  for (int i = 0; i < n; i++) b[low[a[i].key & 4095]++] = a[i];
  for (int i = 0; i < n; i++) a[high[b[i].key >> 12]++] = b[i];
}
static void prepare(World *w) {
  if (w->unsorted) arrange(w);
  aim(w); w->nruns = w->nclear = w->out = 0;
  int n = w->n, solid = 0;
  if (w->drawn_room < 2 * n) { w->drawn_room = 2 * n; free(w->drawn); w->drawn = aligned_alloc(64, (size_t)w->drawn_room * sizeof(Row)); GROW(w->clear, n); GROW(w->clear2, n); }
  // every kind has a part of the list to itself, as long as if all its things were in view
  for (int k = 0; k < w->nkinds; k++) w->counts[k] = 0;
  for (int i = 0; i < n; i++) if (w->kind[i] >= 0) w->counts[w->kind[i]]++;
  for (int k = 0; k < w->nkinds; k++) { w->starts[k] = solid; if (w->paints[w->kinds[k].paint].solid >= 1) solid += w->counts[k]; w->counts[k] = 0; }
  // (everything under a name of its own: the compiler can't know that writing to one list doesn't change where the others are)
  const int *restrict order = w->grouped ? w->order : NULL, *restrict parent = w->parent, *restrict kind = w->kind; uint8_t *restrict seen = w->seen, *restrict stale = w->stale; const uint8_t *restrict shown = w->shown;
  Mat *restrict matrix = w->matrix; const V3 *restrict pos = w->pos, *restrict size = w->size, *restrict tint = w->tint; const Quat *restrict spin = w->spin; Row *restrict drawn = w->drawn;
  const Shape *restrict shapes = w->shapes; const Paint *restrict paints = w->paints; const Kind *restrict kinds = w->kinds; int *restrict counts = w->counts; const int *restrict starts = w->starts; Deep *restrict clear = w->clear;
  float pl[6][4], v2 = w->view[2], v6 = w->view[6], v10 = w->view[10], v14 = w->view[14], reach = 1 / w->far; memcpy(pl, w->planes, sizeof pl); int out = 0, nclear = 0;
  for (int j = 0; j < n; j++) {
    int i = order ? order[j] : j, up = parent[i], k = kind[i], see = shown[i] && (up < 0 || seen[up]); Mat m; seen[i] = see;
    if (stale[i] || (up >= 0 && stale[up])) { m = matrix_of(pos[i], spin[i], size[i]); if (up >= 0) m = within(&matrix[up], m); matrix[i] = m; stale[i] = 1; } else m = matrix[i];
    if (k < 0 || !see) continue;
    const Shape *s = &shapes[kinds[k].shape]; V3 c = add(dir(&m, s->mid), m.p); float r = s->r * sqrtf(maxf(dot(m.a, m.a), maxf(dot(m.b, m.b), dot(m.c, m.c)))); int in = 1;
    for (int p = 0; p < 6; p++) if (pl[p][0] * c.x + pl[p][1] * c.y + pl[p][2] * c.z + pl[p][3] < -r) { in = 0; break; }
    if (!in) { out++; continue; }
    if (paints[kinds[k].paint].solid < 1) { float deep = -(v2 * m.p.x + v6 * m.p.y + v10 * m.p.z + v14); clear[nclear++] = (Deep){ (uint32_t)((1 - maxf(0, minf(1, deep * reach))) * 16777215.0f), i }; continue; }
    drawn[starts[k] + counts[k]++] = (Row){ m, tint[i], 0 };
  }
  w->out = out; w->nclear = nclear;
  memset(w->stale, 0, n);
  for (int k = 0; k < w->nkinds; k++) if (w->counts[k]) run(w, k, w->starts[k], w->counts[k], 1);
  if (w->nclear) {
    sort_clear(w); int was = -1, start = solid;
    for (int j = 0; j < w->nclear; j++) { int i = w->clear[j].id, k = w->kind[i]; w->drawn[solid + j] = (Row){ w->matrix[i], w->tint[i], 0 }; if (k != was) { if (was >= 0) run(w, was, start, solid + j - start, 2); was = k; start = solid + j; } }
    run(w, was, start, solid + w->nclear - start, 2);
  }
}

// ---- what's under the finger ----
static Hit ray(World *w, V3 from, V3 along) {
  V3 d = unit(along); Hit best = { -1, INFINITY, from };
  for (int i = 0; i < w->n; i++) {
    int k = w->kind[i]; if (k < 0 || !w->seen[i]) continue;
    const Shape *s = &w->shapes[w->kinds[k].shape]; const Mat *m = &w->matrix[i];
    V3 ball = add(dir(m, s->mid), m->p), to = sub(ball, from); float r2 = s->r * s->r * maxf(dot(m->a, m->a), maxf(dot(m->b, m->b), dot(m->c, m->c))), t = dot(to, d), t2 = dot(to, to);
    if (t2 - t * t > r2 * 1.000001f || (t < 0 && t2 > r2)) continue;
    V3 bc = cross(m->b, m->c), ca = cross(m->c, m->a), ab = cross(m->a, m->b); float det = dot(m->a, bc); if (det == 0) continue;
    V3 q = sub(from, m->p), o = v3(dot(q, bc) / det, dot(q, ca) / det, dot(q, ab) / det), e = v3(dot(d, bc) / det, dot(d, ca) / det, dot(d, ab) / det);
    float near = best.far; const uint32_t *ts = w->tris + s->from; const Corner *cs = w->corners;
    for (int f = 0; f < s->count; f += 3) {
      V3 v0 = cs[ts[f]].at, e1 = sub(cs[ts[f + 1]].at, v0), e2 = sub(cs[ts[f + 2]].at, v0), h = cross(e, e2); float g = dot(e1, h); if (g <= 0) continue;
      V3 z = sub(o, v0); float u = dot(z, h) / g; if (u < 0 || u > 1) continue;
      V3 y = cross(z, e1); float v = dot(e, y) / g; if (v < 0 || u + v > 1) continue;
      float l = dot(e2, y) / g; if (l > 0 && l < near) near = l;
    }
    if (near < best.far) best = (Hit){ i, near, add(from, scale(d, near)) };
  }
  return best;
}
static Hit pick(World *w, float x, float y) {
  const float *v = w->view; V3 r = v3(v[0], v[4], v[8]), u = v3(v[1], v[5], v[9]), f = v3(-v[2], -v[6], -v[10]);
  return ray(w, w->eye, add(f, add(scale(r, x / w->proj[0]), scale(u, y / w->proj[5]))));
}
