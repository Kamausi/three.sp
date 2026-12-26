// Eight kinds of work for a 3D library, in C. Every program here does the same, and prints for each kind: its name, milliseconds
// (the best frame, and the one in the middle), and what came out.
#include "scene.h"
#include <time.h>

static World *w = NULL; static int n = 50000;

// boxes in rows, seen from the front
static void rows(float solid) {
  if (w) done(w);
  w = world(); int b = box(w, 1, 1, 1), p = paint(w, v3(1, 1, 1), solid);
  for (int i = 0; i < n; i++) place(w, mesh(w, b, p), i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f);
  w->eye = v3(0, 0, 120);
}

// 1. everything turns
static void turn_start(void) { rows(1); }
static void turn_frame(float time) { for (int i = 0; i < n; i++) turn(w, i, time + i, time * 0.5f, 0); prepare(w); }

// 2. everything moves, and there are four shapes, mixed
static void wave_start(void) {
  w = world(); int s[4] = { box(w, 1, 1, 1), sphere(w, 0.5f, 16, 8), box(w, 0.5f, 2, 0.5f), sphere(w, 0.7f, 8, 6) }, p = paint(w, v3(1, 1, 1), 1);
  for (int i = 0; i < n; i++) mesh(w, s[i % 4], p);
  w->eye = v3(0, 40, 90);
}
static void wave_frame(float time) {
  for (int i = 0; i < n; i++) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f, far = sqrtf(x * x + z * z); place(w, i, x, sinf(far * 0.35f - time * 2) * 1.6f, z); }
  prepare(w);
}

// 3. groups turn, with 49 things in each
static void groups_start(void) {
  w = world(); int b = box(w, 1, 1, 1), p = paint(w, v3(1, 1, 1), 1), g = 0;
  for (int i = 0; i < n; i++) {
    if (i % 50 == 0) { g = group(w); place(w, g, i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f); }
    else { int id = mesh(w, b, p); place(w, id, i % 7 - 3, i % 5 - 2, i % 3 - 1); put(w, g, id); }
  }
  w->eye = v3(0, 0, 120);
}
static void groups_frame(float time) { for (int i = 0; i < n; i += 50) turn(w, i, time + i, time * 0.5f, 0); prepare(w); }

// 4. nothing moves but the camera
static void look_start(void) { rows(1); prepare(w); }
static void look_frame(float time) { w->eye = v3(sinf(time) * 120, 20, cosf(time) * 120); prepare(w); }

// 5. the same, with see-through things: the furthest have to be drawn first
static void glass_start(void) { rows(0.5f); prepare(w); }

// 6. a new scene with that many things in it
static void none(void) {}
static void make_frame(float time) { (void)time; rows(1); prepare(w); }

// 7. shapes with many corners
static void shapes_frame(float time) { (void)time; done(w); w = world(); torus_knot(w, 1, 0.3f, 1024, 64, 2, 3); sphere(w, 1, 256, 128); }

// 8. what's under the finger, at 100 places, among 1,000 things of 1,024 triangles
static double found;
static void pick_start(void) {
  w = world(); int k = torus_knot(w, 0.6f, 0.2f, 64, 8, 2, 3), p = paint(w, v3(1, 1, 1), 1);
  for (int i = 0; i < 1000; i++) { int id = mesh(w, k, p); place(w, id, i % 10 * 2 - 9, i / 10 % 10 * 2 - 9, -(i / 100) * 2); turn(w, id, i, i * 0.5f, 0); }
  w->eye = v3(0, 0, 25); prepare(w);
}
static void pick_frame(float time) { (void)time; found = 0; for (int i = 0; i < 100; i++) { Hit h = pick(w, (i % 10 - 4.5f) * 0.12f, (i / 10 - 4.5f) * 0.15f); if (h.thing >= 0) found += h.thing + h.far; } }

// everything the graphics card would get, in the order it would get it
static double drawn(void) {
  double s = 0;
  for (int r = 0; r < w->nruns; r++) for (int j = 0; j < w->runs[r].many; j++) {
    const float *f = (const float *)&w->drawn[w->runs[r].from + j]; double t = 0; for (int k = 0; k < 16; k++) t += f[k] * (k + 1);
    s += t * (1 + j % 7);
  }
  return s;
}
static double corners(void) { double s = 0; for (int i = 0; i < w->ncorners; i++) { Corner c = w->corners[i]; s += c.at.x + 2 * c.at.y + 3 * c.at.z + 4 * c.out.x + 5 * c.out.y + 6 * c.out.z + 7 * c.u + 8 * c.v; } for (int i = 0; i < w->ntris; i++) s += w->tris[i] % 1000; return s + w->shapes[0].r; }
static double hits(void) { return found; }

static const struct { const char *name; void (*start)(void), (*frame)(float); double (*answer)(void); int share; } work[] = {
  { "turn", turn_start, turn_frame, drawn, 1 }, { "wave", wave_start, wave_frame, drawn, 1 }, { "groups", groups_start, groups_frame, drawn, 1 }, { "look", look_start, look_frame, drawn, 1 },
  { "glass", glass_start, look_frame, drawn, 1 }, { "make", none, make_frame, drawn, 5 }, { "shapes", none, shapes_frame, corners, 5 }, { "pick", pick_start, pick_frame, hits, 5 } };

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec * 1e-6; }
static int less(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return x < y ? -1 : x > y; }
int main(int argc, char **argv) {
  if (argc > 1) n = atoi(argv[1]);
  int frames = argc > 2 ? atoi(argv[2]) : 200; double *ms = malloc(frames * sizeof *ms);
  for (unsigned k = 0; k < sizeof work / sizeof *work; k++) {
    if (argc > 3 && strcmp(argv[3], work[k].name)) continue;
    int many = frames / work[k].share + 1; if (many > frames) many = frames;
    work[k].start(); float time = 0;
    for (int f = 0; f < many; f++) { time += 0.016f; double t = now(); work[k].frame(time); ms[f] = now() - t; }
    qsort(ms, many, sizeof *ms, less); printf("%s %.4f %.4f %.7g\n", work[k].name, ms[0], ms[many / 2], work[k].answer());
  }
}
