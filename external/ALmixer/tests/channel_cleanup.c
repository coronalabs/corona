/* Standalone regression test. From external/ALmixer on macOS:
 * clang -DALMIXER_COMPILE_WITHOUT_SDL -DENABLE_ALMIXER_THREADS -I. -IIsolated \
 *   -I"$(xcrun --show-sdk-path)/System/Library/Frameworks/OpenAL.framework/Headers" \
 *   tests/channel_cleanup.c ALmixer.c LinkedList.c CircularQueue.c \
 *   Isolated/{ALmixer_RWops,SimpleMutex,SimpleThreadPosix,SoundDecoder,coreaudio,tErrorLib}.c \
 *   -framework OpenAL -framework AudioToolbox -framework CoreFoundation -framework QuartzCore \
 *   -o /tmp/channel_cleanup
 * /tmp/channel_cleanup /System/Library/Sounds/Glass.aiff
 */
#include "ALmixer.h"
#include <stdio.h>
#include <unistd.h>

#define CHECK(expr) do { if (!(expr)) { fprintf(stderr, "Failed: %s\n", #expr); return 1; } } while (0)

static int stopped, finished;

static void onFinished(ALint channel, ALuint source, ALmixer_Data* data, ALboolean natural, void* context)
{
	if(natural) finished++;
	else stopped++;
}

static int detached(ALuint source)
{
	ALint state, queued;
	alGetSourcei(source, AL_SOURCE_STATE, &state);
	alGetSourcei(source, AL_BUFFERS_QUEUED, &queued);
	return alGetError() == AL_NO_ERROR && state != AL_PLAYING && state != AL_PAUSED && !queued;
}

static int waitForStop(void)
{
	int i;
	for(i = 0; i < 300 && ALmixer_CountAllUsedChannels(); i++) usleep(10000);
	return !ALmixer_CountAllUsedChannels();
}

int main(int argc, char** argv)
{
	ALshort silence[1024] = {0};
	ALuint source, buffer;
	ALmixer_Data *sound, *stream;
	int i;
	CHECK(argc == 2 && ALmixer_Init(0, 4, 0));
	ALmixer_SetMasterVolume(0.0f);
	ALmixer_SetPlaybackFinishedCallback(onFinished, NULL);
	sound = ALmixer_LoadAll(argv[1], AL_FALSE);
	stream = ALmixer_LoadStream(argv[1], 4096, 4, 2, 1, AL_FALSE);
	CHECK(sound && stream && !ALmixer_IsPredecoded(stream));
	source = ALmixer_GetSource(0);

	/* Create real OpenAL playback outside the mixer's channel bookkeeping. */
	alGenBuffers(1, &buffer);
	alBufferData(buffer, AL_FORMAT_MONO16, silence, sizeof(silence), 22050);
	alSourcei(source, AL_LOOPING, AL_TRUE);
	alSourcei(source, AL_BUFFER, buffer);
	alSourcePlay(source);
	CHECK(alGetError() == AL_NO_ERROR);
	CHECK(ALmixer_HaltChannel(0) == 1 && detached(source));
	CHECK(ALmixer_HaltChannel(0) == 0 && stopped == 0);

	alSourceQueueBuffers(source, 1, &buffer);
	alSourcePlay(source);
	alSourcePause(source);
	CHECK(alGetError() == AL_NO_ERROR);
	CHECK(ALmixer_PlayChannel(1, sound, -1) == 1);
	CHECK(ALmixer_PlayChannel(2, stream, -1) == 2);
	CHECK(ALmixer_HaltChannel(-1) == 3 && detached(source));
	CHECK(ALmixer_HaltChannel(-1) == 0 && stopped == 2);

	/* A stopped source can still have a queue when automatically reused. */
	alSourceQueueBuffers(source, 1, &buffer);
	CHECK(alGetError() == AL_NO_ERROR);
	CHECK(ALmixer_PlayChannel(-1, sound, -1) == 0);
	CHECK(ALmixer_HaltChannel(0) == 1 && detached(source));
	alDeleteBuffers(1, &buffer);
	CHECK(alGetError() == AL_NO_ERROR);

	for(i = 0; i < 6; i++)
	{
		CHECK(ALmixer_RewindData(stream));
		CHECK(ALmixer_PlayChannel(0, i % 2 ? sound : stream, -1) == 0);
		ALmixer_BeginInterruption();
		CHECK(ALmixer_AreUpdatesSuspended());
		ALmixer_EndInterruption();
		CHECK(!ALmixer_AreUpdatesSuspended());
		CHECK(ALmixer_HaltChannel(0) == 1 && detached(source));
	}
	CHECK(stopped == 9);

	CHECK(ALmixer_SetMinVolumeChannel(0, 0.125f));
	CHECK(ALmixer_PlayChannel(0, sound, -1) == 0);
	CHECK(ALmixer_PauseChannel(0) == 1);
	CHECK(ALmixer_FadeOutChannel(-1, 30) == 1);
	CHECK(ALmixer_ResumeChannel(0) == 1);
	CHECK(waitForStop() && stopped == 10 && detached(source));
	CHECK(ALmixer_GetVolumeChannel(0) == 0.125f);
	CHECK(ALmixer_SetVolumeChannel(0, 1.0f));
	CHECK(ALmixer_RewindData(stream));
	CHECK(ALmixer_PlayChannel(0, stream, 0) == 0);
	CHECK(waitForStop() && finished == 1 && detached(source));
	CHECK(ALmixer_PlayChannel(0, sound, 0) == 0);
	CHECK(waitForStop() && finished == 2 && detached(source));
	ALmixer_Quit();
	return 0;
}
