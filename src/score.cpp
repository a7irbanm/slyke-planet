#include <cmath>
#include <algorithm>
#include <cstdio>
#include <random>
using namespace std;
const int rate = 48000, samplesN = rate * 8;
double l[samplesN], r[samplesN];
const double tau = 6.283185307;

void sample(int i, double v, double p) {
  if (i >= samplesN || i < 0)
    return;
  l[i] += v * sqrt(1 - p);
  r[i] += v * sqrt(p);
}

void note(double t, double hz, double vol, double d, double pan, double attack = .015,
          bool pad = false) {
  for (int i = 0; i < d * rate; i++) {
    double x = i / double(rate), f = hz * tau * x;
    double a = pad ? sin(M_PI * x / d) * sin(M_PI * x / d)
                   : exp(-4 * x / d) * (1 - exp(-x / attack)) * min(1., (d - x) * 30);
    double y = sin(f) + .29 * sin(f * 2.001) + .11 * sin(f * 3.002) + .047 * sin(4.003 * f);
    if (pad)
      y = .8 * sin(f) + .23 * sin(f * .996) + .28 * sin(2 * f);
    sample(t * rate + i, y * vol * a, pan);
    sample((t + .17) * rate + i, y * vol * a * .19, 1 - pan);
    sample((t + .32) * rate + i, y * vol * a * .075, pan);
  }
}

int main() {
  double q[][4] = {{146.83, 220., 293.66, 369.99},
                   {123.47, 185., 246.94, 293.66},
                   {98., 146.83, 196., 293.66},
                   {146.83, 220., 293.66, 369.99}};
  for (int j = 0; j < 4; j++)
    for (int a = 0; a < 4; a++)
      note(j * 1.93 - .48, q[j][a], .059, 3.21, .23 + .16 * a, .08, true);
  double k[][3] = {
      {.03, 440, .14},      {.34, 587.33, .14},    {.68, 739.99, .15},    {.92, 880, .12},
      {1.16, 1174.66, .09}, {1.51, 1479.98, .047}, {1.95, 493.88, .097},  {2.27, 369.99, .122},
      {2.54, 587.33, .1},   {2.85, 739.99, .105},  {3.17, 987.76, .098},  {3.55, 1174.66, .066},
      {3.92, 392, .13},     {4.24, 587.33, .104},  {4.72, 880, .084},     {5.03, 1174.66, .088},
      {5.38, 987.76, .08},  {5.67, 739.99, .085},  {6., 440, .092},       {6.28, 587.33, .108},
      {6.52, 739.99, .09},  {6.83, 880, .064},     {7.09, 1174.66, .054}, {7.16, 293.66, .078}};
  for (auto &a : k)
    note(a[0], a[1], a[2], 1.8, .52 + .24 * sin(5 * a[0]));
  mt19937 m(512);
  uniform_real_distribution<double> u(-1., 1.);
  double lp = 0, l2 = 0;
  for (int i = 0; i < samplesN; i++) {
    double t = i / double(rate);
    lp = .96 * lp + .04 * u(m);
    l2 = .993 * l2 + .007 * lp;
    double w = exp(-pow((t - 4.79) * 2.3, 2)) + exp(-pow((t - 5.72) * 4, 2)) * .7;
    sample(i, (lp - l2) * (.012 + .23 * w + .08 * exp(-pow((t - 2.87) * 5, 2))),
           .5 + .32 * sin(t * 4));
  }
  for (int j = 0; j < 13; j++) {
    double offset = 2.32 + j * .075 + .04 * u(m), p = .5 + .38 * u(m), f = 440 + u(m) * 180;
    for (int i = 0; i < 6400; i++) {
      double t = i / double(rate);
      sample(offset * rate + i,
             .063 * sin(tau * (f * t + 1850 * t * t)) * exp(-t * 29) * (1 - exp(-t * 400)), p);
    }
  }
  for (int i = 0; i < samplesN; i++) {
    double e = min(1., min(i / 5500., (samplesN - i) / 26700.));
    short v[2] = {(short)(tanh(1.54 * l[i] * e) * 29000), (short)(tanh(1.54 * r[i] * e) * 29000)};
    fwrite(v, 2, 2, stdout);
  }
}
