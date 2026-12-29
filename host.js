// @license three.sp, copyright 2026 Kamausi, after three.js, copyright 2010-2026 three.js authors. SPDX-License-Identifier: MIT
// The outside half of three.sp: hands the lists that three.prepare made to the graphics card (WebGL 2), and
// taps, drags and keys to the scene. All the thinking is in three.sp. `node build.js` puts this into the page.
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
  // (a paint with more pictures than the one with its colour, or with holes in it, has a program of its own, with the lines that begin with MORE)
  const FRAG = (more) => `${FRAME}${LOOK}
in vec3 at, normal, color; in vec2 pic; in float deep; out vec4 result;
uniform vec4 base, glow; uniform float rough, metal, sort; uniform bool lines, hasPicture, shadowPass;
uniform sampler2D picture, thrown; uniform sampler2DShadow shadow; uniform float shadowDot;
MORE uniform sampler2D bumps, roughBy, glowBy, shadeBy; uniform vec3 bumpy; uniform float shaded, cut;
uniform int lights; uniform vec4 lamp[${LIGHTS * 4}];
const float PI = 3.141592653589793;
float lit(vec3 n) {
  vec3 q = (shade * vec4(at + n * shadowDot * 1.5, 1)).xyz;
  if (any(lessThan(q, vec3(0))) || any(greaterThan(q, vec3(1)))) return 1.0;
  float s = 0.0; for (int i = 0; i < 9; i++) s += texture(shadow, vec3(q.xy + vec2(i % 3 - 1, i / 3 - 1) / ${SHADOW}.0, q.z - 0.0004));
  vec2 e = abs(q.xy - 0.5) * 2.0; return mix(s / 9.0, 1.0, smoothstep(0.9, 1.0, max(e.x, e.y)));
}
vec3 back(vec3 f, vec2 t) { vec3 one = f * t.x + t.y, mean = f + (1.0 - f) / 21.0; float rest = 1.0 - t.x - t.y; return one + one * mean / (1.0 - rest * mean) * rest; }
MORE vec3 nook(float k, vec3 c) { return max(vec3(k), ((k * (2.0404 * c - 0.3324) + (0.6417 - 4.7951 * c)) * k + (2.7552 * c + 0.6903)) * k); }
void main() {
  MORE if (shadowPass) { if (hasPicture && texture(picture, pic).a < cut) discard; return; }
  if (shadowPass) return;
  vec4 c = vec4(base.rgb * color, base.a); if (hasPicture) c *= texture(picture, pic);
  MORE if (c.a < cut * base.a) discard;
  if (base.a >= 1.0) c.a = 1.0;
  vec3 light = c.rgb, shine = glow.rgb;
  MORE shine *= texture(glowBy, pic).rgb;
  if (sort < 1.5 && !lines) {
    // light that comes straight from a lamp, and light from all round: matt (d) and shining (g)
    vec3 n = normalize(gl_FrontFacing ? normal : -normal), v = flatView ? -ahead : normalize(eye - at), d = vec3(0), g = vec3(0), d2 = vec3(0), g2 = vec3(0);
    vec3 dn = max(abs(dFdx(n)), abs(dFdy(n))); bool real = sort < 0.5; float chalk = rough, bare = metal;
    MORE vec4 made = texture(roughBy, pic); chalk *= made.g; bare *= made.b;
    MORE if (bumpy.z > 0.0) {      // which way across and up in the picture lie on the surface: from how both change towards the next dot of the screen
      MORE vec3 q0 = dFdx(at), q1 = dFdy(at), a = cross(q1, n), b = cross(n, q0); vec2 s0 = dFdx(pic), s1 = dFdy(pic); vec3 x = a * s0.x + b * s1.x, y = a * s0.y + b * s1.y;
      MORE float k = max(dot(x, x), dot(y, y)); k = k == 0.0 ? 0.0 : inversesqrt(k); if (!gl_FrontFacing) k = -k; vec3 w = texture(bumps, pic).xyz * 2.0 - 1.0; n = normalize(x * (k * w.x * bumpy.x) + y * (k * w.y * bumpy.y) + n * w.z);
    MORE }
    float r = min(max(chalk, 0.045) + max(max(dn.x, dn.y), dn.z), 1.0), al = r * r, a2 = al * al, nv = clamp(dot(n, v), 0.0, 1.0);
    vec3 f0 = mix(vec3(0.04), c.rgb, bare), body = real ? c.rgb * (1.0 - bare) : c.rgb;
    // how much light a surface as rough as this throws back in all, and what it swallows between its bumps, which comes out later
    vec2 t = textureLod(thrown, vec2(r, nv), 0.0).rg; vec3 again = 1.0 + f0 * (1.0 / (t.x + t.y) - 1.0), plain = back(vec3(0.04), t), all = real ? 1.0 - plain : vec3(1), mirror = mix(plain, back(c.rgb, t), bare), way = normalize(mix(reflect(-v, n), n, r * r * r * r)); float soft = 2.0 * al / (1.0 + al);
    for (int i = 0; i < lights; i++) {
      vec4 k = lamp[4 * i], p = lamp[4 * i + 1], q = lamp[4 * i + 2], u = lamp[4 * i + 3]; vec3 e = k.yzw, l;
      if (k.x < 0.5) { d2 += e * all; if (real) g2 += e / PI * mirror; continue; }
      if (k.x < 1.5) { d2 += mix(q.xyz, e, 0.5 * n.y + 0.5) * all; if (real) g2 += mix(q.xyz, e, 0.5 + 0.5 * way.y / max(sqrt(way.y * way.y + soft * soft * (1.0 - way.y * way.y)), 1e-4)) / PI * mirror; continue; }
      if (k.x < 2.5) { l = normalize(p.xyz); if (u.y > 0.5) e *= lit(n); }
      else {
        l = p.xyz - at; float far = length(l); l /= far; e /= max(far * far, 0.01);
        if (p.w > 0.0) { float w = clamp(1.0 - pow(far / p.w, 4.0), 0.0, 1.0); e *= w * w; }
        if (k.x > 3.5) e *= smoothstep(u.x, q.w, dot(l, normalize(p.xyz - q.xyz)));
      }
      float nl = clamp(dot(n, l), 0.0, 1.0); if (nl == 0.0) continue;
      e *= nl; if (!real) { d += e; continue; }
      vec3 h = normalize(l + v); float nh = clamp(dot(n, h), 0.0, 1.0), vh = clamp(dot(v, h), 0.0, 1.0), s = exp2((-5.55473 * vh - 6.98316) * vh), w = nh * nh * (a2 - 1.0) + 1.0;
      float vis = 0.5 / max(nl * sqrt(a2 + (1.0 - a2) * nv * nv) + nv * sqrt(a2 + (1.0 - a2) * nl * nl), 1e-6);
      g += e * (f0 * (1.0 - s) + s) * vis * a2 / (PI * w * w) * again; d += e * (1.0 - (0.04 * (1.0 - s) + s));
    }
    if (hasSky) {
      d2 += PI * 0.5 * (mix(skyGround, skyEdge, clamp(n.y + 1.0, 0.0, 1.0)) + mix(skyEdge, skyTop, clamp(n.y, 0.0, 1.0))) * all;
      if (real) g2 += mix(sky(way), mix(skyGround, skyTop, 0.5 * n.y + 0.5), r * r) * mirror;
    }
    MORE float open = (texture(shadeBy, pic).r - 1.0) * shaded + 1.0;      // how much of what's round it a place sees. What it sees of its own walls shines back a little
    MORE if (real) { d2 *= nook(open, body); g2 *= nook(clamp(pow(nv + open, exp2(-16.0 * r - 1.0)) - 1.0 + open, 0.0, 1.0), f0); } else d2 *= open;
    light = body * (d + d2) / PI + g + g2;
  }
  light += shine;
  light = shown(light); if (fogRange.y > 0.0) light = mix(light, coded(fogColor), smoothstep(fogRange.x, fogRange.y, deep));
  result = vec4(light * c.a, c.a);
}`.replace(/^( *)MORE (.*\n)/gm, more ? '$1$2' : '');
  const BACK = [`${FRAME}
out vec3 way; void main() { vec2 q = vec2(gl_VertexID == 1 ? 3 : -1, gl_VertexID == 2 ? 3 : -1); vec3 v = flatView ? vec3(0, 0, -1) : vec3(q.x / proj[0][0], q.y / proj[1][1], -1); way = transpose(mat3(view)) * v; gl_Position = vec4(q, 1, 1); }`,
  `${FRAME}${LOOK}
in vec3 way; out vec4 result; void main() { result = vec4(shown(sky(normalize(way))), 1); }`];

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

  let main, more, back, shape, corners, sides, things, quads, shadowMap, shadowView, pictures, white, sent, room, grown, seen, own, last, calls, shaded, ready = 0;
  const read = new Map();      // files with pictures that the browser is reading or has read: which one and whether it's upside down
  // everything the graphics card holds: made at the start, and again if it was lost
  const setUp = () => {
    main = program(VERT, FRAG(false)); more = null; back = program(...BACK); pictures = []; sent = 0; room = [0, 0]; grown = 0; own = true; last = []; shaded = -1;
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

  // A picture's dots go to the graphics card: rows of colours, or what the browser made of a file. `how` says what `picture_of` in three.sp says.
  const dots = (x, w, h, how, from) => {
    const kind = how & 1 ? gl.RGBA8 : gl.SRGB8_ALPHA8, ends = (k) => (k & 1 ? gl.CLAMP_TO_EDGE : k & 2 ? gl.MIRRORED_REPEAT : gl.REPEAT); gl.bindTexture(gl.TEXTURE_2D, x);
    if (from instanceof Uint8Array) gl.texImage2D(gl.TEXTURE_2D, 0, kind, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, from); else gl.texImage2D(gl.TEXTURE_2D, 0, kind, gl.RGBA, gl.UNSIGNED_BYTE, from);
    gl.generateMipmap(gl.TEXTURE_2D);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR], [gl.TEXTURE_MAG_FILTER, how & 64 ? gl.NEAREST : gl.LINEAR], [gl.TEXTURE_WRAP_S, ends(how >> 2)], [gl.TEXTURE_WRAP_T, ends(how >> 4)]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  };
  setUp();
  // Has the browser read a file with a picture? If it hasn't been asked yet, it is now.
  const photo = (i, down) => {      //@photos
    const name = `${i} ${down}`; if (read.has(name)) return read.get(name).dots;      //@photos
    const one = { dots: null }, most = gl.getParameter(gl.MAX_TEXTURE_SIZE), as = (o) => createImageBitmap(new Blob([bytes]), { premultiplyAlpha: 'none', colorSpaceConversion: 'none', imageOrientation: down ? 'none' : 'flipY', ...o }), bytes = world.scans.at(i).read(); read.set(name, one);      //@photos
    one.done = as().then((b) => (Math.max(b.width, b.height) <= most ? b : as({ resizeWidth: Math.max(1, Math.floor(b.width * most / Math.max(b.width, b.height))) }))).then((b) => { one.dots = b; ready++; }, () => { console.error(`three.sp: the browser can't read picture ${i + 1}`); });      //@photos
    return null;      //@photos
  };      //@photos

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
      const x = pictures[i] = gl.createTexture(); if (!w) { dots(x, 0, 0, how, from); continue; }
      const pixels = world.pixels.view(), rgba = new Uint8Array(w * h * 4); for (let k = 0; k < w * h; k++) { const c = Number(pixels[at + k]); rgba[4 * k] = c >> 16; rgba[4 * k + 1] = c >> 8; rgba[4 * k + 2] = c; rgba[4 * k + 3] = 255; }
      dots(x, w, h, Math.max(w, h) <= 16 ? how | 64 : how, rgba);
    }
    if (!pictures.includes(null)) { for (const x of read.values()) x.dots.close(); read.clear(); }      // (the graphics card has them all now)
  };

  const common = (u, look, camera) => {
    gl.uniformMatrix4fv(u.view, false, narrow(last[5])); gl.uniformMatrix4fv(u.proj, false, narrow(last[6])); gl.uniform1i(u.flatView, camera[12] > 0);
    for (const [name, i] of [['skyTop', 10], ['skyEdge', 13], ['skyGround', 16], ['fogColor', 3]]) gl.uniform3f(u[name] || null, look[i], look[i + 1], look[i + 2]);
    gl.uniform1f(u.bright || null, look[8]); gl.uniform1i(u.film || null, look[9] > 0);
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
  const draw = () => {
    if (gl.isContextLost()) return 0;
    // copies, because a list's numbers are only there until the next call into the program
    const runs = Array.from(world.runs.view(), Number), flags = Array.from(world.flags.view(), Number), [paints, look, camera, lamps, view, proj, shade, maps] = [world.paints, world.look, world.camera, world.lights, world.view, world.proj, world.shade, world.maps].map((l) => l.view().slice());
    const all = [runs, paints, look, camera, lamps, view, proj, shade, maps, [canvas.width, canvas.height, world.verts.length, world.pictures.length, ready]], other = send(runs, flags);
    if (!other && last.length && all.every((l, k) => l.length === last[k].length && l.every((x, i) => x === last[k][i]))) return calls;
    last = all; upload();
    gl.bindVertexArray(shape); gl.bindBuffer(gl.ARRAY_BUFFER, things); const lit = narrow(lamps.subarray(0, LIGHTS * 16)).slice();
    let u = null, now = null, told = [], inShadow = false;
    // One of the two programs, and what's the same for all things in this frame.
    const use = (m) => {
      if (m !== now) { now = m; u = m.u; gl.useProgram(m.p); }
      if (!told.includes(m)) {
        told.push(m); common(u, look, camera); gl.uniformMatrix4fv(u.shade, false, narrow(shade)); gl.uniform3f(u.eye, camera[0], camera[1], camera[2]); gl.uniform3f(u.ahead, -view[2], -view[6], -view[10]);
        gl.uniform2f(u.fogRange, look[6], look[7]); gl.uniform1i(u.hasSky, look[19] > 0); gl.uniform1f(u.shadowDot, 2 * look[20] / SHADOW); gl.uniform1i(u.lights, lit.length / 16); if (lit.length) gl.uniform4fv(u.lamp, lit);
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
    const skyBehind = () => { gl.useProgram(back.p); gl.bindVertexArray(quads); common(back.u, look, camera); gl.depthFunc(gl.LEQUAL); gl.disable(gl.CULL_FACE); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.depthFunc(gl.LESS); now = null; gl.bindVertexArray(shape); };
    calls = 0; const old = shaded === flags[7]; if (look[20] > 0 && !old) { start(0); shaded = flags[7]; }      // (the shadows are as they were, unless the sun sees something new)
    for (let i = 0; i < runs.length; i += 8) {
      const [first, count, lines, paint, from, many, k, steps] = runs.slice(i, i + 8), p = paint * 16, m = paint * 12;
      if (k === 0 && old) continue; if (k !== when) start(k);
      const has = (j) => maps[m + j] >= 0 && pictures[maps[m + j]], cut = maps[m + 7] > 0, rich = cut || (k > 0 && (has(0) || has(3) || has(4) || has(5)));
      use(rich ? more || (more = program(VERT, FRAG(true))) : main);
      if (k > 0 || cut) {
        const x = paints[p + 11] >= 0 ? pictures[paints[p + 11]] : null, turn = maps[m + 8] || 0; gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, x);
        gl.uniform1i(u.hasPicture, !!x); gl.uniform4f(u.again, paints[p + 12], paints[p + 13], paints[p + 14], paints[p + 15]); gl.uniform2f(u.turned, Math.cos(turn), Math.sin(turn));
      }
      if (rich) { gl.uniform1f(u.cut, maps[m + 7]); gl.uniform3f(u.bumpy, maps[m + 1], maps[m + 2], has(0) ? 1 : 0); gl.uniform1f(u.shaded, maps[m + 6]); [0, 3, 4, 5].forEach((j, n) => put(3 + n, has(j) || white)); }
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

  // ---- the frames ----
  let before = 0, time = 0, stopped = false;
  const stats = { frames: 0, think: 0, draw: 0, calls: 0 };
  const step = (dt) => {
    const box = canvas.getBoundingClientRect(), k = Math.min(devicePixelRatio || 1, 2), w = Math.max(1, Math.round(box.width * k)), h = Math.max(1, Math.round(box.height * k));
    if (canvas.width !== w) canvas.width = w; if (canvas.height !== h) canvas.height = h;
    time += dt; const t0 = performance.now();
    fns.three_frame_(state, time, dt, [mouse.x, mouse.y, mouse.down, mouse.dx, mouse.dy, mouse.wheel, mouse.tap, box.width, box.height]);
    mouse.dx = mouse.dy = mouse.wheel = mouse.tap = 0; const t1 = performance.now();
    stats.calls = draw(); stats.frames++; stats.think += t1 - t0; stats.draw += performance.now() - t1;
  };
  const loop = (now) => { if (stopped) return; try { step(before ? Math.min(0.1, (now - before) / 1000) : 0); } catch (e) { stopped = true; complain(String(e && e.message || e)); throw e; } before = now; requestAnimationFrame(loop); };
  canvas.addEventListener('webglcontextlost', (e) => e.preventDefault()); canvas.addEventListener('webglcontextrestored', setUp);
  // (the first picture that anybody sees has everything on it: photos that are there from the start are read first)
  const all = () => { upload(); return Promise.all([...read.values()].map((x) => x.done)); };
  return { start() { all().then(() => requestAnimationFrame(loop)); }, step, all, stop() { stopped = true; }, stats, gl, world, state };
}
