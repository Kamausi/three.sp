// The eight kinds of work of bench/ with raylib 6.0. It has no scene that keeps things: a program works out a matrix for each with raymath and
// hands them all to DrawMeshInstanced, as its example shaders_mesh_instancing does. The graphics card behind it does nothing, so this is only raylib's
// own work and the program's. It doesn't look what's in view, and doesn't sort what's see-through: `look` is what it takes to hand everything over again.
// `shapes` is missing: the shapes that it makes end at 65,535 corners. Its knot is another one, but as large as ours: 1,024 triangles, 1.1 from the middle to
// the furthest corner, and the same surface to one percent.
//   ./raybench things frames kind
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define GRAPHICS_API_OPENGL_33
#include "raylib.h"
#include "raymath.h"
#include "rlgl.h"
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static int cmp(const void *a, const void *b) { double x = *(double *)a, y = *(double *)b; return (x > y) - (x < y); }
static long nothing(void) { return 0; }
static void number(int n, unsigned *out) { static unsigned k; for (int i = 0; i < n; i++) out[i] = ++k; }
static void yes(unsigned a, unsigned b, int *out) { (void)a; (void)b; *out = 1; }
static const unsigned char *text(unsigned a) { (void)a; return (const unsigned char *)"4.6"; }
static void *loader(const char *name) {
  if (!strcmp(name, "glGetString") || !strcmp(name, "glGetStringi")) return (void *)text;
  if (!strncmp(name, "glGen", 5) && strcmp(name, "glGenerateMipmap")) return (void *)number;
  if (!strcmp(name, "glGetShaderiv") || !strcmp(name, "glGetProgramiv")) return (void *)yes;
  return (void *)nothing;
}
static Matrix turned(float a, float b, Vector3 p) { return MatrixMultiply(MatrixRotateXYZ((Vector3){ a, b, 0 }), MatrixTranslate(p.x, p.y, p.z)); }
static Vector3 at(int i) { return (Vector3){ i % 100 * 2 - 100, i / 100 % 50 * 2 - 50, -(i / 5000) * 2 }; }
static Material paint(void) { static int locs[RL_MAX_SHADER_LOCATIONS]; static MaterialMap maps[12]; for (int i = 0; i < RL_MAX_SHADER_LOCATIONS; i++) locs[i] = i; Material m = { 0 }; m.shader.id = 1; m.shader.locs = locs; m.maps = maps; maps[0].color = WHITE; return m; }
static double sum(Matrix *m, int n) { double s = 0; for (int i = 0; i < n; i++) s += m[i].m0 * 0.1 + m[i].m12 + m[i].m13 + m[i].m14; return s; }
int main(int c, char **v) {
  int n = c > 1 ? atoi(v[1]) : 50000, frames = c > 2 ? atoi(v[2]) : 60; const char *kind = c > 3 ? v[3] : "turn"; SetTraceLogLevel(LOG_NONE); rlLoadExtensions((void *)loader); rlglInit(300, 200);
  int few = !strcmp(kind, "make") || !strcmp(kind, "shapes") || !strcmp(kind, "pick"), all = few ? frames / 5 + 1 : frames; double *ms = malloc(all * sizeof(double)), t = 0, answer = 0;
  Material m = paint(); Mesh shapes[4] = { GenMeshCube(1, 1, 1), GenMeshSphere(0.5, 8, 16), GenMeshCube(0.5, 2, 0.5), GenMeshSphere(0.7, 6, 8) }; int lots = n / 4 + 1;
  Matrix *w = malloc(n * sizeof(Matrix)), *part[4], *inside = malloc(n * sizeof(Matrix)); for (int k = 0; k < 4; k++) part[k] = malloc(lots * sizeof(Matrix));
  for (int i = 0; i < n; i++) { Vector3 p = at(i); w[i] = MatrixTranslate(p.x, p.y, p.z); inside[i] = MatrixTranslate(i % 7 - 3, i % 5 - 2, i % 3 - 1); }
  Mesh knot = { 0 }; Matrix *knots = NULL;
  if (!strcmp(kind, "pick")) { knot = GenMeshKnot(3, 1, 64, 8); knots = malloc(1000 * sizeof(Matrix)); for (int i = 0; i < 1000; i++) knots[i] = turned(i, i * 0.5f, (Vector3){ i % 10 * 2 - 9, i / 10 % 10 * 2 - 9, -(i / 100) * 2 }); }
  for (int f = 0; f < all; f++) {
    t += 0.016; double a = now();
    if (!strcmp(kind, "turn")) { for (int i = 0; i < n; i++) w[i] = turned(t + i, t * 0.5, at(i)); DrawMeshInstanced(shapes[0], m, w, n); }
    else if (!strcmp(kind, "wave")) { for (int i = 0; i < n; i++) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f; part[i & 3][i >> 2] = MatrixTranslate(x, sinf(sqrtf(x * x + z * z) * 0.35f - t * 2) * 1.6f, z); } for (int k = 0; k < 4; k++) DrawMeshInstanced(shapes[k], m, part[k], n / 4); }
    else if (!strcmp(kind, "groups")) { int k = 0; for (int g = 0; g < n / 50; g++) { Matrix o = turned(t + 50 * g, t * 0.5, at(50 * g)); for (int j = 1; j < 50; j++) w[k++] = MatrixMultiply(inside[50 * g + j], o); } DrawMeshInstanced(shapes[0], m, w, k); }
    else if (!strcmp(kind, "look")) DrawMeshInstanced(shapes[0], m, w, n);
    else if (!strcmp(kind, "make")) { Mesh cube = GenMeshCube(1, 1, 1); Matrix *x = malloc(n * sizeof(Matrix)); for (int i = 0; i < n; i++) { Vector3 p = at(i); x[i] = MatrixTranslate(p.x, p.y, p.z); } DrawMeshInstanced(cube, m, x, n); answer = sum(x, n); free(x); UnloadMesh(cube); }
    else if (!strcmp(kind, "pick")) {
      answer = 0; float h = tanf(25 * DEG2RAD);
      for (int r = 0; r < 100; r++) {
        Ray ray = { { 0, 0, 25 }, Vector3Normalize((Vector3){ (r % 10 - 4.5f) * 0.12f * h * 1.5f, (r / 10 - 4.5f) * 0.15f * h, -1 }) }; float best = 1e30f; int who = -1;
        for (int i = 0; i < 1000; i++) { Vector3 p = { knots[i].m12, knots[i].m13, knots[i].m14 }; RayCollision s = GetRayCollisionSphere(ray, p, 1.1f); if (!s.hit || s.distance > best) continue; RayCollision q = GetRayCollisionMesh(ray, knot, knots[i]); if (q.hit && q.distance < best) { best = q.distance; who = i; } }
        if (who >= 0) answer += who + best;
      }
    } else { printf("raylib doesn't do %s\n", kind); return 1; }
    ms[f] = now() - a;
  }
  if (!few) answer = sum(w, n); qsort(ms, all, sizeof(double), cmp); printf("%s %.4f %.4f %.7g\n", kind, ms[0], ms[all / 2], answer); return 0;
}
