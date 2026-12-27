#ifndef TYST_INTERNAL_H
#define TYST_INTERNAL_H

#include <math.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>

#define TYST_PI 3.14159265358979323846

static inline float tyst_db_to_lin(float db) { return powf(10.0f, db / 20.0f); }
static inline float tyst_clampf(float x, float lo, float hi) { return x < lo ? lo : (x > hi ? hi : x); }

/* ---- wait-free single writer / single reader triple buffer ------------ */
#define TYST_DIRTY 4u
typedef struct {
    _Atomic uint32_t middle;
    uint32_t write_index;
    uint32_t read_index;
} tyst_triple;

static inline void tyst_triple_init(tyst_triple *t) {
    atomic_init(&t->middle, 1u);
    t->write_index = 0;
    t->read_index = 2;
}
/* writer: fill buffer[write_index], then publish */
static inline void tyst_triple_publish(tyst_triple *t) {
    uint32_t old = atomic_exchange_explicit(&t->middle, t->write_index | TYST_DIRTY, memory_order_acq_rel);
    t->write_index = old & 3u;
}
/* reader: returns 1 and updates read_index when new data is available */
static inline int tyst_triple_fetch(tyst_triple *t) {
    if (!(atomic_load_explicit(&t->middle, memory_order_acquire) & TYST_DIRTY)) return 0;
    uint32_t old = atomic_exchange_explicit(&t->middle, t->read_index, memory_order_acq_rel);
    t->read_index = old & 3u;
    return 1;
}

/* ---- deterministic noise ---------------------------------------------- */
typedef struct { uint32_t state; } tyst_rng;
static inline uint32_t tyst_rng_next(tyst_rng *r) {
    uint32_t x = r->state;
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    r->state = x;
    return x;
}
static inline float tyst_rand(tyst_rng *r) { return (float)(tyst_rng_next(r) >> 8) * (1.0f / 16777216.0f); }
static inline float tyst_white(tyst_rng *r) { return tyst_rand(r) * 2.0f - 1.0f; }

typedef struct { float b0, b1, b2; float brown; } tyst_color_state;
/* color: 0 white, 1 pink (Kellet economy), 2 brown (leaky integrator) */
static inline float tyst_colored(tyst_rng *r, tyst_color_state *s, int color) {
    float w = tyst_white(r);
    if (color == 1) {
        s->b0 = 0.99765f * s->b0 + w * 0.0990460f;
        s->b1 = 0.96300f * s->b1 + w * 0.2965164f;
        s->b2 = 0.57000f * s->b2 + w * 1.0526913f;
        return (s->b0 + s->b1 + s->b2 + w * 0.1848f) * 0.16f;
    }
    if (color == 2) {
        s->brown = (s->brown + 0.02f * w) * 0.996f;
        return s->brown * 3.2f;
    }
    return w * 0.45f;
}

/* ---- transposed direct form II, double state -------------------------- */
typedef struct { double z1, z2; } tyst_bq_state;

#endif
