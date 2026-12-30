void jewel(double x, double y, double a, double b, rgb light, rgb dark, double shift = -.34,
           double lift = -.52) {
  at(x, y);
  scale(a, b);
  CGContextAddEllipseInRect(g, CGRectMake(-1, -1, 2, 2));
  CGContextClip(g);
  auto l = grad(light, dark);
  CGContextDrawRadialGradient(g, l, {shift, lift}, .03, {0, 0}, 1.1, 3);
  CGGradientRelease(l);
  restore();
}

void ovalGlow(double x, double y, double a, double b, rgb c, double ang = 0) {
  at(x, y, 1, ang);
  scale(a, b);
  halo(0, 0, 1, c);
  restore();
}

void portrait(double x, double y, double scl, double look, double blink, double t, rgb iris) {
  at(x, y, scl);
  for (int side : {-1, 1}) {
    at(side * 30, 0, 1 - .075 * side * look, -.07 * side);
    ovalGlow(0, 1, 21, 20, rgb(0x271132, .65));
    scale(1, max(.065, 1. - blink));
    jewel(0, 1, 13, 14.5, 0x140e2f, 0x251537);
    jewel(0, 1, 11.9, 13, iris, 0x0d142b, 0, .8);
    dot(look * 2, -1, 8.1, 9.8, 0x100d25);
    start(-11, 2);
    curve(-12, -16, 8, -18, 13, -3);
    trace(rgb(0x1a1131), 1.8);
    start(-7, 10);
    curve(-2, 15, 6, 13, 8, 8);
    trace(rgb(0xa8fff5, .74), 1.1);
    dot(-3 + look, -6, 3.3, 3, 0xffffff);
    dot(4 + look, -2, 1.22, 1.22, 0xe0ffff);
    restore();
    for (int j = 0; j < 3; j++) {
      dot(side * (40 + 5 * j), 14 + 2.2 * sin(2 * j + t), 1.55 - .17 * j, 1.44, rgb(0xfff4bb, .8));
    }
  }
  start(-6, 11);
  curve(-2, 14.3, 3, 14.1, 7, 10);
  trace(rgb(0x33132f, .88), 1.7);
  start(-4, 15);
  curve(-1, 16.5, 1, 16.2, 4, 14.8);
  trace(rgb(0xfffced, .52), 1.1);
  restore();
}

// A flexible membrane curves as a traveling wave passes along the animal.
void fin(double x, double y, double len, double span, double rise, double wave, rgb base, rgb tip,
         double alpha = 1) {
  at(x, y);
  CGContextSetAlpha(g, alpha);
  scale(len, span);
  start(0, 0);
  curve(.26, -.56 + rise * .14, .68, rise * .86 - .55 + wave, 1, rise);
  curve(.78, rise - .14 + wave * .35, .69, rise + .55, .39, .30 + rise * .34);
  curve(.14, .37, .08, .2, 0, 0);
  shaded(.04, 0, .92, rise, base, tip, 0xd5f9ff, .015);
  for (int i = 0; i < 5; i++) {
    double f = i * .155;
    start(.03, .02);
    curve(.36, -.48 + f + rise * .22, .57, rise * .88 - .44 + f + wave * .4, .93 - .6 * f,
          rise - .078 + .53 * f);
    trace(rgb(0xd7ffff, .33), .012);
  }
  start(.03, 0);
  curve(.24, -.30 + rise * .14, .65, rise * .92 - .36 + wave * .9, .95, rise - .04);
  trace(rgb(0xfff7ea, .72), .024);
  restore();
}

void gills(double x, double y, int d, double t, rgb main, rgb tip, double depth) {
  at(x, y, depth);
  scale(d, 1);
  for (int i = 0; i < 3; i++) {
    double a = t * 5.4 + i * .8 + d * .25, h = sin(a), l = 65 + i * 8 + 7 * cos(a);
    at(0, i * 6, 1, -1.01 + i * .46 + .11 * sin(a));
    start(-10, 11);
    curve(22, 10, 34, -18 + h * 9, l, -9 + h * 13);
    curve(l - 28, -5 + h * 16, 28, 25, -10, 18);
    closeit();
    shaded(8, 2, l - 4, -12, main, tip, 0xdafaff, 1.1);
    for (int j = 0; j < 6; j++) {
      double f = .37 + .093 * j, xx = l * f, yy = 5 - 15 * f + h * 10 * f;
      at(xx, yy, 1, -.73 + f * .6);
      start(-3, 0);
      curve(0, -9, 6, -14 - 7 * sin(f * M_PI), 12, -13);
      curve(11, -8, 3, -2, 3, 1);
      closeit();
      shaded(0, -2, 8, -17, tip.opacity(.89), main, tip, .6);
      restore();
    }
    dot(l, -9 + h * 13, 4.1, 3.4, 0xe0fcff);
    halo(l, -9 + h * 13, 15, tip.opacity(.9));
    restore();
  }
  restore();
}

void sylph(double x, double y, double s, double t, double power, double ang = 0, int mirror = 1) {
  at(x, y, s, ang);
  scale(mirror, 1);
  auto hi = mix(0xebff93, 0xffacf8, power), mid = mix(0x92fc42, 0xc943ff, power),
       lo = mix(0x076652, 0x381384, power), deep = mix(0x054354, 0x250540, power);
  halo(0, 0, 168, mid.opacity(.56));
  for (int j = 0; j < 6; j++) {
    double a = 7 * t - j * 1.13;
    at(-59 + j * 19, 17, 1, -.18 + .085 * cos(a));
    fin(0, 0, -124 + j * 7, 29 - j * .66, 1.1 + .21 * j + .62 * sin(a), .85 * cos(a), lo, hi, .91);
    restore();
  }
  for (int j = 0; j < 2; j++) {
    double w = sin(t * 5 + j * .67);
    start(4 + j * 27, -42);
    curve(-29 + j * 36, -99, -62 + j * 48, -66 + w * 13, -91 + j * 54, -87 + w * 14);
    trace(lo, 4);
    start(4 + j * 27, -42);
    curve(-29 + j * 36, -99, -62 + j * 48, -66 + w * 13, -91 + j * 54, -87 + w * 14);
    trace(hi, 2.1);
    halo(-91 + j * 54, -87 + w * 14, 19, hi.opacity(.76));
    jewel(-91 + j * 54, -87 + w * 14, 5.6, 4.8, 0xffffff, mid);
  }
  double a = sin(t * 7);
  scale(1 - .038 * a, 1 + .044 * a);
  jewel(-1, -6, 88, 62, mid.opacity(.99), deep.opacity(.92), -.1, -.5);
  ovalGlow(-18, -42, 69, 26, hi, .05);
  ovalGlow(-15, 36, 84, 16, mid, .03);
  ring(-1, -6, 87, 61.7, 1.6, hi.opacity(.9));
  start(-86, -15);
  curve(-78, -61, -4, -85, 45, -57);
  trace(0xfefff5, 2.3);
  at(-50, -47, 1, -.45);
  dot(0, 0, 13, 3, rgb(0xf9fffd, .82));
  restore();
  for (int j = 0; j < 5; j++) {
    at(-55 + 13 * j, -31 - 6 * sin(.6 * j), 1, .2);
    start(-16, 17);
    curve(-17, 2, -9, -15, 4, -20);
    curve(-3, -9, -13, 1, -16, 17);
    paint(hi.opacity(.47));
    restore();
  }
  for (int j = 0; j < 18; j++) {
    double f = j / 17., xx = -77 + 150 * f, yy = 15 + 29 * sin(f * M_PI);
    dot(xx, yy, 1 + sin(f * M_PI) * 1.5, 1.6, hi);
    halo(xx, yy, 6, hi.opacity(.46));
  }
  fin(-44, 7, -96, 33, -.16 + .69 * sin(t * 6.6), .68 * cos(t * 6.6), lo, hi, .87);
  portrait(27, -3, .97, .82, wink(fmod(t + .38, 2.), 1), t, 0x8cffff);
  restore();
}
