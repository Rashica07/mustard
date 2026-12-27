// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public enum OrbState: String, CaseIterable, Sendable, Codable { case idle, listening, thinking, speaking, working, interrupted, offline, error }

public struct OrbPose: Sendable, Equatable {
  public var spin, ripple, core, crack, flow, ring, light, colour, slip, fall, settled: Double
}

extension OrbState {
  public static let priority: [OrbState] = [.listening, .error, .interrupted, .speaking, .working, .thinking, .offline, .idle]
  public static let settleSeconds: Double = 0.35
  public var label: String {
    switch self {
    case .idle: "Ready"
    case .listening: "Listening"
    case .thinking: "Thinking"
    case .speaking: "Speaking"
    case .working: "Working"
    case .interrupted: "Interrupted"
    case .offline: "Offline"
    case .error: "Problem"
    }
  }
  public var meaning: String {
    switch self {
    case .idle: "Nothing is running"
    case .listening: "The microphone is on"
    case .thinking: "Waiting for the AI to answer"
    case .speaking: "Reading the answer aloud"
    case .working: "Running a task or a tool"
    case .interrupted: "You stopped it"
    case .offline: "The connected AI cannot be reached"
    case .error: "Something failed and needs your attention"
    }
  }
  public var fps: Int {
    switch self {
    case .idle: 12
    case .listening: 60
    case .thinking: 30
    case .speaking: 60
    case .working: 30
    case .interrupted: 12
    case .offline: 0
    case .error: 12
    }
  }
  public var pose: OrbPose {
    switch self {
    case .idle: OrbPose(spin: 0.1, ripple: 0.05, core: 1.0, crack: 0.0, flow: 0.0, ring: 0.0, light: 0.85, colour: 0.75, slip: 0.0, fall: 1.0, settled: 0.0)
    case .listening: OrbPose(spin: 0.18, ripple: 0.3, core: 0.94, crack: 0.0, flow: -1.0, ring: 0.0, light: 0.95, colour: 1.0, slip: 0.0, fall: 0.6, settled: 0.0)
    case .thinking: OrbPose(spin: 0.9, ripple: 0.55, core: 0.98, crack: 0.0, flow: 0.0, ring: 0.0, light: 0.9, colour: 0.9, slip: 0.0, fall: 2.0, settled: 0.0)
    case .speaking: OrbPose(spin: 0.2, ripple: 0.7, core: 1.04, crack: 0.0, flow: 1.0, ring: 0.0, light: 1.0, colour: 1.0, slip: 0.0, fall: 0.6, settled: 0.0)
    case .working: OrbPose(spin: 0.45, ripple: 0.15, core: 0.9, crack: 0.0, flow: 0.0, ring: 1.0, light: 0.9, colour: 0.9, slip: 0.0, fall: 0.8, settled: 0.0)
    case .interrupted: OrbPose(spin: 0.0, ripple: 0.0, core: 1.0, crack: 0.0, flow: 0.0, ring: 0.0, light: 0.65, colour: 0.4, slip: 1.0, fall: 0.0, settled: 0.0)
    case .offline: OrbPose(spin: 0.0, ripple: 0.0, core: 0.95, crack: 0.0, flow: 0.0, ring: 0.0, light: 0.12, colour: 0.0, slip: 0.0, fall: 0.0, settled: 1.0)
    case .error: OrbPose(spin: 0.0, ripple: 0.05, core: 1.0, crack: 1.0, flow: 0.0, ring: 0.0, light: 0.6, colour: 1.0, slip: 0.0, fall: 0.0, settled: 0.0)
    }
  }
}

public enum OrbShader {
  public static let source = #"""
// The Mustard orb: a crystal inside a glass sphere, with the season falling around it.
// One source for both apps. It uses only what Metal and Android's AGSL both understand:
// no #define, no out parameters, no bit operations, fixed loop lengths.
//
// p      pixel position            size   canvas size in pixels
// a.x    time in seconds           a.y    pixel cell size (1 = smooth)   a.z  tone steps (0 = smooth)   a.w  light theme 0..1
// b.x    turn angle                b.y    ripple 0..1                    b.z  core size                 b.w  crack 0..1
// c.x    flow -1 in, +1 out        c.y    ring 0..1                      c.z  light 0..1                c.w  colour 0..1
// d.x    sound level 0..1          d.y    slip 0..1                      d.z  distance fallen               d.w  settled 0..1
// e.x    sway                      e.y    speck size                     e.z  speck colour 0..1         e.w  spare
// hue    accent colour             hue2   second accent colour

float orbHash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float orbWrap(float v, float m) { return v - m * floor(v / m); }

float orbBayer2(float2 q) { float2 f = floor(q); return fract(f.x * 0.5 + f.y * f.y * 0.75); }

float orbBayer(float2 q) { return orbBayer2(q * 0.25) * 0.0625 + orbBayer2(q * 0.5) * 0.25 + orbBayer2(q); }

float3 orbTurn(float3 v, float yaw, float tilt) {
  float cy = cos(yaw); float sy = sin(yaw);
  float3 q = float3(cy * v.x + sy * v.z, v.y, cy * v.z - sy * v.x);
  float ct = cos(tilt); float st = sin(tilt);
  return float3(ct * q.x - st * q.y, st * q.x + ct * q.y, q.z);
}

float3 orbUnturn(float3 v, float yaw, float tilt) {
  float ct = cos(tilt); float st = sin(tilt);
  float3 q = float3(ct * v.x + st * v.y, ct * v.y - st * v.x, v.z);
  float cy = cos(yaw); float sy = sin(yaw);
  return float3(cy * q.x - sy * q.z, q.y, cy * q.z + sy * q.x);
}

float4 orb(float2 p, float2 size, float4 a, float4 b, float4 c, float4 d, float4 e, float3 hue, float3 hue2) {
  float t = a.x;
  float2 cellIndex = floor(p / a.y);
  float2 uv = ((cellIndex + 0.5) * a.y * 2.0 - size) / min(size.x, size.y) * 1.36;
  uv.y = -uv.y;
  float band = floor(uv.y * 5.0 + 0.5);
  uv.x += d.y * 0.16 * (orbHash(band + 3.0) - 0.5) * 2.0 * step(0.45, orbHash(band + 9.0));

  float tone = 0.0; float cover = 0.0; float tint = 0.0; float tint2 = 0.0;
  float r2 = dot(uv, uv);
  float yaw = b.x; float tilt = 0.42;
  bool inside = r2 < 1.0;
  bool core = false; bool speck = false;

  if (inside) {
    float3 n = float3(uv, -sqrt(1.0 - r2));
    float3 dir = normalize(refract(float3(0.0, 0.0, 1.0), n, 0.86));
    float rim = pow(1.0 + n.z, 2.2);
    float mist = sin(uv.x * 3.1 + t * 0.31 + 1.7 * sin(uv.y * 2.3 - t * 0.23)) * sin(uv.y * 2.7 + t * 0.19) * 0.5 + 0.5;
    cover = 1.0;
    tone = 0.05 + 0.10 * mist * c.z + 0.10 * clamp(-uv.y, 0.0, 1.0);
    tint = 0.30 * mist * mist * c.w * (0.5 - 0.5 * uv.y);

    float3 o = n;
    float push = b.y * (0.55 + 0.9 * d.x);
    o += push * 0.085 * sin(o.yzx * 5.0 + float3(t * 2.1, t * 1.7, t * 2.6));
    float side = sign(uv.x * 0.94 + uv.y * 0.34 + 0.06 * sin(uv.y * 17.0));
    o.xy += b.w * 0.10 * side * float2(0.94, 0.34) * -1.0;
    o = orbTurn(o, yaw, tilt); float3 v = orbTurn(dir, yaw, tilt);

    float near = -9.0; float near2 = -9.0; float far = 9.0; float far2 = 9.0;
    float3 nn = float3(0.0); float3 fn = float3(0.0); float nid = 0.0;
    for (int i = 0; i < 18; i++) {
      float k = float(i);
      float ringId = floor(k / 6.0);
      float ang = (k - ringId * 6.0) * 1.0471976 + 0.2;
      float lean = ringId < 0.5 ? 0.0 : (ringId < 1.5 ? 0.66 : -0.66);
      float3 q = float3(cos(ang) * sqrt(1.0 - lean * lean), lean, sin(ang) * sqrt(1.0 - lean * lean));
      float h = ringId < 0.5 ? 0.375 + 0.07 * orbHash(k + 1.0) : 0.545 + 0.10 * orbHash(k + 5.0);
      h = b.z * 0.92 * (h + 0.035 * sin(t * 0.7 + k * 2.4) * (0.35 + b.y) + 0.10 * d.x * orbHash(k + 21.0));
      float den = dot(q, v); float hit = (h - dot(q, o)) / den;
      if (den < 0.0) {
        if (hit > near) { near2 = near; near = hit; nn = q; nid = k; } else if (hit > near2) { near2 = hit; }
      } else {
        if (hit < far) { far2 = far; far = hit; fn = q; } else if (hit < far2) { far2 = hit; }
      }
    }
    if (near < far && far > 0.0) {
      core = true;
      float3 wn = orbUnturn(nn, yaw, tilt); float3 wf = orbUnturn(fn, yaw, tilt);
      float3 key = normalize(float3(-0.55, 0.72, -0.62));
      float lit = clamp(dot(wn, key), 0.0, 1.0);
      float back = clamp(dot(wf, normalize(float3(0.5, -0.45, 0.75))), 0.0, 1.0);
      float side2 = clamp(dot(wn, normalize(float3(0.85, 0.1, -0.35))), 0.0, 1.0);
      float thick = clamp((far - near) * 0.9, 0.0, 1.0);
      float spark = pow(clamp(dot(reflect(dir, wn), key), 0.0, 1.0), 18.0);
      float edge = 1.0 - smoothstep(0.012, 0.045, near - near2);
      float edgeBack = 1.0 - smoothstep(0.012, 0.05, far2 - far);
      float walk = pow(clamp(sin(t * 2.4 + nid * 2.4), 0.0, 1.0), 6.0) * clamp(b.y * 1.6, 0.0, 1.0);
      tone = 0.10 + 0.74 * lit * lit + 0.30 * pow(back, 3.0) + 0.16 * side2 + 0.7 * spark + 0.26 * walk;
      tone = tone * (0.40 + 0.60 * c.z) + 0.05 * thick;
      tone = mix(tone, 1.0, edge * 0.78 * (0.35 + 0.65 * c.z));
      tone = tone + 0.20 * edgeBack * (1.0 - edge) * c.z;
      tint = c.w * clamp(0.18 + 1.15 * pow(back, 1.5) + 0.55 * side2 * thick - 0.8 * lit - 0.6 * edge, 0.0, 1.0);
      tint2 = c.w * clamp(side2 * 1.1 - lit, 0.0, 1.0);
      float seam = abs(uv.x * 0.94 + uv.y * 0.34 + 0.06 * sin(uv.y * 17.0));
      if (b.w > 0.01 && seam < 0.035 * b.w) { tone = 0.0; tint = 1.0; }
    }
    float glint = smoothstep(0.80, 0.97, dot(n, normalize(float3(-0.52, 0.60, -0.62))));
    float lamp = step(abs(uv.x + 0.47 + 0.16 * uv.y), 0.10) * step(abs(uv.y - 0.60), 0.085);
    tone += 0.12 * glint + 0.55 * lamp * (0.4 + 0.6 * c.z);
    tone = mix(tone, 0.30 + 0.62 * clamp(0.45 + 0.55 * uv.y - 0.35 * uv.x, 0.0, 1.0) * (0.45 + 0.55 * c.z), rim * 0.92);
    tint = tint * (1.0 - rim) + rim * 0.35 * c.w * clamp(-uv.y + 0.2, 0.0, 1.0);
    if (d.w > 0.01) {
      float pile = -0.80 + 0.055 * sin(uv.x * 9.0) + 0.035 * sin(uv.x * 23.0 + 1.0);
      if (uv.y < pile + 0.10 * d.w && r2 < 0.93) { tone = max(tone, 0.55); tint = 0.0; }
    }
  }

  for (int i = 0; i < 18; i++) {
    float k = float(i);
    float h1 = orbHash(k + 31.0); float h2 = orbHash(k + 57.0); float h3 = orbHash(k + 83.0);
    float2 s = float2((h1 * 2.0 - 1.0) * 0.86 + e.x * sin(t * (0.5 + h2) + k), 0.0);
    s.y = orbWrap(h2 * 2.0 - d.z * (0.6 + 0.8 * h3) + 1.0, 2.0) - 1.0;
    float grow = 0.75 + 0.7 * h3;
    bool front = h3 > 0.45;
    bool keep = dot(s, s) < 0.80 && d.w < 0.5;
    if (abs(c.x) > 0.05 && i < 12) {
      float ph = orbWrap(h1 + t * (0.35 + 0.25 * h2) * (c.x > 0.0 ? 1.0 : -1.0), 1.0);
      float an = k * 0.5236 + 0.35 * sin(t * 0.4 + k);
      s = float2(cos(an), sin(an)) * (0.62 + 0.72 * ph);
      grow = (1.15 - 0.6 * ph) * abs(c.x) * (0.55 + 0.9 * d.x); front = true; keep = true;
    }
    if (c.y > 0.05 && i >= 6) {
      float an = (k - 6.0) * 0.5236 + t * 0.9;
      float zz = sin(an);
      s = float2(cos(an) * 1.24, sin(an) * 0.34 + cos(an) * 0.30);
      front = zz < 0.0; keep = true; grow = (1.0 - 0.35 * zz) * c.y;
      if (!front && dot(s, s) < 0.98) { keep = false; }
    }
    float half1 = e.y * grow;
    float2 gap = abs(uv - s);
    if (keep && max(gap.x, gap.y) < half1 && (front || !core)) {
      bool out1 = r2 >= 0.97;
      tone = out1 ? mix(0.62 + 0.38 * h1, 0.30 * h1, a.w) : 0.96; cover = 1.0; speck = true;
      tint = e.z * c.w * step(0.45, h2); tint2 = step(0.72, h2) * tint;
      if (tint > 0.0) { tone = out1 ? mix(0.7, 0.35, a.w) : 0.7; }
    }
  }

  tone = clamp(tone, 0.0, 1.0); tint = clamp(tint, 0.0, 1.0); tint2 = clamp(tint2, 0.0, 1.0);
  if (a.z > 0.5) {
    // Flat facets stay clean; only the glass around them is dithered.
    float grain = (core || speck) ? 0.0 : 1.0;
    float th = mix(0.5, orbBayer(cellIndex) * 0.75 + 0.02, grain);
    float steps = core ? a.z * 2.0 : a.z;
    tone = floor(tone * steps + th) / steps;
    tint = floor(tint * 4.0 + th) / 4.0;
    tint2 = step(0.5, tint2);
  }
  float3 darkInk = float3(0.035); float3 lightInk = float3(0.10);
  float3 grey = mix(mix(darkInk, lightInk, a.w), float3(0.98), tone);
  float3 colour = mix(hue, hue2, tint2);
  float3 shade = colour * (0.45 + 0.75 * tone);
  float3 rgb = clamp(mix(grey, shade, tint), 0.0, 1.0);
  return float4(rgb * cover, cover);
}
"""#
}
