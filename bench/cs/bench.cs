// The same eight kinds of work as bench.c, in C#: structs in arrays, and the vectors that come with .NET, which use the processor's own. See bench.c for what's what.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

struct Mat {      // three columns, then the place
  public Vector3 A, B, C, P;
  [MethodImpl(MethodImplOptions.AggressiveInlining)]
  public Mat(Vector3 a, Vector3 b, Vector3 c, Vector3 p) { A = a; B = b; C = c; P = p; }
  [MethodImpl(MethodImplOptions.AggressiveInlining)]
  public Mat(Vector3 p, in Quaternion q, Vector3 s) {
    float x = q.X, y = q.Y, z = q.Z, w = q.W;
    A = new Vector3(1 - 2 * (y * y + z * z), 2 * (x * y + w * z), 2 * (x * z - w * y)) * s.X; B = new Vector3(2 * (x * y - w * z), 1 - 2 * (x * x + z * z), 2 * (y * z + w * x)) * s.Y;
    C = new Vector3(2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y)) * s.Z; P = p;
  }
  [MethodImpl(MethodImplOptions.AggressiveInlining)] public readonly Vector3 Dir(Vector3 v) => A * v.X + B * v.Y + C * v.Z;
  [MethodImpl(MethodImplOptions.AggressiveInlining)] public static Mat operator *(in Mat g, in Mat m) => new(g.Dir(m.A), g.Dir(m.B), g.Dir(m.C), g.Dir(m.P) + g.P);
  [MethodImpl(MethodImplOptions.AggressiveInlining)] public readonly float Grows() => MathF.Sqrt(MathF.Max(A.LengthSquared(), MathF.Max(B.LengthSquared(), C.LengthSquared())));
}
struct Row { public Mat M; public Vector3 Tint; public float None; }
struct Corner { public Vector3 At, Out; public float U, V; }
struct Shape { public Vector3 Mid; public float R; public int From, Count; }
struct Paint { public Vector3 Color; public float Solid; }
struct Kind { public int Shape, Paint; }
struct Run { public int First, Count, Paint, From, Many, When; }
struct Deep { public uint Key; public int Id; }
struct Hit { public int Thing; public float Far; public Vector3 Place; }

sealed class World {
  int n; int[] parent = new int[16], kind = new int[16], order = new int[16]; bool[] shown = new bool[16], seen = new bool[16], stale = new bool[16];
  Vector3[] pos = new Vector3[16], size = new Vector3[16], tint = new Vector3[16]; Quaternion[] spin = new Quaternion[16]; Mat[] matrix = new Mat[16];
  readonly List<Paint> paints = []; readonly List<Kind> kinds = []; int[] starts = [], counts = []; Deep[] clear = [], clear2 = []; bool unsorted, grouped;
  readonly float angle = 50, near = 0.1f, far = 1000, aspect = 1.5f; readonly float[] view = new float[16], proj = new float[16]; readonly Vector4[] planes = new Vector4[6]; public int Out;
  public Vector3 Eye = new(0, 0, 5), Target = Vector3.Zero; public readonly List<Corner> Corners = []; public readonly List<uint> Tris = []; public readonly List<Shape> Shapes = []; public Row[] Drawn = []; public readonly List<Run> Runs = [];

  int Thing(int k) {
    if (n == parent.Length) {
      int r = 2 * n; Array.Resize(ref parent, r); Array.Resize(ref kind, r); Array.Resize(ref order, r); Array.Resize(ref shown, r); Array.Resize(ref seen, r); Array.Resize(ref stale, r);
      Array.Resize(ref pos, r); Array.Resize(ref size, r); Array.Resize(ref tint, r); Array.Resize(ref spin, r); Array.Resize(ref matrix, r);
    }
    int i = n++; parent[i] = -1; kind[i] = k; order[i] = i; shown[i] = seen[i] = stale[i] = true; pos[i] = Vector3.Zero; size[i] = tint[i] = Vector3.One; spin[i] = Quaternion.Identity; return i;
  }
  int KindOf(int shape, int paint) {
    for (int k = kinds.Count - 1; k >= 0; k--) if (kinds[k].Shape == shape && kinds[k].Paint == paint) return k;
    kinds.Add(new Kind { Shape = shape, Paint = paint }); starts = new int[kinds.Count]; counts = new int[kinds.Count]; return kinds.Count - 1;
  }
  public int Mesh(int shape, int paint) => Thing(KindOf(shape, paint));
  public int Group() => Thing(-1);
  public void Put(int into, int id) { parent[id] = into; stale[id] = true; unsorted = grouped = true; }
  public void Place(int id, float x, float y, float z) { pos[id] = new Vector3(x, y, z); stale[id] = true; }
  public void Turn(int id, float x, float y, float z) {
    var (s1, c1) = MathF.SinCos(x / 2); var (s2, c2) = MathF.SinCos(y / 2); var (s3, c3) = MathF.SinCos(z / 2);
    spin[id] = new Quaternion(s1 * c2 * c3 + c1 * s2 * s3, c1 * s2 * c3 - s1 * c2 * s3, c1 * c2 * s3 + s1 * s2 * c3, c1 * c2 * c3 - s1 * s2 * s3); stale[id] = true;
  }
  public int Paint(Vector3 color, float solid) { paints.Add(new Paint { Color = color, Solid = solid }); return paints.Count - 1; }

  void Corner(Vector3 at, Vector3 o, float u, float v) => Corners.Add(new Corner { At = at, Out = o, U = u, V = v });
  void Tri(int a, int b, int c) { Tris.Add((uint)a); Tris.Add((uint)b); Tris.Add((uint)c); }
  int Shape(int first, int from) {
    var lo = new Vector3(float.PositiveInfinity); var hi = new Vector3(float.NegativeInfinity); float far = 0; var cs = CollectionsMarshal.AsSpan(Corners)[first..];
    foreach (ref var c in cs) { lo = Vector3.Min(lo, c.At); hi = Vector3.Max(hi, c.At); }
    var mid = (lo + hi) * 0.5f; foreach (ref var c in cs) far = MathF.Max(far, Vector3.DistanceSquared(c.At, mid));
    Shapes.Add(new Shape { Mid = mid, R = MathF.Sqrt(far), From = from, Count = Tris.Count - from }); return Shapes.Count - 1;
  }
  void Sheet(int first, int across, int up) {
    int row = across + 1;
    for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) { int a = first + x + row * y; Tri(a, a + row, a + 1); Tri(a + row, a + row + 1, a + 1); }
  }
  static readonly Vector3[] sides = [new(0, 0, -1), new(0, -1, 0), new(1, 0, 0), new(0, 0, 1), new(0, -1, 0), new(-1, 0, 0), new(1, 0, 0), new(0, 0, 1), new(0, 1, 0), new(1, 0, 0), new(0, 0, -1), new(0, -1, 0), new(1, 0, 0), new(0, -1, 0), new(0, 0, 1), new(-1, 0, 0), new(0, -1, 0), new(0, 0, -1)];
  public int Box(float wide, float high, float deep) {
    int first = Corners.Count, from = Tris.Count; var s = new Vector3(wide, high, deep);
    for (int i = 0; i < 18; i += 3) { int at = Corners.Count; for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) Corner((sides[i] * (x - 0.5f) + sides[i + 1] * (y - 0.5f) + sides[i + 2] * 0.5f) * s, sides[i + 2], x, 1 - y); Sheet(at, 1, 1); }
    return Shape(first, from);
  }
  public int Sphere(float r, int across, int up) {
    int first = Corners.Count, from = Tris.Count, row = across + 1;
    for (int y = 0; y <= up; y++) {
      float v = (float)y / up, shift = y == 0 ? 0.5f / across : y == up ? -0.5f / across : 0; var (st, ct) = MathF.SinCos(v * MathF.PI);
      for (int x = 0; x <= across; x++) { float u = (float)x / across; var (s, c) = MathF.SinCos(u * MathF.PI * 2); var o = new Vector3(-c * st, ct, s * st); Corner(o * r, o, u + shift, 1 - v); }
    }
    for (int y = 0; y < up; y++) for (int x = 0; x < across; x++) {
      int b = first + x + row * y, a = b + 1, c = b + row, d = c + 1;
      if (y != 0) Tri(a, b, d);
      if (y != up - 1) Tri(b, c, d);
    }
    return Shape(first, from);
  }
  static Vector3 Knot(float u, float k, float radius) { float c = 2 + MathF.Cos(k * u); return new(radius * c * 0.5f * MathF.Cos(u), radius * c * MathF.Sin(u) * 0.5f, radius * MathF.Sin(k * u) * 0.5f); }
  static Vector3 Unit(Vector3 v) { float d = v.Length(); return d == 0 ? v : v * (1 / d); }
  public int TorusKnot(float radius, float tube, int along, int around, int p, int q) {
    int first = Corners.Count, from = Tris.Count; float k = (float)q / p;
    for (int i = 0; i <= along; i++) {
      float u = (float)i / along * p * MathF.PI * 2; Vector3 here = Knot(u, k, radius), there = Knot(u + 0.01f, k, radius), t = there - here, b = Vector3.Cross(t, there + here), nb = Unit(b), nn = Unit(Vector3.Cross(b, t));
      for (int j = 0; j <= around; j++) { float v = (float)j / around * MathF.PI * 2; var (s, co) = MathF.SinCos(v); var c = here + (nn * (-tube * co) + nb * (tube * s)); Corner(c, Unit(c - here), (float)i / along, (float)j / around); }
    }
    Sheet(first, around, along); return Shape(first, from);
  }

  void Arrange() {      // groups before what's in them
    int most = 0; var deep = new int[n]; Array.Fill(deep, -1);
    for (int i = 0; i < n; i++) {
      int d = 0, j; for (j = i; j >= 0 && deep[j] < 0; j = parent[j]) d++;
      d += j < 0 ? -1 : deep[j];
      for (j = i; j >= 0 && deep[j] < 0; j = parent[j]) deep[j] = d--;
      most = Math.Max(most, deep[i]);
    }
    var at = new int[most + 2]; foreach (int d in deep) at[d + 1]++; for (int d = 0; d <= most; d++) at[d + 1] += at[d];
    for (int i = 0; i < n; i++) order[at[deep[i]]++] = i;
    unsorted = false;
  }
  void Aim() {
    Vector3 f = Unit(Target - Eye), r = Unit(Vector3.Cross(f, Vector3.UnitY)), u = Vector3.Cross(r, f); float half = angle * MathF.PI / 360, t = MathF.Cos(half) / MathF.Sin(half), a = near, l = far;
    new[] { r.X, u.X, -f.X, 0, r.Y, u.Y, -f.Y, 0, r.Z, u.Z, -f.Z, 0, -Vector3.Dot(r, Eye), -Vector3.Dot(u, Eye), Vector3.Dot(f, Eye), 1 }.CopyTo(view, 0); new[] { t / aspect, 0, 0, 0, 0, t, 0, 0, 0, 0, -(l + a) / (l - a), -1, 0, 0, -2 * l * a / (l - a), 0 }.CopyTo(proj, 0);
    var m = new float[16]; for (int c = 0; c < 4; c++) for (int k = 0; k < 4; k++) m[4 * c + k] = proj[k] * view[4 * c] + proj[4 + k] * view[4 * c + 1] + proj[8 + k] * view[4 * c + 2] + proj[12 + k] * view[4 * c + 3];
    for (int i = 0; i < 6; i++) { int k = i / 2; float s = i % 2 == 1 ? -1 : 1; var v = new Vector4(m[3] + s * m[k], m[7] + s * m[4 + k], m[11] + s * m[8 + k], m[15] + s * m[12 + k]); planes[i] = v / new Vector3(v.X, v.Y, v.Z).Length(); }
  }
  void AddRun(int k, int from, int many, int when) { var s = Shapes[kinds[k].Shape]; Runs.Add(new Run { First = s.From, Count = s.Count, Paint = kinds[k].Paint, From = from, Many = many, When = when }); }
  void SortClear(int many) {   // the furthest first: two rounds of a radix sort, 12 of the 24 bits each
    Span<int> low = stackalloc int[4096], high = stackalloc int[4096]; int l = 0, h = 0; Span<Deep> a = clear.AsSpan(0, many), b = clear2.AsSpan(0, many);
    foreach (ref var d in a) { low[(int)(d.Key & 4095)]++; high[(int)(d.Key >> 12)]++; }
    for (int i = 0; i < 4096; i++) { (low[i], l) = (l, l + low[i]); (high[i], h) = (h, h + high[i]); }
    foreach (ref var d in a) b[low[(int)(d.Key & 4095)]++] = d;
    foreach (ref var d in b) a[high[(int)(d.Key >> 12)]++] = d;
  }

  public void Prepare() {
    if (unsorted) Arrange();
    Aim(); Runs.Clear(); int solid = 0, many = 0, gone = 0;
    if (Drawn.Length < 2 * n) { Drawn = GC.AllocateUninitializedArray<Row>(2 * n); clear = new Deep[n]; clear2 = new Deep[n]; }
    // every kind has a part of the list to itself, as long as if all its things were in view
    Array.Clear(counts); foreach (int k in this.kind.AsSpan(0, n)) if (k >= 0) counts[k]++;
    for (int k = 0; k < kinds.Count; k++) { starts[k] = solid; if (paints[kinds[k].Paint].Solid >= 1) solid += counts[k]; counts[k] = 0; }
    int[] parent = this.parent, kind = this.kind, order = this.order, starts_ = starts, counts_ = counts; bool[] shown = this.shown, seen = this.seen, stale = this.stale; Vector3[] pos = this.pos, size = this.size, tint = this.tint; var spin = this.spin; var matrix = this.matrix; var drawn = Drawn;
    var shapes = CollectionsMarshal.AsSpan(Shapes); var paints_ = CollectionsMarshal.AsSpan(paints); var kinds_ = CollectionsMarshal.AsSpan(kinds); var back = new Vector4(view[2], view[6], view[10], view[14]); float reach = 1 / far;
    Vector4 p0 = planes[0], p1 = planes[1], p2 = planes[2], p3 = planes[3], p4 = planes[4], p5 = planes[5];
    for (int j = 0; j < n; j++) {
      int i = grouped ? order[j] : j, up = parent[i], k = kind[i]; bool on = shown[i] && (up < 0 || seen[up]); seen[i] = on; ref Mat m = ref matrix[i];
      if (stale[i] || (up >= 0 && stale[up])) { var own = new Mat(pos[i], spin[i], size[i]); m = up >= 0 ? matrix[up] * own : own; stale[i] = true; }
      if (k < 0 || !on) continue;
      ref var s = ref shapes[kinds_[k].Shape]; var c = new Vector4(m.Dir(s.Mid) + m.P, 1); float r = -s.R * m.Grows();
      if (Vector4.Dot(p0, c) < r || Vector4.Dot(p1, c) < r || Vector4.Dot(p2, c) < r || Vector4.Dot(p3, c) < r || Vector4.Dot(p4, c) < r || Vector4.Dot(p5, c) < r) { gone++; continue; }
      if (paints_[kinds_[k].Paint].Solid < 1) { float deep = -Vector4.Dot(back, new Vector4(m.P, 1)); clear[many++] = new Deep { Key = (uint)((1 - Math.Clamp(deep * reach, 0, 1)) * 16777215.0f), Id = i }; continue; }
      ref var row = ref drawn[starts_[k] + counts_[k]++]; row.M = m; row.Tint = tint[i]; row.None = 0;
    }
    Out = gone; Array.Clear(stale, 0, n);
    for (int k = 0; k < kinds.Count; k++) if (counts[k] > 0) AddRun(k, starts[k], counts[k], 1);
    if (many > 0) {
      SortClear(many); int was = -1, start = solid;
      for (int j = 0; j < many; j++) { int i = clear[j].Id, k = kind[i]; ref var row = ref drawn[solid + j]; row.M = matrix[i]; row.Tint = tint[i]; row.None = 0; if (k != was) { if (was >= 0) AddRun(was, start, solid + j - start, 2); was = k; start = solid + j; } }
      AddRun(was, start, solid + many - start, 2);
    }
  }

  Hit Ray(Vector3 from, Vector3 along) {
    var d = Unit(along); var best = new Hit { Thing = -1, Far = float.PositiveInfinity }; var corners = CollectionsMarshal.AsSpan(Corners); var tris = CollectionsMarshal.AsSpan(Tris);
    for (int i = 0; i < n; i++) {
      int k = kind[i]; if (k < 0 || !seen[i]) continue;
      var s = Shapes[kinds[k].Shape]; ref var m = ref matrix[i]; Vector3 to = m.Dir(s.Mid) + m.P - from; float r = s.R * m.Grows(), r2 = r * r, t = Vector3.Dot(to, d), t2 = to.LengthSquared();
      if (t2 - t * t > r2 * 1.000001f || (t < 0 && t2 > r2)) continue;
      Vector3 bc = Vector3.Cross(m.B, m.C), ca = Vector3.Cross(m.C, m.A), ab = Vector3.Cross(m.A, m.B); float det = Vector3.Dot(m.A, bc); if (det == 0) continue;
      Vector3 q = from - m.P, o = new Vector3(Vector3.Dot(q, bc), Vector3.Dot(q, ca), Vector3.Dot(q, ab)) / det, e = new Vector3(Vector3.Dot(d, bc), Vector3.Dot(d, ca), Vector3.Dot(d, ab)) / det;
      float near = best.Far; var ts = tris.Slice(s.From, s.Count);
      for (int f = 0; f + 2 < ts.Length; f += 3) {
        Vector3 v0 = corners[(int)ts[f]].At, e1 = corners[(int)ts[f + 1]].At - v0, e2 = corners[(int)ts[f + 2]].At - v0, h = Vector3.Cross(e, e2); float g = Vector3.Dot(e1, h); if (g <= 0) continue;
        var z = o - v0; float u = Vector3.Dot(z, h) / g; if (u < 0 || u > 1) continue;
        var y = Vector3.Cross(z, e1); float v = Vector3.Dot(e, y) / g; if (v < 0 || u + v > 1) continue;
        float l = Vector3.Dot(e2, y) / g; if (l > 0 && l < near) near = l;
      }
      if (near < best.Far) best = new Hit { Thing = i, Far = near, Place = from + d * near };
    }
    return best;
  }
  public Hit Pick(float x, float y) { Vector3 r = new(view[0], view[4], view[8]), u = new(view[1], view[5], view[9]), f = new(-view[2], -view[6], -view[10]); return Ray(Eye, f + (r * (x / proj[0]) + u * (y / proj[5]))); }
}

static class Program {
  static World w = new(); static int n = 50000; static double found;
  static void Rows(float solid) {
    w = new World(); int b = w.Box(1, 1, 1), p = w.Paint(Vector3.One, solid);
    for (int i = 0; i < n; i++) w.Place(w.Mesh(b, p), i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f);
    w.Eye = new(0, 0, 120);
  }
  static void TurnFrame(float time) { for (int i = 0; i < n; i++) w.Turn(i, time + i, time * 0.5f, 0); w.Prepare(); }
  static void WaveStart() {
    w = new World(); int[] s = [w.Box(1, 1, 1), w.Sphere(0.5f, 16, 8), w.Box(0.5f, 2, 0.5f), w.Sphere(0.7f, 8, 6)]; int p = w.Paint(Vector3.One, 1);
    for (int i = 0; i < n; i++) w.Mesh(s[i % 4], p);
    w.Eye = new(0, 40, 90);
  }
  static void WaveFrame(float time) {
    for (int i = 0; i < n; i++) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f, far = MathF.Sqrt(x * x + z * z); w.Place(i, x, MathF.Sin(far * 0.35f - time * 2) * 1.6f, z); }
    w.Prepare();
  }
  static void GroupsStart() {
    w = new World(); int b = w.Box(1, 1, 1), p = w.Paint(Vector3.One, 1), g = 0;
    for (int i = 0; i < n; i++) {
      if (i % 50 == 0) { g = w.Group(); w.Place(g, i % 100 * 2.0f - 100, i / 100 % 50 * 2.0f - 50, -(i / 5000) * 2.0f); }
      else { int id = w.Mesh(b, p); w.Place(id, i % 7 - 3, i % 5 - 2, i % 3 - 1); w.Put(g, id); }
    }
    w.Eye = new(0, 0, 120);
  }
  static void GroupsFrame(float time) { for (int i = 0; i < n; i += 50) w.Turn(i, time + i, time * 0.5f, 0); w.Prepare(); }
  static void LookFrame(float time) { w.Eye = new(MathF.Sin(time) * 120, 20, MathF.Cos(time) * 120); w.Prepare(); }
  static void PickStart() {
    w = new World(); int k = w.TorusKnot(0.6f, 0.2f, 64, 8, 2, 3), p = w.Paint(Vector3.One, 1);
    for (int i = 0; i < 1000; i++) { int id = w.Mesh(k, p); w.Place(id, i % 10 * 2 - 9, i / 10 % 10 * 2 - 9, -(i / 100) * 2); w.Turn(id, i, i * 0.5f, 0); }
    w.Eye = new(0, 0, 25); w.Prepare();
  }
  static void PickFrame(float _) { found = 0; for (int i = 0; i < 100; i++) { var h = w.Pick((i % 10 - 4.5f) * 0.12f, (i / 10 - 4.5f) * 0.15f); if (h.Thing >= 0) found += h.Thing + h.Far; } }

  static double Drawn() {
    double s = 0;
    foreach (var r in w.Runs) for (int j = 0; j < r.Many; j++) { var f = MemoryMarshal.Cast<Row, float>(w.Drawn.AsSpan(r.From + j, 1)); double t = 0; for (int k = 0; k < 16; k++) t += f[k] * (k + 1); s += t * (1 + j % 7); }
    return s;
  }
  static double CornersSum() { double s = 0; foreach (var c in w.Corners) s += c.At.X + 2 * c.At.Y + 3 * c.At.Z + 4 * c.Out.X + 5 * c.Out.Y + 6 * c.Out.Z + 7 * c.U + 8 * c.V; foreach (uint t in w.Tris) s += t % 1000; return s + w.Shapes[0].R; }

  static void Main(string[] args) {
    CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
    if (args.Length > 0) n = int.Parse(args[0]);
    int frames = args.Length > 1 ? int.Parse(args[1]) : 200;
    (string name, Action start, Action<float> frame, Func<double> answer, int share)[] work = [("turn", () => Rows(1), TurnFrame, Drawn, 1), ("wave", WaveStart, WaveFrame, Drawn, 1), ("groups", GroupsStart, GroupsFrame, Drawn, 1), ("look", () => { Rows(1); w.Prepare(); }, LookFrame, Drawn, 1),
      ("glass", () => { Rows(0.5f); w.Prepare(); }, LookFrame, Drawn, 1), ("make", () => { }, _ => { Rows(1); w.Prepare(); }, Drawn, 5), ("shapes", () => { }, _ => { w = new World(); w.TorusKnot(1, 0.3f, 1024, 64, 2, 3); w.Sphere(1, 256, 128); }, CornersSum, 5), ("pick", PickStart, PickFrame, () => found, 5)];
    foreach (var k in work) {
      if (args.Length > 2 && args[2] != k.name) continue;
      int many = Math.Min(frames, frames / k.share + 1); var ms = new double[many]; k.start(); float time = 0;
      for (int f = 0; f < many; f++) { time += 0.016f; long t = Stopwatch.GetTimestamp(); k.frame(time); ms[f] = Stopwatch.GetElapsedTime(t).TotalMilliseconds; }
      Array.Sort(ms); Console.WriteLine($"{k.name} {ms[0]:F4} {ms[many / 2]:F4} {k.answer():G7}");
    }
  }
}
