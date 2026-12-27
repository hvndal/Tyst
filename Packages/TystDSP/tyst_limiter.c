#include <stdlib.h>
#include "include/tyst_limiter.h"
#include "tyst_internal.h"

#define TYST_LA_MAX 1024

struct tyst_limiter {
    float ceiling;
    float release_coefficient;
    int window;                      /* look-ahead in samples */
    float delay_left[TYST_LA_MAX];
    float delay_right[TYST_LA_MAX];
    /* monotonic deque for the sliding minimum of required gain */
    float queue_value[TYST_LA_MAX];
    uint64_t queue_time[TYST_LA_MAX];
    int queue_head, queue_size;
    float box[TYST_LA_MAX];          /* moving average gives a ramped attack */
    double box_sum;
    float released;
    uint64_t time;
};

tyst_limiter *tyst_limiter_create(double sample_rate, float ceiling_db) {
    tyst_limiter *l = calloc(1, sizeof *l);
    if (!l) return NULL;
    l->ceiling = tyst_db_to_lin(ceiling_db);
    l->window = (int)(sample_rate * 0.004);
    if (l->window < 8) l->window = 8;
    if (l->window > TYST_LA_MAX) l->window = TYST_LA_MAX;
    l->release_coefficient = 1.0f - expf(-1.0f / (float)(0.100 * sample_rate));
    for (int i = 0; i < l->window; i++) l->box[i] = 1.0f;
    l->box_sum = l->window;
    l->released = 1.0f;
    return l;
}

void tyst_limiter_destroy(tyst_limiter *l) { free(l); }

void tyst_limiter_process(tyst_limiter *l, float *left, float *right, uint32_t frames) {
    const int w = l->window;
    for (uint32_t n = 0; n < frames; n++) {
        float xl = left[n], xr = right[n];
        if (!isfinite(xl)) xl = 0;
        if (!isfinite(xr)) xr = 0;
        const float peak = fmaxf(fabsf(xl), fabsf(xr));
        const float required = peak > l->ceiling ? l->ceiling / peak : 1.0f;

        while (l->queue_size > 0) {
            const int back = (l->queue_head + l->queue_size - 1) % TYST_LA_MAX;
            if (l->queue_value[back] < required) break;
            l->queue_size--;
        }
        const int slot = (l->queue_head + l->queue_size) % TYST_LA_MAX;
        l->queue_value[slot] = required;
        l->queue_time[slot] = l->time;
        l->queue_size++;
        if (l->queue_time[l->queue_head] + (uint64_t)w <= l->time) {
            l->queue_head = (l->queue_head + 1) % TYST_LA_MAX;
            l->queue_size--;
        }
        const float hold = l->queue_value[l->queue_head];

        float r = l->released + (1.0f - l->released) * l->release_coefficient;
        if (r > hold) r = hold;
        l->released = r;

        const int b = (int)(l->time % (uint64_t)w);
        l->box_sum += (double)r - (double)l->box[b];
        l->box[b] = r;
        const float gain = (float)(l->box_sum / w);

        const int write = (int)(l->time % (uint64_t)w);
        const int read = (int)((l->time + 1) % (uint64_t)w);
        l->delay_left[write] = xl;
        l->delay_right[write] = xr;
        left[n] = tyst_clampf(l->delay_left[read] * gain, -l->ceiling, l->ceiling);
        right[n] = tyst_clampf(l->delay_right[read] * gain, -l->ceiling, l->ceiling);
        l->time++;
    }
}
