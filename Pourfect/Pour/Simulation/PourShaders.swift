//
//  PourShaders.swift
//  Pourfect
//
//  Metal source for the pour simulation and renderer. Compiled at runtime with
//  `MTLCompileOptions.mathMode = .safe` so results are deterministic within a GPU family
//  (the project's default library is built with fast math).
//
//  A12 rules followed here: no Metal 3, no SIMD-group functions, no filtering of 32-bit float
//  textures (pressure/divergence are r32Float and only use read()).
//
//  Conventions: cup space p ∈ [-1, 1]², +y up the screen. Texel (i, j) ↔ p = ((i, j) + 0.5)/N·2 − 1,
//  so texture row 0 is the bottom of the cup.
//

nonisolated enum PourShaders {
    static let source = #"""
#include <metal_stdlib>
using namespace metal;

constexpr sampler linearClamp(coord::normalized, filter::linear, address::clamp_to_edge);

struct StepUniforms {
    float4 time;   // dt, t, velocity N, velocity dx
    float4 bulk0;  // surface offset, slope.xy, rim height
    float4 bulk1;  // wet centre.xy, wet radius, stretch rate
    float4 bulk2;  // wet centre velocity.xy, slosh velocity.xy
    float4 bulk3;  // swirl, bulk milk, upwelling crema, texcoord reset flags
    float4 jet0;   // stream segment start.xy, end.xy (this step)
    float4 jet1;   // stream velocity.xy, pouring, segment length
    float4 jetF;   // floatRate, floatSigma, foamTarget, mixRate
    float4 jetS;   // sinkRate, sinkSigma, sinkConsume, cremaBreak
    float4 jetD;   // dragRate, dragSigma, pushRate, pushSigma
    float4 jetP;   // push.xy, plungeRate, plungeSigma
    float4 jetM;   // mixSigma, seed, shear-thinning rate γ0 (1/s), Cross exponent
    float4 visc0;  // alpha crema, alpha foam, damping crema, damping foam
    float4 visc1;  // yield, wall band, crema compression, 0
    float4 jetL;   // float source lead (offset ahead of the impact).xy, 0, 0
};

// ---------------------------------------------------------------- helpers

inline float2 cellToCup(uint2 gid, float n) { return (float2(gid) + 0.5) / n * 2.0 - 1.0; }
inline float2 cupToUV(float2 p) { return p * 0.5 + 0.5; }

inline float bowlFloor(float r, float rim) {
    float r2 = min(r * r, 1.0);
    return rim * (1.0 - sqrt(max(1.0 - r2, 0.0)));
}
inline float bowlSlope(float r, float rim) {
    float rr = min(r, 0.9995);
    return rim * rr / sqrt(max(1.0 - rr * rr, 1e-6));
}

// x: liquid depth, y: distance to the liquid edge (positive inside the liquid).
inline float2 liquidDepthEdge(float2 p, float4 bulk0) {
    float r = length(p);
    float rim = bulk0.w;
    float eta = min(bulk0.x + dot(bulk0.yz, p), rim);
    float d = eta - bowlFloor(r, rim);
    float2 radial = r > 1e-5 ? p / r : float2(0.0);
    float2 g = bulk0.yz - bowlSlope(r, rim) * radial;
    float edge = d / max(length(g), 0.05);
    return float2(d, min(edge, 1.0 - r));
}

inline float edgeAt(texture2d<half, access::sample> bulk, float2 p) {
    return float(bulk.sample(linearClamp, cupToUV(p)).y);
}

inline float2 drift(float2 p, constant StepUniforms& U) {
    float2 d = p - U.bulk1.xy;
    float R = max(U.bulk1.z, 0.05);
    float2 v = U.bulk2.xy + U.bulk1.w * d;
    v += U.bulk2.zw * saturate(1.0 - dot(d, d) / (R * R));
    v += U.bulk3.x * float2(-d.y, d.x);
    return v;
}

struct JetLocal {
    float qFloat;   // local float source rate (1/s)
    float qSink;    // local sink rate (1/s)
    float wDrag;
    float wPush;
    float wMix;
    float wPlunge;
};

// Gaussian smeared along the stream segment of this step, normalised to unit area.
inline float gaussSeg(float d2, float s, float L) {
    return exp(-0.5 * d2 / (s * s)) / (2.0 * M_PI_F * s * s + 2.5066283 * s * L);
}

// Flat-topped (super-Gaussian) profile, unit area: foam surfaces across the whole stream
// footprint and not at all outside it, so new surface is either foam or untouched crema.
inline float flatSeg(float d2, float s, float L) {
    float u = 0.5 * d2 / (s * s);
    return exp(-u * u) / (5.5683280 * s * s + 2.5637 * s * L);
}

inline JetLocal jetAt(float2 p, constant StepUniforms& U) {
    JetLocal j;
    j.qFloat = 0.0; j.qSink = 0.0; j.wDrag = 0.0; j.wPush = 0.0; j.wMix = 0.0; j.wPlunge = 0.0;
    if (U.jet1.z < 0.5) return j;
    float2 a = U.jet0.xy;
    float2 ab = U.jet0.zw - a;
    float t = saturate(dot(p - a, ab) / max(dot(ab, ab), 1e-10));
    float2 q = a + ab * t - p;
    float d2 = dot(q, q);
    float L = U.jet1.w;
    // The low stream dips under and resurfaces just ahead of the impact (toward the push).
    float2 pf = p - U.jetL.xy;
    float tf = saturate(dot(pf - a, ab) / max(dot(ab, ab), 1e-10));
    float2 qf = a + ab * tf - pf;
    j.qFloat = U.jetF.x * flatSeg(dot(qf, qf), U.jetF.y, L);
    j.qSink = U.jetS.x * gaussSeg(d2, U.jetS.y, L);
    j.wDrag = exp(-0.5 * d2 / (U.jetD.y * U.jetD.y));
    // A fast jet entrains fluid into its wake; ahead of it the surface is sucked in, not
    // bulldozed. So the drag acts behind the moving stream and fades quickly in front.
    float sv = length(U.jet1.xy);
    if (sv > 0.05) {
        float ahead = dot(p - U.jet0.zw, U.jet1.xy / sv);
        float lead = 0.35 * U.jetD.y;
        if (ahead > 0.0) j.wDrag *= exp(-0.5 * ahead * ahead / (lead * lead));
    }
    j.wPush = exp(-0.5 * d2 / (U.jetD.w * U.jetD.w));
    j.wMix = exp(-0.5 * d2 / (U.jetM.x * U.jetM.x));
    j.wPlunge = exp(-0.5 * d2 / (U.jetP.w * U.jetP.w));
    return j;
}

inline float2 ghash(int2 c) {
    uint h = uint(c.x) * 1597334677u ^ uint(c.y) * 3812015801u;
    h ^= h >> 16; h *= 2246822519u; h ^= h >> 13; h *= 3266489917u; h ^= h >> 16;
    float a = float(h) * (6.2831853 / 4294967296.0);
    return float2(cos(a), sin(a));
}
inline float gnoise(float2 x) {
    int2 i = int2(floor(x));
    float2 f = x - floor(x);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = dot(ghash(i), f);
    float b = dot(ghash(i + int2(1, 0)), f - float2(1.0, 0.0));
    float c = dot(ghash(i + int2(0, 1)), f - float2(0.0, 1.0));
    float d = dot(ghash(i + int2(1, 1)), f - float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 1.4;
}
inline float fbm3(float2 x) {
    float s = 0.0, a = 0.5;
    for (int k = 0; k < 3; k++) { s += a * gnoise(x); x = x * 2.03 + 17.13; a *= 0.5; }
    return s;
}

// ---------------------------------------------------------------- bulk layer

kernel void bulkField(texture2d<half, access::write> outBulk [[texture(0)]],
                      constant StepUniforms& U [[buffer(0)]],
                      uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, float(outBulk.get_width()));
    float2 de = liquidDepthEdge(p, U.bulk0);
    outBulk.write(half4(half(de.x), half(de.y), 0.0h, 0.0h), gid);
}

// ---------------------------------------------------------------- source compatibility

// Sums the jet's net source over the wet region, the wet area and the wall-band area, so the
// pressure solve stays compatible (∫q = 0): a net sink is balanced by uniform upwelling, a
// net float source by downwelling in a band along the wall.
kernel void reduceSource(texture2d<half, access::sample> bulk [[texture(0)]],
                         constant StepUniforms& U [[buffer(0)]],
                         device float4* partials [[buffer(1)]],
                         uint2 gid [[thread_position_in_grid]],
                         uint2 tid [[thread_position_in_threadgroup]],
                         uint2 tgid [[threadgroup_position_in_grid]],
                         uint2 tgCount [[threadgroups_per_grid]]) {
    threadgroup float4 shared[256];
    float2 p = cellToCup(gid, U.time.z);
    float edge = edgeAt(bulk, p);
    float4 v = float4(0.0);
    if (edge > 0.0) {
        JetLocal j = jetAt(p, U);
        v = float4(j.qFloat - j.qSink, 1.0, edge < U.visc1.y ? 1.0 : 0.0, 0.0);
    }
    uint li = tid.y * 16 + tid.x;
    shared[li] = v;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for (uint s = 128; s > 0; s >>= 1) {
        if (li < s) shared[li] += shared[li + s];
        threadgroup_barrier(mem_flags::mem_threadgroup);
    }
    if (li == 0) partials[tgid.y * tgCount.x + tgid.x] = shared[0];
}

kernel void finalizeSource(constant StepUniforms& U [[buffer(0)]],
                           device const float4* partials [[buffer(1)]],
                           device float4* result [[buffer(2)]],
                           constant uint& count [[buffer(3)]],
                           uint gid [[thread_position_in_grid]]) {
    if (gid != 0) return;
    float4 s = float4(0.0);
    for (uint i = 0; i < count; i++) s += partials[i];
    float cell = U.time.w * U.time.w;
    float net = s.x * cell;
    float wetArea = s.y * cell;
    float bandArea = s.z * cell;
    float qUp = 0.0, qBand = 0.0;
    if (net < 0.0 && wetArea > 1e-4) qUp = -net / wetArea;
    else if (net > 0.0 && bandArea > 1e-4) qBand = -net / bandArea;
    result[0] = float4(qUp, qBand, net, wetArea);
}

// ---------------------------------------------------------------- surface velocity (256²)

kernel void velocityAdvect(texture2d<half, access::sample> vel [[texture(0)]],
                           texture2d<half, access::write> outHat [[texture(1)]],
                           constant StepUniforms& U [[buffer(0)]],
                           uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, U.time.z);
    float2 u = float2(vel.read(gid).xy);
    float2 back = p - (u + drift(p, U)) * U.time.x;
    outHat.write(half4(vel.sample(linearClamp, cupToUV(back))), gid);
}

// MacCormack correction + limiter, then jet forces, foam damping and yield.
kernel void velocityCorrect(texture2d<half, access::sample> vel [[texture(0)]],
                            texture2d<half, access::sample> hat [[texture(1)]],
                            texture2d<half, access::sample> bulk [[texture(2)]],
                            texture2d<half, access::read> coarse [[texture(3)]],
                            texture2d<half, access::write> outVel [[texture(4)]],
                            constant StepUniforms& U [[buffer(0)]],
                            uint2 gid [[thread_position_in_grid]]) {
    float n = U.time.z;
    float dt = U.time.x;
    float2 p = cellToCup(gid, n);
    if (edgeAt(bulk, p) <= 0.0) { outVel.write(half4(0.0h), gid); return; }
    float2 u = float2(vel.read(gid).xy);
    float2 v = u + drift(p, U);
    float2 back = p - v * dt;
    float2 fwd = p + v * dt;
    float2 corrected = float2(hat.read(gid).xy) + 0.5 * (u - float2(hat.sample(linearClamp, cupToUV(fwd)).xy));
    float2 tc = cupToUV(back) * n - 0.5;
    int2 i0 = int2(floor(tc));
    int m = int(n) - 1;
    float2 s0 = float2(vel.read(uint2(clamp(i0, 0, m))).xy);
    float2 s1 = float2(vel.read(uint2(clamp(i0 + int2(1, 0), 0, m))).xy);
    float2 s2 = float2(vel.read(uint2(clamp(i0 + int2(0, 1), 0, m))).xy);
    float2 s3 = float2(vel.read(uint2(clamp(i0 + int2(1, 1), 0, m))).xy);
    float2 un = clamp(corrected, min(min(s0, s1), min(s2, s3)), max(max(s0, s1), max(s2, s3)));

    JetLocal j = jetAt(p, U);
    // Drag: the moving stream carries the surface with it.
    un = mix(un, U.jet1.xy, 1.0 - exp(-U.jetD.x * j.wDrag * dt));
    // Push: a floating stream drives the surface forward, up to the push speed.
    float pushSpeed = length(U.jetP.xy);
    if (pushSpeed > 1e-5) {
        float2 dir = U.jetP.xy / pushSpeed;
        float along = dot(un, dir);
        float k = 1.0 - exp(-U.jetD.z * j.wPush * dt);
        un += dir * max(pushSpeed - along, 0.0) * k;
    }
    // Foam: damping and yield stress (slow foam stops dead, rafts move as a whole).
    float F = saturate(float(coarse.read(gid).x));
    un /= 1.0 + dt * (U.visc0.z + U.visc0.w * F);
    float sp = length(un);
    float y = U.visc1.x * F * dt;
    un *= sp > 1e-6 ? max(sp - y, 0.0) / sp : 0.0;
    outVel.write(half4(half2(un), 0.0h, 0.0h), gid);
}

// Variable viscosity α = ν·dt/dx² from foam thickness, shear-thinning past the yield point
// (Cross model): fresh foam sheared by the stream flows, the resting raft is stiff.
kernel void viscosityCoefficient(texture2d<half, access::read> vel [[texture(0)]],
                                 texture2d<half, access::read> coarse [[texture(1)]],
                                 texture2d<half, access::write> outAlpha [[texture(2)]],
                                 constant StepUniforms& U [[buffer(0)]],
                                 uint2 gid [[thread_position_in_grid]]) {
    int m = int(U.time.z) - 1;
    int2 g = int2(gid);
    float2 uL = float2(vel.read(uint2(clamp(g - int2(1, 0), 0, m))).xy);
    float2 uR = float2(vel.read(uint2(clamp(g + int2(1, 0), 0, m))).xy);
    float2 uB = float2(vel.read(uint2(clamp(g - int2(0, 1), 0, m))).xy);
    float2 uT = float2(vel.read(uint2(clamp(g + int2(0, 1), 0, m))).xy);
    float inv = 1.0 / (2.0 * U.time.w);
    float2 dx = (uR - uL) * inv;
    float2 dy = (uT - uB) * inv;
    float shear = sqrt(2.0 * (dx.x * dx.x + dy.y * dy.y) + (dy.x + dx.y) * (dy.x + dx.y));
    float F = float(coarse.read(gid).x);
    float thinning = 1.0 / (1.0 + pow(shear / max(U.jetM.z, 1e-3), U.jetM.w));
    float a = U.visc0.x + U.visc0.y * smoothstep(0.05, 0.8, F) * thinning;
    outAlpha.write(half4(half(a), 0.0h, 0.0h, 0.0h), gid);
}

// One Jacobi iteration of (I − dt∇·ν(F)∇) u = rhs. Dry neighbours are skipped (free slip).
kernel void viscosityJacobi(texture2d<half, access::read> rhs [[texture(0)]],
                            texture2d<half, access::read> x [[texture(1)]],
                            texture2d<half, access::read> alpha [[texture(2)]],
                            texture2d<half, access::sample> bulk [[texture(3)]],
                            texture2d<half, access::write> outX [[texture(4)]],
                            constant StepUniforms& U [[buffer(0)]],
                            uint2 gid [[thread_position_in_grid]]) {
    float n = U.time.z;
    float dx = U.time.w;
    float2 p = cellToCup(gid, n);
    if (edgeAt(bulk, p) <= 0.0) { outX.write(half4(0.0h), gid); return; }
    float ac = float(alpha.read(gid).x);
    float2 sum = float2(rhs.read(gid).xy);
    float wsum = 1.0;
    int m = int(n) - 1;
    int2 offs[4] = { int2(-1, 0), int2(1, 0), int2(0, -1), int2(0, 1) };
    for (int k = 0; k < 4; k++) {
        int2 nb = int2(gid) + offs[k];
        if (nb.x < 0 || nb.y < 0 || nb.x > m || nb.y > m) continue;
        if (edgeAt(bulk, p + float2(offs[k]) * dx) <= 0.0) continue;
        float a = 0.5 * (ac + float(alpha.read(uint2(nb)).x));
        sum += a * float2(x.read(uint2(nb)).xy);
        wsum += a;
    }
    outX.write(half4(half2(sum / wsum), 0.0h, 0.0h), gid);
}

// rhs = ∇·u − q, with q the jet source plus the compatibility term.
kernel void divergence(texture2d<half, access::read> vel [[texture(0)]],
                       texture2d<half, access::sample> bulk [[texture(1)]],
                       texture2d<float, access::write> outDiv [[texture(2)]],
                       constant StepUniforms& U [[buffer(0)]],
                       device const float4* comp [[buffer(2)]],
                       uint2 gid [[thread_position_in_grid]]) {
    float n = U.time.z;
    float dx = U.time.w;
    float2 p = cellToCup(gid, n);
    float edge = edgeAt(bulk, p);
    if (edge <= 0.0) { outDiv.write(float4(0.0), gid); return; }
    int m = int(n) - 1;
    int2 g = int2(gid);
    float2 uL = (g.x > 0 && edgeAt(bulk, p - float2(dx, 0.0)) > 0.0) ? float2(vel.read(uint2(g - int2(1, 0))).xy) : float2(0.0);
    float2 uR = (g.x < m && edgeAt(bulk, p + float2(dx, 0.0)) > 0.0) ? float2(vel.read(uint2(g + int2(1, 0))).xy) : float2(0.0);
    float2 uB = (g.y > 0 && edgeAt(bulk, p - float2(0.0, dx)) > 0.0) ? float2(vel.read(uint2(g - int2(0, 1))).xy) : float2(0.0);
    float2 uT = (g.y < m && edgeAt(bulk, p + float2(0.0, dx)) > 0.0) ? float2(vel.read(uint2(g + int2(0, 1))).xy) : float2(0.0);
    float div = (uR.x - uL.x + uT.y - uB.y) / (2.0 * dx);
    JetLocal j = jetAt(p, U);
    float4 c = comp[0];
    float q = j.qFloat - j.qSink + c.x + (edge < U.visc1.y ? c.y : 0.0);
    outDiv.write(float4(div - q), gid);
}

kernel void pressureJacobi(texture2d<float, access::read> pIn [[texture(0)]],
                           texture2d<float, access::read> rhs [[texture(1)]],
                           texture2d<half, access::sample> bulk [[texture(2)]],
                           texture2d<float, access::write> pOut [[texture(3)]],
                           constant StepUniforms& U [[buffer(0)]],
                           uint2 gid [[thread_position_in_grid]]) {
    float n = U.time.z;
    float dx = U.time.w;
    float2 p = cellToCup(gid, n);
    if (edgeAt(bulk, p) <= 0.0) { pOut.write(float4(0.0), gid); return; }
    int m = int(n) - 1;
    int2 g = int2(gid);
    float pc = pIn.read(gid).x;
    float pL = (g.x > 0 && edgeAt(bulk, p - float2(dx, 0.0)) > 0.0) ? pIn.read(uint2(g - int2(1, 0))).x : pc;
    float pR = (g.x < m && edgeAt(bulk, p + float2(dx, 0.0)) > 0.0) ? pIn.read(uint2(g + int2(1, 0))).x : pc;
    float pB = (g.y > 0 && edgeAt(bulk, p - float2(0.0, dx)) > 0.0) ? pIn.read(uint2(g - int2(0, 1))).x : pc;
    float pT = (g.y < m && edgeAt(bulk, p + float2(0.0, dx)) > 0.0) ? pIn.read(uint2(g + int2(0, 1))).x : pc;
    pOut.write(float4((pL + pR + pB + pT - dx * dx * rhs.read(gid).x) * 0.25), gid);
}

kernel void subtractGradient(texture2d<half, access::read> vel [[texture(0)]],
                             texture2d<float, access::read> pr [[texture(1)]],
                             texture2d<half, access::sample> bulk [[texture(2)]],
                             texture2d<half, access::write> outVel [[texture(3)]],
                             constant StepUniforms& U [[buffer(0)]],
                             uint2 gid [[thread_position_in_grid]]) {
    float n = U.time.z;
    float dx = U.time.w;
    float2 p = cellToCup(gid, n);
    float edge = edgeAt(bulk, p);
    if (edge <= 0.0) { outVel.write(half4(0.0h), gid); return; }
    int m = int(n) - 1;
    int2 g = int2(gid);
    float pc = pr.read(gid).x;
    float pL = (g.x > 0 && edgeAt(bulk, p - float2(dx, 0.0)) > 0.0) ? pr.read(uint2(g - int2(1, 0))).x : pc;
    float pR = (g.x < m && edgeAt(bulk, p + float2(dx, 0.0)) > 0.0) ? pr.read(uint2(g + int2(1, 0))).x : pc;
    float pB = (g.y > 0 && edgeAt(bulk, p - float2(0.0, dx)) > 0.0) ? pr.read(uint2(g - int2(0, 1))).x : pc;
    float pT = (g.y < m && edgeAt(bulk, p + float2(0.0, dx)) > 0.0) ? pr.read(uint2(g + int2(0, 1))).x : pc;
    float2 u = float2(vel.read(gid).xy) - float2(pR - pL, pT - pB) / (2.0 * dx);
    // Free-slip wall: no flow out through the liquid edge.
    if (edge < 2.0 * dx) {
        float2 ge = float2(edgeAt(bulk, p + float2(dx, 0.0)) - edgeAt(bulk, p - float2(dx, 0.0)),
                           edgeAt(bulk, p + float2(0.0, dx)) - edgeAt(bulk, p - float2(0.0, dx)));
        float lg = length(ge);
        if (lg > 1e-6) {
            float2 nOut = -ge / lg;
            u -= max(dot(u, nOut), 0.0) * nOut;
        }
    }
    float sp = length(u);
    if (sp > 6.0) u *= 6.0 / sp;
    outVel.write(half4(half2(u), 0.0h, 0.0h), gid);
}

// ---------------------------------------------------------------- materials (F, C, M, age)

kernel void materialAdvect(texture2d<half, access::sample> mat [[texture(0)]],
                           texture2d<half, access::sample> vel [[texture(1)]],
                           texture2d<half, access::write> outHat [[texture(2)]],
                           constant StepUniforms& U [[buffer(0)]],
                           uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, float(outHat.get_width()));
    float2 v = float2(vel.sample(linearClamp, cupToUV(p)).xy) + drift(p, U);
    outHat.write(mat.sample(linearClamp, cupToUV(p - v * U.time.x)), gid);
}

kernel void materialCorrect(texture2d<half, access::sample> mat [[texture(0)]],
                            texture2d<half, access::sample> hat [[texture(1)]],
                            texture2d<half, access::sample> vel [[texture(2)]],
                            texture2d<half, access::sample> bulk [[texture(3)]],
                            texture2d<half, access::write> outMat [[texture(4)]],
                            constant StepUniforms& U [[buffer(0)]],
                            device const float4* comp [[buffer(2)]],
                            uint2 gid [[thread_position_in_grid]]) {
    float n = float(outMat.get_width());
    float dt = U.time.x;
    float2 p = cellToCup(gid, n);
    float edge = edgeAt(bulk, p);
    if (edge <= 0.0) {
        // Dry ceramic: when liquid arrives here it brings fresh crema over the mixed canvas.
        outMat.write(half4(0.0h, 1.0h, half(U.bulk3.y), 0.0h), gid);
        return;
    }
    float2 v = float2(vel.sample(linearClamp, cupToUV(p)).xy) + drift(p, U);
    float2 back = p - v * dt;
    float2 fwd = p + v * dt;
    float4 cur = float4(mat.read(gid));
    float4 phi = float4(hat.read(gid)) + 0.5 * (cur - float4(hat.sample(linearClamp, cupToUV(fwd))));
    float2 tc = cupToUV(back) * n - 0.5;
    int2 i0 = int2(floor(tc));
    int m = int(n) - 1;
    float4 s0 = float4(mat.read(uint2(clamp(i0, 0, m))));
    float4 s1 = float4(mat.read(uint2(clamp(i0 + int2(1, 0), 0, m))));
    float4 s2 = float4(mat.read(uint2(clamp(i0 + int2(0, 1), 0, m))));
    float4 s3 = float4(mat.read(uint2(clamp(i0 + int2(1, 1), 0, m))));
    phi = clamp(phi, min(min(s0, s1), min(s2, s3)), max(max(s0, s1), max(s2, s3)));
    float F = phi.x, C = phi.y, M = phi.z, age = phi.w;

    JetLocal j = jetAt(p, U);
    // Foam surfacing at the stream: new surface carries foam.
    float dep = 1.0 - exp(-j.qFloat * dt);
    F = mix(F, U.jetF.z, dep);
    age = mix(age, 0.0, dep);
    // Near-threshold stream: foam is churned into the canvas (muddy white).
    float dF = F * (1.0 - exp(-U.jetF.w * j.wMix * dt));
    F -= dF;
    M = min(1.0, M + dF * 0.7);
    // Sink: foam and crema are dragged under along the stream line.
    float cons = 1.0 - exp(-j.qSink * U.jetS.z * dt);
    F *= 1.0 - cons;
    C = mix(C, U.bulk3.z, cons * U.jetS.w);
    // Milk boiling up around a plunging stream lightens the canvas and breaks the crema.
    float pl = 1.0 - exp(-U.jetP.z * j.wPlunge * dt);
    M = mix(M, 1.0, pl);
    C = mix(C, U.bulk3.z, pl * U.jetS.w);
    // Upwelling that balances a net sink brings the mixed bulk liquid to the surface.
    float4 c = comp[0];
    float up = 1.0 - exp(-c.x * dt);
    M = mix(M, U.bulk3.y, up);
    C = mix(C, U.bulk3.z, up);
    // Downwelling at the wall compresses the crema into a darker ring.
    if (edge < U.visc1.y && c.y < 0.0) C = min(1.5, C * (1.0 + (-c.y) * dt * U.visc1.z));
    age += dt / 60.0;
    outMat.write(half4(half(max(F, 0.0)), half(C), half(M), half(age)), gid);
}

kernel void texcoordAdvect(texture2d<half, access::sample> tc [[texture(0)]],
                           texture2d<half, access::read> vel [[texture(1)]],
                           texture2d<half, access::sample> bulk [[texture(2)]],
                           texture2d<half, access::write> outTc [[texture(3)]],
                           constant StepUniforms& U [[buffer(0)]],
                           uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, U.time.z);
    if (edgeAt(bulk, p) <= 0.0) { outTc.write(half4(half2(p), half2(p)), gid); return; }
    float2 v = float2(vel.read(gid).xy) + drift(p, U);
    float4 X = float4(tc.sample(linearClamp, cupToUV(p - v * U.time.x)));
    uint flags = uint(U.bulk3.w);
    if (flags & 1u) X.xy = p;
    if (flags & 2u) X.zw = p;
    outTc.write(half4(X), gid);
}

// ---------------------------------------------------------------- init / clear

kernel void initMaterials(texture2d<half, access::write> outMat [[texture(0)]],
                          constant StepUniforms& U [[buffer(0)]],
                          uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, float(outMat.get_width()));
    float seed = U.jetM.y;
    // Fresh crema: thick, with large soft variations in concentration.
    float c = 1.0 + 0.03 * fbm3(p * 2.0 + seed);
    outMat.write(half4(0.0h, half(c), 0.0h, 0.0h), gid);
}

kernel void initTexcoords(texture2d<half, access::write> outTc [[texture(0)]],
                          uint2 gid [[thread_position_in_grid]]) {
    float2 p = cellToCup(gid, float(outTc.get_width()));
    outTc.write(half4(half2(p), half2(p)), gid);
}

kernel void clearHalf(texture2d<half, access::write> outT [[texture(0)]],
                      uint2 gid [[thread_position_in_grid]]) {
    outT.write(half4(0.0h), gid);
}

kernel void clearFloat(texture2d<float, access::write> outT [[texture(0)]],
                       uint2 gid [[thread_position_in_grid]]) {
    outT.write(float4(0.0), gid);
}

// ---------------------------------------------------------------- rendering

struct RenderUniforms {
    float4 view;       // cup centre (px).xy, cup radius (px), time
    float4 gravity;    // gravity (cup frame).xyz, foam opacity k
    float4 bulk0;      // surface offset, slope.xy, rim height
    float4 background; // linear rgb, lip width
    float4 blend;      // texcoord weights A, B, material texel (uv), foam relief
    float4 misc;       // eye height above rim, exposure, 0, 0
    float4 art;        // overlay: reveal front, reveal width, guide opacity, outline opacity
    float4 art2;       // overlay: guide done share, overlay on, 0, 0
};

// The guided pour's art (DECISIONS "Guided two-stage pour"): r8 masks in cup space, row 0 at
// the top of the screen, so v is flipped against the material field.
struct ArtTextures {
    texture2d<half, access::sample> before;
    texture2d<half, access::sample> after;
    texture2d<half, access::sample> reveal;
    texture2d<half, access::sample> guide;
    texture2d<half, access::sample> outline;
};

inline float2 artUV(float2 uv) { return float2(uv.x, 1.0 - uv.y); }

// Art milk coverage at a material uv: the move's "after" wherever the reveal front has passed.
inline float artCoverage(float2 uv, constant RenderUniforms& R, ArtTextures A) {
    if (R.art2.y < 0.5) return 0.0;
    float2 a = artUV(uv);
    float b = float(A.before.sample(linearClamp, a).r);
    float n = float(A.after.sample(linearClamp, a).r);
    float t = float(A.reveal.sample(linearClamp, a).r);
    float w = R.art.y;
    float front = R.art.x * (1.0 + 2.0 * w) - w;
    return mix(b, n, smoothstep(t - w, t + w, front));
}

// Foam thickness at a uv: simulated foam, or the art's, whichever is more.
inline float foamAt(float2 uv, texture2d<half, access::sample> mat, constant RenderUniforms& R, ArtTextures A) {
    float simF = max(float(mat.sample(linearClamp, uv).x), 0.0);
    float a = artCoverage(uv, R, A);
    // Coverage → thickness through the renderer's opacity curve (alpha = 1 − e^{−kF}).
    float artF = -log(max(1.0 - 0.985 * a, 1e-3)) / max(R.gravity.w, 1e-3);
    return max(simF, artF);
}

struct VSOut { float4 position [[position]]; };

vertex VSOut fullscreenVertex(uint vid [[vertex_id]]) {
    float2 pos = float2(float((vid << 1) & 2), float(vid & 2));
    VSOut o;
    o.position = float4(pos * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

inline float3 srgb(float r, float g, float b) { return pow(float3(r, g, b) / 255.0, float3(2.2)); }

struct LightRig {
    float3 up;
    float3 L1; float3 c1; float r1;   // window: large, low, warm
    float3 L2; float3 c2; float r2;   // ceiling softbox: small, high
};

inline float3 lightDir(float3 fwd, float3 right, float3 up, float az, float el) {
    return normalize(cos(el) * (cos(az) * fwd + sin(az) * right) + sin(el) * up);
}

// Lights are fixed in the world; the cup (phone) turns under them, so highlights slide.
inline LightRig makeRig(float3 gravity) {
    LightRig rig;
    float3 up = normalize(-gravity);
    float3 f = float3(0.0, 1.0, 0.0) - up * up.y;
    if (length(f) < 1e-3) f = float3(1.0, 0.0, 0.0) - up * up.x;
    float3 fwd = normalize(f);
    float3 right = cross(fwd, up);
    rig.up = up;
    rig.L1 = lightDir(fwd, right, up, 0.55, 0.62);
    rig.c1 = float3(1.0, 0.96, 0.90) * 0.42;
    rig.r1 = 0.35;
    rig.L2 = lightDir(fwd, right, up, -0.25, 1.36);
    rig.c2 = float3(1.0, 0.98, 0.95) * 0.36;
    rig.r2 = 0.05;
    return rig;
}

inline float D_GGX(float NoH, float a) {
    float a2 = a * a;
    float d = NoH * NoH * (a2 - 1.0) + 1.0;
    return a2 / (M_PI_F * d * d);
}
inline float visSmith(float NoV, float NoL, float a) {
    float k = a * 0.5;
    float gv = NoV / (NoV * (1.0 - k) + k);
    float gl = NoL / (NoL * (1.0 - k) + k);
    return gv * gl / max(4.0 * NoV * NoL, 1e-4);
}
inline float schlick(float c, float f0) { return f0 + (1.0 - f0) * pow(1.0 - saturate(c), 5.0); }

// GGX + Schlick for a disc light; the light's size widens the lobe (representative-point trick).
inline float specGGX(float3 N, float3 V, float3 L, float rough, float lightRadius, float f0) {
    float NoL = saturate(dot(N, L));
    if (NoL <= 0.0) return 0.0;
    float3 H = normalize(V + L);
    float NoV = max(dot(N, V), 1e-3);
    float a = max(rough * rough, 0.002);
    float aEff = saturate(a + 0.25 * lightRadius);
    return D_GGX(saturate(dot(N, H)), aEff) * visSmith(NoV, NoL, aEff) * schlick(dot(V, H), f0) * NoL;
}

inline float3 ambient(float3 N, LightRig rig) {
    float t = 0.5 + 0.5 * dot(N, rig.up);
    return mix(float3(0.20, 0.19, 0.18), float3(0.34, 0.34, 0.35), t);
}

inline float3 envReflect(float3 R, LightRig rig) {
    float e = dot(R, rig.up);
    return mix(float3(0.08, 0.07, 0.06), float3(0.75, 0.75, 0.77), smoothstep(-0.2, 0.9, e));
}

// The rim shadows the liquid and the bowl wall on the side away from a light.
inline float rimShadow(float2 p, float z, float3 L, float rim) {
    float2 l = L.xy;
    float a = dot(l, l);
    if (L.z <= 0.0) return 0.0;
    if (a < 1e-6) return 1.0;
    float b = dot(p, l);
    float c = dot(p, p) - 1.0;
    float t = (-b + sqrt(max(b * b - a * c, 0.0))) / a;
    return smoothstep(rim - 0.05, rim + 0.05, z + t * L.z);
}

inline float bowlAO(float r, float z, float rim) {
    float below = max(rim - z, 0.0);
    float ao = mix(0.62, 1.0, exp(-below * 0.7));
    ao *= 1.0 - 0.22 * exp(-max(1.0 - r, 0.0) / 0.07) * saturate(below * 3.0);
    return ao;
}

// Fine tiger flecks: small dark specks, slightly elongated by the gentle warp, mostly absent.
inline float cremaFleck(float2 x) {
    float2 w = float2(gnoise(x * 14.0), gnoise(x * 14.0 + float2(5.2, 1.3)));
    float n = gnoise(x * float2(55.0, 70.0) + w * 0.8);
    return smoothstep(0.25, 0.75, n);
}

inline float3 shadeSurface(float3 albedo, float3 N, float3 V, float3 P, float2 p, float rough, float f0,
                           float ao, float rim, LightRig rig, float wrap, float bounce) {
    float s1 = rimShadow(p, P.z, rig.L1, rim);
    float s2 = rimShadow(p, P.z, rig.L2, rim);
    float d1 = saturate((dot(N, rig.L1) + wrap) / (1.0 + wrap));
    float d2 = saturate((dot(N, rig.L2) + wrap) / (1.0 + wrap));
    float3 diffuse = albedo * (ambient(N, rig) * ao * bounce + rig.c1 * d1 * s1 + rig.c2 * d2 * s2);
    float NoV = max(dot(N, V), 1e-3);
    // Lights are small and bright compared with their diffuse contribution (HDR soft boxes).
    float3 spec = rig.c1 * 3.5 * specGGX(N, V, rig.L1, rough, rig.r1, f0) * s1
                + rig.c2 * 12.0 * specGGX(N, V, rig.L2, rough, rig.r2, f0) * s2
                + envReflect(reflect(-V, N), rig) * schlick(NoV, f0) * ao;
    return diffuse + spec;
}

inline float3 shadeLiquid(float2 p, float eta, float edge, float2 outward, float px,
                          constant RenderUniforms& R, LightRig rig,
                          texture2d<half, access::sample> mat, texture2d<half, access::sample> tc,
                          ArtTextures A) {
    float2 uv = cupToUV(p);
    float4 m = float4(mat.sample(linearClamp, uv));
    float F = foamAt(uv, mat, R, A);
    float C = m.y;
    float M = saturate(m.z);
    float age = m.w;

    // Foam relief: thick foam sits slightly proud of the crema.
    float o = 4.0 * R.blend.z;
    float Fl = foamAt(uv - float2(o, 0.0), mat, R, A);
    float Fr = foamAt(uv + float2(o, 0.0), mat, R, A);
    float Fb = foamAt(uv - float2(0.0, o), mat, R, A);
    float Ft = foamAt(uv + float2(0.0, o), mat, R, A);
    float2 gradF = float2(Fr - Fl, Ft - Fb) / (4.0 * o);
    float3 N = float3(-R.bulk0.yz, 1.0);
    N.xy -= gradF * R.blend.w * smoothstep(0.0, 0.25, max(max(Fl, Fr), max(Fb, Ft)));
    // Meniscus: the surface climbs ~2 mm up the ceramic.
    float men = exp(-max(edge, 0.0) / 0.045);
    N.xy -= outward * men * 0.85;
    N = normalize(N);

    // Crema: an even hazelnut brown. Tiger flecking is fine (~1 mm) and low contrast, on
    // advected texture coordinates (two phase-offset sets) so it drifts with the surface.
    float4 X = float4(tc.sample(linearClamp, uv));
    float fleck = R.blend.x * cremaFleck(X.xy) + R.blend.y * cremaFleck(X.zw);
    float soft = R.blend.x * gnoise(X.xy * 9.0) + R.blend.y * gnoise(X.zw * 9.0);
    float3 crema = srgb(160.0, 100.0, 54.0);
    crema *= 1.0 + 0.035 * soft;                         // soft, broad variation
    crema = mix(crema, srgb(122.0, 70.0, 36.0), fleck * 0.38);
    // Older, compressed crema at the wall: a darker reddish-brown ring.
    float ring = exp(-max(edge, 0.0) / 0.07);
    crema = mix(crema, srgb(112.0, 56.0, 30.0), saturate(ring * 0.55 + 0.6 * saturate(C - 1.0)));
    float3 espresso = srgb(70.0, 38.0, 20.0);
    float3 canvas = mix(espresso, crema, saturate(0.35 + 0.65 * C));
    // Milk that went under lightens the canvas toward caramel and evens out the flecks.
    float3 milky = srgb(178.0, 124.0, 78.0);
    canvas = mix(canvas, milky, smoothstep(0.0, 1.0, M) * 0.55);
    // Where foam meets crema they mix: a thin lighter-brown halo around fresh white.
    float oh = 10.0 * R.blend.z;
    float near = 0.25 * (foamAt(uv + float2(oh, 0.0), mat, R, A) + foamAt(uv - float2(oh, 0.0), mat, R, A)
                       + foamAt(uv + float2(0.0, oh), mat, R, A) + foamAt(uv - float2(0.0, oh), mat, R, A));
    canvas = mix(canvas, srgb(196.0, 150.0, 108.0), saturate(near * 1.6) * (1.0 - saturate(F * 4.0)) * 0.45);

    // The guide, drawn on the coffee under the milk: the goal's faint outline, and the line to
    // follow now, fading where it has been poured.
    if (R.art2.y > 0.5) {
        float2 a = artUV(uv);
        // Under the milk: hidden wherever foam covers the coffee, thin foam included.
        float under = exp(-3.0 * R.gravity.w * F);
        float outline = float(A.outline.sample(linearClamp, a).r) * R.art.w * under;
        float2 g = float2(A.guide.sample(linearClamp, a).rg);
        float done = smoothstep(R.art2.x + 0.01, R.art2.x - 0.01, g.y) * step(0.001, R.art2.x);
        float line = g.x * R.art.z * mix(1.0, 0.25, done) * under;
        canvas = mix(canvas, srgb(232.0, 206.0, 170.0), saturate(outline * 0.5));
        canvas = mix(canvas, srgb(250.0, 240.0, 222.0), saturate(line * 0.85));
    }

    float k = R.gravity.w;
    float alpha = 1.0 - exp(-k * F);
    float3 foam = srgb(248.0, 244.0, 236.0) * (1.0 - 0.05 * saturate(age * 3.0));
    // Thin foam over crema reads as a warm translucent veil, not grey.
    float3 veil = mix(canvas, foam, 0.35);
    float3 albedo = mix(canvas, mix(veil, foam, alpha), alpha);
    // Foam piled against the wall climbs the meniscus.
    albedo = mix(albedo, foam, men * alpha * 0.4);

    float rough = mix(0.14, 0.32, alpha);
    float3 P = float3(p, eta);
    float3 V = normalize(float3(0.0, 0.0, R.bulk0.w + R.misc.x) - P);
    float r = length(p);
    float ao = bowlAO(r, eta, R.bulk0.w);
    float3 col = shadeSurface(albedo, N, V, P, p, rough, 0.02, ao, R.bulk0.w, rig, mix(0.0, 0.5, alpha), 1.0);
    // Contact line: a thin dark seam where the liquid meets the ceramic.
    col *= mix(0.6, 1.0, smoothstep(0.0, max(0.005, 2.0 * px), edge));
    return col;
}

inline float3 shadeBowl(float2 p, float r, float above, constant RenderUniforms& R, LightRig rig) {
    float rim = R.bulk0.w;
    float z = bowlFloor(r, rim);
    float2 radial = r > 1e-5 ? p / r : float2(0.0, 1.0);
    float sl = min(bowlSlope(r, rim), 25.0);
    float3 N = normalize(float3(-sl * radial, 1.0));
    float3 albedo = srgb(240.0, 237.0, 231.0);
    // A wet film just above the liquid line, slightly darker and glossier.
    float wet = exp(-max(above, 0.0) / 0.02);
    albedo *= mix(1.0, 0.82, wet);
    float3 P = float3(p, z);
    float3 V = normalize(float3(0.0, 0.0, rim + R.misc.x) - P);
    return shadeSurface(albedo, N, V, P, p, mix(0.22, 0.12, wet), 0.045, bowlAO(r, z, rim), rim, rig, 0.3, 1.8);
}

inline float3 shadeLip(float2 p, float r, constant RenderUniforms& R, LightRig rig) {
    float lip = R.background.w;
    float rim = R.bulk0.w;
    float u = saturate((r - 1.0) / lip);
    float x = 2.0 * u - 1.0;
    float h = sqrt(max(1.0 - x * x, 0.0));
    float dzdr = -x / max(h, 0.12);
    float2 radial = r > 1e-5 ? p / r : float2(0.0, 1.0);
    float3 N = normalize(float3(-dzdr * radial, 1.0));
    float3 P = float3(p, rim + 0.5 * lip * h);
    float3 V = normalize(float3(0.0, 0.0, rim + R.misc.x) - P);
    float3 albedo = srgb(243.0, 240.0, 234.0);
    return shadeSurface(albedo, N, V, P, p, 0.16, 0.045, 1.0, rim + lip, rig, 0.3, 1.5);
}

inline float3 shadeBackground(float2 p, float r, constant RenderUniforms& R, LightRig rig) {
    float3 base = R.background.rgb;
    float lip = R.background.w;
    // Soft shadow of the cup on the surface it stands on, away from the window light.
    float2 off = -rig.L1.xy / max(rig.L1.z, 0.35) * 0.9;
    float ds = length(p - off);
    float shadow = smoothstep(0.8, 1.55, ds);
    float contact = 1.0 - 0.12 * exp(-max(r - 1.0 - lip, 0.0) / 0.06);
    return base * mix(0.78, 1.0, shadow) * contact;
}

inline float3 toneMap(float3 c) {
    float3 knee = float3(0.82);
    float3 over = max(c - knee, 0.0);
    return min(c, knee) + (1.0 - knee) * (1.0 - exp(-over / (1.0 - knee)));
}

fragment float4 cupFragment(VSOut in [[stage_in]],
                            constant RenderUniforms& R [[buffer(0)]],
                            texture2d<half, access::sample> mat [[texture(0)]],
                            texture2d<half, access::sample> tc [[texture(1)]],
                            texture2d<half, access::sample> artBefore [[texture(2)]],
                            texture2d<half, access::sample> artAfter [[texture(3)]],
                            texture2d<half, access::sample> artReveal [[texture(4)]],
                            texture2d<half, access::sample> artGuide [[texture(5)]],
                            texture2d<half, access::sample> artOutline [[texture(6)]]) {
    ArtTextures A = { artBefore, artAfter, artReveal, artGuide, artOutline };
    float2 p = float2(in.position.x - R.view.x, R.view.y - in.position.y) / R.view.z;
    float px = 1.0 / R.view.z;
    float r = length(p);
    float lip = R.background.w;
    LightRig rig = makeRig(R.gravity.xyz);

    float3 col = shadeBackground(p, r, R, rig);
    if (r < 1.0 + lip + 2.0 * px) {
        float3 lipC = shadeLip(p, r, R, rig);
        col = mix(col, lipC, smoothstep(1.0 + lip + px, 1.0 + lip - px, r));
    }
    if (r < 1.0 + 2.0 * px) {
        float rim = R.bulk0.w;
        float rr = min(r, 0.9995);
        float eta = min(R.bulk0.x + dot(R.bulk0.yz, p), rim);
        float d = eta - bowlFloor(rr, rim);
        float2 radial = r > 1e-5 ? p / r : float2(0.0, 1.0);
        float2 g = R.bulk0.yz - bowlSlope(rr, rim) * radial;
        float lg = max(length(g), 0.05);
        float edge = min(d / lg, 1.0 - r);
        float2 outward = length(g) > 1e-4 ? -g / length(g) : radial;
        float liquid = smoothstep(-px, px, edge);
        float3 inner = float3(0.0);
        if (liquid < 1.0) inner = shadeBowl(p, rr, -edge, R, rig);
        if (liquid > 0.0) inner = mix(inner, shadeLiquid(p, eta, edge, outward, px, R, rig, mat, tc, A), liquid);
        col = mix(col, inner, smoothstep(1.0 + px, 1.0 - px, r));
    }
    return float4(toneMap(col * R.misc.y), 1.0);
}
"""#
}
