#include <complex.h>
#include "include/tyst_dsp.h"
#include "tyst_internal.h"

/* Analog Chebyshev II low-pass prototype -> band-stop -> bilinear transform. */
int tyst_design_cheby2_bandstop(double sample_rate, double f_low, double f_high,
                                double stop_db, tyst_biquad *out) {
    const int order = TYST_NOTCH_SECTIONS;   /* 4 -> 4 band-stop biquads */
    if (sample_rate <= 0 || f_low <= 0 || f_high <= f_low || f_high >= 0.49 * sample_rate) return -1;

    const double w1 = tan(TYST_PI * f_low / sample_rate);
    const double w2 = tan(TYST_PI * f_high / sample_rate);
    const double bandwidth = w2 - w1;
    const double w0sq = w1 * w2;

    const double eps = 1.0 / sqrt(pow(10.0, stop_db / 10.0) - 1.0);
    const double mu = asinh(1.0 / eps) / order;

    int n = 0;
    for (int k = 1; k <= order / 2; k++) {
        const double theta = TYST_PI * (2 * k - 1) / (2.0 * order);
        const double complex cheby1 = -sinh(mu) * sin(theta) + I * cosh(mu) * cos(theta);
        const double complex p = 1.0 / cheby1;          /* low-pass pole  */
        const double complex z = I / cos(theta);        /* low-pass zero  */

        const double complex pd = csqrt(bandwidth * bandwidth - 4.0 * p * p * w0sq);
        const double complex zd = csqrt(bandwidth * bandwidth - 4.0 * z * z * w0sq);
        double complex poles[2] = { (bandwidth + pd) / (2.0 * p), (bandwidth - pd) / (2.0 * p) };
        double complex zeros[2] = { (bandwidth + zd) / (2.0 * z), (bandwidth - zd) / (2.0 * z) };

        /* Pair every pole with the zero closest to it in frequency. */
        if (fabs(fabs(cimag(poles[0])) - fabs(cimag(zeros[0]))) >
            fabs(fabs(cimag(poles[0])) - fabs(cimag(zeros[1])))) {
            double complex t = zeros[0]; zeros[0] = zeros[1]; zeros[1] = t;
        }

        for (int i = 0; i < 2; i++) {
            const double complex zp = (1.0 + poles[i]) / (1.0 - poles[i]);
            const double complex zz = (1.0 + zeros[i]) / (1.0 - zeros[i]);
            tyst_biquad s;
            s.a1 = -2.0 * creal(zp);
            s.a2 = creal(zp * conj(zp));
            const double b1 = -2.0 * creal(zz);
            const double b2 = creal(zz * conj(zz));
            const double gain = (1.0 + s.a1 + s.a2) / (1.0 + b1 + b2);  /* unity at DC */
            s.b0 = gain; s.b1 = gain * b1; s.b2 = gain * b2;
            out[n++] = s;
        }
    }
    return 0;
}

void tyst_design_peaking(double sample_rate, double f0, double q, double gain_db, tyst_biquad *out) {
    const double A = pow(10.0, gain_db / 40.0);
    const double w = 2.0 * TYST_PI * f0 / sample_rate;
    const double alpha = sin(w) / (2.0 * q);
    const double a0 = 1.0 + alpha / A;
    out->b0 = (1.0 + alpha * A) / a0;
    out->b1 = (-2.0 * cos(w)) / a0;
    out->b2 = (1.0 - alpha * A) / a0;
    out->a1 = (-2.0 * cos(w)) / a0;
    out->a2 = (1.0 - alpha / A) / a0;
}

double tyst_magnitude_db(const tyst_biquad *s, int count, double sample_rate, double frequency) {
    const double w = 2.0 * TYST_PI * frequency / sample_rate;
    const double complex z1 = cexp(-I * w);
    const double complex z2 = z1 * z1;
    double db = 0;
    for (int i = 0; i < count; i++) {
        const double complex h = (s[i].b0 + s[i].b1 * z1 + s[i].b2 * z2) /
                                 (1.0 + s[i].a1 * z1 + s[i].a2 * z2);
        db += 20.0 * log10(cabs(h) + 1e-15);
    }
    return db;
}

double tyst_max_pole_radius(const tyst_biquad *s, int count) {
    double worst = 0;
    for (int i = 0; i < count; i++) {
        const double complex d = csqrt(s[i].a1 * s[i].a1 - 4.0 * s[i].a2);
        const double r1 = cabs((-s[i].a1 + d) / 2.0);
        const double r2 = cabs((-s[i].a1 - d) / 2.0);
        if (r1 > worst) worst = r1;
        if (r2 > worst) worst = r2;
    }
    return worst;
}

static double interpolate_db(const float *f, const float *g, int count, double x) {
    if (x <= f[0]) return g[0];
    if (x >= f[count - 1]) return g[count - 1];
    for (int i = 1; i < count; i++) {
        if (x <= f[i]) {
            const double t = log(x / f[i - 1]) / log((double)f[i] / f[i - 1]);
            return g[i - 1] + t * (g[i] - g[i - 1]);
        }
    }
    return g[count - 1];
}

void tyst_design_fir(double sample_rate, const float *frequencies, const float *gains_db,
                     int count, float *taps, int ntaps) {
    enum { GRID = 512 };
    const double mid = (ntaps - 1) / 2.0;
    double mag[GRID / 2 + 1];
    for (int k = 0; k <= GRID / 2; k++) {
        const double f = sample_rate * k / GRID;
        mag[k] = pow(10.0, interpolate_db(frequencies, gains_db, count, f) / 20.0);
    }
    for (int n = 0; n < ntaps; n++) {
        double acc = mag[0];
        for (int k = 1; k < GRID / 2; k++) acc += 2.0 * mag[k] * cos(2.0 * TYST_PI * k * (n - mid) / GRID);
        acc += mag[GRID / 2] * cos(TYST_PI * (n - mid));
        const double window = 0.54 - 0.46 * cos(2.0 * TYST_PI * n / (ntaps - 1));
        taps[n] = (float)(acc / GRID * window);
    }
}

double tyst_fir_magnitude_db(const float *taps, int ntaps, double sample_rate, double frequency) {
    const double w = 2.0 * TYST_PI * frequency / sample_rate;
    double complex h = 0;
    for (int n = 0; n < ntaps; n++) h += taps[n] * cexp(-I * w * n);
    return 20.0 * log10(cabs(h) + 1e-15);
}
