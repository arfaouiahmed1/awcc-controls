#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // item size in pixels
    vec4 cornerRadii;   // (topLeft, topRight, bottomRight, bottomLeft) in px
    float lavaPhase;    // pre-integrated monotonic magma phase (never multiplied by varying heat)
    float firePhase;    // pre-integrated monotonic flame phase (never multiplied by varying heat)
    float windPhase;    // pre-integrated monotonic wind phase (never multiplied by varying gust/speed)
    float lava;         // 0..1 magma heat intensity
    float fire;         // 0..1 live flame intensity
    float wind;         // 0..1 air enable
    float windSpeed;    // 0..1 fan speed factor
    float dir;          // +1 flows right (rotor on left), -1 flows left (rotor on right)
    float gust;         // 0..1 organic gust / alert boost
    float intensity;    // 0..1 overall surface presence
    vec4 lavaCrust;
    vec4 lavaMid;
    vec4 lavaCore;
    vec4 fireTip;
    vec4 fireMid;
    vec4 fireCore;
    vec4 windColor;
    vec4 windHighlight;
};

// Fast branchless 2D value noise + 2-octave FBM (no pow() calls in hot loops for low GPU cost).
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
    return 0.62 * vnoise(p) + 0.38 * vnoise(p * 2.07 + vec2(13.4, 7.1));
}

// Analytical rounded-rectangle SDF (qt_TexCoord0 has y=0 at top, y=1 at bottom).
float sdRoundBox(vec2 p, vec2 b, vec4 r) {
    vec2 rr = (p.x > 0.0) ? vec2(r.y, r.z) : vec2(r.x, r.w);
    float rad = (p.y > 0.0) ? rr.y : rr.x;
    rad = clamp(rad, 0.0, min(b.x, b.y));
    vec2 q = abs(p) - b + vec2(rad);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
}

void main() {
    vec2 safeSize = max(size, vec2(1.0));
    vec2 uv = qt_TexCoord0;
    vec2 px = (uv - 0.5) * safeSize;
    float sd = sdRoundBox(px, safeSize * 0.5, cornerRadii);
    float mask = 1.0 - smoothstep(-0.75, 0.75, sd);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float aspect = safeSize.x / safeSize.y;
    vec4 col = vec4(0.0);

    // ---- Lava: domain-warped magma convection, buoyant plumes, glowing volcanic veins & rising embers.
    if (lava > 0.01) {
        float visAspect = min(aspect, 5.2);
        float vx = uv.x * visAspect;
        vec2 lp = vec2(vx, uv.y) * 2.15;

        vec2 flow1 = vec2(sin(lavaPhase * 0.22 + lp.y * 0.85) * 0.28, lavaPhase * 0.42);
        float n1 = fbm2(lp + flow1);
        float n2 = fbm2(lp * 1.45 + vec2(n1 * 1.35, lavaPhase * 0.46) + vec2(3.1, -1.7));

        float plumes = 0.0;
        float sizeScale = 0.65 + 0.55 * lava;
        for (int i = 0; i < 4; i++) {
            float fi = float(i);
            float cx = visAspect * (0.16 + 0.22 * fi + 0.13 * sin(lavaPhase * (0.18 + 0.035 * fi) + fi * 2.3));
            float rise = fract(0.18 * fi + lavaPhase * (0.065 + 0.02 * fi));
            float cy = 1.15 - rise * 1.32;
            float rx = (0.36 + 0.09 * sin(lavaPhase * 0.28 + fi * 1.9)) * sizeScale;
            float ry = (0.28 + 0.07 * cos(lavaPhase * 0.24 + fi * 2.5)) * sizeScale;
            vec2 d = vec2(vx - cx, uv.y - cy) / vec2(rx, ry);
            float arc = rise * (1.0 - rise) * 4.0;
            plumes += exp(-dot(d, d) * 1.30) * (0.65 + 0.35 * arc);
        }

        float wave = 0.07 * sin(lp.x * 1.6 + lavaPhase * 0.65) + 0.05 * (n1 - 0.5);
        float poolEdge = 1.04 - lava * 0.44 + wave;
        float pool = smoothstep(poolEdge - 0.32, poolEdge + 0.08, uv.y);

        float field = pool * 0.90 + plumes * (0.46 + 0.32 * lava) + (n2 - 0.42) * (0.50 + 0.24 * lava);
        float body = smoothstep(0.32, 0.84, field);

        float ridge = clamp(1.0 - abs(n2 * 2.0 - 1.0), 0.0, 1.0);
        float veins = ridge * ridge * ridge * body;
        float hotCenter = smoothstep(0.76, 1.42, field);

        vec3 magma = mix(lavaCrust.rgb, lavaMid.rgb, smoothstep(0.24, 0.80, field));
        magma = mix(magma, lavaCore.rgb, clamp(hotCenter * 0.82 + veins * (0.64 + 0.32 * lava), 0.0, 1.0));

        float glow = smoothstep(0.08, 0.54, field) * (1.0 - body * 0.65);
        float lavaAlpha = (body * 0.52 + glow * 0.26 + veins * 0.22) * (0.34 + 0.66 * lava);

        if (lava > 0.28) {
            float emberVis = smoothstep(0.28, 0.72, lava);
            float embers = 0.0;
            for (int e = 0; e < 3; e++) {
                float fe = float(e);
                float life = fract(lavaPhase * (0.18 + 0.055 * fe) + fe * 0.33);
                float ex = visAspect * fract(0.16 + 0.31 * fe + 0.06 * sin(lavaPhase * 0.6 + fe * 4.1));
                ex += 0.09 * sin(life * 7.5 + fe * 2.4);
                float ey = 1.02 - life * 1.06;
                vec2 ed = vec2(vx - ex, uv.y - ey);
                float arc = life * (1.0 - life) * 4.0;
                embers = max(embers, exp(-dot(ed, ed) * 160.0) * arc);
            }
            magma = mix(magma, lavaCore.rgb, clamp(embers * 0.95, 0.0, 1.0));
            lavaAlpha = max(lavaAlpha, embers * 0.78 * emberVis);
        }

        col = vec4(magma, clamp(lavaAlpha * intensity, 0.0, 0.88));
    }

    // ---- Fire: energetic upward-licking flames (4-octave warped turbulence) that lean with Air.
    if (fire > 0.01) {
        float visAspect = min(aspect, 5.4);
        float vx = uv.x * visAspect;
        float h = 1.0 - uv.y;
        float ft = firePhase;

        float lean = wind * dir * (0.30 + 0.55 * windSpeed + 0.35 * gust) * (h * sqrt(max(h, 0.001)));
        vec2 fp = vec2(vx - lean * 0.85, uv.y);

        float sway = 0.14 * sin(fp.x * 2.6 + ft * 1.10) * h;
        float w1 = fbm2(vec2(fp.x * 2.7 + sway, fp.y * 1.85 + ft * 0.88));
        float turb = fbm2(vec2(fp.x * 3.8 + (w1 - 0.5) * 1.55, fp.y * 2.4 + ft * 1.45));

        float reach = (0.34 + 0.58 * fire) * (1.0 + wind * gust * 0.14);
        float verticalProfile = 1.0 - smoothstep(0.0, reach, h);
        float tongues = verticalProfile * 1.12 + (turb - 0.36) * (0.85 + 0.45 * fire) * (0.35 + 0.65 * (1.0 - h * 0.45));

        float hearth = exp(-h * h * (8.0 - 4.0 * fire)) * (0.65 + 0.35 * fire);
        float flameField = max(tongues, hearth);

        float outerMask = smoothstep(0.24, 0.58, flameField);
        float midMask = smoothstep(0.50, 0.88, flameField);
        float coreMask = smoothstep(0.90, 1.30, flameField);

        vec3 fRgb = mix(fireTip.rgb, fireMid.rgb, midMask);
        fRgb = mix(fRgb, fireCore.rgb, coreMask);

        float halo = smoothstep(0.06, 0.42, flameField) * (1.0 - outerMask * 0.70);
        float fa = (outerMask * 0.56 + halo * 0.22 + coreMask * 0.16) * (0.36 + 0.64 * fire);

        float cinders = 0.0;
        for (int s = 0; s < 4; s++) {
            float fs = float(s);
            float life = fract(ft * (0.20 + 0.055 * fs) + fs * 0.26);
            float startX = visAspect * fract(0.12 + 0.25 * fs + 0.04 * sin(ft * 0.35 + fs * 3.1));
            float drift = wind * dir * (0.35 + 0.80 * windSpeed + 0.35 * gust) * life;
            float sx = mod(startX + drift + 0.08 * sin(life * 9.0 + fs * 2.1), visAspect);
            float sy = 0.98 - life * (0.72 + 0.32 * fire);
            vec2 sd2 = vec2((vx - sx) * 1.4, (uv.y - sy) * 1.2);
            float arc = life * (1.0 - life) * 4.0;
            cinders = max(cinders, exp(-dot(sd2, sd2) * 190.0) * arc);
        }
        fRgb = mix(fRgb, fireCore.rgb, clamp(cinders * 0.95, 0.0, 1.0));
        fa = max(fa, cinders * 0.85 * (0.4 + 0.6 * fire));

        fa = clamp(fa * intensity, 0.0, 0.90);
        col.rgb = mix(col.rgb, fRgb, fa / (col.a + fa + 1e-4));
        col.a = col.a + fa * (1.0 - col.a);
    }

    // ---- Wind (Air): multi-depth aerodynamic slipstreams, luminous comet streaks & carried air motes.
    if (wind > 0.01) {
        float pxX = uv.x * aspect;
        float along = dir > 0.0 ? uv.x : (1.0 - uv.x);
        float wakeSpread = 0.48 + 0.52 * smoothstep(0.0, 0.56, along);
        float hEdge = smoothstep(0.0, 0.08, along) * smoothstep(0.0, 0.14, 1.0 - along);

        float draft = 0.0;
        for (int b = 0; b < 2; b++) {
            float fb = float(b);
            float lane = mix(0.5, 0.28 + 0.44 * fb, wakeSpread);
            float wave = (0.075 + 0.025 * gust) * sin(pxX * (0.72 + 0.18 * fb) - dir * windPhase * (0.72 + 0.14 * fb) + fb * 2.5);
            float bandDist = uv.y - (lane + wave);
            float band = exp(-bandDist * bandDist * 22.0);
            float swell = 0.55 + 0.45 * sin(along * 4.2 - windPhase * (0.9 + 0.25 * fb) + fb * 1.8);
            draft = max(draft, band * swell * hEdge);
        }

        float streakBody = 0.0;
        float streakTip = 0.0;
        for (int k = 0; k < 5; k++) {
            float fk = float(k);
            float laneY = 0.14 + 0.18 * fk;
            float baseY = mix(0.5, laneY, wakeSpread);
            float curl = (0.062 + 0.032 * gust) * sin(pxX * (0.95 + 0.24 * fk) - dir * windPhase * (0.85 + 0.16 * fk) + fk * 1.75)
                       + 0.024 * sin(pxX * 2.35 - dir * windPhase * 1.15 + fk * 0.9);
            float yk = baseY + curl;
            float pxDist = abs(uv.y - yk) * safeSize.y;
            float halfWidth = (0.65 + 0.30 * mod(fk, 2.0)) + gust * 0.55;
            float line = 1.0 - smoothstep(0.30, halfWidth + 1.05, pxDist);

            float stretch = 0.62 + 0.22 * mod(fk, 3.0);
            float speedMul = 0.44 + 0.12 * fk;
            float u = fract(along * stretch - windPhase * speedMul + fk * 0.27);
            float head = smoothstep(1.0, 0.84, u);
            float tRaw = smoothstep(0.05, 0.84, u);
            float tail = tRaw * tRaw;
            float tipRaw = smoothstep(0.50, 0.86, u);
            float tip = head * tipRaw * tipRaw;

            float weight = line * head * tail * hEdge;
            streakBody = max(streakBody, weight);
            streakTip = max(streakTip, line * tip * hEdge);
        }

        float motes = 0.0;
        float moteDrive = smoothstep(0.15, 0.60, windSpeed + gust * 0.5);
        if (moteDrive > 0.01) {
            float yInv = safeSize.y / max(6.0, safeSize.y * 0.095);
            for (int m = 0; m < 3; m++) {
                float fm = float(m);
                float mx = fract(windPhase * (0.68 + 0.20 * fm) + fm * 0.35);
                float my = mix(0.5, 0.22 + 0.28 * fm, wakeSpread)
                         + 0.045 * sin(mx * 8.0 + windPhase * 0.6 + fm * 2.2);
                vec2 md = vec2((along - mx) * 4.6, (uv.y - my) * yInv);
                motes = max(motes, exp(-dot(md, md) * 4.2) * hEdge);
            }
            motes *= moteDrive;
        }

        float windStrength = 0.28 + 0.44 * windSpeed + 0.26 * gust;
        float wa = (draft * 0.24 + streakBody * 0.68 + motes * 0.52) * wind * windStrength * intensity;
        wa = clamp(wa, 0.0, 0.86);
        vec3 wRgb = mix(windColor.rgb, windHighlight.rgb, clamp(streakTip * 0.90 + motes * 0.95, 0.0, 1.0));
        col.rgb = mix(col.rgb, wRgb, wa / (col.a + wa + 1e-4));
        col.a = col.a + wa * (1.0 - col.a);
    }

    float outAlpha = col.a * mask * qt_Opacity;
    fragColor = vec4(col.rgb * outAlpha, outAlpha);
}
