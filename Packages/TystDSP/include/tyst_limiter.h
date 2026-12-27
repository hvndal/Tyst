#ifndef TYST_LIMITER_H
#define TYST_LIMITER_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Stereo-linked look-ahead peak limiter. Output never exceeds the ceiling. */
typedef struct tyst_limiter tyst_limiter;
tyst_limiter *tyst_limiter_create(double sample_rate, float ceiling_db);
void tyst_limiter_destroy(tyst_limiter *limiter);
/* render: in place. Adds (look-ahead - 1) samples of latency. */
void tyst_limiter_process(tyst_limiter *limiter, float *left, float *right, uint32_t frames);
#ifdef __cplusplus
}
#endif
#endif
