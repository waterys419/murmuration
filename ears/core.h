// Turns sound into a few numbers a flock can dance to. Nothing is kept or saved.
#include <math.h>
#include <string.h>
typedef struct {
    float rate, lb1, lb2, lm1, lm2, lh;      // filters
    double sb, sm, sh, sa; int got, hop;      // sums of this hop
    float pb, pm, ph;                         // slow peaks: every song fills the same range
    float bass, mid, high, slow, avg;         // results 0..1
    float l3, top, low, power;                // loudness of the last seconds against the last minutes
    float gap, strength, prev; unsigned beats; int started;
} Ears;
static float clampf(float v, float a, float b) { return v < a ? a : v > b ? b : v; }
static void ears_init(Ears *e, float rate) {
    unsigned b = e->beats; memset(e, 0, sizeof *e); e->beats = b;
    e->rate = rate; e->hop = (int)(rate / 100.0f); e->pb = e->pm = e->ph = 0.004f; e->gap = 1;
}
static float band(float rms, float *peak) {
    if (rms > *peak) *peak += (rms - *peak) * 0.3f; else *peak += (rms - *peak) * 0.0006f;
    if (*peak < 0.002f) *peak = 0.002f;
    return clampf(rms / *peak, 0, 1);
}
static void ears_hop(Ears *e) {
    float b = sqrtf((float)(e->sb / e->hop)), m = sqrtf((float)(e->sm / e->hop));
    float h = sqrtf((float)(e->sh / e->hop)), a = sqrtf((float)(e->sa / e->hop));
    float db = 20.0f * log10f(a + 1e-5f), x = band(b, &e->pb), y = band(m, &e->pm), z = band(h, &e->ph);
    e->sb = e->sm = e->sh = e->sa = 0; e->got = 0;
    e->bass += (x - e->bass) * (x > e->bass ? 0.7f : 0.09f);
    e->mid  += (y - e->mid)  * (y > e->mid  ? 0.35f : 0.06f);
    e->high += (z - e->high) * (z > e->high ? 0.6f : 0.12f);
    // a beat: the bass jumps well above its own last second
    e->gap += 0.01f;
    if (x > 0.3f && x > e->avg * 1.3f + 0.06f && x > e->prev + 0.03f && e->gap > 0.27f) {
        e->beats++; e->gap = 0; e->strength = clampf((x - e->avg) * 1.6f, 0.25f, 1);
    }
    e->prev = x; e->avg += (x - e->avg) * 0.012f;
    if (db > -62) {
        if (!e->started) e->l3 = db;
        if (e->started < 250) { e->started++; e->l3 += (db - e->l3) * 0.03f; e->top = e->l3 + 6; e->low = e->l3 - 3; }
        e->l3 += (db - e->l3) * 0.005f;
        if (e->l3 > e->top) e->top = e->l3; else e->top -= 0.0008f;
        if (e->l3 < e->low) e->low = e->l3; else e->low += 0.0008f;
        if (e->top - e->low < 6) { e->top += 0.002f; e->low -= 0.002f; }
        e->power = clampf((e->l3 - e->low) / (e->top - e->low), 0, 1);
    } else { e->power *= 0.99f; if (e->power < 0.01f) e->started = 0; }
}
static void ears_add(Ears *e, float s) {
    float kb = 1 - expf(-6.2832f * 130 / e->rate), km = 1 - expf(-6.2832f * 2200 / e->rate), kh = 1 - expf(-6.2832f * 5000 / e->rate);
    e->lb1 += (s - e->lb1) * kb; e->lb2 += (e->lb1 - e->lb2) * kb;
    e->lm1 += (s - e->lm1) * km; e->lm2 += (s - e->lm2) * (kb * 2.2f); e->lh += (s - e->lh) * kh;
    float m = e->lm1 - e->lm2, h = s - e->lh;
    e->sb += e->lb2 * e->lb2; e->sm += m * m; e->sh += h * h; e->sa += s * s;
    if (++e->got >= e->hop) ears_hop(e);
}
