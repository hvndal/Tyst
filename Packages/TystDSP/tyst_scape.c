#include <stdlib.h>
#include "include/tyst_dsp.h"
#include "tyst_internal.h"

#define GRAINS 12
#define CHIRPS 5

typedef struct {
    int active;
    double phase, step;
    float amplitude, decay, pan;
    float noisy, z1, z2;
} grain;

typedef struct {
    int active, position, length;
    double phase, pulse_phase;
    float frequency, amplitude, pan;
} chirp;

typedef struct {
    tyst_color_state color[2];
    float lp[2][2], hp[2][2];
    float mod_value, mod_target;
    int mod_counter;
    double cycle_position, cycle_length;
    grain grains[GRAINS];
    chirp chirps[CHIRPS];
    double hum_phase[4];
} layer_state;

typedef struct {
    int count;
    float gain;
    uint32_t seed;
    tyst_layer layers[TYST_MAX_LAYERS];
} slot_config;

typedef struct {
    slot_config config;
    layer_state state[TYST_MAX_LAYERS];
    tyst_rng rng;
} slot_runtime;

typedef struct {
    tyst_triple link;
    slot_config published[3];
    slot_runtime a, b;
    slot_runtime *now, *next;
    int fade;
} slot;

struct tyst_scape {
    double sample_rate;
    int fade_length;
    slot slots[TYST_SCAPE_SLOTS];
};

tyst_scape *tyst_scape_create(double sample_rate) {
    tyst_scape *s = calloc(1, sizeof *s);
    if (!s) return NULL;
    s->sample_rate = sample_rate;
    s->fade_length = (int)(sample_rate * 0.6);
    for (int i = 0; i < TYST_SCAPE_SLOTS; i++) {
        tyst_triple_init(&s->slots[i].link);
        s->slots[i].now = &s->slots[i].a;
        s->slots[i].next = &s->slots[i].b;
        s->slots[i].a.rng.state = 1;
        s->slots[i].b.rng.state = 1;
    }
    return s;
}

void tyst_scape_destroy(tyst_scape *s) { free(s); }

void tyst_scape_set_slot(tyst_scape *s, int index, const tyst_layer *layers, int count,
                         float gain, uint32_t seed) {
    if (index < 0 || index >= TYST_SCAPE_SLOTS) return;
    slot *sl = &s->slots[index];
    slot_config *c = &sl->published[sl->link.write_index];
    memset(c, 0, sizeof *c);
    if (count > TYST_MAX_LAYERS) count = TYST_MAX_LAYERS;
    c->count = count < 0 ? 0 : count;
    c->gain = tyst_clampf(gain, 0.0f, 8.0f);
    c->seed = seed ? seed : 1;
    if (c->count > 0) memcpy(c->layers, layers, sizeof(tyst_layer) * c->count);
    tyst_triple_publish(&sl->link);
}

static inline float one_pole(float *state, float x, float a) {
    *state += a * (x - *state);
    return *state;
}

static inline float coefficient(double sample_rate, float hz) {
    return 1.0f - expf(-2.0f * (float)TYST_PI * hz / (float)sample_rate);
}

/* two-pole low-pass and high-pass; a cutoff of 0 bypasses */
static inline float shape(const tyst_scape *s, layer_state *st, int c, float x, float lp_hz, float hp_hz) {
    if (lp_hz > 0) {
        const float a = coefficient(s->sample_rate, lp_hz);
        x = one_pole(&st->lp[c][1], one_pole(&st->lp[c][0], x, a), a);
    }
    if (hp_hz > 0) {
        const float a = coefficient(s->sample_rate, hp_hz);
        x -= one_pole(&st->hp[c][0], x, a);
        x -= one_pole(&st->hp[c][1], x, a);
    }
    return x;
}

static inline float slow_mod(const tyst_scape *s, slot_runtime *rt, layer_state *st, const tyst_layer *l) {
    if (l->mod_rate_hz <= 0 || l->mod_depth <= 0) return 1.0f;
    if (--st->mod_counter <= 0) {
        st->mod_counter = (int)(s->sample_rate / l->mod_rate_hz * (0.5f + tyst_rand(&rt->rng)));
        st->mod_target = tyst_rand(&rt->rng);
    }
    st->mod_value += (st->mod_target - st->mod_value) * coefficient(s->sample_rate, l->mod_rate_hz * 0.5f);
    return 1.0f - l->mod_depth + l->mod_depth * 2.0f * st->mod_value;
}

static void render_layer(const tyst_scape *s, slot_runtime *rt, int index, float *out_l, float *out_r) {
    const tyst_layer *l = &rt->config.layers[index];
    layer_state *st = &rt->state[index];
    const double sr = s->sample_rate;
    float a = 0, b = 0;

    switch (l->kind) {
    case TYST_LAYER_NOISE: {
        const float m = slow_mod(s, rt, st, l);
        a = shape(s, st, 0, tyst_colored(&rt->rng, &st->color[0], l->color), l->lowpass_hz, l->highpass_hz) * m;
        b = shape(s, st, 1, tyst_colored(&rt->rng, &st->color[1], l->color), l->lowpass_hz, l->highpass_hz) * m;
        break;
    }
    case TYST_LAYER_SWELL: {
        if (st->cycle_position >= st->cycle_length) {
            st->cycle_position = 0;
            st->cycle_length = sr / (l->mod_rate_hz > 0 ? l->mod_rate_hz : 0.12f) * (0.7 + 0.6 * tyst_rand(&rt->rng));
        }
        const double p = st->cycle_position++ / st->cycle_length;
        /* quicker rise than fall, like a wave arriving */
        const float shaped = (float)sin(TYST_PI * pow(p, 0.7));
        const float env = (1.0f - l->mod_depth) + l->mod_depth * shaped * shaped;
        const float cutoff = l->lowpass_hz > 0 ? l->lowpass_hz * (0.35f + 0.65f * env) : 0;
        a = shape(s, st, 0, tyst_colored(&rt->rng, &st->color[0], l->color), cutoff, l->highpass_hz) * env;
        b = shape(s, st, 1, tyst_colored(&rt->rng, &st->color[1], l->color), cutoff, l->highpass_hz) * env;
        break;
    }
    case TYST_LAYER_GRAINS: {
        if (tyst_rand(&rt->rng) < l->density / (float)sr) {
            for (int i = 0; i < GRAINS; i++) {
                grain *g = &st->grains[i];
                if (g->active) continue;
                const float f = l->freq_lo * powf(l->freq_hi / l->freq_lo, tyst_rand(&rt->rng));
                g->active = 1;
                g->phase = 0;
                g->step = 2.0 * TYST_PI * f / sr;
                g->amplitude = 0.15f + 0.85f * tyst_rand(&rt->rng) * tyst_rand(&rt->rng);
                g->decay = expf(-1.0f / (l->decay_ms * 0.001f * (float)sr));
                g->pan = tyst_rand(&rt->rng);
                g->noisy = l->color == 0 ? 1.0f : 0.0f;
                g->z1 = 0;
                break;
            }
        }
        for (int i = 0; i < GRAINS; i++) {
            grain *g = &st->grains[i];
            if (!g->active) continue;
            float v;
            if (g->noisy > 0) {
                /* crackle: band-limited click */
                const float w = tyst_white(&rt->rng);
                const float k = coefficient(sr, (float)(g->step * sr / (2.0 * TYST_PI)));
                v = one_pole(&g->z1, w, k) - one_pole(&g->z2, w, k * 0.25f);
            } else {
                v = (float)sin(g->phase);
                g->phase += g->step;
            }
            /* 1 ms onset so droplets never click */
            const float onset = g->phase < g->step * sr * 0.001 && g->noisy == 0
                ? (float)(g->phase / (g->step * sr * 0.001)) : 1.0f;
            v *= g->amplitude * onset;
            a += v * (1.0f - g->pan);
            b += v * g->pan;
            g->amplitude *= g->decay;
            if (g->amplitude < 0.0008f) g->active = 0;
        }
        break;
    }
    case TYST_LAYER_CHIRPS: {
        if (tyst_rand(&rt->rng) < l->density / (float)sr) {
            for (int i = 0; i < CHIRPS; i++) {
                chirp *c = &st->chirps[i];
                if (c->active) continue;
                c->active = 1;
                c->position = 0;
                c->length = (int)(l->decay_ms * 0.001f * (float)sr * (0.7f + 0.6f * tyst_rand(&rt->rng)));
                if (c->length < 64) c->length = 64;
                c->frequency = l->freq_lo * powf(l->freq_hi / l->freq_lo, tyst_rand(&rt->rng));
                c->amplitude = 0.35f + 0.65f * tyst_rand(&rt->rng);
                c->pan = tyst_rand(&rt->rng);
                c->phase = 0;
                c->pulse_phase = 0;
                break;
            }
        }
        for (int i = 0; i < CHIRPS; i++) {
            chirp *c = &st->chirps[i];
            if (!c->active) continue;
            const float p = (float)c->position / c->length;
            float env = sinf((float)TYST_PI * p);
            env *= env;
            /* bells: instant-ish strike, long tail */
            if (l->color == 2) {
                const float attack = fminf(1.0f, c->position / (float)(0.008 * sr));
                env = attack * expf(-4.0f * p) * (1.0f - p);
            }
            if (l->pulse_hz > 0) {
                const float pulse = 0.5f - 0.5f * cosf((float)c->pulse_phase);
                env *= pulse * pulse;
                c->pulse_phase += 2.0 * TYST_PI * l->pulse_hz / sr;
            }
            const float bend = l->bend > 0 ? powf(l->bend, p) : 1.0f;
            float v = (float)sin(c->phase);
            if (l->color == 2) v = 0.75f * v + 0.25f * (float)sin(c->phase * 2.756);
            v *= env * c->amplitude;
            c->phase += 2.0 * TYST_PI * c->frequency * bend / sr;
            a += v * (1.0f - c->pan);
            b += v * c->pan;
            if (++c->position >= c->length) c->active = 0;
        }
        break;
    }
    case TYST_LAYER_HUM: {
        static const float ratio[4] = { 1.0f, 2.003f, 2.996f, 4.51f };
        static const float level[4] = { 0.6f, 0.25f, 0.12f, 0.05f };
        float v = 0;
        for (int h = 0; h < 4; h++) {
            v += (float)sin(st->hum_phase[h]) * level[h];
            st->hum_phase[h] += 2.0 * TYST_PI * l->freq_lo * ratio[h] / sr;
            if (st->hum_phase[h] > 2.0 * TYST_PI) st->hum_phase[h] -= 2.0 * TYST_PI;
        }
        v *= slow_mod(s, rt, st, l);
        a = v;
        b = v;
        break;
    }
    default:
        break;
    }
    *out_l += a * l->gain;
    *out_r += b * l->gain;
}

static void render_slot(const tyst_scape *s, slot_runtime *rt, float *l, float *r) {
    float a = 0, b = 0;
    for (int i = 0; i < rt->config.count; i++) render_layer(s, rt, i, &a, &b);
    *l += a * rt->config.gain;
    *r += b * rt->config.gain;
}

static inline float source_ceiling(float x) {
    const float knee = 0.40f, ceiling = 0.50118723f;
    const float a = fabsf(x);
    if (a <= knee) return x;
    const float y = knee + (ceiling - knee) * tanhf((a - knee) / (ceiling - knee));
    return x < 0 ? -y : y;
}

void tyst_scape_render(tyst_scape *s, float *left, float *right, uint32_t frames) {
    for (int i = 0; i < TYST_SCAPE_SLOTS; i++) {
        slot *sl = &s->slots[i];
        if (sl->fade == 0 && tyst_triple_fetch(&sl->link)) {
            memset(sl->next->state, 0, sizeof sl->next->state);
            sl->next->config = sl->published[sl->link.read_index];
            sl->next->rng.state = sl->next->config.seed ? sl->next->config.seed : 1;
            sl->fade = s->fade_length;
        }
    }
    for (uint32_t n = 0; n < frames; n++) {
        float l = 0, r = 0;
        for (int i = 0; i < TYST_SCAPE_SLOTS; i++) {
            slot *sl = &s->slots[i];
            if (sl->fade > 0) {
                const float t = 1.0f - (float)sl->fade / s->fade_length;
                float al = 0, ar = 0, bl = 0, br = 0;
                render_slot(s, sl->now, &al, &ar);
                render_slot(s, sl->next, &bl, &br);
                l += al * (1.0f - t) + bl * t;
                r += ar * (1.0f - t) + br * t;
                if (--sl->fade == 0) {
                    slot_runtime *swap = sl->now; sl->now = sl->next; sl->next = swap;
                }
            } else if (sl->now->config.count > 0) {
                render_slot(s, sl->now, &l, &r);
            }
        }
        left[n] = source_ceiling(l);
        right[n] = source_ceiling(r);
    }
}
