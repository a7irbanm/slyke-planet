#include <cmath>
#include <algorithm>
#include <cstdio>
#include <random>
using namespace std;
const int rate = 48000, samplesN = rate * 20;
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
  double q[][4] = {{146.83, 220., 293.66, 369.99}, {123.47, 185., 246.94, 293.66},
                   {98., 146.83, 196., 293.66},    {110, 164.81, 220., 329.63},
                   {146.83, 220., 293.66, 369.99}, {98., 146.83, 196., 293.66},
                   {123.47, 185., 246.94, 293.66}, {110, 164.81, 220., 329.63},
                   {146.83, 220., 293.66, 369.99}};
  for (int j = 0; j < 9; j++) {
    for (int a = 0; a < 4; a++)
      note(j * 2.15 - .46, q[j][a], .053, 3.45, .23 + .16 * a, .08, true);
    for (int a = 0; a < 6; a++) {
      int ix[] = {0, 2, 1, 3, 2, 1};
      note(.09 + j * 2.15 + a * .3583, q[j][ix[a]] * 2, .061 * (1 - .055 * a), 1.62,
           .53 + .21 * sin(j + a));
    }
  }
  double melody[][2] = {{.1, 440},        {.8, 587.33},     {1.51, 739.99},  {2.34, 493.88},
                        {2.69, 587.33},   {3.4, 739.99},    {3.89, 987.76},  {4.37, 1174.66},
                        {5.1, 987.76},    {5.8, 783.99},    {6.57, 659.26},  {7.2, 739.99},
                        {7.94, 880},      {8.68, 1174.66},  {9.09, 1479.98}, {9.85, 1318.51},
                        {10.25, 1174.66}, {10.86, 987.76},  {11.51, 783.99}, {11.88, 987.76},
                        {12.24, 1174.66}, {13.05, 739.99},  {13.74, 587.33}, {14.45, 493.88},
                        {15.13, 440},     {15.85, 659.26},  {16.59, 880},    {17.31, 739.99},
                        {17.66, 880},     {18.03, 1174.66}, {18.72, 587.33}};
  for (auto &a : melody)
    note(a[0], a[1], .087, 2.1, .52 + .19 * sin(4 * a[0]));
  mt19937 m(821);
  uniform_real_distribution<double> u(-1., 1.);
  double lp = 0, l2 = 0;
  for (int i = 0; i < samplesN; i++) {
    double t = i / double(rate);
    lp = .947 * lp + .053 * u(m);
    l2 = .992 * l2 + .008 * lp;
    double w = exp(-pow((t - 7.37) * .66, 2)) + exp(-pow((t - 15.72) * 1.12, 2)) * .72;
    sample(i, (lp - l2) * (.021 + .162 * w + .08 * exp(-pow((t - 4.07) * 5, 2))),
           .5 + .32 * sin(t * 2));
  }
  for (int j = 0; j < 57; j++) {
    double offset = (j < 35 ? 1.48 + j * .075 : 12.92 + (j - 35) * .112) + .043 * u(m),
           p = .5 + .35 * u(m), f = 425 + u(m) * 251;
    for (int i = 0; i < 6400; i++) {
      double t = i / double(rate);
      sample(offset * rate + i,
             .058 * sin(tau * (f * t + 1890 * t * t)) * exp(-t * 29) * (1 - exp(-t * 380)), p);
    }
  }
  for (int i = 0; i < samplesN; i++) {
    double e = min(1., min(i / 5500., (samplesN - i) / 45800.));
    short v[2] = {(short)(tanh(1.64 * l[i] * e) * 29000), (short)(tanh(1.64 * r[i] * e) * 29000)};
    fwrite(v, 2, 2, stdout);
  }
}
