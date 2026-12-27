#include <stdlib.h>
#include "include/tyst_dsp.h"
#include "include/tyst_limiter.h"
#include "tyst_internal.h"

#define MAX_SECTIONS (TYST_MAX_NOTCHES * (TYST_NOTCH_SECTIONS + 2))

typedef struct {
    int count[2];
    tyst_biquad sections[2][MAX_SECTIONS];
} notch_bank;

typedef struct {
    notch_bank bank;
    tyst_bq_state state[2][MAX_SECTIONS];
} notch_runtime;

typedef struct {
    int enabled;
    float taps[2][TYST_EQ_TAPS];
} eq_set;

typedef struct { float target; uint64_t delay, duration; } fade_command;
typedef struct { int stop; tyst_tone tone; } tone_command;

struct tyst_engine {
    double sample_rate;

    tyst_triple notch_link;
    notch_bank notch_published[3];
    notch_runtime notch_a, notch_b;
    notch_runtime *notch_now, *notch_next;
    int notch_fade, notch_fade_length;

    tyst_triple eq_link;
    eq_set eq_published[3];
    eq_set eq_a, eq_b;
    eq_set *eq_now, *eq_next;
    float history[2][TYST_EQ_TAPS * 2];
    int history_index;
    int eq_fade, eq_fade_length;

    _Atomic float program_gain_target;
    _Atomic float fill_gain_target;
    float program_gain, fill_gain, smooth;

    tyst_triple fade_link;
    fade_command fade_published[3];
    float envelope, fade_from, fade_target;
    uint64_t fade_delay, fade_duration, fade_position;
    int fading;
    _Atomic float envelope_report;

    tyst_triple tone_link;
    tone_command tone_published[3];
    tyst_tone tone;
    tone_command pending;
    int has_pending;
    int tone_active, tone_stop_position, tone_stopping, ramp;
    uint64_t tone_position;
    int tone_pulses_done;
    double tone_phase;
    float tone_frequency, tone_amplitude;

    _Atomic float probe_frequency;
    _Atomic float probe_level;       /* linear */
    float probe_amplitude, probe_hz;
    double probe_phase;

    _Atomic int killed;
    float kill_gain;

    tyst_rng rng;
    tyst_color_state fill_state[2];

    tyst_limiter *limiter;
};

tyst_engine *tyst_engine_create(double sample_rate) {
    tyst_engine *e = calloc(1, sizeof *e);
    if (!e) return NULL;
    e->sample_rate = sample_rate;
    tyst_triple_init(&e->notch_link);
    tyst_triple_init(&e->eq_link);
    tyst_triple_init(&e->fade_link);
    tyst_triple_init(&e->tone_link);
    e->notch_now = &e->notch_a;
    e->notch_next = &e->notch_b;
    e->eq_now = &e->eq_a;
    e->eq_next = &e->eq_b;
    e->notch_fade_length = (int)(sample_rate * 0.050);
    e->eq_fade_length = (int)(sample_rate * 0.050);
    atomic_init(&e->program_gain_target, 1.0f);
    atomic_init(&e->fill_gain_target, 0.0f);
    atomic_init(&e->envelope_report, 0.0f);
    atomic_init(&e->probe_frequency, 1000.0f);
    atomic_init(&e->probe_level, 0.0f);
    atomic_init(&e->killed, 0);
    e->program_gain = 1.0f;
    e->kill_gain = 1.0f;
    e->smooth = 1.0f - expf(-1.0f / (float)(0.030 * sample_rate));
    e->ramp = (int)(sample_rate * 0.020);
    e->rng.state = 0x9E3779B9u;
    e->limiter = tyst_limiter_create(sample_rate, TYST_MASTER_CEILING_DB);
    if (!e->limiter) { free(e); return NULL; }
    return e;
}

void tyst_engine_destroy(tyst_engine *e) {
    if (!e) return;
    tyst_limiter_destroy(e->limiter);
    free(e);
}

/* ---- control ----------------------------------------------------------- */

static int add_notches(const tyst_engine *e, const tyst_notch_config *c, const float *centers,
                       int count, tyst_biquad *out) {
    int n = 0;
    const double nyquist_limit = 0.45 * e->sample_rate;
    if (count > TYST_MAX_NOTCHES) count = TYST_MAX_NOTCHES;
    for (int i = 0; i < count; i++) {
        const double half = c->width_octaves / 2.0;
        const double lo = centers[i] * pow(2.0, -half);
        double hi = centers[i] * pow(2.0, half);
        if (hi > nyquist_limit) hi = nyquist_limit;
        if (tyst_design_cheby2_bandstop(e->sample_rate, lo, hi, 42.0, out + n) != 0) continue;
        n += TYST_NOTCH_SECTIONS;
        if (c->edge_lift) {
            const double offsets[2] = { -(half + 0.5), half + 0.5 };
            for (int k = 0; k < 2; k++) {
                const double f = centers[i] * pow(2.0, offsets[k]);
                if (f > 20 && f < nyquist_limit) tyst_design_peaking(e->sample_rate, f, 3.0, 3.0, out + n++);
            }
        }
    }
    return n;
}

void tyst_engine_set_notch(tyst_engine *e, const tyst_notch_config *c) {
    notch_bank *bank = &e->notch_published[e->notch_link.write_index];
    memset(bank, 0, sizeof *bank);
    if (c->enabled) {
        bank->count[0] = add_notches(e, c, c->centers_left, c->count_left, bank->sections[0]);
        bank->count[1] = add_notches(e, c, c->centers_right, c->count_right, bank->sections[1]);
    }
    tyst_triple_publish(&e->notch_link);
}

void tyst_engine_set_eq(tyst_engine *e, const float *left, const float *right, int enabled) {
    eq_set *set = &e->eq_published[e->eq_link.write_index];
    set->enabled = enabled && left && right;
    if (set->enabled) {
        memcpy(set->taps[0], left, sizeof set->taps[0]);
        memcpy(set->taps[1], right, sizeof set->taps[1]);
    }
    tyst_triple_publish(&e->eq_link);
}

void tyst_engine_set_program_gain(tyst_engine *e, float linear) {
    atomic_store(&e->program_gain_target, tyst_clampf(linear, 0.0f, 4.0f));
}

void tyst_engine_set_fill_gain(tyst_engine *e, float linear) {
    atomic_store(&e->fill_gain_target, tyst_clampf(linear, 0.0f, 0.25f));
}

void tyst_engine_fade(tyst_engine *e, float target, double delay_s, double duration_s) {
    fade_command *c = &e->fade_published[e->fade_link.write_index];
    c->target = tyst_clampf(target, 0.0f, 1.0f);
    c->delay = (uint64_t)(delay_s > 0 ? delay_s * e->sample_rate : 0);
    c->duration = (uint64_t)(duration_s > 0 ? duration_s * e->sample_rate : 1);
    if (c->duration == 0) c->duration = 1;
    tyst_triple_publish(&e->fade_link);
}

void tyst_engine_play_tone(tyst_engine *e, const tyst_tone *tone) {
    tone_command *c = &e->tone_published[e->tone_link.write_index];
    c->stop = 0;
    c->tone = *tone;
    if (c->tone.level_db > TYST_TONE_CEILING_DB || !isfinite(c->tone.level_db))
        c->tone.level_db = isfinite(c->tone.level_db) ? TYST_TONE_CEILING_DB : TYST_TONE_FLOOR_DB;
    c->tone.frequency = tyst_clampf(c->tone.frequency, 20.0f, (float)(0.45 * e->sample_rate));
    c->tone.gain_left = tyst_clampf(c->tone.gain_left, 0.0f, 1.0f);
    c->tone.gain_right = tyst_clampf(c->tone.gain_right, 0.0f, 1.0f);
    tyst_triple_publish(&e->tone_link);
}

void tyst_engine_stop_tone(tyst_engine *e) {
    tone_command *c = &e->tone_published[e->tone_link.write_index];
    memset(c, 0, sizeof *c);
    c->stop = 1;
    tyst_triple_publish(&e->tone_link);
}

void tyst_engine_set_probe(tyst_engine *e, float frequency, float level_db) {
    atomic_store(&e->probe_frequency, tyst_clampf(frequency, 20.0f, (float)(0.45 * e->sample_rate)));
    float linear = 0.0f;
    if (level_db > -100.0f) linear = tyst_db_to_lin(level_db > TYST_TONE_CEILING_DB ? TYST_TONE_CEILING_DB : level_db);
    atomic_store(&e->probe_level, linear);
}

void tyst_engine_kill(tyst_engine *e) { atomic_store(&e->killed, 1); }
void tyst_engine_revive(tyst_engine *e) { atomic_store(&e->killed, 0); }
float tyst_engine_envelope(const tyst_engine *e) {
    return atomic_load(&((tyst_engine *)e)->envelope_report);
}

/* ---- render ------------------------------------------------------------ */

static inline float run_cascade(notch_runtime *r, int channel, float x) {
    double v = x;
    for (int i = 0; i < r->bank.count[channel]; i++) {
        const tyst_biquad *s = &r->bank.sections[channel][i];
        tyst_bq_state *z = &r->state[channel][i];
        const double y = s->b0 * v + z->z1;
        z->z1 = s->b1 * v - s->a1 * y + z->z2;
        z->z2 = s->b2 * v - s->a2 * y;
        v = y;
    }
    return (float)v;
}

static inline float run_fir(const float *taps, const float *history, int newest) {
    /* history is mirrored so history[newest - n] is always contiguous */
    float acc = 0;
    const float *h = history + newest + TYST_EQ_TAPS;
    for (int n = 0; n < TYST_EQ_TAPS; n++) acc += taps[n] * h[-n];
    return acc;
}

/* Keeps program material under the source ceiling without hard edges. */
static inline float soft_ceiling(float x) {
    const float knee = 0.45f, ceiling = 0.50118723f;
    const float a = fabsf(x);
    if (a <= knee) return x;
    const float y = knee + (ceiling - knee) * tanhf((a - knee) / (ceiling - knee));
    return x < 0 ? -y : y;
}

static void start_tone(tyst_engine *e, const tyst_tone *t) {
    e->tone = *t;
    e->tone_active = 1;
    e->tone_stopping = 0;
    e->tone_position = 0;
    e->tone_pulses_done = 0;
    e->tone_phase = 0;
    e->tone_frequency = t->frequency;
    e->tone_amplitude = tyst_db_to_lin(t->level_db);
}

static inline float raised_cosine(int position, int length) {
    if (position >= length) return 1.0f;
    return 0.5f - 0.5f * cosf((float)TYST_PI * position / length);
}

static void render_tone(tyst_engine *e, float *l, float *r) {
    if (!e->tone_active) return;
    const int ramp = e->ramp;
    float env;
    if (e->tone.pulses > 0) {
        int on = (int)(e->tone.on_ms * 0.001f * e->sample_rate);
        if (on < 2 * ramp) on = 2 * ramp;
        const int off = (int)(e->tone.off_ms * 0.001f * e->sample_rate);
        const uint64_t cycle = (uint64_t)on + off;
        const int in_cycle = (int)(e->tone_position % cycle);
        if (in_cycle < on) {
            env = raised_cosine(in_cycle, ramp);
            if (in_cycle > on - ramp) env = raised_cosine(on - in_cycle, ramp);
        } else {
            env = 0;
        }
        if (e->tone_position + 1 >= cycle * (uint64_t)e->tone.pulses) e->tone_active = 0;
    } else {
        env = raised_cosine(e->tone_position > (uint64_t)ramp ? ramp : (int)e->tone_position, ramp);
        /* glide towards a retuned frequency or level */
        const float g = 1.0f - expf(-1.0f / (float)(0.012 * e->sample_rate));
        e->tone_frequency += (e->tone.frequency - e->tone_frequency) * g;
        e->tone_amplitude += (tyst_db_to_lin(e->tone.level_db) - e->tone_amplitude) * g;
    }
    if (e->tone_stopping) {
        env *= 1.0f - raised_cosine(e->tone_stop_position, ramp);
        if (++e->tone_stop_position >= ramp) e->tone_active = 0;
    }
    const float s = (float)sin(e->tone_phase) * e->tone_amplitude * env;
    e->tone_phase += 2.0 * TYST_PI * e->tone_frequency / e->sample_rate;
    if (e->tone_phase > 2.0 * TYST_PI) e->tone_phase -= 2.0 * TYST_PI;
    *l += s * e->tone.gain_left;
    *r += s * e->tone.gain_right;
    e->tone_position++;
}

static void take_tone_command(tyst_engine *e) {
    const tone_command *c = &e->tone_published[e->tone_link.read_index];
    if (c->stop) {
        e->has_pending = 0;
        if (e->tone_active && !e->tone_stopping) { e->tone_stopping = 1; e->tone_stop_position = 0; }
        return;
    }
    if (!e->tone_active) { start_tone(e, &c->tone); return; }
    if (c->tone.pulses <= 0 && e->tone.pulses <= 0 && !e->tone_stopping) {
        e->tone = c->tone;          /* retune the sustaining tone */
        return;
    }
    e->pending = *c;
    e->has_pending = 1;
    if (!e->tone_stopping) { e->tone_stopping = 1; e->tone_stop_position = 0; }
}

static void take_updates(tyst_engine *e) {
    if (e->notch_fade == 0 && tyst_triple_fetch(&e->notch_link)) {
        memset(e->notch_next, 0, sizeof *e->notch_next);
        e->notch_next->bank = e->notch_published[e->notch_link.read_index];
        e->notch_fade = e->notch_fade_length;
    }
    if (e->eq_fade == 0 && tyst_triple_fetch(&e->eq_link)) {
        *e->eq_next = e->eq_published[e->eq_link.read_index];
        e->eq_fade = e->eq_fade_length;
    }
    if (tyst_triple_fetch(&e->fade_link)) {
        const fade_command c = e->fade_published[e->fade_link.read_index];
        e->fade_target = c.target;
        e->fade_delay = c.delay;
        e->fade_duration = c.duration;
        e->fade_position = 0;
        e->fade_from = e->envelope;
        e->fading = 1;
    }
    if (tyst_triple_fetch(&e->tone_link)) take_tone_command(e);
}

void tyst_engine_process(tyst_engine *e, float *left, float *right, uint32_t frames) {
    take_updates(e);
    const float program_target = atomic_load(&e->program_gain_target);
    const float fill_target = atomic_load(&e->fill_gain_target);
    const float probe_target = atomic_load(&e->probe_level);
    const float probe_frequency = atomic_load(&e->probe_frequency);
    const int killed = atomic_load(&e->killed);
    const float kill_step = 1.0f / (float)(e->sample_rate * (killed ? 0.005 : 0.020));
    const float probe_smooth = 1.0f - expf(-1.0f / (float)(0.015 * e->sample_rate));

    for (uint32_t n = 0; n < frames; n++) {
        float x[2] = { left[n], right[n] };
        if (!isfinite(x[0])) x[0] = 0;
        if (!isfinite(x[1])) x[1] = 0;

        e->fill_gain += (fill_target - e->fill_gain) * e->smooth;
        if (e->fill_gain > 1e-6f) {
            x[0] += tyst_colored(&e->rng, &e->fill_state[0], 1) * e->fill_gain;
            x[1] += tyst_colored(&e->rng, &e->fill_state[1], 1) * e->fill_gain;
        }

        /* personal cut-outs, crossfading 50 ms between coefficient sets */
        float y[2];
        if (e->notch_fade > 0) {
            const float t = 1.0f - (float)e->notch_fade / e->notch_fade_length;
            for (int c = 0; c < 2; c++)
                y[c] = run_cascade(e->notch_now, c, x[c]) * (1.0f - t) + run_cascade(e->notch_next, c, x[c]) * t;
            if (--e->notch_fade == 0) {
                notch_runtime *swap = e->notch_now; e->notch_now = e->notch_next; e->notch_next = swap;
                take_updates(e);
            }
        } else {
            for (int c = 0; c < 2; c++) y[c] = run_cascade(e->notch_now, c, x[c]);
        }

        /* ear-balanced equaliser */
        e->history_index = (e->history_index + 1) % TYST_EQ_TAPS;
        for (int c = 0; c < 2; c++) {
            e->history[c][e->history_index] = y[c];
            e->history[c][e->history_index + TYST_EQ_TAPS] = y[c];
        }
        const int fading_eq = e->eq_fade > 0;
        const float t = fading_eq ? 1.0f - (float)e->eq_fade / e->eq_fade_length : 0.0f;
        for (int c = 0; c < 2; c++) {
            float now = e->eq_now->enabled ? run_fir(e->eq_now->taps[c], e->history[c], e->history_index) : y[c];
            if (fading_eq) {
                const float next = e->eq_next->enabled ? run_fir(e->eq_next->taps[c], e->history[c], e->history_index) : y[c];
                now = now * (1.0f - t) + next * t;
            }
            y[c] = now;
        }
        if (fading_eq && --e->eq_fade == 0) {
            eq_set *swap = e->eq_now; e->eq_now = e->eq_next; e->eq_next = swap;
        }

        /* program envelope: fade in, fade out and the long night fade */
        if (e->fading) {
            if (e->fade_delay > 0) {
                e->fade_delay--;
                e->fade_from = e->envelope;
            } else {
                e->fade_position++;
                if (e->fade_position >= e->fade_duration) {
                    e->envelope = e->fade_target;
                    e->fading = 0;
                } else {
                    const double p = (double)e->fade_position / (double)e->fade_duration;
                    e->envelope = e->fade_from + (e->fade_target - e->fade_from) * (float)(0.5 - 0.5 * cos(TYST_PI * p));
                }
            }
        }
        e->program_gain += (program_target - e->program_gain) * e->smooth;
        const float g = e->program_gain * e->envelope;
        float out_l = soft_ceiling(y[0] * g);
        float out_r = soft_ceiling(y[1] * g);

        /* calibration tones and the cut-out probe bypass the cut-outs */
        if (!e->tone_active && e->has_pending) { e->has_pending = 0; start_tone(e, &e->pending.tone); }
        render_tone(e, &out_l, &out_r);

        e->probe_amplitude += (probe_target - e->probe_amplitude) * probe_smooth;
        if (e->probe_amplitude > 1e-6f) {
            if (e->probe_hz <= 0) e->probe_hz = probe_frequency;
            e->probe_hz += (probe_frequency - e->probe_hz) * probe_smooth;
            const float s = (float)sin(e->probe_phase) * e->probe_amplitude;
            e->probe_phase += 2.0 * TYST_PI * e->probe_hz / e->sample_rate;
            if (e->probe_phase > 2.0 * TYST_PI) e->probe_phase -= 2.0 * TYST_PI;
            out_l += s;
            out_r += s;
        } else {
            e->probe_hz = 0;
        }

        left[n] = out_l;
        right[n] = out_r;
    }

    tyst_limiter_process(e->limiter, left, right, frames);

    for (uint32_t n = 0; n < frames; n++) {
        e->kill_gain = tyst_clampf(e->kill_gain + (killed ? -kill_step : kill_step), 0.0f, 1.0f);
        left[n] *= e->kill_gain;
        right[n] *= e->kill_gain;
    }
    if (killed && e->kill_gain <= 0.0f) {
        e->tone_active = 0;
        e->has_pending = 0;
        e->probe_amplitude = 0;
        e->envelope = 0;
        e->fading = 0;
    }
    atomic_store(&e->envelope_report, e->envelope);
}
