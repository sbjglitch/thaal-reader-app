#version 460 core

// A page rolling up from its right edge around a vertical cylinder, as
// when turning to the next page (UI/UX §7.3, turning pages; Page curl).
//
// The page is uPage, drawn over the whole area. The cylinder's axis is the
// vertical line x = uCurl (logical pixels from the left); the part of the
// page right of the axis is wrapped around it and laid back over the page,
// showing its back. Where the page has gone, the page below shows through,
// darkened by a soft shadow near the roll.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uCurl;
uniform float uRadius;
// 1 when uPage holds the page; 0 draws plain paper (uPaper) instead.
uniform float uHasPage;
// Straight (not premultiplied) colours.
uniform vec4 uPaper;
uniform vec4 uShadow;
uniform sampler2D uPage;

out vec4 fragColor;

const float PI = 3.14159265;

vec3 frontAt(float x, float y) {
  if (uHasPage < 0.5) return uPaper.rgb;
  // Premultiplied; the view leaves some areas clear (EPUB margins), which
  // show the paper as they do on screen.
  vec4 c = texture(uPage, vec2(x / uSize.x, y / uSize.y));
  return c.rgb + uPaper.rgb * (1.0 - c.a);
}

// The back of the page: paper, with the print showing through faintly.
vec3 backAt(float x, float y) {
  return mix(uPaper.rgb, frontAt(x, y), 0.1);
}

vec4 opaque(vec3 rgb) {
  return vec4(rgb, 1.0);
}

// The shadow alone, over the page below; premultiplied.
vec4 shadow(float strength) {
  float a = clamp(uShadow.a * strength, 0.0, 1.0);
  return vec4(uShadow.rgb * a, a);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float x = p.x;
  float y = p.y;
  float r = uRadius;
  float d = x - uCurl;

  if (d > r) {
    // Past the roll: only the shadow it casts on the page below.
    fragColor = shadow(1.0 - smoothstep(0.0, 1.5 * r, d - r));
    return;
  }

  if (d >= 0.0) {
    // On the roll. Its top shows the back of the page further along; its
    // underside, the front, nearer the axis.
    float theta = asin(clamp(d / r, 0.0, 1.0));
    float top = uCurl + r * (PI - theta);
    float under = uCurl + r * theta;
    if (top <= uSize.x) {
      // Lit from above: brightest at the crest.
      float light = 0.82 + 0.18 * cos(theta);
      fragColor = opaque(backAt(top, y) * light);
      return;
    }
    if (under <= uSize.x) {
      // Turning away from the light towards the edge of the roll.
      float light = 0.7 + 0.3 * cos(theta);
      fragColor = opaque(frontAt(under, y) * light);
      return;
    }
    fragColor = shadow(1.0);
    return;
  }

  // Left of the axis: the part laid back over the page, else the page.
  float over = uCurl + PI * r - d;
  if (over <= uSize.x) {
    fragColor = opaque(backAt(over, y) * 0.96);
    return;
  }
  // A thin shadow along the edge of the part laid over.
  float edge = 2.0 * uCurl + PI * r - uSize.x;
  float darken = 0.0;
  if (edge < uCurl) {
    darken = uShadow.a * 0.6 * (1.0 - smoothstep(0.0, 0.4 * r, edge - x));
  }
  fragColor = opaque(mix(frontAt(x, y), uShadow.rgb, darken));
}
