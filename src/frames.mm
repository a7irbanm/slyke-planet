#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include <cmath>
#include <algorithm>
#include <cstdio>
#include <cstdlib>
using namespace std;
using C = CGContextRef;
C g;
const int W = 1280, H = 720, FPS = 30, NF = 8 * FPS;
double tau = 2 * M_PI;

struct rgb {
  double r, g, b, a;

  rgb(int hex = 0xffffff, double v = 1)
      : r((hex >> 16) / 255.), g(((hex >> 8) & 255) / 255.), b((hex & 255) / 255.), a(v) {}

  rgb opacity(double v) {
    auto c = *this;
    c.a *= v;
    return c;
  }
};

rgb mix(rgb a, rgb b, double k) {
  a.r += (b.r - a.r) * k;
  a.g += (b.g - a.g) * k;
  a.b += (b.b - a.b) * k;
  a.a += (b.a - a.a) * k;
  return a;
}

double clamp01(double v) { return min(1., max(0., v)); }

double ease(double a, double b, double t) {
  double m = clamp01((t - a) / (b - a));
  return m * m * (3 - 2 * m);
}

double rnd(int i) {
  double v = sin(i * 16.34 + 7.992) * 20932.951;
  return v - floor(v);
}

void save() { CGContextSaveGState(g); }

void restore() { CGContextRestoreGState(g); }

void at(double x, double y, double s = 1., double angle = 0.) {
  save();
  CGContextTranslateCTM(g, x, y);
  CGContextRotateCTM(g, angle);
  CGContextScaleCTM(g, s, s);
}

void scale(double x, double y) { CGContextScaleCTM(g, x, y); }

void fill(rgb c) { CGContextSetRGBFillColor(g, c.r, c.g, c.b, c.a); }

void color(rgb c) { CGContextSetRGBStrokeColor(g, c.r, c.g, c.b, c.a); }

void width(double w) { CGContextSetLineWidth(g, w); }

void dot(double x, double y, double rx, double ry, rgb c) {
  fill(c);
  CGContextFillEllipseInRect(g, CGRectMake(x - rx, y - ry, rx * 2, ry * 2));
}

void ring(double x, double y, double rx, double ry, double w, rgb c) {
  color(c);
  width(w);
  CGContextStrokeEllipseInRect(g, CGRectMake(x - rx, y - ry, rx * 2, ry * 2));
}

void box(rgb c) {
  fill(c);
  CGContextFillRect(g, CGRectMake(0, 0, W, H));
}

void start(double x, double y) {
  CGContextBeginPath(g);
  CGContextMoveToPoint(g, x, y);
}

void line(double x, double y) { CGContextAddLineToPoint(g, x, y); }

void curve(double a, double b, double c, double d, double e, double f) {
  CGContextAddCurveToPoint(g, a, b, c, d, e, f);
}

void closeit() { CGContextClosePath(g); }

void trace(rgb c, double w) {
  color(c);
  width(w);
  CGContextStrokePath(g);
}

void paint(rgb c) {
  fill(c);
  CGContextFillPath(g);
}

CGColorSpaceRef cs;

CGGradientRef grad(rgb c, rgb d) {
  CGFloat p[] = {c.r, c.g, c.b, c.a, d.r, d.g, d.b, d.a};
  return CGGradientCreateWithColorComponents(cs, p, NULL, 2);
}

void linear(double a, double b, double x, double y, rgb u, rgb v) {
  CGGradientRef l = grad(u, v);
  CGContextDrawLinearGradient(g, l, {a, b}, {x, y}, 3);
  CGGradientRelease(l);
}

void shaded(double a, double b, double x, double y, rgb u, rgb v, rgb edge, double w = 2) {
  auto path = CGContextCopyPath(g);
  save();
  CGContextClip(g);
  linear(a, b, x, y, u, v);
  restore();
  CGContextAddPath(g, path);
  trace(edge, w);
  CGPathRelease(path);
}

void halo(double x, double y, double r, rgb c) {
  auto l = grad(c, c.opacity(0));
  CGContextDrawRadialGradient(g, l, {x, y}, 0, {x, y}, r, 0);
  CGGradientRelease(l);
}

void flare(double x, double y, double s, rgb c, double rot = 0) {
  at(x, y, s, rot);
  start(0, -1);
  curve(.08, -.18, .11, -.1, .82, 0);
  curve(.13, .1, .08, .15, 0, 1);
  curve(-.08, .2, -.1, .1, -.82, 0);
  curve(-.12, -.09, -.09, -.2, 0, -1);
  paint(c);
  restore();
}

void face(double x, double y, double s, double k, double blink) {
  at(x, y, s);
  for (int i : {-1, 1}) {
    double ex = i * 27 + k;
    double h = max(.07, 1 - blink);
    dot(ex + i * 9, 11, 9, 4.1, rgb(0xff8699, .62));
    at(ex, 0);
    scale(1, h);
    dot(0, 0, 11, 14, rgb(0x251343));
    dot(.5, -2, 9, 10, rgb(0x090d2e));
    dot(-3, -6, 4, 4, 0xffffff);
    dot(4, 4, 2, 2, 0xbdeaff);
    restore();
  }
  start(k - 6, 10);
  curve(k - 4, 17, k + 4, 17, k + 6, 10);
  trace(0x49204a, 3);
  restore();
}

double wink(double t, double a) { return exp(-pow((a - t) / .047, 2)); }

CGImageRef bg[4];

void loadBG(const char *path) {
  NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
  CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
  if (!src) {
    fprintf(stderr, "Cannot load %s\n", path);
    exit(1);
  }
  CGImageRef sheet = CGImageSourceCreateImageAtIndex(src, 0, NULL);
  if (!sheet) {
    fprintf(stderr, "Cannot decode %s\n", path);
    exit(1);
  }
  int w = CGImageGetWidth(sheet) / 2, h = CGImageGetHeight(sheet) / 2;
  fprintf(stderr, "Plate panels %d x %d\n", w, h);
  for (int i = 0; i < 4; i++) {
    bg[i] = CGImageCreateWithImageInRect(
        sheet, CGRectMake((i % 2) * w + 5, (i / 2) * h + 5, w - 10, h - 10));
  }
  CGImageRelease(sheet);
  CFRelease(src);
}

void plate(int i, double zoom, double pan, double tilt) {
  CGImageRef im = bg[i];
  save();
  double w = CGImageGetWidth(im), h = CGImageGetHeight(im), z = max(W / w, H / h) * zoom;
  CGContextTranslateCTM(g, (W - w * z) * pan, H - (H - h * z) * tilt);
  scale(1, -1);
  CGContextDrawImage(g, CGRectMake(0, 0, w * z, h * z), im);
  restore();
}

void slyke(double x, double y, double s, double t, double power, double ang = 0, int mirror = 1) {
  at(x, y, s, ang);
  scale(mirror, 1);
  auto hi = mix(0xedff56, 0xff97ff, power), mid = mix(0x8cf002, 0xc52aff, power),
       lo = mix(0x218227, 0x5513c7, power);
  halo(0, 0, 165, mid.opacity(.72));
  halo(0, 0, 107, hi.opacity(.65));
  for (int j = 0; j < 5; j++) {
    double a = j * 22. - 54, h = sin(t * 8 + j * 1.4) * 17, b = -171 + j * 28 + 7 * cos(t * 7 + j),
           v = 56 + j * 8 + h;
    start(a - 14, 14);
    curve(a - 32, 53 + h, b + 43, v - 22, b, v);
    curve(b + 47, v + 3, a + 18, 72 + h, a + 14, 20);
    closeit();
    shaded(0, 25, 0, 88, lo, mid, hi, 2.2);
    start(a + 4, 28);
    curve(a - 6, 59 + h, b + 22, v - 4, b + 10, v - 2);
    trace(rgb(0xffffff, .45), 1.5);
  }
  double a = sin(t * 8);
  scale(1 - .045 * a, 1 + .053 * a);
  start(-81, 14);
  curve(-82, -24, -55, -69, -7, -69);
  curve(43, -72, 80, -27, 84, 9);
  curve(91, 42, 52, 53, 9, 52);
  curve(-24, 52, -86, 52, -81, 14);
  closeit();
  shaded(-20, -67, 2, 50, hi, lo, 0xfffece, 3);
  dot(1, -3, 75, 48, mid.opacity(.53));
  halo(-18, -18, 57, hi.opacity(.54));
  start(-72, -6);
  curve(-47, -66, 2, -77, 49, -38);
  trace(rgb(0xffffff, .61), 3.4);
  at(-42, -43, 1, -.56);
  dot(0, 0, 15, 6, rgb(0xffffff, .85));
  restore();
  dot(-61, -24, 4, 5, 0xffffff);
  for (int j = 0; j < 9; j++) {
    dot(-64 + j * 15, 35 + 3 * sin(j * 5 + t * 5), 2.5, 1.8, hi);
  }
  face(21, -1, 1.09, 2, wink(fmod(t + 0.38, 2.0), 1));
  restore();
}

void drippy(double x, double y, double s, double t, double full, double ang) {
  at(x, y, s, ang);
  auto hi = mix(0xfffecd, 0xff9c97, full), mid = mix(0xffa5a1, 0xff2240, full),
       lo = mix(0xffd653, 0xce024f, full);
  halo(0, 0, 150, mid.opacity(.5));
  double a = sin(t * 6);
  scale(1 - .06 * a, 1 + .06 * a);
  double p = 18 * sin(t * 4);
  start(p, -112);
  curve(p - 13, -63, -74, -41, -76, 10);
  curve(-78, 79, 71, 90, 76, 15);
  curve(81, -43, p + 11, -73, p, -112);
  closeit();
  shaded(0, -61, 0, 52, mid, lo, 0xfffbca, 3.4);
  halo(-15, -4, 61, mid);
  halo(4, 46, 43, hi.opacity(.58));
  start(p, -97);
  curve(p - 13, -49, -68, -22, -65, 6);
  trace(rgb(0xffeeee, .6), 3);
  start(-61, 30);
  curve(-45, 60, 37, 77, 65, 21);
  trace(hi.opacity(.82), 4);
  at(-43, -28, 1, .68);
  dot(0, 0, 7, 15, rgb(0xffffff, .84));
  restore();
  dot(-56, -9, 4, 5, 0xffffff);
  for (int j = 0; j < 11; j++) {
    double u = -47 + j * 9;
    double v = 45 - 40 * fmod(t * .65 + rnd(j), 1.);
    dot(u, v, 1 + rnd(j) * 2, 1 + rnd(j) * 2, rgb(0xfff4aa, .68));
  }
  face(4, 5, 1, 0, wink(fmod(t, 2.), 1.16));
  restore();
}

void ray(double x, double y, double s, double t, double bank, double power) {
  at(x, y, s, bank);
  double u = t * 5.8, flap = sin(u), slow = cos(u);
  start(2, 1);
  curve(-145, 15, -211, -46 - 57 * slow, -346, 4 + 40 * flap);
  trace(0xffe6ef, 9);
  start(2, 1);
  curve(-145, 15, -211, -46 - 57 * slow, -346, 4 + 40 * flap);
  trace(0xeb76f4, 5);
  halo(-345, 4 + 40 * flap, 38, rgb(0xfa71ff, .85));
  flare(-345, 4 + 40 * flap, 12, 0xffd8fc);
  halo(0, 0, 237, rgb(0xff4bf2, .23 + power * .35));
  for (int d : {1, -1}) {
    double tip = -74 - 107 * flap + d * 35 * slow, l = d * 246 + d * 33 * flap - d * 18, b = d * 60;
    double ys = d * 9;
    start(-83, 21);
    curve(l * .41, -13 + tip * .19, l * .73, tip + 54, l, tip);
    curve(l * 1.04, tip - 12, l * .9, tip - 16, l * .8, tip - 14);
    curve(l * .46, tip - 6, b, -62, 21, -44);
    curve(39, -24, 70, 11, 63, 22);
    curve(17, 59, -58, 24, -83, 21);
    closeit();
    shaded(0, min(tip - 10, -44.), 0, 49, mix(0xffa2e9, 0xfff1d7, power),
           d > 0 ? 0xe72ab1 : 0xb52dca, 0xffdfed, 3.4);
    start(l * .94, tip - 6);
    curve(l * .65, tip + 8, l * .5, -53 + tip * .19, 5, -26);
    trace(rgb(0xfff5ec, .74), 3);
    for (int j = 1; j < 8; j++) {
      double f = .19 + j * .09;
      double xx = l * f, yy = tip * f * f - 26 + 4 * sin(j + u);
      dot(xx, yy, 2.5 + 2 * sin(f * M_PI), 2.3, rgb(0xfff5da, .88));
    }
    halo(l, tip, 42 + power * 34, rgb(0xffbcec, .55 + power * .38));
    flare(l, tip, 8 + power * 13, 0xfffeec);
  }
  start(-104, 10);
  curve(-37, 10, -19, -45, 37, -49);
  curve(83, -56, 121, -9, 113, 20);
  curve(103, 66, 35, 64, -6, 42);
  curve(-45, 21, -81, 26, -104, 10);
  closeit();
  shaded(12, -43, 21, 55, 0xff78db, 0xf74798, 0xffe2fc, 2.8);
  start(-29, 30);
  curve(26, 51, 86, 55, 110, 14);
  curve(101, 73, 35, 61, -29, 30);
  paint(0xffebcd);
  start(-27, 0);
  curve(18, -46, 39, -46, 61, -42);
  trace(rgb(0xfffafa, .8), 4);
  at(7, -23, 1, -.48);
  dot(0, 0, 11, 4, 0xffdeff);
  restore();
  face(64, -1, 1.09, 0, wink(t, .92));
  flare(36, -30, 7 + power * 7, 0xfffede);
  restore();
}

void dust(double t, int n, int type) {
  for (int i = 0; i < n; i++) {
    double d = rnd(i + 32), y = fmod(1500 + rnd(i + 543) * 820. - t * (18 + 39 * d), 820) - 50,
           x = fmod(rnd(i + 225) * 1480. + 1500 + t * (15 + d * 84), 1480) - 100;
    double s = (1.2 + 3 * d) * (.6 + .4 * sin(i * 67 + t * 6));
    rgb c = type == 1 ? 0xbffbff : 0xffed94;
    if (i % 6 == 0) {
      halo(x, y, s * 5, c.opacity(.66));
      flare(x, y, s * 2.2, 0xfffeeb, t * .15);
    } else
      dot(x, y, s * .67, s * .67, c.opacity(.77));
  }
}

void render(double t) {
  CGContextSetLineCap(g, kCGLineCapRound);
  CGContextSetLineJoin(g, kCGLineJoinRound);
  CGContextSetInterpolationQuality(g, kCGInterpolationHigh);
  if (t < 2.1) {
    double f = t / 2.1;
    plate(0, 1.10, .2 + .64 * f, .6);
    double y = 344 - 183 * ease(-.5, 2.6, t), x = 967 - 47 * f;
    box(rgb(0x291447, .43 * (1 - ease(.03, 1.55, t))));
    halo(x, y, 334, rgb(0xffb553, .7));
    halo(x, y, 131, rgb(0xffef91, .88));
    dot(x, y, 50, 50, 0xffffda);
    for (int i = 0; i < 18; i++) {
      at(x, y, 1, i * tau / 18 + .12 * t);
      start(-11, 39);
      line(0, 152 + 68 * sin(i * 2));
      line(11, 39);
      paint(rgb(0xfffcaf, .135));
      restore();
    }
    slyke(151 + 324 * f, 384 - 138 * f + 15 * sin(7 * t), .43 + .12 * f, t + .33, ease(1.2, 1.6, t),
          -.09);
    double a = ease(.66, 1.15, t), xx = 286 + 492 * f, yy = 364 - 96 * f + 28 * cos(t * 5);
    for (int i = 0; i < 33; i++) {
      double m = fmod(rnd(i) + t * 1.3, 1.);
      double q = xx - (80 + m * 239), b = yy + 48 + sin(i * 24 + t * 4) * 54 * m;
      flare(q, b, (1 - m) * 7, mix(0xeaff5a, 0xffbcff, a));
    }
    slyke(xx, yy, 1.07 + f * .51, t, a, -.13 + .13 * cos(t * 5));
    double ch = sin(M_PI * a);
    if (ch > 0.01) {
      halo(xx, yy, 208, rgb(0xffefc1, .55 * ch));
      ring(xx, yy, 125 + 126 * a, 84 + 104 * a, 3, rgb(0xffffec, ch * .84));
      for (int j = 0; j < 12; j++) {
        double r = .52 * j;
        flare(xx + (122 + a * 72) * cos(r), yy + (85 + a * 72) * sin(r), ch * 15, 0xffffff);
      }
    }
    dust(t, 69, 0);
  } else if (t < 3.9) {
    double u = t - 2.1, f = u / 1.8;
    plate(1, 1.015 + .10 * f, .48, .68);
    for (int j = 0; j < 55; j++) {
      double x = 189 + rnd(j) * 900, y = 529 + rnd(j + 44) * 133,
             w = (1 + sin(t * 7 + j * 83)) * 10;
      dot(x, y, w, 1.35, rgb(0xb7ffff, .52));
    }
    double a = ease(.12, .97, u), lift = ease(.4, 1.53, u), x = 575 + 145 * f,
           y = 548 - lift * 290 + 16 * sin(7 * u);
    drippy(337 + 38 * f, 478 + sin(u * 5) * 13, .66, t, .05, .14);
    drippy(944 - 64 * f, 444 + 25 * sin(u * 4.4), .64, t + .3, .95, -.15);
    for (int i = 0; i < 4; i++) {
      double z = fmod(.55 * u + .25 * i, 1.);
      ring(630, 562, 31 + z * 262, 7 + z * 34, 3, rgb(0xe2ffff, (1 - z) * .79));
    }
    save();
    CGContextClipToRect(g, CGRectMake(0, 0, W, 566));
    drippy(x, y, 1.07 + .34 * a, u, a, -.14 + .14 * sin(4 * u));
    restore();
    for (int i = 0; i < 23; i++) {
      double time = u - .38 - rnd(i + 70) * .27;
      double xx = 620 + time * (rnd(i) - .5) * 770,
             yy = 562 - (280 + rnd(i + 14) * 572) * time + 805 * time * time;
      if (time > 0 && yy < 562) {
        dot(xx, yy, 3 + rnd(i) * 5, 5 + rnd(i) * 7, 0x91fafe);
        dot(xx - 1, yy - 2, 2, 2, 0xffffff);
      }
    }
    dust(u, 68, 1);
  } else if (t < 6.0) {
    double u = t - 3.9, f = u / 2.1;
    plate(2, 1.12 - .08 * f, .71 - .36 * f, .5);
    for (int i = 0; i < 47; i++) {
      double x = fmod(4600 + rnd(i) * 1850 - u * (660 + rnd(i + 21) * 605), 1850) - 290,
             y = rnd(i + 95) * 603 + 49;
      start(x, y);
      curve(x + 45, y - 4, x + 75, y - 32, x + rnd(i + 341) * 140 + 95, y - 41);
      trace(rgb(i % 2 == 0 ? 0xd4b1ff : 0x55ffed, .1 + rnd(i + 73) * .2), .7 + rnd(i) * 2.8);
    }
    double w = ease(.55, .95, u) * (1 - ease(1.27, 1.98, u)), x = 178 + 864 * f,
           y = 360 + 95 * cos(3.2 * u) - 44 * sin(6 * u), z = .58 + .88 * sin(f * M_PI * .8);
    if (w > 0) {
      for (int i = 0; i < 3; i++) {
        double a = fmod(.89 * u + i / 3., 1.);
        ring(x, y, 69 + 416 * a, 43 + 321 * a, 3, rgb(0xffbbf7, w * (1 - a) * .68));
      }
    }
    ray(x, y, z, u, .24 * sin(3 * u) - .12, w);
    for (int i = 0; i < 29; i++) {
      double a = fmod(rnd(i) + u, 1.);
      flare(x - z * (304 + a * 249), y + sin(u * 6 + i) * 60 * z + (1 - a) * 27, (1 - a) * 9,
            0xffd6ff);
    }
  } else {
    double u = t - 6, f = u / 2;
    plate(3, 1.08 - .065 * f, .49, .56);
    ray(464 + 312 * f, 227 - 34 * sin(u * 3), .41, u + .9, .02, .4);
    double shield = ease(-.24, .97, u);
    save();
    CGContextClipToRect(g, CGRectMake(0, 0, W, 602));
    double r = 116 + 443 * shield;
    halo(640, 595, r, rgb(0xd877fe, .21));
    ring(640, 595, r, r * .67, 5, rgb(0xffbcff, .83 - .38 * shield));
    ring(640, 595, r - 9, r * .67 - 6, 2, rgb(0xcc96ff, .7));
    for (int i = 0; i < 29; i++) {
      double a = M_PI * rnd(i);
      flare(640 + r * cos(a), 595 - r * .67 * sin(a), 4 + 4 * sin(t * 6 + i), 0xfffbdd);
    }
    restore();
    double a = ease(0, 1.26, u);
    dot(384, 586, 97, 13, rgb(0x37124b, .24));
    dot(793, 588, 94, 14, rgb(0x37124b, .24));
    slyke(137 + 321 * a, 408 + 82 * a + 15 * sin(t * 6), 1.12, t, 1., -.21 * (1 - a));
    drippy(1058 - 236 * a, 437 + 75 * a + 11 * sin(6 * t + .3), 1.06, t, 1., -.11);
    slyke(644 + 43 * (1 - a), 310 + 30 * a + 13 * sin(6 * u), .64, t + .2, .05, -.03, -1);
    dust(u, 95, 0);
  }
}

C bitmap(void *p, int w, int h, int stride) {
  return CGBitmapContextCreate(p, w, h, 8, stride, cs,
                               kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
}

void draw(C c, int i) {
  g = c;
  save();
  CGContextTranslateCTM(c, 0, H);
  scale(1, -1);
  render(i / (double)FPS);
  restore();
}

int main() {
  @autoreleasepool {
    cs = CGColorSpaceCreateDeviceRGB();
    loadBG("assets/set.png");
    C ctx = bitmap(NULL, W, H, 4 * W);
    for (int i = 0; i < NF; i++) {
      @autoreleasepool {
        draw(ctx, i);
        if (fwrite(CGBitmapContextGetData(ctx), 1, H * W * 4, stdout) != W * H * 4)
          return 2;
      }
    }
    CGContextRelease(ctx);
  }
  return 0;
}
