/* Standalone regression test. Pass a PCM audio file larger than 1 KiB.
 * From external/ALmixer on macOS:
 * clang -DALMIXER_COMPILE_WITHOUT_SDL -DENABLE_ALMIXER_THREADS -I. -IIsolated \
 *   -I"$(xcrun --show-sdk-path)/System/Library/Frameworks/OpenAL.framework/Headers" \
 *   tests/reset_missing_audio.c ALmixer.c LinkedList.c CircularQueue.c \
 *   Isolated/{ALmixer_RWops,SimpleMutex,SimpleThreadPosix,SoundDecoder,coreaudio,tErrorLib}.c \
 *   -framework OpenAL -framework AudioToolbox -framework CoreFoundation -framework QuartzCore \
 *   -o /tmp/reset_missing_audio
 * /tmp/reset_missing_audio /System/Library/Sounds/Glass.aiff
 */
#include "ALmixer.h"
#include <stdio.h>

#define CHECK(expr) do { if (!(expr)) { fprintf(stderr, "Failed: %s\n", #expr); return 1; } } while (0)

static ALmixer_Data* missing;
static ALmixer_Data* unmapped;
static int stopped;
static int resolved;

static void onFinished(ALint channel, ALuint source, ALmixer_Data* data, ALboolean natural, void* context)
{
	if(!natural) stopped++;
}

static const char* resolveMissingFiles(ALmixer_Data* data, void* path)
{
	resolved++;
	if(data == missing) return "/nonexistent/removed.wav";
	if(data == unmapped) return NULL;
	return (const char*)path;
}

static const char* resolveAll(ALmixer_Data* data, void* path)
{
	(void)data;
	return (const char*)path;
}

int main(int argc, char** argv)
{
	ALmixer_Data* sound;
	ALmixer_Data* stream;
	ALmixer_Data* discarded;
	ALfloat pitch;
	CHECK(argc == 2);
	CHECK(ALmixer_Init(0, 4, 0));
	ALmixer_SetPlaybackFinishedCallback(onFinished, NULL);
	CHECK(ALmixer_SetMasterVolume(0.0f));
	CHECK(ALmixer_ReserveChannels(2) == 2);
	CHECK(ALmixer_SetVolumeChannel(0, 0.5f));
	CHECK(ALmixer_SetMinVolumeChannel(0, 0.125f));
	CHECK(ALmixer_SetMaxVolumeChannel(0, 0.75f));
	alSourcef(ALmixer_GetSource(0), AL_PITCH, 1.25f);
	missing = ALmixer_LoadAll(argv[1], AL_FALSE);
	sound = ALmixer_LoadAll(argv[1], AL_FALSE);
	unmapped = ALmixer_LoadAll(argv[1], AL_FALSE);
	discarded = ALmixer_LoadAll(argv[1], AL_FALSE);
	stream = ALmixer_LoadStream(argv[1], 1024, 4, 2, 1, AL_FALSE);
	CHECK(missing && sound && unmapped && discarded && stream && !ALmixer_IsPredecoded(stream));

	CHECK(ALmixer_PlayChannel(0, missing, -1) == 0);
	ALmixer_BeginInterruption();
	ALmixer_FreeData(discarded);
	CHECK(ALmixer_ResetOpenALDevice(resolveMissingFiles, argv[1]));
	CHECK(stopped == 1 && resolved == 3);
	CHECK(!ALmixer_IsInInterruption() && !ALmixer_AreUpdatesSuspended());
	CHECK(ALmixer_GetMasterVolume() == 0.0f && ALmixer_CountReservedChannels() == 2);
	CHECK(ALmixer_GetVolumeChannel(0) == 0.5f);
	CHECK(ALmixer_GetMinVolumeChannel(0) == 0.125f && ALmixer_GetMaxVolumeChannel(0) == 0.75f);
	alGetSourcef(ALmixer_GetSource(0), AL_PITCH, &pitch);
	CHECK(pitch == 1.25f);
	CHECK(!ALmixer_IsDataAvailable(missing) && !ALmixer_IsDataAvailable(unmapped));
	CHECK(!ALmixer_RewindData(missing) && !ALmixer_SeekData(missing, 0));
	CHECK(ALmixer_PlayChannel(0, missing, 0) == -1);
	CHECK(ALmixer_PlayChannel(0, sound, -1) == 0);
	CHECK(ALmixer_PlayChannel(1, stream, -1) == 1);
	ALmixer_FreeData(unmapped);

	/* A later reset can restore the original handle without a fresh load. */
	CHECK(ALmixer_ResetOpenALDevice(resolveAll, argv[1]));
	CHECK(stopped == 3 && ALmixer_IsDataAvailable(missing));
	CHECK(ALmixer_PlayChannel(-1, missing, -1) == 2);
	ALmixer_BeginInterruption();
	ALmixer_Quit();
	CHECK(stopped == 4 && !ALmixer_IsInitialized());
	return 0;
}
