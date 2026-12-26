// The same eight kinds of work as bench.c, in Objective-C: a scene is an object, and everything that's done to it is a message.
// What's inside the methods is C, as it is in Objective-C (scene.h).
#include "scene.h"
#include <objc/runtime.h>
#include <time.h>

__attribute__((objc_root_class)) @interface Scene { Class isa; World *w; }
+ (instancetype)new;
- (void)free;
- (World *)world;
- (void)eyeX:(float)x y:(float)y z:(float)z;
- (int)boxWide:(float)wide high:(float)high deep:(float)deep;
- (int)sphere:(float)r across:(int)across up:(int)up;
- (int)torusKnot:(float)radius tube:(float)tube along:(int)along around:(int)around p:(int)p q:(int)q;
- (int)paint:(V3)color solid:(float)solid;
- (int)meshOf:(int)shape paint:(int)paint;
- (int)group;
- (void)put:(int)thing into:(int)group;
- (void)place:(int)thing x:(float)x y:(float)y z:(float)z;
- (void)turn:(int)thing x:(float)x y:(float)y z:(float)z;
- (void)prepare;
- (Hit)pickX:(float)x y:(float)y;
@end

@implementation Scene
+ (instancetype)new { Scene *s = class_createInstance(self, 0); s->w = world(); return s; }
- (void)free { done(w); object_dispose((id)self); }
- (World *)world { return w; }
- (void)eyeX:(float)x y:(float)y z:(float)z { w->eye = v3(x, y, z); }
- (int)boxWide:(float)wide high:(float)high deep:(float)deep { return box(w, wide, high, deep); }
- (int)sphere:(float)r across:(int)across up:(int)up { return sphere(w, r, across, up); }
- (int)torusKnot:(float)radius tube:(float)tube along:(int)along around:(int)around p:(int)p q:(int)q { return torus_knot(w, radius, tube, along, around, p, q); }
- (int)paint:(V3)color solid:(float)solid { return paint(w, color, solid); }
- (int)meshOf:(int)shape paint:(int)paint { return mesh(w, shape, paint); }
- (int)group { return group(w); }
- (void)put:(int)thing into:(int)into { put(w, into, thing); }
- (void)place:(int)thing x:(float)x y:(float)y z:(float)z { place(w, thing, x, y, z); }
- (void)turn:(int)thing x:(float)x y:(float)y z:(float)z { turn(w, thing, x, y, z); }
- (void)prepare { prepare(w); }
- (Hit)pickX:(float)x y:(float)y { return pick(w, x, y); }
@end

static Scene *s = nil; static int n = 50000; static double found;
static void anew(void) { if (s) [s free]; s = [Scene new]; }
static void rows(float solid) {
  anew(); int b = [s boxWide:1 high:1 deep:1], p = [s paint:v3(1, 1, 1) solid:solid];
  for (int i = 0; i < n; i++) [s place:[s meshOf:b paint:p] x:i % 100 * 2.0f - 100 y:i / 100 % 50 * 2.0f - 50 z:-(i / 5000) * 2.0f];
  [s eyeX:0 y:0 z:120];
}
static void none(void) {}
static void turn_start(void) { rows(1); }
static void turn_frame(float time) { for (int i = 0; i < n; i++) [s turn:i x:time + i y:time * 0.5f z:0]; [s prepare]; }
static void wave_start(void) {
  anew(); int k[4] = { [s boxWide:1 high:1 deep:1], [s sphere:0.5f across:16 up:8], [s boxWide:0.5f high:2 deep:0.5f], [s sphere:0.7f across:8 up:6] }, p = [s paint:v3(1, 1, 1) solid:1];
  for (int i = 0; i < n; i++) [s meshOf:k[i % 4] paint:p];
  [s eyeX:0 y:40 z:90];
}
static void wave_frame(float time) {
  for (int i = 0; i < n; i++) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f, far = sqrtf(x * x + z * z); [s place:i x:x y:sinf(far * 0.35f - time * 2) * 1.6f z:z]; }
  [s prepare];
}
static void groups_start(void) {
  anew(); int b = [s boxWide:1 high:1 deep:1], p = [s paint:v3(1, 1, 1) solid:1], g = 0;
  for (int i = 0; i < n; i++) {
    if (i % 50 == 0) { g = [s group]; [s place:g x:i % 100 * 2.0f - 100 y:i / 100 % 50 * 2.0f - 50 z:-(i / 5000) * 2.0f]; }
    else { int it = [s meshOf:b paint:p]; [s place:it x:i % 7 - 3 y:i % 5 - 2 z:i % 3 - 1]; [s put:it into:g]; }
  }
  [s eyeX:0 y:0 z:120];
}
static void groups_frame(float time) { for (int i = 0; i < n; i += 50) [s turn:i x:time + i y:time * 0.5f z:0]; [s prepare]; }
static void look_start(void) { rows(1); [s prepare]; }
static void glass_start(void) { rows(0.5f); [s prepare]; }
static void look_frame(float time) { [s eyeX:sinf(time) * 120 y:20 z:cosf(time) * 120]; [s prepare]; }
static void make_frame(float time) { (void)time; rows(1); [s prepare]; }
static void shapes_frame(float time) { (void)time; anew(); [s torusKnot:1 tube:0.3f along:1024 around:64 p:2 q:3]; [s sphere:1 across:256 up:128]; }
static void pick_start(void) {
  anew(); int k = [s torusKnot:0.6f tube:0.2f along:64 around:8 p:2 q:3], p = [s paint:v3(1, 1, 1) solid:1];
  for (int i = 0; i < 1000; i++) { int it = [s meshOf:k paint:p]; [s place:it x:i % 10 * 2 - 9 y:i / 10 % 10 * 2 - 9 z:-(i / 100) * 2]; [s turn:it x:i y:i * 0.5f z:0]; }
  [s eyeX:0 y:0 z:25]; [s prepare];
}
static void pick_frame(float time) { (void)time; found = 0; for (int i = 0; i < 100; i++) { Hit h = [s pickX:(i % 10 - 4.5f) * 0.12f y:(i / 10 - 4.5f) * 0.15f]; if (h.thing >= 0) found += h.thing + h.far; } }

static double drawn(void) {
  double t = 0; World *w = [s world];
  for (int r = 0; r < w->nruns; r++) for (int j = 0; j < w->runs[r].many; j++) { const float *f = (const float *)&w->drawn[w->runs[r].from + j]; double x = 0; for (int k = 0; k < 16; k++) x += f[k] * (k + 1); t += x * (1 + j % 7); }
  return t;
}
static double corners(void) { World *w = [s world]; double t = 0; for (int i = 0; i < w->ncorners; i++) { Corner c = w->corners[i]; t += c.at.x + 2 * c.at.y + 3 * c.at.z + 4 * c.out.x + 5 * c.out.y + 6 * c.out.z + 7 * c.u + 8 * c.v; } for (int i = 0; i < w->ntris; i++) t += w->tris[i] % 1000; return t + w->shapes[0].r; }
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
