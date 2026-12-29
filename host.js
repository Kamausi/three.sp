// @license three.spr, copyright 2026 Kamausi, after three.js, copyright 2010-2026 three.js authors. SPDX-License-Identifier: MIT
// The outside half of three.spr: hands the lists that three.prepare made to the graphics card (WebGL 2), and
// taps, drags and keys to the scene. All the thinking is in three.spr. `node build.js` puts this into the page.
function threeHost(canvas, fns, state, complain) {
  const world = state.world || state;
  const gl = canvas.getContext('webgl2', { antialias: true, alpha: false, preserveDrawingBuffer: location.hash === '#keep' });
  if (!gl) { complain('This browser has no WebGL 2, which 3D needs.'); return null; }

  const LIGHTS = 8, SHADOW = 2048;
  const FRAME = `#version 300 es
precision highp float; precision highp int; precision highp sampler2DShadow;
uniform mat4 view, proj, shade; uniform vec3 eye, ahead; uniform bool flatView;`;
  const VERT = `${FRAME}
layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in vec2 uv;
layout(location=3) in vec3 a; layout(location=4) in vec3 b; layout(location=5) in vec3 c; layout(location=6) in vec3 o; layout(location=7) in vec4 tint;
uniform bool shadowPass; uniform vec4 again; uniform vec2 turned;
out vec3 at, normal, color; out vec2 pic; out float deep;
void main() {
  mat3 m = mat3(a, b, c); at = m * p + o; color = tint.rgb; pic = uv * again.xy; pic = vec2(turned.x * pic.x + turned.y * pic.y, turned.x * pic.y - turned.y * pic.x) + again.zw;
  // the normal goes with the inverse, so that stretched things are lit right
  normal = mat3(cross(b, c), cross(c, a), cross(a, b)) * n; if (dot(a, cross(b, c)) < 0.0) normal = -normal;
  if (shadowPass) { gl_Position = vec4((shade * vec4(at, 1)).xyz * 2.0 - 1.0, 1); return; }
  vec4 v = view * vec4(at, 1); deep = -v.z; gl_Position = proj * v;
}`;
  const LOOK = `
uniform vec3 skyTop, skyEdge, skyGround, fogColor; uniform vec2 fogRange; uniform bool hasSky, film; uniform float bright;
vec3 sky(vec3 d) { return d.y >= 0.0 ? mix(skyEdge, skyTop, pow(d.y, 0.6)) : mix(skyEdge, skyGround, pow(-d.y, 0.35)); }
vec3 coded(vec3 c) { c = clamp(c, 0.0, 1.0); return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
vec3 shown(vec3 c) {
  if (film) {
    c *= bright / 0.6; c = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777) * c;
    c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081);
    c = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602) * c;
  }
  return coded(c);
}`;
  // Lines that begin with a word in capitals are only in some programs. MORE: paints with more pictures than the one with its colour, or with holes. ROUND: a panorama or the studio is all round.
  // COAT: lacquer.
  const only = (text, has) => text.replace(/^( *)((?:(?:MORE|ROUND|COAT) )+)(.*\n)/gm, (_all, gap, tags, line) => (tags.trim().split(' ').every((t) => has.includes(t)) ? gap + line : ''));
  const FRAG = (has) => only(`${FRAME}${LOOK}${has.includes('ROUND') ? AROUND : ''}
in vec3 at, normal, color; in vec2 pic; in float deep; out vec4 result;
uniform vec4 base, glow; uniform float rough, metal, sort; uniform bool lines, hasPicture, shadowPass;
uniform sampler2D picture, thrown; uniform sampler2DShadow shadow; uniform float shadowDot;
MORE uniform sampler2D bumps, roughBy, glowBy, shadeBy; uniform vec3 bumpy; uniform float shaded, cut;
COAT uniform vec2 coat;
uniform int lights; uniform vec4 lamp[${LIGHTS * 4}];
const float PI = 3.141592653589793;
float lit(vec3 n) {
  vec3 q = (shade * vec4(at + n * shadowDot * 1.5, 1)).xyz;
  if (any(lessThan(q, vec3(0))) || any(greaterThan(q, vec3(1)))) return 1.0;
  float s = 0.0; for (int i = 0; i < 9; i++) s += texture(shadow, vec3(q.xy + vec2(i % 3 - 1, i / 3 - 1) / ${SHADOW}.0, q.z - 0.0004));
  vec2 e = abs(q.xy - 0.5) * 2.0; return mix(s / 9.0, 1.0, smoothstep(0.9, 1.0, max(e.x, e.y)));
}
vec3 back(vec3 f, vec2 t) { vec3 one = f * t.x + t.y, mean = f + (1.0 - f) / 21.0; float rest = 1.0 - t.x - t.y; return one + one * mean / (1.0 - rest * mean) * rest; }
COAT float gloss(vec3 n, vec3 v, vec3 l, float a2) {
COAT   vec3 h = normalize(l + v); float nl = clamp(dot(n, l), 0.0, 1.0), nv = clamp(dot(n, v), 0.0, 1.0), nh = clamp(dot(n, h), 0.0, 1.0), vh = clamp(dot(v, h), 0.0, 1.0), s = exp2((-5.55473 * vh - 6.98316) * vh), w = nh * nh * (a2 - 1.0) + 1.0;
COAT   return nl * (0.04 * (1.0 - s) + s) * 0.5 / max(nl * sqrt(a2 + (1.0 - a2) * nv * nv) + nv * sqrt(a2 + (1.0 - a2) * nl * nl), 1e-6) * a2 / (PI * w * w);
COAT }
MORE vec3 nook(float k, vec3 c) { return max(vec3(k), ((k * (2.0404 * c - 0.3324) + (0.6417 - 4.7951 * c)) * k + (2.7552 * c + 0.6903)) * k); }
void main() {
  MORE if (shadowPass) { if (hasPicture && texture(picture, pic).a < cut) discard; return; }
  if (shadowPass) return;
  vec4 c = vec4(base.rgb * color, base.a); if (hasPicture) c *= texture(picture, pic);
  MORE if (c.a < cut * base.a) discard;
  if (base.a >= 1.0) c.a = 1.0;
  vec3 light = c.rgb, shine = glow.rgb;
  COAT vec3 over = vec3(0); float under = 1.0;
  MORE shine *= texture(glowBy, pic).rgb;
  if (sort < 1.5 && !lines) {
    // light that comes straight from a lamp, and light from all round: matt (d) and shining (g)
    vec3 n = normalize(gl_FrontFacing ? normal : -normal), v = flatView ? -ahead : normalize(eye - at), d = vec3(0), g = vec3(0), d2 = vec3(0), g2 = vec3(0);
    vec3 dn = max(abs(dFdx(n)), abs(dFdy(n))); bool real = sort < 0.5; float chalk = rough, bare = metal;
    COAT vec3 cn = n;
    MORE vec4 made = texture(roughBy, pic); chalk *= made.g; bare *= made.b;
    MORE if (bumpy.z > 0.0) {      // which way across and up in the picture lie on the surface: from how both change towards the next dot of the screen
      MORE vec3 q0 = dFdx(at), q1 = dFdy(at), a = cross(q1, n), b = cross(n, q0); vec2 s0 = dFdx(pic), s1 = dFdy(pic); vec3 x = a * s0.x + b * s1.x, y = a * s0.y + b * s1.y;
      MORE float k = max(dot(x, x), dot(y, y)); k = k == 0.0 ? 0.0 : inversesqrt(k); if (!gl_FrontFacing) k = -k; vec3 w = texture(bumps, pic).xyz * 2.0 - 1.0; n = normalize(x * (k * w.x * bumpy.x) + y * (k * w.y * bumpy.y) + n * w.z);
    MORE }
    float r = min(max(chalk, 0.045) + max(max(dn.x, dn.y), dn.z), 1.0), al = r * r, a2 = al * al, nv = clamp(dot(n, v), 0.0, 1.0);
    vec3 f0 = mix(vec3(0.04), c.rgb, bare), body = real ? c.rgb * (1.0 - bare) : c.rgb;
    // how much light a surface as rough as this throws back in all, and what it swallows between its bumps, which comes out later
    vec2 t = textureLod(thrown, vec2(r, nv), 0.0).rg; vec3 again = 1.0 + f0 * (1.0 / (t.x + t.y) - 1.0), plain = back(vec3(0.04), t), all = real ? 1.0 - plain : vec3(1), mirror = mix(plain, back(c.rgb, t), bare), way = normalize(mix(reflect(-v, n), n, r * r * r * r)); float soft = 2.0 * al / (1.0 + al);
    // the lacquer mirrors by itself, and isn't bumpy
    COAT float cr = min(max(coat.y, 0.045) + max(max(dn.x, dn.y), dn.z), 1.0), cv = clamp(dot(cn, v), 0.0, 1.0), cs = exp2((-5.55473 * cv - 6.98316) * cv), ca = 2.0 * cr * cr / (1.0 + cr * cr); vec3 cw = normalize(mix(reflect(-v, cn), cn, cr * cr * cr * cr)), c2 = vec3(0);
    COAT vec2 ct = textureLod(thrown, vec2(cr, cv), 0.0).rg; float cm = 0.04 * ct.x + ct.y; under = 1.0 - coat.x * (0.04 * (1.0 - cs) + cs);
    for (int i = 0; i < lights; i++) {
      vec4 k = lamp[4 * i], p = lamp[4 * i + 1], q = lamp[4 * i + 2], u = lamp[4 * i + 3]; vec3 e = k.yzw, l;
      COAT if (k.x < 1.5) c2 += (k.x < 0.5 ? e : mix(q.xyz, e, 0.5 + 0.5 * cw.y / max(sqrt(cw.y * cw.y + ca * ca * (1.0 - cw.y * cw.y)), 1e-4))) / PI;
      if (k.x < 0.5) { d2 += e * all; if (real) g2 += e / PI * mirror; continue; }
      if (k.x < 1.5) { d2 += mix(q.xyz, e, 0.5 * n.y + 0.5) * all; if (real) g2 += mix(q.xyz, e, 0.5 + 0.5 * way.y / max(sqrt(way.y * way.y + soft * soft * (1.0 - way.y * way.y)), 1e-4)) / PI * mirror; continue; }
      if (k.x < 2.5) { l = normalize(p.xyz); if (u.y > 0.5) e *= lit(n); }
      else {
        l = p.xyz - at; float far = length(l); l /= far; e /= max(far * far, 0.01);
        if (p.w > 0.0) { float w = clamp(1.0 - pow(far / p.w, 4.0), 0.0, 1.0); e *= w * w; }
        if (k.x > 3.5) e *= smoothstep(u.x, q.w, dot(l, normalize(p.xyz - q.xyz)));
      }
      COAT over += e * gloss(cn, v, l, cr * cr * cr * cr);
      float nl = clamp(dot(n, l), 0.0, 1.0); if (nl == 0.0) continue;
      e *= nl; if (!real) { d += e; continue; }
      vec3 h = normalize(l + v); float nh = clamp(dot(n, h), 0.0, 1.0), vh = clamp(dot(v, h), 0.0, 1.0), s = exp2((-5.55473 * vh - 6.98316) * vh), w = nh * nh * (a2 - 1.0) + 1.0;
      float vis = 0.5 / max(nl * sqrt(a2 + (1.0 - a2) * nv * nv) + nv * sqrt(a2 + (1.0 - a2) * nl * nl), 1e-6);
      g += e * (f0 * (1.0 - s) + s) * vis * a2 / (PI * w * w) * again; d += e * (1.0 - (0.04 * (1.0 - s) + s));
    }
    if (hasSky) {
      d2 += PI * 0.5 * (mix(skyGround, skyEdge, clamp(n.y + 1.0, 0.0, 1.0)) + mix(skyEdge, skyTop, clamp(n.y, 0.0, 1.0))) * all;
      if (real) g2 += mix(sky(way), mix(skyGround, skyTop, 0.5 * n.y + 0.5), r * r) * mirror;
      COAT c2 += mix(sky(cw), mix(skyGround, skyTop, 0.5 * cn.y + 0.5), cr * cr);
    }
    ROUND d2 += PI * around(n, 1.0) * all; if (real) g2 += around(way, r) * mirror;
    ROUND COAT c2 += around(cw, cr);
    MORE float open = (texture(shadeBy, pic).r - 1.0) * shaded + 1.0;      // how much of what's round it a place sees. What it sees of its own walls shines back a little
    MORE if (real) { d2 *= nook(open, body); g2 *= nook(clamp(pow(nv + open, exp2(-16.0 * r - 1.0)) - 1.0 + open, 0.0, 1.0), f0); } else d2 *= open;
    MORE COAT c2 *= clamp(pow(cv + open, exp2(-16.0 * cr - 1.0)) - 1.0 + open, 0.0, 1.0);
    COAT over = (over + c2 * cm) * coat.x;
    light = body * (d + d2) / PI + g + g2;
  }
  light += shine;
  COAT light = light * under + over;
  light = shown(light); if (fogRange.y > 0.0) light = mix(light, coded(fogColor), smoothstep(fogRange.x, fogRange.y, deep));
  result = vec4(light * c.a, c.a);
}`, has);
  const BACK = [`${FRAME}
out vec3 way; void main() { vec2 q = vec2(gl_VertexID == 1 ? 3 : -1, gl_VertexID == 2 ? 3 : -1); vec3 v = flatView ? vec3(0, 0, -1) : vec3(q.x / proj[0][0], q.y / proj[1][1], -1); way = transpose(mat3(view)) * v; gl_Position = vec4(q, 1, 1); }`,
  `${FRAME}${LOOK}
in vec3 way; out vec4 result; void main() { result = vec4(shown(sky(normalize(way))), 1); }`];
  //@round from here
  const AROUND = `
uniform highp samplerCube cubes; uniform vec4 turns;      // how far it's turned (cosine, sine), how strongly it shines, and the roughest level
vec3 turned(vec3 d) { return vec3(turns.x * d.x - turns.y * d.z, d.y, turns.y * d.x + turns.x * d.z); }
vec3 around(vec3 d, float r) { return textureLod(cubes, turned(d), turns.w * r * (2.0 - r)).rgb * turns.z; }`;
  // Which colour a panorama has in a direction. In an .hdr file, `doubled`, every dot says how often its colour is doubled, so the graphics card can't mix four of them by itself.
  const SEEN = `
uniform sampler2D picture; uniform bool doubled;
vec3 dotAt(ivec2 p, ivec2 s) { vec4 c = texelFetch(picture, ivec2((p.x + s.x) % s.x, clamp(p.y, 0, s.y - 1)), 0); return doubled ? min(c.rgb * exp2(c.a * 255.0 - 128.0), vec3(65504)) : c.rgb; }
vec3 seen(vec3 d) {
  ivec2 s = textureSize(picture, 0); vec2 p = vec2(atan(d.z, d.x) * 0.15915494 + 0.5, asin(clamp(d.y, -1.0, 1.0)) * 0.31830989 + 0.5) * vec2(s) - 0.5, f = fract(p); ivec2 i = ivec2(floor(p));
  return mix(mix(dotAt(i, s), dotAt(i + ivec2(1, 0), s), f.x), mix(dotAt(i + ivec2(0, 1), s), dotAt(i + 1, s), f.x), f.y);
}`;
  BACK.push(`${FRAME}${LOOK}${AROUND}${SEEN}
uniform float blurred; in vec3 way; out vec4 result; void main() { vec3 d = normalize(way), c = blurred > 0.0 ? around(d, blurred) : seen(turned(d)) * turns.z; result = vec4(doubled ? shown(c) : coded(c), 1); }`);
  // What's all round, as a cube of six pictures with one level after the other for ever rougher things (after three.js's PMREMGenerator). `what` it does: 0 takes the panorama's dots; 1 blurs for things
  // that are nearly smooth, by looking in 256 directions; 2 for rough ones, by looking at every dot of a small one; 3 paints the studio (three.js's RoomEnvironment): boxes and lamps in a big box, with a
  // light in it; 4 softens that.
  const ROUND = [`#version 300 es
void main() { gl_Position = vec4(gl_VertexID == 1 ? 3 : -1, gl_VertexID == 2 ? 3 : -1, 0, 1); }`, `#version 300 es
precision highp float; precision highp int; precision highp samplerCube;
uniform int side, what; uniform float wide, rough, big; uniform samplerCube from; out vec4 result; const float PI = 3.141592653589793;${SEEN}
const vec4 BOX[26] = vec4[26](vec4(-0.757, 13.219, 0.717, 0), vec4(31.713, 28.305, 28.591, 0), vec4(-10.906, 2.009, 1.846, -0.195), vec4(2.328, 7.905, 4.651, 0), vec4(-5.607, -0.754, -0.758, 0.994), vec4(1.97, 1.534, 3.955, 0),
  vec4(6.167, 0.857, 7.803, 0.561), vec4(3.927, 6.285, 3.687, 0), vec4(-2.017, 0.018, 6.124, 0.333), vec4(2.002, 4.566, 2.064, 0), vec4(2.291, -0.756, -2.621, -0.286), vec4(1.546, 1.552, 1.496, 0), vec4(-2.193, -0.369, -5.547, 0.516), vec4(3.875, 3.487, 2.986, 0),
  vec4(-16.116, 14.37, 8.208, 0), vec4(0.1, 2.428, 2.739, 50), vec4(-16.109, 18.021, -8.207, 0), vec4(0.1, 2.425, 2.751, 50), vec4(14.904, 12.198, -1.832, 0), vec4(0.15, 4.265, 6.331, 17), vec4(-0.462, 8.89, 14.52, 0), vec4(4.38, 5.441, 0.088, 43),
  vec4(3.235, 11.486, -12.541, 0), vec4(2.5, 2, 0.1, 20), vec4(0, 20, 0, 0), vec4(1, 0.1, 1, 100));
vec3 way(vec2 p) { vec2 q = p / wide * 2.0 - 1.0; return normalize(side == 0 ? vec3(1, -q.y, -q.x) : side == 1 ? vec3(-1, -q.y, q.x) : side == 2 ? vec3(q.x, 1, q.y) : side == 3 ? vec3(q.x, -1, -q.y) : side == 4 ? vec3(q.x, -q.y, 1) : vec3(-q.x, -q.y, -1)); }
float room(vec3 d) {
  vec3 o = vec3(0, 3.5, 0); float best = 1e9, c = 0.0;
  for (int i = 0; i < 13; i++) {
    vec4 b = BOX[2 * i], s = BOX[2 * i + 1]; float k = cos(b.w), q = sin(b.w); mat3 m = mat3(k, 0, q, 0, 1, 0, -q, 0, k); vec3 p = m * (o - b.xyz), w = m * d, t0 = (-0.5 * s.xyz - p) / w, t1 = (0.5 * s.xyz - p) / w, a = min(t0, t1), e = max(t0, t1);
    float near = max(max(a.x, a.y), a.z), far = min(min(e.x, e.y), e.z), t = i == 0 ? far : near; if (near > far || t < 0.1 || t > best) continue; best = t; c = s.w; if (c > 0.0) continue;
    vec3 n = (-sign(w) * vec3(i == 0 ? equal(e, vec3(far)) : equal(a, vec3(near)))) * m, l = vec3(0.418, 16.199, 0.3) - o - d * t; float r = length(l), f = clamp(1.0 - pow(r / 28.0, 4.0), 0.0, 1.0); l /= r;
    float nl = max(dot(n, l), 0.0), vh = clamp(-dot(d, normalize(l - d)), 0.0, 1.0), g = exp2((-5.55473 * vh - 6.98316) * vh); g = 0.04 * (1.0 - g) + g; c = 900.0 / (r * r) * f * f * nl / PI * (1.0 - g + g * 0.525 / max(nl - dot(n, d), 1e-6));
  }
  return c;
}
void main() {
  vec3 n = way(gl_FragCoord.xy), sum = vec3(0), x = normalize(cross(abs(n.z) < 0.999 ? vec3(0, 0, 1) : vec3(1, 0, 0), n)), y = cross(n, x); float all = 0.0, a = rough * rough, a2 = a * a;
  if (what == 0) { for (int i = 0; i < 4; i++) sum += seen(way(gl_FragCoord.xy + vec2(i % 2, i / 2) * 0.5 - 0.25)); all = 4.0; }
  else if (what == 1 && rough == 0.0) { sum = textureLod(from, n, 0.0).rgb; all = 1.0; }
  else if (what == 1) for (uint i = 0u; i < 256u; i++) {
    uint k = (i << 16) | (i >> 16); k = ((k & 0x55555555u) << 1) | ((k & 0xAAAAAAAAu) >> 1); k = ((k & 0x33333333u) << 2) | ((k & 0xCCCCCCCCu) >> 2); k = ((k & 0x0F0F0F0Fu) << 4) | ((k & 0xF0F0F0F0u) >> 4); k = ((k & 0x00FF00FFu) << 8) | ((k & 0xFF00FF00u) >> 8);
    float u = float(i) / 256.0, turn = 2.0 * PI * float(k) * 2.3283064365386963e-10, q = 1.0 / (1.0 - u + a2 * u), nl = (1.0 - u - a2 * u) * q; if (nl <= 0.0) continue;
    sum += textureLod(from, n * nl + (x * cos(turn) + y * sin(turn)) * 2.0 * a * sqrt(u * (1.0 - u)) * q, max(log2(a2 * q * big) + 0.5 * log2(6.0 / (256.0 * a2)) + 0.5, 0.0)).rgb * nl; all += nl;
  }
  else if (what == 2) for (int i = 0; i < 768; i++) {
    vec2 p = (vec2(i % 16, i / 16 % 16) + 0.5) / 8.0 - 1.0; vec3 d = i < 256 ? vec3(1, p) : i < 512 ? vec3(p.x, 1, p.y) : vec3(p, 1); float k = inversesqrt(1.0 + dot(p, p)), nl = dot(n, d); if (nl < 0.0) d = -d; nl = abs(nl) * k;
    float q = 1.0 + a2 + (a2 - 1.0) * nl, w = nl * k * k * k / (q * q); sum += textureLod(from, d, log2(big / 16.0)).rgb * w; all += w;
  }
  else if (what == 3) { sum = vec3(room(n)); all = 1.0; }
  else for (int i = 0; i < 20; i++) {
    float s = 0.02828427, t = s * sqrt(-2.0 * log(1.0 - (float(i) + 0.5) / 20.0 * 0.988891)), k = float(i) * 2.39996322973, w = sin(t) / t; sum += textureLod(from, cos(t) * n + sin(t) * (cos(k) * x + sin(k) * y), 0.0).rgb * w; all += w;
  }
  result = vec4(sum / all, 1);
}`];
  //@round to here

  const program = (vs, fs) => {
    const p = gl.createProgram(), parts = [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]].map(([t, s]) => { const x = gl.createShader(t); gl.shaderSource(x, s); gl.compileShader(x); gl.attachShader(p, x); return x; });
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p) || parts.map((x) => gl.getShaderInfoLog(x)).join('\n'));
    const u = {}; for (let i = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i--;) { const n = gl.getActiveUniform(p, i).name; u[n.replace('[0]', '')] = gl.getUniformLocation(p, n); }
    return { p, u };
  };

  // For every roughness (across) and slant (up): how much of the light from all round a surface throws back towards the eye, in
  // two parts, because the second doesn't take on the surface's colour. Worked out by trying 512 of its little mirrors.
  const thrownBack = () => {
    const out = new Float32Array(16 * 16 * 2), N = 512;
    for (let y = 0; y < 16; y++) for (let x = 0; x < 16; x++) {
      const r = (x + 0.5) / 16, nv = (y + 0.5) / 16, a2 = r ** 4, vx = Math.sqrt(1 - nv * nv); let one = 0, two = 0;
      for (let i = 0; i < N; i++) {
        let bits = i, turn = 0; for (let k = 0.5; bits; bits >>= 1, k /= 2) if (bits & 1) turn += k;
        const u = (i + 0.5) / N, nh = Math.sqrt((1 - u) / (1 + (a2 - 1) * u)), vh = vx * Math.sqrt(1 - nh * nh) * Math.cos(2 * Math.PI * turn) + nv * nh, nl = 2 * vh * nh - nv; if (nl <= 0 || vh <= 0) continue;
        const w = 2 * nl * vh / (nh * (nl * Math.sqrt(a2 + (1 - a2) * nv * nv) + nv * Math.sqrt(a2 + (1 - a2) * nl * nl))), f = (1 - vh) ** 5; one += (1 - f) * w; two += f * w;
      }
      out[2 * (16 * y + x)] = one / N; out[2 * (16 * y + x) + 1] = two / N;
    }
    return out;
  };

  let made, shape, corners, sides, things, quads, shadowMap, shadowView, pictures, white, sent, room, grown, seen, own, last, calls, shaded, sharp, cubes, ready = 0;
  // A program for the graphics card, made when it's first needed: which lines it has, or what's behind everything.
  const kindOf = (has) => made[has] || (made[has] = has === 'sky' ? program(BACK[0], BACK[1]) : has === 'panorama' ? program(BACK[0], BACK[2]) : program(VERT, FRAG(has)));
  const read = new Map();      // files with pictures that the browser is reading or has read: which one and whether it's upside down
  // everything the graphics card holds: made at the start, and again if it was lost
  const setUp = () => {
    made = {}; pictures = []; cubes = null; gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float'); sharp = gl.getExtension('EXT_texture_filter_anisotropic') ? Math.min(8, gl.getParameter(34047)) : 0; sent = 0; room = [0, 0]; grown = 0; own = true; last = []; shaded = -1;
    shape = gl.createVertexArray(); quads = gl.createVertexArray(); corners = gl.createBuffer(); sides = gl.createBuffer(); things = gl.createBuffer();
    gl.bindVertexArray(shape); gl.bindBuffer(gl.ARRAY_BUFFER, corners); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, sides);
    [[0, 3, 0], [1, 3, 12], [2, 2, 24]].forEach(([i, n, at]) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, 32, at); });
    for (let i = 3; i < 8; i++) { gl.enableVertexAttribArray(i); gl.vertexAttribDivisor(i, 1); }
    gl.vertexAttrib3f(3, 1, 0, 0); gl.vertexAttrib3f(4, 0, 1, 0); gl.vertexAttrib3f(5, 0, 0, 1); gl.vertexAttrib4f(7, 1, 1, 1, 0);      // a thing that only has a place is as its shape is
    shadowMap = gl.createTexture(); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, shadowMap); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, SHADOW, SHADOW);
    for (const [k, v] of [[gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    gl.activeTexture(gl.TEXTURE2); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RG16F, 16, 16, 0, gl.RG, gl.FLOAT, thrownBack());
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    shadowView = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, shadowView); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, shadowMap, 0); gl.drawBuffers([gl.NONE]); gl.readBuffer(gl.NONE);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.activeTexture(gl.TEXTURE0); white = gl.createTexture(); dots(white, 1, 1, 64, new Uint8Array([255, 255, 255, 255]));
  };

  // A picture's dots go to the graphics card: rows of colours, or what the browser made of a file. `how` says what `picture_of` in three.spr says.
  const dots = (x, w, h, how, from) => {
    const kind = how & 1 ? gl.RGBA8 : gl.SRGB8_ALPHA8, ends = (k) => (k & 1 ? gl.CLAMP_TO_EDGE : k & 2 ? gl.MIRRORED_REPEAT : gl.REPEAT); gl.bindTexture(gl.TEXTURE_2D, x);
    if (from instanceof Uint8Array) gl.texImage2D(gl.TEXTURE_2D, 0, kind, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, from); else gl.texImage2D(gl.TEXTURE_2D, 0, kind, gl.RGBA, gl.UNSIGNED_BYTE, from);
    gl.generateMipmap(gl.TEXTURE_2D);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR], [gl.TEXTURE_MAG_FILTER, how & 64 ? gl.NEAREST : gl.LINEAR], [gl.TEXTURE_WRAP_S, ends(how >> 2)], [gl.TEXTURE_WRAP_T, ends(how >> 4)]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    if (sharp && !(how & 64)) gl.texParameteri(gl.TEXTURE_2D, 34046, sharp);      // (floors stay sharp far away: TEXTURE_MAX_ANISOTROPY_EXT)
  };
  setUp();
  // Has the browser read a file with a picture? If it hasn't been asked yet, it is now.
  const photo = (i, down) => {      //@photos
    const name = `${i} ${down}`; if (read.has(name)) return read.get(name).dots;      //@photos
    const one = { dots: null }, most = gl.getParameter(gl.MAX_TEXTURE_SIZE), as = (o) => createImageBitmap(new Blob([bytes]), { premultiplyAlpha: 'none', colorSpaceConversion: 'none', imageOrientation: down ? 'none' : 'flipY', ...o }), bytes = world.scans.at(i).read(); read.set(name, one);      //@photos
    one.done = as().then((b) => (Math.max(b.width, b.height) <= most ? b : as({ resizeWidth: Math.max(1, Math.floor(b.width * most / Math.max(b.width, b.height))) }))).then((b) => { one.dots = b; ready++; }, () => { console.error(`three.spr: the browser can't read picture ${i + 1}`); });      //@photos
    return null;      //@photos
  };      //@photos

  //@round from here
  // The cube with what's all round: made anew if that's another panorama. Null as long as the browser hasn't read its picture.
  const surround = (look) => {
    const studio = look[21] > 1, i = look[25], x = studio ? null : pictures[i], about = studio ? -1 : i; if (cubes && cubes.about === about) return cubes; if (!studio && !x) return null;
    const p = program(...ROUND), u = p.u, view = gl.createFramebuffer(), w = studio ? 0 : pictures[i].wide, big = studio ? 256 : Math.max(256, 2 ** Math.floor(Math.log2(w / 4))), last = Math.log2(big) - 3, kind = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float') ? gl.RGBA16F : gl.RGBA8;
    const cube = (levels) => { const c = gl.createTexture(); gl.bindTexture(gl.TEXTURE_CUBE_MAP, c); gl.texStorage2D(gl.TEXTURE_CUBE_MAP, levels, kind, big, big); for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_CUBE_MAP, k, v); return c; };
    gl.useProgram(p.p); gl.bindVertexArray(quads); gl.bindFramebuffer(gl.FRAMEBUFFER, view); gl.disable(gl.DEPTH_TEST); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, x); gl.activeTexture(gl.TEXTURE7);
    const from = cube(last + 4), to = cube(last + 1), paint = (c, level, what, out, rough = 0) => {
      gl.bindTexture(gl.TEXTURE_CUBE_MAP, out); gl.uniform1i(u.what, what); gl.uniform1f(u.wide, big >> level); gl.uniform1f(u.rough, rough); gl.viewport(0, 0, big >> level, big >> level);
      for (let k = 0; k < 6; k++) { gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_CUBE_MAP_POSITIVE_X + k, c, level); gl.uniform1i(u.side, k); gl.drawArrays(gl.TRIANGLES, 0, 3); }
    };
    gl.uniform1i(u.picture, 0); gl.uniform1i(u.from, 7); gl.uniform1f(u.big, big); gl.uniform1i(u.doubled, !studio && x.doubled);
    paint(from, 0, studio ? 3 : 0, to); if (studio) { paint(to, 0, 4, from); paint(from, 0, 4, to); } gl.bindTexture(gl.TEXTURE_CUBE_MAP, from); gl.generateMipmap(gl.TEXTURE_CUBE_MAP);
    for (let l = 0; l <= last; l++) paint(to, l, l > last - 3 ? 2 : 1, from, 1 - Math.sqrt(1 - l / last));
    gl.deleteTexture(from); gl.deleteFramebuffer(view); gl.deleteProgram(p.p); if (cubes) gl.deleteTexture(cubes.x); gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.enable(gl.DEPTH_TEST); return cubes = { x: to, last, about };
  };
  //@round to here
  let small = new Float32Array(1024);
  const narrow = (list) => { if (small.length < list.length) small = new Float32Array(list.length * 2); small.set(list); return small.subarray(0, list.length); };
  const upload = () => {
    // The corners and sides of all shapes, one shape after the other, just as they lie in the program's memory. If new shapes don't fit behind the others, all get more room.
    if (world.verts.length !== sent) {
      const lists = [[gl.ARRAY_BUFFER, corners, world.verts], [gl.ELEMENT_ARRAY_BUFFER, sides, world.tris]].map(([kind, buffer, l]) => [kind, buffer, Array.from({ length: l.length }, (_, i) => l.at(i))]);
      const sizes = lists.map(([, , l]) => l.reduce((n, b) => n + b.length, 0)), again = sizes.some((n, k) => n > room[k]); gl.bindVertexArray(shape);
      lists.forEach(([kind, buffer, l], k) => {
        gl.bindBuffer(kind, buffer); if (again) gl.bufferData(kind, room[k] = sent ? 2 * sizes[k] : sizes[k], gl.STATIC_DRAW);
        let at = 0; l.forEach((b, i) => { if (again || i >= sent) gl.bufferSubData(kind, at, b.view()); at += b.length; });
      });
      sent = world.verts.length;
    }
    const about = Array.from(world.pictures.view(), Number); if (about.length / 4 === pictures.length && !pictures.includes(null)) return;
    gl.activeTexture(gl.TEXTURE0);
    for (let i = 0; i < about.length / 4; i++) {
      if (pictures[i]) continue; const [w, h, at, how] = about.slice(4 * i, 4 * i + 4), from = w ? null : photo(at, how & 2); pictures[i] = null; if (!w && !from) continue;
      const x = pictures[i] = gl.createTexture(); x.wide = w || from.width; if (!w) { dots(x, 0, 0, how, from); continue; }
      //@round from here
      if (how & 128) {      // (an .hdr file: rows of four bytes as they are. If it's larger than the graphics card can take, only every so-manieth dot)
        const l = world.scans.at(at).view(), k = Math.ceil(w / gl.getParameter(gl.MAX_TEXTURE_SIZE)), a = Math.floor(w / k), b = Math.floor(h / k); let some = l; x.doubled = true; x.wide = a;
        if (k > 1) { some = new Uint8Array(4 * a * b); for (let q = 0; q < a * b; q++) for (let c = 0; c < 4; c++) some[4 * q + c] = l[4 * k * (w * Math.floor(q / a) + q % a) + c]; }
        gl.bindTexture(gl.TEXTURE_2D, x); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, a, b, 0, gl.RGBA, gl.UNSIGNED_BYTE, some); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST); continue;
      }
      //@round to here
      const pixels = world.pixels.view(), rgba = new Uint8Array(w * h * 4); for (let k = 0; k < w * h; k++) { const c = Number(pixels[at + k]); rgba[4 * k] = c >> 16; rgba[4 * k + 1] = c >> 8; rgba[4 * k + 2] = c; rgba[4 * k + 3] = 255; }
      dots(x, w, h, Math.max(w, h) <= 16 ? how | 64 : how, rgba);
    }
    if (!pictures.includes(null)) { for (const x of read.values()) x.dots.close(); read.clear(); }      // (the graphics card has them all now)
  };

  const common = (u, look, camera) => {
    gl.uniformMatrix4fv(u.view, false, narrow(last[5])); gl.uniformMatrix4fv(u.proj, false, narrow(last[6])); gl.uniform1i(u.flatView, camera[12] > 0);
    for (const [name, i] of [['skyTop', 10], ['skyEdge', 13], ['skyGround', 16], ['fogColor', 3]]) gl.uniform3f(u[name] || null, look[i], look[i + 1], look[i + 2]);
    gl.uniform1f(u.bright || null, look[8]); gl.uniform1i(u.film || null, look[9] > 0);
    if (u.turns) { gl.uniform4f(u.turns, Math.cos(look[23]), Math.sin(look[23]), look[22], cubes.last); gl.uniform1i(u.cubes, 7); gl.activeTexture(gl.TEXTURE7); gl.bindTexture(gl.TEXTURE_CUBE_MAP, cubes.x); gl.activeTexture(gl.TEXTURE0); }      //@round
  };
  const shownAs = (x) => { x = Math.min(1, Math.max(0, x)); return x <= 0.0031308 ? x * 12.92 : 1.055 * x ** (1 / 2.4) - 0.055; };

  // Only what's different from the last frame goes to the graphics card. If nothing is, the picture stays as it is.
  const send = (runs, flags) => {
    const drawn = world.drawn.at(0).view(), whole = grown !== drawn.length || flags[5] > 0 || flags[4] > seen + 1; if (!whole && flags[4] === seen) return false;
    gl.bindBuffer(gl.ARRAY_BUFFER, things); seen = flags[4]; const part = (from, to) => gl.bufferSubData(gl.ARRAY_BUFFER, from, drawn, from, Math.min(to, drawn.length) - from);
    if (!whole) { const l = Array.from(world.sends.view(), Number); for (let i = 0; i < l.length; i += 2) part(l[i], l[i + 1]); return true; }
    gl.bufferData(gl.ARRAY_BUFFER, grown = drawn.length, gl.DYNAMIC_DRAW);      // (a new one: the graphics card may still be busy with the last)
    for (let i = 0; i < runs.length;) {      // each kind of thing has room for all of its things, so where some have no row there's a gap: only small ones go along
      const end = (k) => runs[k + 4] + runs[k + 5] * runs[k + 7], from = runs[i + 4]; let to = end(i); for (i += 8; i < runs.length && runs[i + 4] <= to + 256; i += 8) to = end(i);
      part(from * 16, to * 16);
    }
    return true;
  };
  const draw = (box) => {
    if (gl.isContextLost()) return 0;
    // copies, because a list's numbers are only there until the next call into the program
    const runs = Array.from(world.runs.view(), Number), flags = Array.from(world.flags.view(), Number), [paints, look, camera, lamps, view, proj, shade, maps] = [world.paints, world.look, world.camera, world.lights, world.view, world.proj, world.shade, world.maps].map((l) => l.view().slice());
    const all = [runs, paints, look, camera, lamps, view, proj, shade, maps, [world.verts.length, world.pictures.length, ready]], other = send(runs, flags);
    still = !other && last.length && all.every((l, k) => l.length === last[k].length && l.every((x, i) => x === last[k][i])) ? still + 1 : 0;
    if (!resize(box, still > 20 ? 1 : pace.dots()) && still) return calls;
    last = all; upload(); let round = null;
    if (look[21] > 0) round = surround(look);      //@round
    gl.bindVertexArray(shape); gl.bindBuffer(gl.ARRAY_BUFFER, things); const lit = narrow(lamps.subarray(0, LIGHTS * 16)).slice();
    let u = null, now = null, told = [], inShadow = false;
    // One of the programs, and what's the same for all things in this frame.
    const use = (has) => {
      const m = kindOf(round ? has + 'ROUND' : has);
      if (m !== now) { now = m; u = m.u; gl.useProgram(m.p); }
      if (!told.includes(m)) {
        told.push(m); common(u, look, camera); gl.uniformMatrix4fv(u.shade, false, narrow(shade)); gl.uniform3f(u.eye, camera[0], camera[1], camera[2]); gl.uniform3f(u.ahead, -view[2], -view[6], -view[10]);
        gl.uniform2f(u.fogRange, look[6], look[7]); gl.uniform1i(u.hasSky, look[19] === 1 && !(look[21] > 0)); gl.uniform1f(u.shadowDot, 2 * look[20] / SHADOW); gl.uniform1i(u.lights, lit.length / 16); if (lit.length) gl.uniform4fv(u.lamp, lit);
        ['picture', 'shadow', 'thrown', 'bumps', 'roughBy', 'glowBy', 'shadeBy'].forEach((name, i) => gl.uniform1i(u[name] || null, i));
      }
      gl.uniform1i(u.shadowPass, inShadow);
    };
    const put = (unit, x) => { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, x); };
    put(1, null); gl.activeTexture(gl.TEXTURE0);

    gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.disable(gl.BLEND);
    let when = -1;
    const start = (k) => {
      if (k === 0) {
        gl.bindFramebuffer(gl.FRAMEBUFFER, shadowView); gl.viewport(0, 0, SHADOW, SHADOW); gl.clear(gl.DEPTH_BUFFER_BIT); inShadow = true;
        gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(1.5, 2); gl.disable(gl.CULL_FACE);
      } else if (when < 1) {
        gl.disable(gl.POLYGON_OFFSET_FILL); gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, canvas.width, canvas.height); inShadow = false;
        const b = look[9] > 0 ? 1 : look[8]; gl.clearColor(shownAs(look[0] * b), shownAs(look[1] * b), shownAs(look[2] * b), 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
        put(1, shadowMap); gl.activeTexture(gl.TEXTURE0);
      }
      if (k === 2) { if (look[19] > 0) skyBehind(); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); }
      when = k;
    };
    const skyBehind = () => {
      if (look[19] > 1 && !round) return; const b = kindOf(look[19] > 1 ? 'panorama' : 'sky'); gl.useProgram(b.p); gl.bindVertexArray(quads); common(b.u, look, camera);
      if (look[19] > 1) { put(0, pictures[look[25]]); gl.uniform1i(b.u.picture, 0); gl.uniform1i(b.u.doubled, !!pictures[look[25]].doubled); gl.uniform1f(b.u.blurred, look[24]); }      //@round
      gl.depthFunc(gl.LEQUAL); gl.disable(gl.CULL_FACE); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.depthFunc(gl.LESS); now = null; gl.bindVertexArray(shape);
    };
    calls = 0; const old = shaded === flags[7]; if (look[20] > 0 && !old) { start(0); shaded = flags[7]; }      // (the shadows are as they were, unless the sun sees something new)
    for (let i = 0; i < runs.length; i += 8) {
      const [first, count, lines, paint, from, many, k, steps] = runs.slice(i, i + 8), p = paint * 16, m = paint * 12;
      if (k === 0 && old) continue; if (k !== when) start(k);
      const has = (j) => maps[m + j] >= 0 && pictures[maps[m + j]], cut = maps[m + 7] > 0, rich = cut || (k > 0 && (has(0) || has(3) || has(4) || has(5))), coat = k > 0 && maps[m + 10] > 0 && !(paints[p + 7] > 0);
      use((rich ? 'MORE ' : '') + (coat ? 'COAT ' : ''));
      if (k > 0 || cut) {
        const x = paints[p + 11] >= 0 ? pictures[paints[p + 11]] : null, turn = maps[m + 8] || 0; gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, x);
        gl.uniform1i(u.hasPicture, !!x); gl.uniform4f(u.again, paints[p + 12], paints[p + 13], paints[p + 14], paints[p + 15]); gl.uniform2f(u.turned, Math.cos(turn), Math.sin(turn));
      }
      if (rich) { gl.uniform1f(u.cut, maps[m + 7]); gl.uniform3f(u.bumpy, maps[m + 1], maps[m + 2], has(0) ? 1 : 0); gl.uniform1f(u.shaded, maps[m + 6]); [0, 3, 4, 5].forEach((j, n) => put(3 + n, has(j) || white)); }
      if (coat) gl.uniform2f(u.coat, maps[m + 10], maps[m + 11]);
      if (k > 0) {
        gl.uniform4f(u.base, paints[p], paints[p + 1], paints[p + 2], paints[p + 3]); gl.uniform1f(u.rough, paints[p + 4]); gl.uniform1f(u.metal, paints[p + 5]); gl.uniform1f(u.sort, paints[p + 7]);
        gl.uniform4f(u.glow, paints[p + 8], paints[p + 9], paints[p + 10], 0); gl.uniform1i(u.lines, lines); gl.depthMask(!(maps[m + 9] > 0));
        if (paints[p + 6] > 0) gl.disable(gl.CULL_FACE); else gl.enable(gl.CULL_FACE);
      }
      if (own !== (steps === 4)) { own = !own; for (const j of [3, 4, 5, 7]) if (own) gl.enableVertexAttribArray(j); else gl.disableVertexAttribArray(j); }
      if (own) { for (let j = 0; j < 4; j++) gl.vertexAttribPointer(3 + j, 3, gl.FLOAT, false, 64, from * 16 + j * 12); gl.vertexAttribPointer(7, 4, gl.FLOAT, false, 64, from * 16 + 48); }
      else gl.vertexAttribPointer(6, 3, gl.FLOAT, false, 16, from * 16 + 4);
      gl.drawElementsInstanced(lines ? gl.LINES : gl.TRIANGLES, count, gl.UNSIGNED_INT, first * 4, many); calls++;
    }
    gl.depthMask(true); if (when < 1) start(1);
    if (when < 2 && look[19] > 0) skyBehind();
    return calls;
  };

  // ---- the person ----
  const mouse = { x: 0, y: 0, down: 0, dx: 0, dy: 0, wheel: 0, tap: 0 }, fingers = new Map(); let moved = 0;
  const where = (e) => { const r = canvas.getBoundingClientRect(); mouse.x = (e.clientX - r.left) / r.width * 2 - 1; mouse.y = 1 - (e.clientY - r.top) / r.height * 2; };
  canvas.addEventListener('pointerdown', (e) => { if (!fingers.size) moved = 0; fingers.set(e.pointerId, [e.clientX, e.clientY]); try { canvas.setPointerCapture(e.pointerId); } catch {} where(e); mouse.down = 1; canvas.focus({ preventScroll: true }); });
  canvas.addEventListener('pointermove', (e) => {
    const p = fingers.get(e.pointerId); where(e); if (!p) return;
    const dx = e.clientX - p[0], dy = e.clientY - p[1]; moved += Math.abs(dx) + Math.abs(dy);
    if (fingers.size === 1) { if (moved > 6) { mouse.dx += dx; mouse.dy += dy; } }
    else { const o = [...fingers].find(([id]) => id !== e.pointerId)[1], a = Math.hypot(p[0] - o[0], p[1] - o[1]), b = Math.max(1, Math.hypot(e.clientX - o[0], e.clientY - o[1])); moved = 99; mouse.wheel += Math.log(Math.max(1, a) / b) * 1000; }
    p[0] = e.clientX; p[1] = e.clientY;
  });
  const up = (e) => { if (!fingers.delete(e.pointerId)) return; if (!fingers.size) { mouse.down = 0; if (moved <= 6 && e.type === 'pointerup') { where(e); mouse.tap = 1; } } };
  canvas.addEventListener('pointerup', up); canvas.addEventListener('pointercancel', up);
  canvas.addEventListener('wheel', (e) => { e.preventDefault(); mouse.wheel += e.deltaY * (e.deltaMode ? 30 : 1); }, { passive: false });
  const key = (on) => (e) => { if (e.keyCode > 0 && e.keyCode < 256 && !/^(?:INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)) { if (on && e.keyCode >= 32 && e.keyCode <= 40) e.preventDefault(); fns.three_key_(state, e.keyCode, on); } };
  addEventListener('keydown', key(1)); addEventListener('keyup', key(0)); addEventListener('blur', () => { for (let i = 0; i < 256; i++) fns.three_key_(state, i, 0); });

  // ---- how many dots ----
  const resize = (box, dots) => {
    const k = Math.min(devicePixelRatio || 1, 2) * dots, w = Math.max(1, Math.round(box.width * k)), h = Math.max(1, Math.round(box.height * k)), other = canvas.width !== w || canvas.height !== h;
    if (other) { canvas.width = w; canvas.height = h; } return other;
  };
  // If the graphics card can't keep up with the screen, the picture gets fewer dots, a step at a time, and more again later on. As soon as it stands still, it has all of them.
  // (After optimize-three by Max Liebscher: only pictures that were drawn count, down quickly, up slowly, and not soon again to where it didn't work.)
  const pacer = () => {
    const DOTS = [1, 0.85, 0.7, 0.6, 0.5]; let level = 0, gaps = [], own = 0, clock = 0, late = 0, calm = 0, tried = 0, from = 0, raised = -1e9, rest = 0, patience = 8000, trust = 120000;
    const to = (i) => { level = i; late = calm = 0; };
    // A picture came `gap` milliseconds after the one before, and this program worked for `mine` of them.
    const judge = (gap, mine) => {
      if (gap > 1000) { gaps = []; own = 0; return; }      // (somebody looked at something else)
      clock += gap; gaps.push(gap); own += mine; const n = gaps.length, sum = gaps.reduce((a, b) => a + b, 0); if (sum < 1000 || (n < 20 && sum < 2000)) return;
      const mean = sum / n, slow = gaps.filter((g) => g > 22).length / n, busy = own / n; gaps = []; own = 0;
      if (tried && mean > 0.93 * tried) {      // Fewer dots didn't help. Even fewer may, because a screen waits for its next turn; if they don't either, it's something else that takes so long.
        if (level < DOTS.length - 1) to(level + 1); else { tried = 0; rest = clock + trust; trust *= 2; to(from); } return;
      }
      tried = 0;
      if (slow > 0.15 && busy < 14) {
        calm = 0; late++; if ((late < 2 && slow < 0.35) || level === DOTS.length - 1 || clock < rest) return;
        if (clock - raised < 40000) patience = Math.min(2 * patience, 240000);
        tried = mean; from = level; to(Math.min(DOTS.length - 1, level + (mean > 42 ? 2 : 1)));
      } else { late = 0; calm = slow < 0.02 ? calm + sum : 0; if (level && calm > patience) { raised = clock; to(level - 1); } }
    };
    return { judge, dots: () => DOTS[level] };
  };
  const pace = pacer(); let still = 0;

  // ---- the frames ----
  let before = 0, time = 0, took = 0, stopped = false;
  const stats = { frames: 0, think: 0, draw: 0, calls: 0 };
  const step = (dt) => {
    const box = canvas.getBoundingClientRect(); time += dt; const t0 = performance.now();
    fns.three_frame_(state, time, dt, [mouse.x, mouse.y, mouse.down, mouse.dx, mouse.dy, mouse.wheel, mouse.tap, box.width, box.height]);
    mouse.dx = mouse.dy = mouse.wheel = mouse.tap = 0; const t1 = performance.now();
    stats.calls = draw(box); const t2 = performance.now(); took = t2 - t0; stats.frames++; stats.think += t1 - t0; stats.draw += t2 - t1;
  };
  const loop = (now) => { if (stopped) return; try { if (before && !still) pace.judge(now - before, took); step(before ? Math.min(0.1, (now - before) / 1000) : 0); } catch (e) { stopped = true; complain(String(e && e.message || e)); throw e; } before = now; requestAnimationFrame(loop); };
  canvas.addEventListener('webglcontextlost', (e) => e.preventDefault()); canvas.addEventListener('webglcontextrestored', setUp);
  // (the first picture that anybody sees has everything on it: photos that are there from the start are read first)
  const all = () => { upload(); return Promise.all([...read.values()].map((x) => x.done)); };
  return { start() { all().then(() => requestAnimationFrame(loop)); }, step, all, stop() { stopped = true; }, stats, gl, world, state };
}
