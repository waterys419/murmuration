// Listens to what the PC plays and tells the game, on this computer only, how loud the low, middle
// and high sounds are. It never saves or sends any sound. It ends by itself with the game.
// Use: ears.exe <port> <process id of the game>
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <windows.h>
#include <initguid.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <stdio.h>
#include <stdlib.h>
#include "core.h"
DEFINE_GUID(CE, 0xBCDE0395,0xE52F,0x467C,0x8E,0x3D,0xC4,0x57,0x92,0x91,0x69,0x2E);
DEFINE_GUID(IE, 0xA95664D2,0x9614,0x4F35,0xA7,0x46,0xDE,0x8D,0xB6,0x36,0x17,0xE6);
DEFINE_GUID(IC, 0x1CB9AD4C,0xDBFA,0x4C32,0xB1,0x78,0xC2,0xF5,0x68,0xA7,0x03,0xB2);
DEFINE_GUID(ICC,0xC8ADBD64,0xE71E,0x48A0,0xA4,0xDE,0x18,0x5C,0x39,0x5C,0xD3,0x17);
static SOCKET s; static struct sockaddr_in to; static HANDLE game; static Ears e;
static void tell(int ok) {
    char t[160];
    int n = snprintf(t, sizeof t, "%d %.3f %.3f %.3f %.3f %u %.3f", ok, e.bass, e.mid, e.high, e.power, e.beats, e.strength);
    sendto(s, t, n, 0, (struct sockaddr *)&to, sizeof to);
}
static int gone(DWORD ms) { return WaitForSingleObject(game, ms) != WAIT_TIMEOUT; }
static WCHAR *speaker(IMMDeviceEnumerator *en, IMMDevice **d) {
    WCHAR *id = NULL;
    if (FAILED(IMMDeviceEnumerator_GetDefaultAudioEndpoint(en, eRender, eConsole, d))) return NULL;
    IMMDevice_GetId(*d, &id); return id;
}
static void listen_once(IMMDeviceEnumerator *en) {
    IMMDevice *d = NULL; IAudioClient *c = NULL; IAudioCaptureClient *cc = NULL; WAVEFORMATEX *f = NULL;
    WCHAR *id = speaker(en, &d);
    if (!id) return;
    if (FAILED(IMMDevice_Activate(d, &IC, CLSCTX_ALL, NULL, (void **)&c)) || FAILED(IAudioClient_GetMixFormat(c, &f))) goto end;
    if (FAILED(IAudioClient_Initialize(c, AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK, 2000000, 0, f, NULL))) goto end;
    if (FAILED(IAudioClient_GetService(c, &ICC, (void **)&cc)) || FAILED(IAudioClient_Start(c))) goto end;
    ears_init(&e, (float)f->nSamplesPerSec);
    int ch = f->nChannels, bits = f->wBitsPerSample; DWORD heard = GetTickCount(), look = heard;
    while (!gone(8)) {
        UINT32 n = 0; HRESULT r;
        while (SUCCEEDED(r = IAudioCaptureClient_GetNextPacketSize(cc, &n)) && n) {
            BYTE *p; DWORD fl; UINT32 k;
            if (FAILED(r = IAudioCaptureClient_GetBuffer(cc, &p, &k, &fl, NULL, NULL))) break;
            for (UINT32 i = 0; i < k; i++) {
                float v = 0;
                if (!(fl & AUDCLNT_BUFFERFLAGS_SILENT)) for (int j = 0; j < ch && j < 2; j++)
                    v += bits == 32 ? ((float *)p)[i * ch + j] : bits == 16 ? ((short *)p)[i * ch + j] / 32768.0f : 0;
                ears_add(&e, v * 0.5f);
            }
            IAudioCaptureClient_ReleaseBuffer(cc, k); heard = GetTickCount();
        }
        if (FAILED(r)) break;
        DWORD now = GetTickCount();
        if (now - heard > 60) for (int i = 0; i < e.hop; i++) ears_add(&e, 0);   // nothing plays
        tell(1);
        if (now - look > 2000) {                                                 // another speaker or headset?
            IMMDevice *d2 = NULL; WCHAR *id2 = speaker(en, &d2); int same = id2 && !wcscmp(id, id2); look = now;
            if (id2) CoTaskMemFree(id2);
            if (d2) IMMDevice_Release(d2);
            if (!same) break;
        }
    }
    IAudioClient_Stop(c);
end:
    if (cc) IAudioCaptureClient_Release(cc);
    if (c) IAudioClient_Release(c);
    if (f) CoTaskMemFree(f);
    CoTaskMemFree(id); IMMDevice_Release(d);
}
int WINAPI WinMain(HINSTANCE a, HINSTANCE b, LPSTR c, int d) {
    WSADATA w; IMMDeviceEnumerator *en = NULL;
    if (__argc < 3 || !(game = OpenProcess(SYNCHRONIZE, FALSE, (DWORD)atoi(__argv[2])))) return 1;
    WSAStartup(MAKEWORD(2, 2), &w); s = socket(AF_INET, SOCK_DGRAM, 0);
    to.sin_family = AF_INET; to.sin_port = htons((u_short)atoi(__argv[1])); to.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    CoInitializeEx(NULL, COINIT_MULTITHREADED);
    if (FAILED(CoCreateInstance(&CE, NULL, CLSCTX_ALL, &IE, (void **)&en))) return 2;
    do { listen_once(en); tell(0); } while (!gone(700));
    return 0;
}
