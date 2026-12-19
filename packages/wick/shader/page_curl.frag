#include <flutter/runtime_effect.glsl>

// 仿真翻页（折叠卷曲模型）。
//
// 坐标以屏幕高度为单位归一化：y 向下，x ∈ [0, aspect]。
// uCorner 是翻起的页角，uFinger 是卷曲推进到的位置（像素）：
//   e = normalize(uFinger - uCorner)      卷曲推进方向（从页角指向书页内侧）
//   D = |uFinger - uCorner|               折痕到页角起点的距离
//   r = min(R_MAX, D / π)                 卷边半径，随拉动增长并饱和
//   qEdge = 2D - πr                       翻起页角的落点
// 任意点 p 到页角起点沿 e 的投影 q = dot(p - corner, e) 划分四个区域：
//   q < D - r          已露出的下一页，卷边在其上投下软阴影
//   q ∈ [D - r, D]     卷边（半圆柱外表面，显示页背），法线随弧面变化
//   q ∈ [D, qEdge]     翻起的页背（平躺，带折痕处的接触阴影）
//   q > qEdge          尚未翻起的当前页，页背自由边在其上投下阴影
// 页背与卷边通过材料坐标 m 反查原书页内容，形成轻微的透印（BLEED）。

uniform vec2 uResolution;      // 视口像素尺寸
uniform vec2 uCorner;          // 翻起的页角（像素）
uniform vec2 uFinger;          // 卷曲推进点（像素）
uniform vec3 uBackColor;       // 页背纸色（sRGB 0..1）
uniform sampler2D uCurrentPage; // 被翻起的书页
uniform sampler2D uNextPage;    // 露出的下一页

out vec4 fragColor;

const float PI = 3.14159265359;
const float R_MAX = 0.075;
const float BLEED = 0.07;
const float SH_UNDER = 0.42;
const float SH_FLAP = 0.24;
const float W_UNDER_MIN = 0.055;
const float W_FLAP = 0.030;
const float AMBIENT = 0.60;
const float DIFFUSE = 0.50;
const float SHEEN = 0.16;
const float FOLD_AO = 0.10;
// 光源方向（屏幕坐标：x 向右、y 向下、z 指向读者），来自左上方。
const vec3 LIGHT = vec3(-0.4511, -0.5514, 0.7018);
// 半程向量 H = normalize(LIGHT + V)，V = (0, 0, 1)。
const vec3 HALF = vec3(-0.2445, -0.2989, 0.9224);

void main() {
  vec2 res = uResolution;
  float aspect = res.x / res.y;
  float invH = 1.0 / res.y;
  vec2 uv = FlutterFragCoord().xy / res;

  vec4 cur = texture(uCurrentPage, uv);

  vec2 corner = uCorner * invH;
  vec2 finger = uFinger * invH;
  vec2 delta = finger - corner;
  float D = length(delta);
  if (D < 1e-4) {
    fragColor = cur;
    return;
  }
  vec2 e = delta / D;

  float r = min(R_MAX, D / PI);
  float qEdge = 2.0 * D - PI * r;
  float aa = 0.6 * invH;

  vec2 p = FlutterFragCoord().xy * invH;
  float q = dot(p - corner, e);

  // --- 1. 已露出的下一页 / 尚未翻起的当前页 ---
  vec4 nxt = texture(uNextPage, uv);
  vec3 col;
  if (q < D - r) {
    float dist = (D - r) - q;
    float wu = max(W_UNDER_MIN, 1.6 * r);
    float sh = SH_UNDER * pow(1.0 - smoothstep(0.0, wu, dist), 1.6);
    col = nxt.rgb * (1.0 - sh);
  } else if (q > qEdge) {
    float dist = q - qEdge;
    float sh = SH_FLAP * pow(1.0 - smoothstep(0.0, W_FLAP, dist), 1.6);
    col = cur.rgb * (1.0 - sh);
  } else {
    col = cur.rgb;
  }
  vec3 baseCol = col;

  // --- 2. 卷边：半圆柱外表面，显示页背 ---
  if (q >= D - r - aa && q <= D + aa) {
    float u = clamp((D - q) / r, 0.0, 1.0);
    float phi = PI - asin(u);
    float m = D - r * phi;
    vec2 src = p + (m - q) * e;
    float inside = step(0.0, src.x) * step(src.x, aspect) * step(0.0, src.y) * step(src.y, 1.0);
    vec3 printCol = texture(uCurrentPage, clamp(vec2(src.x / aspect, src.y), 0.0, 1.0)).rgb;
    vec3 base = mix(uBackColor, printCol, BLEED * inside);

    float nz = sqrt(max(1.0 - u * u, 0.0));
    vec3 N = vec3(-u * e.x, -u * e.y, nz);
    float ndl = max(dot(N, LIGHT), 0.0);
    float shade = (AMBIENT + DIFFUSE * ndl) / (AMBIENT + DIFFUSE * LIGHT.z);
    float ndh = max(dot(N, HALF), 0.0);
    float spec = SHEEN * pow(ndh, 32.0);

    vec3 rollCol = base * shade + vec3(spec);
    float mRoll = smoothstep(D - r - aa, D - r + aa, q) * (1.0 - smoothstep(D - aa, D + aa, q));
    col = mix(col, rollCol, mRoll);
  }

  // --- 3. 翻起的页背：q ∈ [D, qEdge] ---
  float mFlap = smoothstep(D - aa, D + aa, q) * (1.0 - smoothstep(qEdge - aa, qEdge + aa, q));
  if (mFlap > 0.0) {
    float m = qEdge - q;
    vec2 src = p + (m - q) * e;
    float inside = step(0.0, src.x) * step(src.x, aspect) * step(0.0, src.y) * step(src.y, 1.0);
    vec3 printCol = texture(uCurrentPage, clamp(vec2(src.x / aspect, src.y), 0.0, 1.0)).rgb;
    vec3 base = mix(uBackColor, printCol, BLEED * inside);
    float ao = 1.0 - FOLD_AO * exp(-max(q - D, 0.0) / max(0.5 * r, 1e-4));
    col = mix(col, base * ao, mFlap);
  }

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
