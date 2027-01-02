#include <stdio.h>
#include <stdlib.h>
#include "core.h"
// 120 beats a minute with a tune and hiss: 20 s quiet verse, 20 s loud chorus, 5 s nothing; at two volumes
int main(void) { int bad = 0;
  for (int v = 0; v < 2; v++) { static Ears e; memset(&e, 0, sizeof e); ears_init(&e, 48000); float vol = v ? 0.04f : 0.9f; unsigned b20 = 0, b40 = 0; float p20 = 0, p40 = 0;
    for (int i = 0; i < 48000 * 45; i++) { float t = i / 48000.0f, k = fmodf(t, 0.5f), q = t < 20 ? 0.35f : t < 40 ? 1 : 0;
      float s = sinf(6.2832f * 55 * k) * expf(-k * 14) * 0.6f + 0.15f * sinf(6.2832f * 440 * t) + 0.05f * (rand() / (float)RAND_MAX - 0.5f);
      ears_add(&e, s * q * vol); if (i == 48000 * 20) b20 = e.beats, p20 = e.power; if (i == 48000 * 40) b40 = e.beats, p40 = e.power; }
    printf("volume %.2f: beats quiet %u/40 loud %u/40 after %u, power quiet %.2f loud %.2f end %.2f bass end %.2f\n", vol, b20, b40 - b20, e.beats - b40, p20, p40, e.power, e.bass);
    bad |= abs((int)b20 - 40) > 3 || abs((int)(b40 - b20) - 40) > 3 || e.beats - b40 > 1 || p40 < p20 + 0.3f || e.power > 0.1f || e.bass > 0.05f; }
  puts(bad ? "FAIL" : "OK"); return bad; }
