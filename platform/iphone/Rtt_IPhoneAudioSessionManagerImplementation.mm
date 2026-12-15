//////////////////////////////////////////////////////////////////////////////
//
// This file is part of the Corona game engine.
// For overview and more information on licensing please refer to README.md 
// Home page: https://github.com/coronalabs/corona
// Contact: support@coronalabs.com
//
//////////////////////////////////////////////////////////////////////////////

#include "Core/Rtt_Build.h"

#import "Rtt_IPhoneAudioSessionManagerImplementation.h"
#include <AudioToolbox/AudioToolbox.h>
#import "Rtt_PlatformOpenALPlayer.h"
#include "Rtt_IPhoneAudioSessionConstants.h"

#include <TargetConditionals.h>
#import <objc/runtime.h>

#if (TARGET_OS_IOS == 1)
	#import <AVFoundation/AVFoundation.h>
	#import <UIKit/UIApplication.h>
	#import <UIKit/UIDevice.h>
	#include <arpa/inet.h> /* htonl */
	#include "Rtt_IPhoneAudioSessionManager.h"

@interface Rtt_IPhoneAudioSessionManagerImplementation ()
@property(assign, nonatomic, readwrite) BOOL inInterruption;
- (void) setInternalAudioSessionActive:(BOOL)is_active;
- (BOOL) applyLegacyCategory:(UInt32)category;
- (BOOL) applyLegacyCategory:(UInt32)category withOptions:(AVAudioSessionCategoryOptions)options;
- (void) scheduleActivationRetry:(NSUInteger)generation attempt:(NSUInteger)attempt;
- (void) handleAudioSessionInterruption:(NSNotification*)notification;
- (void) handleMediaServicesWereLost:(NSNotification*)notification;
- (void) handleMediaServicesWereReset:(NSNotification*)notification;
- (void) handleApplicationDidBecomeActive:(NSNotification*)notification;
@end

static const char* CoreAudio_FourCCToString(int32_t error_code)
{
	static char return_string[16];
	uint32_t big_endian_code = htonl(error_code);
	char* big_endian_str = (char*)&big_endian_code;
	// see if it appears to be a 4-char-code
	if(isprint(big_endian_str[0])
	   && isprint(big_endian_str[1])
	   && isprint(big_endian_str[2])
	   && isprint (big_endian_str[3]))
	{
		return_string[0] = '\'';
		return_string[1] = big_endian_str[0];
		return_string[2] = big_endian_str[1];
		return_string[3] = big_endian_str[2];
		return_string[4] = big_endian_str[3];
		return_string[5] = '\'';
		return_string[6] = '\0';
	}
	else if(error_code > -200000 && error_code < 200000)
	{
		// no, format it as an integer
		snprintf(return_string, 16, "%d", error_code);
	}
	else
	{
		// no, format it as an integer but in hex
		snprintf(return_string, 16, "0x%x", error_code);
	}
	return return_string;
}

static AVAudioSessionCategory Rtt_AVAudioSessionCategoryForLegacyCategory(UInt32 category)
{
	switch ( category )
	{
		case kAudioSessionCategory_AmbientSound:
			return AVAudioSessionCategoryAmbient;
		case kAudioSessionCategory_SoloAmbientSound:
			return AVAudioSessionCategorySoloAmbient;
		case kAudioSessionCategory_MediaPlayback:
			return AVAudioSessionCategoryPlayback;
		case kAudioSessionCategory_RecordAudio:
			return AVAudioSessionCategoryRecord;
		case kAudioSessionCategory_PlayAndRecord:
			return AVAudioSessionCategoryPlayAndRecord;
		default:
			return nil;
	}
}

static UInt32 Rtt_LegacyCategoryForAVAudioSessionCategory(AVAudioSessionCategory category)
{
	if ( [category isEqualToString:AVAudioSessionCategoryAmbient] )
	{
		return kAudioSessionCategory_AmbientSound;
	}
	if ( [category isEqualToString:AVAudioSessionCategorySoloAmbient] )
	{
		return kAudioSessionCategory_SoloAmbientSound;
	}
	if ( [category isEqualToString:AVAudioSessionCategoryPlayback] )
	{
		return kAudioSessionCategory_MediaPlayback;
	}
	if ( [category isEqualToString:AVAudioSessionCategoryRecord] )
	{
		return kAudioSessionCategory_RecordAudio;
	}
	if ( [category isEqualToString:AVAudioSessionCategoryPlayAndRecord] )
	{
		return kAudioSessionCategory_PlayAndRecord;
	}
	return kAudioSessionCategory_SoloAmbientSound;
}

#endif // (TARGET_OS_IOS == 1)

@implementation Rtt_IPhoneAudioSessionManagerImplementation

@synthesize inInterruption;

static Rtt_IPhoneAudioSessionManagerImplementation* s_AudioSessionManagerInstance = nil;

+ (id) sharedManager
{
	@synchronized(self)
	{
		if(nil == s_AudioSessionManagerInstance)
		{
			s_AudioSessionManagerInstance = [[Rtt_IPhoneAudioSessionManagerImplementation alloc] init];
		}
	}
	return s_AudioSessionManagerInstance;
}

- (id) init
{
	self = [super init];
	if(nil != self)
	{
#if (TARGET_OS_IOS == 1)
		audioSessionActive = NO;
		usingManualSessionManagment = NO;
		// Expected iOS default
		savedPreviousSessionCategory = kAudioSessionCategory_SoloAmbientSound;
		savedCurrentSessionCategory = kAudioSessionCategory_SoloAmbientSound;
		savedManualSessionCategory = kAudioSessionCategory_SoloAmbientSound;
		savedBackgroundPreviousSessionCategory = kAudioSessionCategory_SoloAmbientSound;
		savedCategoryOptions = 0;
		savedPreferredSampleRate = 0.0;
		savedPreferredIOBufferDuration = 0.0f;
		needToRestoreFromBackgroundOrScreenLock = NO;
		inInterruption = NO;
		activationRetryGeneration = 0;

		NSNotificationCenter* nc = [NSNotificationCenter defaultCenter];
		[nc addObserver:self
			   selector:@selector(handleAudioSessionInterruption:)
				   name:AVAudioSessionInterruptionNotification
				 object:[AVAudioSession sharedInstance]];
		[nc addObserver:self
			   selector:@selector(handleMediaServicesWereLost:)
				   name:AVAudioSessionMediaServicesWereLostNotification
				 object:[AVAudioSession sharedInstance]];
		[nc addObserver:self
			   selector:@selector(handleMediaServicesWereReset:)
				   name:AVAudioSessionMediaServicesWereResetNotification
				 object:[AVAudioSession sharedInstance]];
		[nc addObserver:self
			   selector:@selector(handleApplicationDidBecomeActive:)
				   name:UIApplicationDidBecomeActiveNotification
				 object:nil];

		// If the user has declared they want background audio in the Info.plist, we will infer they really want MediaPlayback mode instead.
		if(YES == [self supportsBackgroundAudio])
		{
			savedPreviousSessionCategory = kAudioSessionCategory_MediaPlayback;
			savedCurrentSessionCategory = kAudioSessionCategory_MediaPlayback;
			savedBackgroundPreviousSessionCategory = kAudioSessionCategory_MediaPlayback;
			[self applyLegacyCategory:savedCurrentSessionCategory];
		}
#endif
	}
	return self;
}

- (void) dealloc
{
#if (TARGET_OS_IOS == 1)
	[[NSNotificationCenter defaultCenter] removeObserver:self];
#endif
	[super dealloc];
}

#if (TARGET_OS_IOS == 1)

- (void) processInterruptionType:(NSUInteger)type
{
	Rtt::PlatformOpenALPlayer *player = Rtt::PlatformOpenALPlayer::SharedInstance();
	if ( ! player )
	{
		return;
	}

	if ( AVAudioSessionInterruptionTypeBegan == type )
	{
		activationRetryGeneration++;
		self.inInterruption = YES;
		audioSessionActive = NO;
		player->BeginInterruption();
	}
	else if ( AVAudioSessionInterruptionTypeEnded == type )
	{
		self.inInterruption = NO;
		if ( ! player->IsPlayerSuspended() )
		{
			player->EndInterruption();
		}
	}
}

- (void) handleAudioSessionInterruption:(NSNotification*)notification
{
	NSNumber* typeNumber = [[notification userInfo] objectForKey:AVAudioSessionInterruptionTypeKey];
	if ( nil == typeNumber )
	{
		return;
	}
	NSUInteger type = [typeNumber unsignedIntegerValue];
	if ( [NSThread isMainThread] )
	{
		[self processInterruptionType:type];
	}
	else
	{
		dispatch_async(dispatch_get_main_queue(), ^{
			[self processInterruptionType:type];
		});
	}
}

- (void) processMediaServicesWereLost
{
	activationRetryGeneration++;
	audioSessionActive = NO;

	Rtt::PlatformOpenALPlayer *player = Rtt::PlatformOpenALPlayer::SharedInstance();
	if ( player )
	{
		player->MarkNeedsDeviceReset();
	}
}

- (void) handleMediaServicesWereLost:(NSNotification*)notification
{
	if ( [NSThread isMainThread] )
	{
		[self processMediaServicesWereLost];
	}
	else
	{
		dispatch_async(dispatch_get_main_queue(), ^{
			[self processMediaServicesWereLost];
		});
	}
}

- (void) processMediaServicesWereReset
{
	activationRetryGeneration++;
	audioSessionActive = NO;
	self.inInterruption = NO;

	UInt32 desiredCategory = usingManualSessionManagment ? savedManualSessionCategory : savedCurrentSessionCategory;
	[self applyLegacyCategory:desiredCategory withOptions:(AVAudioSessionCategoryOptions)savedCategoryOptions];

	AVAudioSession* session = [AVAudioSession sharedInstance];
	if ( savedPreferredSampleRate > 0.0 )
	{
		NSError* error = nil;
		if ( ! [session setPreferredSampleRate:savedPreferredSampleRate error:&error] )
		{
			NSLog(@"Error restoring AVAudioSession preferredSampleRate: %@\n", error);
		}
	}
	if ( savedPreferredIOBufferDuration > 0.0f )
	{
		NSError* error = nil;
		if ( ! [session setPreferredIOBufferDuration:(NSTimeInterval)savedPreferredIOBufferDuration error:&error] )
		{
			NSLog(@"Error restoring AVAudioSession preferredIOBufferDuration: %@\n", error);
		}
	}

	Rtt::PlatformOpenALPlayer *player = Rtt::PlatformOpenALPlayer::SharedInstance();
	if ( player )
	{
		player->MarkNeedsDeviceReset();
	}

	if ( [[UIApplication sharedApplication] applicationState] == UIApplicationStateActive )
	{
		if ( [self setAudioSessionActive:YES] )
		{
			if ( player && ! player->IsPlayerSuspended() )
			{
				if ( ! player->RecoverFromDeviceReset() )
				{
					[self scheduleRecoveryRetry];
				}
			}
		}
	}
}

- (void) handleMediaServicesWereReset:(NSNotification*)notification
{
	if ( [NSThread isMainThread] )
	{
		[self processMediaServicesWereReset];
	}
	else
	{
		dispatch_async(dispatch_get_main_queue(), ^{
			[self processMediaServicesWereReset];
		});
	}
}

- (void) handleApplicationDidBecomeActive:(NSNotification*)notification
{
	Rtt::PlatformOpenALPlayer *player = Rtt::PlatformOpenALPlayer::SharedInstance();
	if ( ! player || player->IsPlayerSuspended() )
	{
		return;
	}

	if ( player->NeedsDeviceReset() )
	{
		if ( [self setAudioSessionActive:YES] )
		{
			if ( ! player->RecoverFromDeviceReset() )
			{
				[self scheduleRecoveryRetry];
			}
		}
	}
	else if ( player->HasPendingChannelResume() )
	{
		if ( [self setAudioSessionActive:YES] )
		{
			player->ReactivateOpenALContext();
		}
	}
}

- (void) scheduleActivationRetry:(NSUInteger)generation attempt:(NSUInteger)attempt
{
	static const int64_t kRetryDelaysMs[] = { 200, 600 };
	static const NSUInteger kMaxRetries = sizeof(kRetryDelaysMs) / sizeof(kRetryDelaysMs[0]);

	if ( attempt >= kMaxRetries )
	{
		return;
	}

	dispatch_time_t delay = dispatch_time(DISPATCH_TIME_NOW, kRetryDelaysMs[attempt] * NSEC_PER_MSEC);
	dispatch_after(delay, dispatch_get_main_queue(), ^{
		if ( generation != self->activationRetryGeneration )
		{
			return;
		}
		if ( self->audioSessionActive )
		{
			return;
		}
		if ( [[UIApplication sharedApplication] applicationState] != UIApplicationStateActive )
		{
			return;
		}

		NSError* error = nil;
		BOOL ok = [[AVAudioSession sharedInstance] setActive:YES error:&error];
		if ( ok )
		{
			self->audioSessionActive = YES;
			self.inInterruption = NO;
			Rtt::PlatformOpenALPlayer *player = Rtt::PlatformOpenALPlayer::SharedInstance();
			if ( player )
			{
				player->ReactivateOpenALContext();
				if ( player->NeedsDeviceReset() )
				{
					self->audioSessionActive = NO;
					[self scheduleActivationRetry:generation attempt:(attempt + 1)];
				}
			}
		}
		else
		{
			NSLog(@"Retry %lu setting AVAudioSession active failed: %@\n", (unsigned long)(attempt + 1), error);
			[self scheduleActivationRetry:generation attempt:(attempt + 1)];
		}
	});
}

- (BOOL) applyLegacyCategory:(UInt32)category
{
	AVAudioSession* session = [AVAudioSession sharedInstance];
	return [self applyLegacyCategory:category withOptions:[session categoryOptions]];
}

- (BOOL) applyLegacyCategory:(UInt32)category withOptions:(AVAudioSessionCategoryOptions)requestedOptions
{
	AVAudioSession* session = [AVAudioSession sharedInstance];
	AVAudioSessionCategory avCategory = Rtt_AVAudioSessionCategoryForLegacyCategory(category);
	if ( nil != avCategory )
	{
		// Only preserve options compatible with the target category
		AVAudioSessionCategoryOptions compatibleOptions = 0;
		if ( [avCategory isEqualToString:AVAudioSessionCategoryPlayAndRecord] )
		{
			compatibleOptions = requestedOptions;
		}
		else if ( [avCategory isEqualToString:AVAudioSessionCategoryPlayback] )
		{
			compatibleOptions = requestedOptions & (AVAudioSessionCategoryOptionMixWithOthers | AVAudioSessionCategoryOptionDuckOthers);
		}

		NSError* error = nil;
		BOOL ok = [session setCategory:avCategory withOptions:compatibleOptions error:&error];
		if ( ok )
		{
			savedCurrentSessionCategory = category;
			savedCategoryOptions = (NSUInteger)compatibleOptions;
		}
		else
		{
			NSLog(@"Rtt_IPhoneAudioSessionManagerImplementation: Error setting AVAudioSession category (%@): %@\n", avCategory, error);
		}
		return ok;
	}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
	OSStatus error = AudioSessionSetProperty(kAudioSessionProperty_AudioCategory, sizeof(category), &category);
#pragma clang diagnostic pop
	if ( noErr != error )
	{
		NSLog(@"Rtt_IPhoneAudioSessionManagerImplementation: Error setting legacy audio session category! %s\n", CoreAudio_FourCCToString(error));
		return NO;
	}
	savedCurrentSessionCategory = category;
	return YES;
}

#endif // (TARGET_OS_IOS == 1)

- (void) setInternalAudioSessionActive:(BOOL)is_active
{
	audioSessionActive = is_active;
}

- (bool) setAudioSessionActive:(BOOL)is_active
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	NSError* error = nil;

	if ( is_active )
	{
		// Always ask AVAudioSession to activate rather than trusting the local shadow flag,
		// because iOS or external apps may have deactivated our session in the background.
		activationRetryGeneration++;
		NSUInteger currentGeneration = activationRetryGeneration;

		BOOL ok = [session setActive:YES error:&error];
		if ( ok )
		{
			audioSessionActive = YES;
			self.inInterruption = NO;
			return true;
		}

		NSLog(@"Error setting AVAudioSession active to YES: %@\n", error);
		audioSessionActive = NO;

		if ( [[UIApplication sharedApplication] applicationState] == UIApplicationStateActive )
		{
			[self scheduleActivationRetry:currentGeneration attempt:0];
		}
		return false;
	}
	else
	{
		activationRetryGeneration++;
		if ( ! audioSessionActive )
		{
			return true;
		}

		BOOL ok = [session setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:&error];
		if ( ! ok )
		{
			NSLog(@"Error setting AVAudioSession active to NO: %@\n", error);
		}
		audioSessionActive = NO;
		return ok ? true : false;
	}
#else
	audioSessionActive = is_active;
	return true;
#endif
}

- (BOOL) audioSessionActive
{
	return audioSessionActive;
}

- (void) scheduleRecoveryRetry
{
#if (TARGET_OS_IOS == 1)
	if ( [[UIApplication sharedApplication] applicationState] != UIApplicationStateActive )
	{
		return;
	}
	audioSessionActive = NO;
	activationRetryGeneration++;
	[self scheduleActivationRetry:activationRetryGeneration attempt:0];
#endif
}

- (void) setAudioSessionCategory:(UInt32)category
{
#if (TARGET_OS_IOS == 1)
	if(NO == usingManualSessionManagment)
	{
		savedPreviousSessionCategory = [self audioSessionCategory];
	}
	[self applyLegacyCategory:category];
#endif
}

- (void) setManualAudioSessionCategory:(UInt32)category
{
#if (TARGET_OS_IOS == 1)
	usingManualSessionManagment = YES;
	savedManualSessionCategory = category;
	[self applyLegacyCategory:category];
#endif
}

- (UInt32) audioSessionCategory
{
#if (TARGET_OS_IOS == 1)
	return Rtt_LegacyCategoryForAVAudioSessionCategory([[AVAudioSession sharedInstance] category]);
#else
	return 0;
#endif
}

- (void) restoreAudioSessionCategoryIfNecessary
{
#if (TARGET_OS_IOS == 1)
	if(NO == usingManualSessionManagment)
	{
		[self applyLegacyCategory:savedPreviousSessionCategory];
	}
#endif
}

- (void) setImplicitRecordingModeIfNecessary
{
#if (TARGET_OS_IOS == 1)
	UInt32 category = [self audioSessionCategory];

	// No matter what, the audio session must be set active.
	[self setAudioSessionActive:YES];

	if( (kAudioSessionCategory_RecordAudio == category) || (kAudioSessionCategory_PlayAndRecord == category) )
	{
		// don't need to do anything
		return;
	}

	if(NO == usingManualSessionManagment)
	{
		savedPreviousSessionCategory = category;
	}
	else
	{
		NSLog(@"AudioSession categories are being managed manually, but while trying to record, the audio session is set incorrectly.");
		savedPreviousSessionCategory = category;
		usingManualSessionManagment = NO;
	}

	if ([[[UIDevice currentDevice] systemVersion] doubleValue] >= 8.0)
	{
		category = kAudioSessionCategory_PlayAndRecord;
	}
	else
	{
		category = kAudioSessionCategory_RecordAudio;
	}

	[self applyLegacyCategory:category];
#endif
}

- (void) prepareAudioSystemForMoviePlayback
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	BOOL mixing_allowed = (([session categoryOptions] & AVAudioSessionCategoryOptionMixWithOthers) != 0)
		|| [[session category] isEqualToString:AVAudioSessionCategoryAmbient];

	if ( NO == mixing_allowed )
	{
		Rtt::PlatformOpenALPlayer::SharedInstance()->BeginInterruption();
	}
#endif
}

- (void) restoreAudioSystemFromMoviePlayback
{
#if (TARGET_OS_IOS == 1)
	if(Rtt::PlatformOpenALPlayer::SharedInstance()->IsInInterruption())
	{
		Rtt::PlatformOpenALPlayer::SharedInstance()->EndInterruption();
	}
#endif
}

- (BOOL) supportsBackgroundAudio
{
#if (TARGET_OS_IOS == 1)
	// UIBackgroundModes is an array containing keys. We want to find the key 'audio'.
	NSArray* modes = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"UIBackgroundModes"];
	return [modes containsObject:@"audio"];
#else
	// Actually, maybe we should return YES since we can always do background on a Mac
	return NO;
#endif
}

- (BOOL) allowsAudioDuringScreenLock
{
#if (TARGET_OS_IOS == 1)
	UInt32 category = [self audioSessionCategory];

	if( (kAudioSessionCategory_MediaPlayback == category)
		|| (kAudioSessionCategory_RecordAudio == category)
		|| (kAudioSessionCategory_PlayAndRecord == category) )
	{
		return YES;
	}
	else
	{
		return NO;
	}
#else
	return YES;
#endif
}

#ifdef Rtt_AUDIO_SESSION_PROPERTY

/* Implementation Note: Care was actually put into this implementation to deal with different size type issues depending on the platform you are compiling on.
 * The types used are deliberate.
 */
- (char) propertyType:(AudioSessionPropertyID)the_property
{
#if (TARGET_OS_IOS == 1)
	switch ( the_property )
	{
		// I made up 'wxyz' to represent AudioSessionSetActive
		case kRtt_Fake_AudioSessionProperty_SetActiveMode:
		{
			return @encode(BOOL)[0];
		}
		case kAudioSessionProperty_PreferredHardwareSampleRate:
		case kAudioSessionProperty_CurrentHardwareSampleRate:
		{
			return @encode(Float64)[0];
		}
		case kAudioSessionProperty_PreferredHardwareIOBufferDuration:
		case kAudioSessionProperty_CurrentHardwareOutputVolume:
		case kAudioSessionProperty_CurrentHardwareInputLatency:
		case kAudioSessionProperty_CurrentHardwareOutputLatency:
		case kAudioSessionProperty_CurrentHardwareIOBufferDuration:
		{
			return @encode(Float32)[0];
		}
		default:
		{
			return @encode(UInt32)[0];
		}
	}
#else
	return @encode(UInt32)[0];
#endif
}

- (UInt32) propertyUInt32:(AudioSessionPropertyID)the_property
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	switch ( the_property )
	{
		case kAudioSessionProperty_AudioCategory:
			return [self audioSessionCategory];
		case kAudioSessionProperty_OtherAudioIsPlaying:
			return [session isOtherAudioPlaying] ? 1 : 0;
		case kAudioSessionProperty_OverrideCategoryMixWithOthers:
			return ([session categoryOptions] & AVAudioSessionCategoryOptionMixWithOthers) ? 1 : 0;
		case kAudioSessionProperty_OtherMixableAudioShouldDuck:
			return ([session categoryOptions] & AVAudioSessionCategoryOptionDuckOthers) ? 1 : 0;
		default:
		{
			UInt32 value = 0;
			UInt32 size = sizeof(value);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionGetProperty(the_property, &size, &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionGetProperty UInt32: %s\n", CoreAudio_FourCCToString(error));
			}
			return value;
		}
	}
#else
	return 0;
#endif
}

- (Float32) propertyFloat32:(AudioSessionPropertyID)the_property
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	switch ( the_property )
	{
		case kAudioSessionProperty_PreferredHardwareIOBufferDuration:
			return (Float32)[session preferredIOBufferDuration];
		case kAudioSessionProperty_CurrentHardwareIOBufferDuration:
			return (Float32)[session IOBufferDuration];
		case kAudioSessionProperty_CurrentHardwareOutputVolume:
			return (Float32)[session outputVolume];
		case kAudioSessionProperty_CurrentHardwareInputLatency:
			return (Float32)[session inputLatency];
		case kAudioSessionProperty_CurrentHardwareOutputLatency:
			return (Float32)[session outputLatency];
		default:
		{
			Float32 value = 0;
			UInt32 size = sizeof(value);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionGetProperty(the_property, &size, &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionGetProperty Float32: %s\n", CoreAudio_FourCCToString(error));
			}
			return value;
		}
	}
#else
	return 0.0;
#endif
}

- (Float64) propertyFloat64:(AudioSessionPropertyID)the_property
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	switch ( the_property )
	{
		case kAudioSessionProperty_PreferredHardwareSampleRate:
			return (Float64)[session preferredSampleRate];
		case kAudioSessionProperty_CurrentHardwareSampleRate:
			return (Float64)[session sampleRate];
		default:
		{
			Float64 value = 0;
			UInt32 size = sizeof(value);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionGetProperty(the_property, &size, &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionGetProperty Float64: %s\n", CoreAudio_FourCCToString(error));
			}
			return value;
		}
	}
#else
	return 0.0;
#endif
}

- (BOOL) propertyBool:(AudioSessionPropertyID)the_property
{
#if (TARGET_OS_IOS == 1)
	switch ( the_property )
	{
		// I made up 'wxyz' to represent AudioSessionSetActive
		case kRtt_Fake_AudioSessionProperty_SetActiveMode:
		{
			return (BOOL)audioSessionActive;
		}
		default:
		{
			BOOL value = 0;
			UInt32 size = sizeof(value);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionGetProperty(the_property, &size, &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionGetProperty Bool: %s\n", CoreAudio_FourCCToString(error));
			}
			return value;
		}
	}
#else
	return false;
#endif
}

- (void) setProperty:(AudioSessionPropertyID)the_property valueUInt32:(UInt32)value
{
#if (TARGET_OS_IOS == 1)
	AVAudioSession* session = [AVAudioSession sharedInstance];
	switch ( the_property )
	{
		// Call our special wrapper for AudioCategory which disables automatic mode
		case kAudioSessionProperty_AudioCategory:
		{
			[self setManualAudioSessionCategory:value];
			return;
		}
		case kAudioSessionProperty_OverrideCategoryMixWithOthers:
		case kAudioSessionProperty_OtherMixableAudioShouldDuck:
		{
			AVAudioSessionCategoryOptions flag = (the_property == kAudioSessionProperty_OverrideCategoryMixWithOthers)
				? AVAudioSessionCategoryOptionMixWithOthers
				: AVAudioSessionCategoryOptionDuckOthers;
			AVAudioSessionCategoryOptions options = [session categoryOptions];
			if ( value )
			{
				options |= flag;
			}
			else
			{
				options &= ~flag;
			}
			NSError* error = nil;
			if ( [session setCategory:[session category] withOptions:options error:&error] )
			{
				savedCategoryOptions = (NSUInteger)options;
			}
			else
			{
				NSLog(@"Error setting AVAudioSession category options: %@\n", error);
			}
			return;
		}
		default:
		{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionSetProperty(the_property, sizeof(value), &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionSetProperty UInt32: %s\n", CoreAudio_FourCCToString(error));
			}
			return;
		}
	}
#endif
}

- (void) setProperty:(AudioSessionPropertyID)the_property valueFloat32:(Float32)value
{
#if (TARGET_OS_IOS == 1)
	if ( kAudioSessionProperty_PreferredHardwareIOBufferDuration == the_property )
	{
		NSError* error = nil;
		if ( [[AVAudioSession sharedInstance] setPreferredIOBufferDuration:(NSTimeInterval)value error:&error] )
		{
			savedPreferredIOBufferDuration = value;
		}
		else
		{
			NSLog(@"Error setting AVAudioSession preferredIOBufferDuration: %@\n", error);
		}
		return;
	}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
	OSStatus error = AudioSessionSetProperty(the_property, sizeof(value), &value);
#pragma clang diagnostic pop
	if(noErr != error)
	{
		NSLog(@"Error with AudioSessionSetProperty Float32: %s\n", CoreAudio_FourCCToString(error));
	}
#endif
}

- (void) setProperty:(AudioSessionPropertyID)the_property valueFloat64:(Float64)value
{
#if (TARGET_OS_IOS == 1)
	if ( kAudioSessionProperty_PreferredHardwareSampleRate == the_property )
	{
		NSError* error = nil;
		if ( [[AVAudioSession sharedInstance] setPreferredSampleRate:(double)value error:&error] )
		{
			savedPreferredSampleRate = value;
		}
		else
		{
			NSLog(@"Error setting AVAudioSession preferredSampleRate: %@\n", error);
		}
		return;
	}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
	OSStatus error = AudioSessionSetProperty(the_property, sizeof(value), &value);
#pragma clang diagnostic pop
	if(noErr != error)
	{
		NSLog(@"Error with AudioSessionSetProperty Float64: %s\n", CoreAudio_FourCCToString(error));
	}
#endif
}

- (void) setProperty:(AudioSessionPropertyID)the_property valueBool:(BOOL)value
{
#if (TARGET_OS_IOS == 1)
	switch ( the_property )
	{
		// I made up 'wxyz' to represent AudioSessionSetActive
		// Hopefully Apple won't use this one.
		case kRtt_Fake_AudioSessionProperty_SetActiveMode:
		{
			[self setAudioSessionActive:value];
			return;
		}
		default:
		{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			OSStatus error = AudioSessionSetProperty(the_property, sizeof(value), &value);
#pragma clang diagnostic pop
			if(noErr != error)
			{
				NSLog(@"Error with AudioSessionSetProperty Bool: %s\n", CoreAudio_FourCCToString(error));
			}
			return;
		}
	}
#endif
}

#endif // Rtt_AUDIO_SESSION_PROPERTY

@end
