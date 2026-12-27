/*
 * TystDSP: real-time kernels for Tyst.
 *
 * Threading contract
 *   - "control" functions are called from one non-audio thread at a time.
 *   - "render" functions are called from the audio thread only. They never
 *     allocate, lock, log or block. Parameters cross threads through
 *     single-writer / single-reader triple buffers and atomics.
 */
#ifndef TYST_DSP_H
#define TYST_DSP_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ---- Safety ceilings (dBFS) ------------------------------------------- */
#define TYST_TONE_CEILING_DB   (-12.0f)
#define TYST_SOURCE_CEILING_DB (-6.0f)
#define TYST_MASTER_CEILING_DB (-1.0f)
#define TYST_TONE_FLOOR_DB     (-60.0f)

#define TYST_NOTCH_SECTIONS 4   /* 4th-order Chebyshev II prototype */
#define TYST_MAX_NOTCHES    2
#define TYST_EQ_TAPS        127
#define TYST_MAX_LAYERS     6
#define TYST_SCAPE_SLOTS    3

/* ---- Filter design (control thread) ----------------------------------- */
typedef struct {
    double b0, b1, b2, a1, a2;
} tyst_biquad;

/* Band-stop whose stop band [f_low, f_high] is at least stop_db down.
 * Writes TYST_NOTCH_SECTIONS sections. Returns 0 on success. */
int tyst_design_cheby2_bandstop(double sample_rate, double f_low, double f_high,
                                double stop_db, tyst_biquad *out);
void tyst_design_peaking(double sample_rate, double f0, double q, double gain_db,
                         tyst_biquad *out);
double tyst_magnitude_db(const tyst_biquad *sections, int count,
                         double sample_rate, double frequency);
double tyst_max_pole_radius(const tyst_biquad *sections, int count);

/* Linear-phase FIR from a gain curve given at ascending frequencies. */
void tyst_design_fir(double sample_rate, const float *frequencies,
                     const float *gains_db, int count, float *taps, int ntaps);
double tyst_fir_magnitude_db(const float *taps, int ntaps, double sample_rate,
                             double frequency);

/* ---- Master chain ------------------------------------------------------ */
typedef struct tyst_engine tyst_engine;

typedef struct {
    int   enabled;
    int   count_left;
    float centers_left[TYST_MAX_NOTCHES];
    int   count_right;
    float centers_right[TYST_MAX_NOTCHES];
    float width_octaves;   /* 0.5 or 1.0 */
    int   edge_lift;       /* gentle +3 dB shoulders beside each cut */
} tyst_notch_config;

typedef struct {
    float frequency;
    float level_db;        /* clamped to TYST_TONE_CEILING_DB */
    float gain_left;       /* 0 or 1 */
    float gain_right;
    float on_ms;           /* length of one pulse, ramps included */
    float off_ms;          /* gap between pulses */
    int   pulses;          /* <= 0 means sustain until stopped */
} tyst_tone;

tyst_engine *tyst_engine_create(double sample_rate);
void tyst_engine_destroy(tyst_engine *engine);

/* control */
void tyst_engine_set_notch(tyst_engine *engine, const tyst_notch_config *config);
void tyst_engine_set_eq(tyst_engine *engine, const float *left, const float *right, int enabled);
void tyst_engine_set_program_gain(tyst_engine *engine, float linear);
void tyst_engine_set_fill_gain(tyst_engine *engine, float linear);
/* Sample-accurate fade of the program envelope: wait delay_s, then move to
 * target over duration_s. */
void tyst_engine_fade(tyst_engine *engine, float target, double delay_s, double duration_s);
void tyst_engine_play_tone(tyst_engine *engine, const tyst_tone *tone);
/* Retune a sustaining tone without restarting it (used by the pitch dial). */
void tyst_engine_stop_tone(tyst_engine *engine);
void tyst_engine_set_probe(tyst_engine *engine, float frequency, float level_db);
/* Immediate silence within 5 ms (headphones pulled). */
void tyst_engine_kill(tyst_engine *engine);
void tyst_engine_revive(tyst_engine *engine);
/* Current program envelope value, for UI. */
float tyst_engine_envelope(const tyst_engine *engine);

/* render: processes stereo audio in place */
void tyst_engine_process(tyst_engine *engine, float *left, float *right, uint32_t frames);

/* ---- Live sound synthesis --------------------------------------------- */
typedef enum {
    TYST_LAYER_NOISE  = 0,  /* filtered, slowly modulated noise */
    TYST_LAYER_GRAINS = 1,  /* droplets, crackles */
    TYST_LAYER_CHIRPS = 2,  /* crickets, birds, frogs, bells */
    TYST_LAYER_HUM    = 3,  /* motors and cabins */
    TYST_LAYER_SWELL  = 4   /* waves and gusts */
} tyst_layer_kind;

typedef struct {
    int32_t kind;
    int32_t color;      /* 0 white, 1 pink, 2 brown */
    float gain;
    float lowpass_hz;
    float highpass_hz;
    float mod_rate_hz;
    float mod_depth;    /* 0..1 */
    float density;      /* events per second */
    float freq_lo;
    float freq_hi;
    float decay_ms;     /* grain decay or chirp length */
    float pulse_hz;     /* amplitude pulsing inside a chirp */
    float bend;         /* end pitch / start pitch of a chirp */
} tyst_layer;

typedef struct tyst_scape tyst_scape;

tyst_scape *tyst_scape_create(double sample_rate);
void tyst_scape_destroy(tyst_scape *scape);
/* control: count == 0 silences the slot. Changes crossfade over 600 ms. */
void tyst_scape_set_slot(tyst_scape *scape, int slot, const tyst_layer *layers,
                         int count, float gain, uint32_t seed);
/* render: overwrites left/right; peak never exceeds TYST_SOURCE_CEILING_DB. */
void tyst_scape_render(tyst_scape *scape, float *left, float *right, uint32_t frames);

#ifdef __cplusplus
}
#endif
#endif
