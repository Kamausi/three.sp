// The kinds of work of bench/ with Stride 4.2: entities in a scene, a transform each, and Stride's own processor that works out where everything is. That's all of it that runs
// without a graphics card: finding what's in view, sorting and writing it for the card would come on top, so Stride has less to do here than three.spr.
//   stridebench THINGS FRAMES KIND      (DOTNET_PROCESSOR_COUNT=1 for one thread)
using System.Diagnostics;
using Stride.Core;
using Stride.Core.Mathematics;
using Stride.Engine;
using Stride.Engine.Processors;
using Stride.Games;

int n = args.Length > 0 ? int.Parse(args[0]) : 50000, frames = args.Length > 1 ? int.Parse(args[1]) : 60; string kind = args.Length > 2 ? args[2] : "turn"; bool make = kind == "make";
int many = make ? frames / 5 + 1 : frames;

static Vector3 At(int i) => new(i % 100 * 2 - 100, i / 100 % 50 * 2 - 50, -(i / 5000) * 2);
static Vector3 Waved(float t, int i) { float x = i % 250 - 124.5f, z = i / 250 - 99.5f; return new(x, MathF.Sin(MathF.Sqrt(x * x + z * z) * 0.35f - t * 2) * 1.6f, z); }
static Quaternion Turned(float t, int i) => Quaternion.RotationX(t + i) * Quaternion.RotationY(t * 0.5f);

SceneInstance Start(out Entity[] all) {
  var scene = new Scene(); var list = new List<Entity>(n);
  if (kind == "groups") for (int g = 0; g < n; g += 50) {
    var up = new Entity(position: At(g)); list.Add(up); for (int i = g + 1; i < g + 50; i++) up.AddChild(new Entity(position: new Vector3(i % 7 - 3, i % 5 - 2, i % 3 - 1))); scene.Entities.Add(up);
  } else for (int i = 0; i < n; i++) { var e = new Entity(position: At(i)); list.Add(e); scene.Entities.Add(e); }
  all = list.ToArray(); return new SceneInstance(new ServiceRegistry(), scene);
}
void Frame(SceneInstance s) { s.Update(new GameTime()); s.GetProcessor<TransformProcessor>().Draw(null); }

Entity[] all = []; SceneInstance s = null!; if (!make) { s = Start(out all); for (int i = 0; i < 3; i++) Frame(s); }
var ms = new List<double>(); float t = 0; var clock = new Stopwatch();
for (int f = -30; f < many; f++) {      // (the first 30 are for the compiler that works as the program runs)
  t += 0.016f; clock.Restart();
  switch (kind) {
    case "turn": for (int i = 0; i < all.Length; i++) all[i].Transform.Rotation = Turned(t, i); break;
    case "wave": for (int i = 0; i < all.Length; i++) all[i].Transform.Position = Waved(t, i); break;
    case "groups": for (int g = 0; g < all.Length; g++) all[g].Transform.Rotation = Turned(t, 50 * g); break;
    case "make": s = Start(out all); break;
    default: Console.WriteLine($"Stride doesn't do {kind} without a graphics card"); return;
  }
  Frame(s); if (f >= 0) ms.Add(clock.Elapsed.TotalMilliseconds);
}
double sum = 0; foreach (var e in all) { var m = e.Transform.WorldMatrix; sum += m.M11 * 0.1 + m.M41 + m.M42 + m.M43; }
ms.Sort(); Console.WriteLine($"{kind} {ms[0]:0.000} {ms[many / 2]:0.000} {sum:0.0}");
