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
const int W = 1280, H = 720, FPS = 30, NF = 20 * FPS;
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

#include "slyke.inc"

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
           d > 0 ? 0xb53093 : 0x7429a3, 0xffdfed, 1.65);
    for (int h = 0; h < 6; h++) {
      double f = h * .14;
      start(0, -20 + f * 44);
      curve(l * .4, -60 + tip * .06 + f * 52, l * .49, tip + 20 + f * 34, l * (.85 - .4 * f),
            tip - 7 + f * 61);
      trace(rgb(0xffdfcf, .25), 1.45);
    }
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
  shaded(12, -43, 21, 55, 0xff8bde, 0x9e217c, 0xffe2fc, 1.7);
  ovalGlow(53, -16, 65, 43, rgb(0xffc6b9, .72));
  for (int j = 0; j < 4; j++) {
    start(-47 + 11 * j, 5 - 5 * j);
    curve(-35 + 11 * j, 20 - 4 * j, -34 + 11 * j, 17 - 4 * j, -19 + 11 * j, 24 - 3 * j);
    trace(rgb(0x74315e, .61), 2.75);
  }
  for (int j = 0; j < 3; j++)
    fin(-8 + j * 5, -13 + j * 10, -64, 14, .3 * j - .5, .4 * flap, 0xb52f9d, rgb(0xf6b7fb), .72);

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
  portrait(66, -1, 1.01, .55, wink(t, .92), t, 0xa6f2ff);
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

C bitmap(void *p, int w, int h, int stride) {
  return CGBitmapContextCreate(p, w, h, 8, stride, cs,
                               kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
}

void texture(CGImageRef im, double x, double y, double w, double h) {
  at(x, y + h);
  scale(1, -1);
  CGContextDrawImage(g, CGRectMake(0, 0, w, h), im);
  restore();
}

double bell(double t, double loc, double length) {
  double a = (t - loc) / length;
  return exp(-a * a);
}

void run(double x1, double y1, double x2, double y2, double ww, rgb cc) {
  start(x1, y1);
  line(x2, y2);
  trace(cc, ww);
}

void bumpy(double t) {
  for (int j = 0; j <= 240; j++) {
    double a = j * tau / 240.;
    double r = 1 + .059 * cos(10 * a + .24 * sin(t * 3)) + .022 * cos(7 * a + t * 1.3) +
               .022 * cos(3 * a + .25 * sin(t * 3));
    double x = 97 * r * cos(a), y = 67 * r * sin(a);
    if (!j)
      start(x, y);
    else
      line(x, y);
  }
  closeit();
}

void drip(double x, double y, double s, double t, double full, double rot, double look,
          double shiver = 0) {
  double ws = sin(4.6 * t), wh = cos(4.6 * t);
  at(x + shiver * sin(35 * t) * 2.9, y, s, rot + .031 * ws + .021 * shiver * cos(t * 38));
  scale(1 + .027 * ws, 1 - .031 * ws);
  rgb core = mix(0xffbe72, 0xf51837, full), shade = mix(0xd5667f, 0x9b103e, full),
      brim = mix(0xffedb5, 0xff8891, full);
  rgb skin = mix(0xf395b6, 0xc23579, full), shell = mix(0xffebd3, 0x9ee6fa, full);
  ovalGlow(0, 0, 161, 120, core.opacity(.48));
  bumpy(t);
  shaded(-20, -69, 15, 66, brim.opacity(.95), rgb(0x6f296b, .89), shell, 2.2);
  save();
  bumpy(t);
  CGContextClip(g);
  jewel(0, 0, 94, 65, core.opacity(.98), shade.opacity(.78), .12, -.47);
  ovalGlow(-25, -48, 96, 31, brim.opacity(.96), -.14);
  ovalGlow(3, 52, 99, 30, rgb(0x9aecff, .64));
  // liquid visible through an oval window beneath the living surface
  at(0, 5);
  CGContextAddEllipseInRect(g, CGRectMake(-78, -47, 156, 99));
  CGContextClip(g);
  ovalGlow(-34, 17, 90, 49, rgb(0xffd8a4, .81));
  double level = 38 - 78 * full;
  start(-92, 76);
  line(-92, level);
  for (int k = -90; k <= 92; k += 3) {
    line(k, level + 3.2 * sin(.065 * k + 5 * t) + 1.6 * cos(k * .12 - 4 * t) - k * rot * .62);
  }
  line(92, 72);
  closeit();
  shaded(0, level, 0, 58, core, shade, brim, 1.9);
  ovalGlow(0, 34, 71, 15, core);
  for (int j = 0; j < 41; j++) {
    double xx = 145 * (rnd(j + 54) - .5) + sin(4 * t + j) * 2.2,
           yy = 53 - fmod(.35 * t + rnd(j) * .96, 1.) * 94;
    if (yy > level + 5) {
      double r = 1.25 + 2.2 * rnd(400 + j);
      ring(xx, yy, r, r, 1, rgb(0xfff5cd, .43));
      dot(xx - 1, yy - 1, .85, .85, 0xfff3de);
    }
  }
  restore();
  // Ten soft lobes around the outline, with smaller domes under the same skin
  for (int i = 0; i < 10; i++) {
    double a = i * tau / 10 - .024 * sin(t * 3), u = sin(3 * t + i * 2.1);
    double xx = 83 * cos(a), yy = 55 * sin(a);
    at(xx, yy, 1, a);
    ovalGlow(2, 0, 24, 23, skin.opacity(.93));
    ovalGlow(5, -2, 16, 17, brim.opacity(.61));
    restore();
    at(xx - 2, yy - 4, 1, .12 + .32 * sin(a));
    dot(-1, -2, 4 + u * .8, 2.15, rgb(0xfffdee, .72));
    dot(5, 0, 1.2, 1.2, 0xfffee9);
    restore();
  }
  for (int j = 0; j < 17; j++) {
    double a = tau * (j + .55) / 17 + .08 * sin(t * 1.63), r = 3.6 + 3.7 * rnd(j + 1);
    double xx = 71 * cos(a), yy = 45 * sin(a);
    jewel(xx, yy, r * 1.14, r, brim.opacity(.84), shade.opacity(.43));
    dot(xx - r * .24, yy - r * .55, r * .33, r * .22, rgb(0xfff9df, .81));
  }
  restore();
  start(-73, 30);
  curve(-58, 48, -17, 63, 39, 48);
  trace(shell.opacity(.55), 1.7);
  start(-80, -21);
  curve(-76, -32, -64, -41, -51, -43);
  trace(rgb(0xfffbec, .78), 2.6);
  double blink = 0;
  for (double b : {1.58, 3.5, 6.6, 10.1, 13.37, 16.22, 19.6})
    blink += wink(t, b);
  portrait(look * 13, -7 + 3 * wh, 1.01, look, min(1., blink), t, 0xffd07d);
  for (int j = 0; j < 5; j++) {
    double a = j * 2 * M_PI / 5;
    dot(look * 12 + 5.4 * cos(a), -31 + 4 * sin(a), 1.45, 1.22, rgb(0xfffadb, .9));
  }
  restore();
}

void gem(double x, double y, double len, double a, rgb inner, rgb outer) {
  at(x, y, len, a);
  start(-.22, 0);
  line(-.19, -.7);
  line(.01, -1);
  line(.24, -.64);
  line(.18, 0);
  closeit();
  shaded(0, -1, 0, 0, inner, outer, inner.opacity(.71), .007);
  start(-.19, -.7);
  line(.01, -1);
  line(.04, -.64);
  line(-.06, -.13);
  closeit();
  paint(rgb(0xfeffff, .45));
  start(.04, -.64);
  line(.24, -.64);
  line(.18, 0);
  line(-.05, 0);
  closeit();
  paint(rgb(0x4454b1, .34));
  restore();
}

double bend(double y) { return 638 + 88 * sin((y - 572) / 186.) + 44 * sin(y / 112.); }

double gap(double y) {
  return 228 + 26 * cos(y / 78.) + 60 * ease(1460, 1840, y) + 190 * ease(1610, 1862, y);
}

double wall(double y, int side) {
  return bend(y) + side * (gap(y) + 10 * sin(y * .036 + side) + 7 * sin(y * .072));
}

CGImageRef rocks;

void buildStone() {
  int w = 2050, h = 1550;
  C q = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaPremultipliedLast);
  g = q;
  CGContextTranslateCTM(g, 330, 2020);
  scale(1, -1);
  for (int side : {-1, 1}) {
    int left = side == -1 ? -365 : 1750;
    save();
    start(left, 604);
    for (double y = 582; y <= 1920; y += 4)
      line(wall(y, side), y);
    line(left, 1850);
    closeit();
    CGContextClip(g);
    linear(0, 577, 0, 1900, 0x573152, 0x11173b);
    for (int j = 0; j < 35; j++) {
      double yy = 580 + j * 39;
      start(left, yy - 40);
      for (int i = 0; i < 17; i++)
        line(left - side * i * 73, yy + (rnd(i + 51 * j) - .5) * 33 + sin(i) * 57);
      line(left - side * 1300, yy + 64);
      line(left, yy + 35);
      closeit();
      paint(mix(rgb(0xf39675, .23), rgb(0x282c6c, .2), rnd(j)));
    }
    for (int j = 0; j < 180; j++) {
      double yy = 585 + rnd(j) * 1350, xx = wall(yy, side) + side * (100 + rnd(j + 400) * 630);
      at(xx, yy, 19 + rnd(j + 201) * 93, rnd(j + 21));
      start(-1, .02);
      line(-.7, -.57);
      line(.63, -.6);
      line(1, .17);
      line(.5, .62);
      line(-.76, .46);
      closeit();
      shaded(0, -.68, 0, .5, rgb(0x604064, .7), rgb(0x151637, .88), rgb(0x905b79, .42), .025);
      restore();
    }
    for (int j = 0; j < 25; j++) {
      double yy = 580 + 51 * j;
      start(wall(yy, side), yy);
      line(wall(yy, side) + side * (120 + 80 * rnd(j)), yy + 18);
      line(wall(yy + 42, side) + side * 70, yy + 94);
      line(wall(yy + 80, side) - side * 49, yy + 118);
      closeit();
      shaded(0, yy, 0, yy + 82, 0x60476c, 0x1b2246, rgb(0xac8193, .4), .8);
    }
    restore();
    for (int i = 0; i < 21; i++) {
      double yy = 674 + 53 * i + rnd(i + 122) * 27, xx = wall(yy, side) + side * 30;
      if (i % 3 != 0)
        continue;
      rgb k = (i % 2) ? 0x5ffffb : 0xc594fe;
      ovalGlow(xx, yy, 104, 98, k.opacity(.42));
      for (int h = 0; h < 5; h++)
        gem(xx + side * (13 * h - 30), yy + h * 5, 34 + 45 * rnd(h + i * 6),
            -side * (.25 + h * .24), k, 0x292357);
    }
    for (int i = 0; i < 310; i++) {
      double yy = 615 + rnd(i + 54) * 1273, xx = wall(yy, side) + side * rnd(i + 900) * 68;
      double r = 1 + 2 * rnd(i);
      dot(xx, yy, r, r, rgb(0xc1e6f5, .59));
    }
    // mossy lips along the opening
    double edge = wall(589, side);
    for (int j = 0; j < 78; j++) {
      double xx = edge + side * (j * 15 - 6), yy = 590 + sin(j * .32) * 9 + 12 * rnd(j);
      jewel(xx, yy, 29, 16, 0xadbd5a, 0x204943);
      for (int i = 0; i < 6; i++)
        run(xx + i * 2, yy - 10, xx + i * 3 - 5, yy - 19 - 11 * rnd(i + j), 1.8, 0x94bf54);
    }
  }
  rocks = CGBitmapContextCreateImage(q);
  CGContextRelease(q);
}

void seed(double x, double y, double s, double t) {
  at(x, y, s, .23 + .53 * sin(t * 2 + x * .02));
  halo(0, 0, 40, rgb(0xffcc36, .53));
  start(-3, 17);
  curve(-17, 9, -7, -13, 3, -21);
  curve(15, -8, 16, 13, -3, 17);
  shaded(-11, 0, 10, 2, 0xffffa1, 0xff8010, 0xfffc99, 1.35);
  start(-3, 14);
  curve(-3, 8, 2, -2, 3, -15);
  trace(0xfffda3, 1.8);
  restore();
}

void flower(double x, double y, double s, double t, double lean) {
  if (s <= .025)
    return;
  at(x, y, s, lean + .024 * sin(t * 2.7 + x));
  double h = -157;
  start(0, 2);
  curve(-4, -52, 28, -97, 0, h);
  trace(0x854114, 10);
  start(-3, 0);
  curve(-9, -51, 26, -97, -3, h);
  trace(0xffce4b, 3);
  for (int d : {-1, 1}) {
    start(3, -27);
    curve(27 * d, -74, 53 * d, -53, 72 * d, -76);
    curve(68 * d, -51, 38 * d, -28, 3, -22);
    shaded(0, -68, 0, -25, 0xe0df50, 0x348336, 0xc6e275, 1.7);
  }
  double ww = .95 + .04 * sin(t * 3);
  ovalGlow(0, h, 142, 107, rgb(0xffad28, .47));
  for (int j : {-2, 2, -1, 1, 0}) {
    double e = 39 * j * ww, dy = h + 28 + 3 * cos(j);
    start(0, h - 44);
    curve(e * .41 - 26, h - 38, e - 31, h - 7, e - 24, dy);
    curve(e - 4, dy - 12, e + 6, dy - 13, e + 23, dy);
    curve(e + 27, h - 24, e * .47 + 29, h - 38, 0, h - 44);
    closeit();
    shaded(0, h - 43, 0, dy, 0xfff484, 0xe3850f, 0xffea67, 1.8);
    start(0, h - 40);
    curve(e * .62, h - 21, e - 1, h - 5, e, dy - 13);
    trace(rgb(0xfffbad, .9), 1.8);
  }
  for (int j : {-1, 0, 1}) {
    double ex = j * 63, ay = h + 24 + 7 * sin(3 * t + j);
    run(ex, ay - 7, ex, ay + 17, 1.4, 0xffde5b);
    halo(ex, ay + 23, 22, rgb(0xffd100, .74));
    jewel(ex, ay + 20, 6, 9, 0xfffff2, 0xffac00);
  }
  restore();
}

void sky(double t, double pan) {
  double night = ease(12.8, 18.4, t), light = ease(10.15, 12.35, t);
  double x = 965 - 31 * (t - 9.), y = 254 - 120 * sin(.38 * (t - 8));
  at(-pan * .28, 0);
  texture(bg[0], -115, -54, 1580, 889);
  fill(rgb(0x170e4c, .72 * night));
  CGContextFillRect(g, {-200, -125, 1900, 1024});
  save();
  CGContextClipToRect(g, CGRectMake(-170, -94, 1800, 580));
  linear(0, 0, 0, 450, rgb(0x090b39, .95 * night), rgb(0x270f63, 0));
  restore();
  double day = 1 - ease(13.8, 16.4, t);
  halo(x, y, 251, rgb(0xffb349, .8 * day));
  halo(x, y, 110, rgb(0xffe494, .81 * day));
  dot(x, y, 42, 42, rgb(0xfff5c7, day));
  for (int i = 0; i < 12; i++) {
    at(x, y, 1, i * tau / 12 + .1 * t);
    start(-12, 37);
    line(0, 121 + 31 * sin(i * 4));
    line(12, 37);
    paint(rgb(0xfff3b1, .18 * day));
    restore();
  }
  for (int j = 0; j < 210; j++) {
    double xx = rnd(j) * 1490, yy = rnd(j + 481) * 327;
    double u = sin(t * 2.5 + j);
    dot(xx, yy, 1.1 + .6 * u, 1.1 + .6 * u, rgb(0xeaffff, night * (.6 + .39 * u)));
    if (j % 17 == 0)
      flare(xx, yy, 4 + 2 * u, rgb(0xffffff, night));
  }
  halo(1058, 99, 112, rgb(0xb2d5ff, .56 * night));
  at(1058, 99, 1, -.72);
  start(-27, -17);
  curve(-58, 42, 58, 42, 27, -17);
  curve(32, 22, -32, 22, -27, -17);
  paint(rgb(0xfffbd1, ease(15.22, 17.4, t)));
  restore();
  if (t > 12.8) {
    for (int i = 0; i < 6; i++) {
      rgb colorNow = i < 3 ? 0x66ffdc : 0xe298ff;
      double a = sin(t * 2 + i * .21) * 40;
      start(-40, 125 + a + i * 14);
      for (int j = 0; j < 80; j++) {
        double xx = j * 20;
        line(xx,
             123 + sin(.009 * xx + t * 1.6 + i * .1) * 41 + i * 15 + 35 * sin(.013 * xx + t * .3));
      }
      line(1600, -130);
      line(-90, -130);
      closeit();
      save();
      CGContextClip(g);
      linear(0, -15, 0, 208, rgb(0xb067ff, 0), colorNow.opacity(.16 * night));
      restore();
    }
  }
  restore();
  if (t > 9) {
    double r = ease(9.5, 13.9, t), f = ease(11.42, 12.08, t);
    double xx = -116 + 527 * r + 67 * sin(2.4 * t),
           yy = 238 + 68 * cos(2.9 * t) + 137 * ease(13, 16.5, t);
    xx += 58 * ease(15., 18.92, t);
    yy += 54 * ease(15.5, 17.3, t);
    if (f > .01 && f < 1) {
      ring(xx, yy, 104 + 93 * f, 77 + 76 * f, 3, rgb(0xfff7ac, sin(M_PI * f) * .81));
      halo(xx, yy, 177, rgb(0xfffeab, .42 * sin(M_PI * f)));
    }
    sylph(xx, yy, .61 + .43 * r, t, f, .1 * sin(2.7 * t), 1);
  }
  if (t > 12.45) {
    double u = (t - 12.45) / 7.55;
    double xx = -322 + 1550 * ease(0, 1.18, u) + 124 * sin(u * 4),
           yy = 194 + 34 * sin(u * 8) + 14 * cos(u * 14);
    double sc = .36 + .415 * bell(u, .48, .25);
    double aura = ease(14.35, 15.9, t) * (1 - ease(16.3, 18.9, t));
    for (int i = 0; i < 27; i++) {
      double m = fmod(t * .64 + rnd(i), 1.);
      flare(xx - sc * (234 + m * 321), yy + sin(2 * t + i) * 39 * sc, (1 - m) * 6,
            rgb(0xffc1ff, .9));
    }
    ray(xx, yy, sc, t * .68, .13 * cos(7 * u), aura);
  }
}

void world(double t) {
  CGContextSetLineCap(g, kCGLineCapRound);
  CGContextSetLineJoin(g, kCGLineJoinRound);
  CGContextSetInterpolationQuality(g, kCGInterpolationHigh);
  double ascent = ease(4.23, 10.13, t), pan = 195 * ease(10.2, 17.8, t) + 23 * sin(.82 * t),
         cy = 1740 * (1 - ascent) + 6 * sin(1.55 * t),
         zoom =
             1.023 + .118 * bell(t, 3, 1.95) + .066 * bell(t, 7, .95) + .105 * bell(t, 18.6, 2.2);
  at(640, 360, zoom);
  CGContextTranslateCTM(g, -640, -360);
  save();
  CGContextTranslateCTM(g, 0, -cy);
  linear(0, 475, 0, 1890, 0x21355e, 0x073a49);
  if (cy < 885) {
    sky(t, pan);
    save();
    CGContextClipToRect(g, CGRectMake(-90, 568, 1520, 380));
    linear(0, 568, 0, 783, rgb(0x1e3151, 0), 0x1a2b57);
    restore();
  }
  if (cy > 850) {
    texture(bg[1], -90 - 9 * t, 1640, 1570, 884);
    save();
    CGContextClipToRect(g, CGRectMake(-100, 1640, 1520, 341));
    linear(0, 1640, 0, 1943, 0x0a2c48, rgb(0x08364c, 0));
    restore();
    for (int j = 0; j < 31; j++) {
      double xx = 110 + rnd(j) * 1180,
             yy = 1651 + fmod(t * (71 + 67 * rnd(j + 55)) + rnd(j + 633) * 642, 665);
      run(xx, yy - 12, xx, yy, 1, rgb(0x8ef4ff, .31));
    }
    for (int j = 0; j < 97; j++) {
      double xx = 137 + rnd(j) * 1000, yy = 2310 + rnd(j + 44) * 153,
             ww = (1 + sin(t * 5 + j * 83)) * 14;
      dot(xx, yy, ww, 1.04, rgb(0xb7ffff, .55));
    }
    // Faint shafts sweeping the cavern
    for (int i = 0; i < 6; i++) {
      double xx = 740 + sin(1.1 * t + i) * 60 + i * 32;
      start(xx, 1830);
      line(xx - 189 + 50 * cos(.8 * t), 2296);
      line(xx - 38, 2280);
      closeit();
      paint(rgb(0x84fbff, .028));
    }
    drip(1035 + 65 * sin(1.08 * t), 2164 + 83 * cos(t * 1.7), .59, t + 2, .43 + .39 * sin(.87 * t),
         -.14, -1);
    drip(148 + 108 * sin(.63 * t), 2228 + 28 * cos(t * 2), .54, t + 3, .9, .14, 1);
  }
  save();
  CGContextTranslateCTM(g, -pan, 0);
  double night = ease(13.5, 18.2, t);
  texture(rocks, -330, 470, 2050, 1550);
  if (cy < 771) {
    for (int i = 0; i < 13; i++) {
      double xx = i * 130. - 58;
      if (xx > 364 && xx < 912)
        continue;
      double sc = .22 + .53 * rnd(37 + i);
      if (xx > 902 && xx < 1200)
        sc *= .49;
      flower(xx, 588 + 12 * sin(i), sc, t, .1 * sin(i * 8));
    }
  }
  for (int j = 0; j < 34; j++) {
    double yy = 1900 - fmod(t * (70 + 36 * rnd(j)) + rnd(81 + j) * 1460., 1460.);
    if (yy < cy - 80 || yy > cy + 810)
      continue;
    double xx = bend(yy) + 134 * sin(j * 41 + yy * .007);
    double depth = ease(441, 596, yy);
    seed(xx, yy, (.48 + .59 * rnd(77 + j)) * depth + .001, t);
  }
  for (int i = 0; i < 84; i++) {
    double yy = 595 + fmod(i * 123.97, 1090);
    if (fabs(yy - cy - 360) > 420)
      continue;
    double xx = wall(yy, i % 2 ? 1 : -1) + 15 * sin(t + i);
    double r = 5 + sin(t * 3 + i) * 3;
    halo(xx, yy, r * 3, rgb(0x98fffc, .64));
    flare(xx, yy, r, 0xdcffff);
  }
  if (cy > 320 && cy < 1290) {
    double xx = wall(1022, 1) - 34 + sin(2 * t) * 23, yy = 1054 + 30 * sin(t * 2.1);
    halo(xx, yy, 157, rgb(0x71fbff, .46));
    jewel(xx + 17, yy, 74, 68, rgb(0xffdf5d, .88), rgb(0x5c367f, .93));
    for (int j = 0; j < 3; j++) {
      at(xx, yy, 1, j * .92);
      ring(0, 0, 65, 41, 3.4, rgb(0xffdd76, .8));
      restore();
    }
    sylph(xx, yy, .51, t, .02, .06, -1);
    ring(xx, yy, 102, 93, 2.3, rgb(0x93fbff, .8));
  }
  restore();
  // Ripples follow the animal all the way down to the pool.
  double progress = ease(.06, 1.93, t), lift = ease(3.41, 5.25, t);
  double px = 186 + 426 * progress + 43 * sin(1.66 * t),
         py = 257 + 264 * progress - 241 * lift + 13 * sin(3.5 * t);
  if (t < 6.3) {
    double k = ease(1.01, 2.41, t) * (1 - ease(4.2, 5.93, t));
    ovalGlow(px, 2293, 197, 28, rgb(0xfbd3af, .4 * k));
    for (int i = 0; i < 5; i++) {
      double z = fmod(.65 * t + .2 * i, 1.);
      ring(581 + 24 * sin(.9 * t), 2294, 17 + 320 * z, 4 + 44 * z, 2.8,
           rgb(0xb0fdff, (1 - z) * .89 * k));
    }
  }
  restore();
  // Our guide is always in the same shot, even through the twisting passage.
  double mid = ease(4.22, 5.35, t) * (1 - ease(9.54, 11.3, t));
  double yy = py + 26 * sin(t * 2.86) * mid;
  double xx =
      px * (1 - mid) + (bend(cy + yy) - pan + 67 * sin(t * 2.75) - 64 * bell(t, 7.58, .51)) * mid;
  double toSky = ease(9.38, 11.37, t);
  xx = xx * (1 - toSky) +
       toSky * (441 + 390 * ease(11.1, 13.71, t) + 50 * cos(1.61 * t) - 45 * ease(15, 18, t));
  yy = yy * (1 - toSky) +
       toSky * (290 - 63 * sin((t - 10) * 1.35) + 49 * ease(14, 17.4, t) + 18 * sin(t * 4.08));
  double full = .04 + .96 * ease(1.64, 3.69, t) - .888 * ease(12.37, 15.07, t);
  double sc = 1.17 + .27 * progress + .11 * bell(t, 4.53, .61) - .33 * mid - .31 * toSky;
  double rot = .084 * cos(t * 1.8) + .09 * sin(2.83 * t) * mid;
  double look = 1. - 1.77 * ease(11.78, 13.6, t);
  if (t > 11.3) {
    double plantX = 1000 - pan, grow = ease(12.95, 16., t);
    ovalGlow(plantX, 569, 48 + 143 * grow, 21, rgb(0x6de9fc, .64 * grow));
    for (int j = 0; j < 34; j++) {
      double u = (t - 12.17 - j * .077) / .57;
      if (u < 0 || u > 1)
        continue;
      double ax = xx + 22 * sin(j * 92), dx = plantX + (rnd(j) - .5) * 211;
      double tx = ax + (dx - ax) * u, ty = yy + 54 + u * u * (563 - yy - 54);
      halo(tx, ty, 10, rgb(0xa3faff, .69));
      jewel(tx, ty, 4.6, 10, 0xffffff, 0x48d3ff);
    }
    for (int j = 0; j < 18; j++) {
      double a = j * .936, z = ease(0, .46, grow - .3 * rnd(j));
      double rx = plantX + 124 * sin(a);
      if (z > 0) {
        double b = 12 + 39 * rnd(j + 91);
        start(rx, 580);
        curve(rx - 2, 566, rx + 20 * cos(a), 581 - z * b, rx + 25 * cos(a), 573 - z * b);
        curve(rx + 5, 583 - z * b, rx + 4, 573, rx, 580);
        shaded(rx, 575, rx, 541, 0x426849, 0xb1fe96, 0x9bcc65, .6);
      }
    }
    flower(plantX + 99, 580, .37 * grow, t, -.1);
    flower(plantX - 109, 578, .29 * grow, t, .19);
    flower(plantX, 580, .64 * grow, t, -.14);
  }
  if (t > 14.9) {
    double a = ease(14.92, 17.84, t);
    double r = 42 + 514 * a;
    save();
    CGContextClipToRect(g, CGRectMake(0, 0, W, 595));
    halo(676, 598, r, rgb(0x9a5bfc, .18 * a));
    for (int i = 0; i < 3; i++)
      ring(676, 598, r + i * 4, (r + i * 4) * .63, 2.6 - i * .6,
           rgb(0xffc9ff, .68 * a - .12 * a * i));
    for (int j = 0; j < 45; j++) {
      double angle = M_PI * rnd(j) + .026 * sin(t * 2);
      flare(676 + r * cos(angle), 598 - r * .63 * sin(angle), 3 + 3 * a * sin(j + t * 4),
            rgb(0xfffdd2, a));
    }
    restore();
  }
  save();
  CGContextClipToRect(g, CGRectMake(-120, -125, 1550, t < 5. ? 2294 - cy + 125 : 1110));
  drip(xx, yy, sc, t, full, rot, look, bell(t, 15.75, .46));
  restore();
  if (t < 5.25) {
    for (int j = 0; j < 69; j++) {
      double z = t - (j < 28 ? 1.58 : 3.75) - rnd(31 + j) * .43;
      double ax = (j < 28 ? 575 : 620) + z * (rnd(j) - .5) * 675,
             ay = 2292 - cy - (193 + rnd(j + 14) * 547) * z + 822 * z * z;
      if (z > 0 && ay < 2292 - cy) {
        double r = 2 + rnd(j + 66) * 5;
        jewel(ax, ay, r, r * 1.6, 0xf4ffff, 0x58d8f5);
      }
    }
    for (int j = 0; j < 43; j++) {
      double a = t - 1.67 - 1.94 * rnd(j);
      if (a < 0 || a > .46)
        continue;
      double x = xx + (rnd(j + 53) * 2 - 1) * (177 - 231 * a);
      double y = 2294 - cy - 130 * a;
      ring(x, y, 3, 3, 1, rgb(0xe7ffff, .82));
    }
  }
  if (cy < 400) {
    flower(1331 - 1.03 * pan, 707 + 0.9 * cy, 1.38, t, .16);
    flower(68 - .56 * pan, 752 + 0.9 * cy, 1.13, t, -.09);
  }
  dust(t, 74, t < 9 ? 1 : 0);
  restore();
}

void frame(C ctx, int i) {
  g = ctx;
  save();
  CGContextTranslateCTM(ctx, 0, H);
  scale(1, -1);
  world(i / (double)FPS);
  restore();
}

int main() {
  @autoreleasepool {
    cs = CGColorSpaceCreateDeviceRGB();
    loadBG("assets/set.png");
    buildStone();
    C ctx = bitmap(NULL, W, H, W * 4);
    for (int i = 0; i < NF; i++) {
      @autoreleasepool {
        frame(ctx, i);
        if (fwrite(CGBitmapContextGetData(ctx), 1, W * H * 4, stdout) != W * H * 4)
          return 2;
      }
    }
    CGContextRelease(ctx);
    return 0;
  }
}
