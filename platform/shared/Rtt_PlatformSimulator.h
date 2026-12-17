//////////////////////////////////////////////////////////////////////////////
//
// This file is part of the Corona game engine.
// For overview and more information on licensing please refer to README.md 
// Home page: https://github.com/coronalabs/corona
// Contact: support@coronalabs.com
//
//////////////////////////////////////////////////////////////////////////////

#ifndef _Rtt_PlatformSimulator_H__
#define _Rtt_PlatformSimulator_H__

#include "Rtt_DeviceOrientation.h"
#include "Rtt_MPlatform.h"
#include "Rtt_MPlatformDevice.h"
#include "Rtt_String.h"
#include "Rtt_TargetDevice.h"

// ----------------------------------------------------------------------------

namespace Rtt
{

class MPlatform;
class PlatformPlayer;

// ----------------------------------------------------------------------------

struct SimulatorOptions
{
	bool connectToDebugger;
	bool isInteractive;
};

// Base class
// 
// A PlatformSimulator instance owns a platform-specific Player instance.
// 
// Each platform should have its own subclass.
// 
// The MPlatform is owned by this class --- it must outlive the player instance
// b/c the player instance owns the Runtime.
class PlatformSimulator
{
	Rtt_CLASS_NO_COPIES( PlatformSimulator )

	public:
		typedef PlatformSimulator Self;

		typedef void(*PlatformFinalizer)(const MPlatform*);

	public:
		template< typename T >
		static void Finalizer( const MPlatform* p )
		{
			delete static_cast< T* >( const_cast< MPlatform* >( p ) );
		}

	public:
		typedef enum _PropertyMask
		{
			kUninitializedMask = 0x0,

			kIsAppStartedMask = 0x0001,
			kIsOrientationLocked = 0x0002,

			// Event Masks
			kOrientationEventMask	= 0x0100,
			kAccelerometerEventMask = 0x0200,
			kLocationEventMask		= 0x0400,
			kHeadingEventMask		= 0x0800,
			kMultitouchEventMask	= 0x1000,
			kGyroscopeEventMask		= 0x2000,
			kMouseEventMask			= 0x4000,
			kFoldEventMask			= 0x8000
		}
		PropertyMask;

	public:
		// Regions a skin reserves on its screen (camera cutouts), in pixels. See Config::reservedRegions.
		enum { kMaxSkinReservedRegions = 8 };
		struct SkinReservedRegions
		{
			// The counts other than portraitCount are -1 when the skin doesn't give that orientation
			int portraitCount;
			int landscapeCount;
			int landscapeLeftCount;
			int upsideDownCount;
			MPlatform::ReservedRegion portrait[kMaxSkinReservedRegions];
			MPlatform::ReservedRegion landscape[kMaxSkinReservedRegions]; // landscapeRight
			MPlatform::ReservedRegion landscapeLeft[kMaxSkinReservedRegions];
			MPlatform::ReservedRegion upsideDown[kMaxSkinReservedRegions];
		};

		struct Config
		{
			Config( Rtt_Allocator & allocator );
			~Config();

            bool configLoaded;
			TargetDevice::Platform platform;
			float screenOriginX;
			float screenOriginY;
			float screenWidth;
			float screenHeight;
			float safeScreenInsetStatusBar;
			float safeScreenInsetTop;
			float safeScreenInsetLeft;
			float safeScreenInsetBottom;
			float safeScreenInsetRight;
			float safeLandscapeScreenInsetStatusBar;
			// "safeLandscapeScreenInsetStatusBarEdge" = "right": in landscape the status bar's inset is on the
			// right edge (a status column, as on the unfolded iPhone Duo) rather than the top.
			bool isLandscapeStatusBarInsetOnRight;
			float safeLandscapeScreenInsetTop;
			float safeLandscapeScreenInsetLeft;
			float safeLandscapeScreenInsetBottom;
			float safeLandscapeScreenInsetRight;
			// Insets for landscapeLeft, for skins where they aren't the landscape ones mirrored. Negative when not given.
			float safeLandscapeLeftScreenInsetTop;
			float safeLandscapeLeftScreenInsetLeft;
			float safeLandscapeLeftScreenInsetBottom;
			float safeLandscapeLeftScreenInsetRight;
			String osName;
			String deviceImageFile;
			String displayManufacturer;
			String displayName;
			String statusBarDefaultFile;
			String statusBarTranslucentFile;
			String statusBarBlackFile;
			String statusBarLightTransparentFile;
			String statusBarDarkTransparentFile;
			String screenDressingFile;
			bool supportsScreenRotation;
			bool supportsExitRequests;
			bool supportsInputDevices;
			bool supportsKeyEvents;
			bool supportsKeyEventsFromKeyboard;
			bool supportsBackKey;
			bool supportsMouse;
			bool supportsMultipleAlerts;
			bool isAlertButtonOrderRightToLeft;
			bool isUprightOrientationPortrait;
			bool hasAccelerometer;
			bool hasGyroscope;
			String windowTitleBarName;
			float defaultFontSize;
			// Height in pixels that display.topStatusBarContentHeight reports, for skins whose status bar
			// art is taller than the bar the device reports. 0 means use the art's height.
			float statusBarHeight;
			// The skin has an "unfolded" table describing the screen of an opened foldable.
			bool isFoldable;
			// From the "unfolded" table, whichever screen is loaded: the fold runs top to bottom in the
			// art as drawn ("hingeOrientation", default "vertical"), and the art is wider than tall.
			bool unfoldedHingeIsVertical;
			bool unfoldedScreenIsWide;
			// "hingeWidth" in the "unfolded" table: how thick the hinge is in pixels, across the fold (0 = a line).
			float unfoldedHingeWidth;
			// "reservedRegions" lists the camera cutouts for portrait, as { x, y, width, height } in pixels
			// (optional kind = "occlusion" or "division", and isActive, default true). "landscapeReservedRegions"
			// (landscapeRight), "landscapeLeftReservedRegions" and "portraitUpsideDownReservedRegions" list them
			// where they aren't turned with the device; otherwise the Simulator turns them. An unfolded
			// foldable's hinge isn't listed: the Simulator adds it.
			SkinReservedRegions reservedRegions;

			// iOS skin-specific
			S32 iosPointWidth;
			S32 iosPointHeight;

			// Android skin-specific
			S32 androidDisplayApproximateDpi;

			S32 GetAdaptiveWidth() const;
			S32 GetAdaptiveHeight() const;
		};

	public:
		PlatformSimulator( PlatformFinalizer finalizer );
		virtual ~PlatformSimulator();

	public:
		virtual const char *GetPlatformName() const;
		virtual const char *GetPlatform() const;

	protected:
		void Initialize( MPlatform* platform, MCallback *viewCallback = NULL );

		// build.settings
		void LoadBuildSettings( const MPlatform& platform );

	public:
		static const char kPlatformKeyNameIPhone[];
		static const char kPlatformKeyNameAndroid[];
		static const char kPlatformKeyNameMac[];
		// Currently loads the Lua state, computes the modules for a platform, closes the lua state.
		// isdefined is true if the components array is defined in the build.settings. If the field is omitted, it is false, intended to let us know if we should revert to the old behavior. An empty array {} should be provided if you want to specify no modules are desired.
		// iserror is true if the build.settings fails to load/run.
		// U32 is from the LuaContext::ModuleMask
		// platform keys are like: "iphone" or "android" or "mac", etc
		U32 GetModulesFromBuildSettings( const char* platformkeyname, bool& isdefined, bool& iserror );
	
		// Device configuration --- not to be confused with config.lua
		// When unfolded is true, a foldable skin's "unfolded" values replace the folded ones.
		static void LoadConfig(const char deviceConfigFile[], Config& rConfig, bool unfolded = false);
//TODO: Deprecate this function. MPlatform object is never used here and it is expensive to create one when not needed.
		static void LoadConfig(const char deviceConfigFile[], const MPlatform& platform, Config& rConfig, bool unfolded = false);
		static void ValidateSettings( const MPlatform& platform );

//		virtual PlatformStringRef CreatePlatformString( const char* src ) const = 0;
//		virtual void ReleasePlatformString( PlatformStringRef str ) const = 0;


	public:
		Rtt_INLINE bool IsProperty( U32 mask ) const { return (fProperties & mask) != 0; }
		Rtt_INLINE void ToggleProperty( U32 mask ) { fProperties ^= mask; }
		void SetProperty( U32 mask, bool value );

	public:
		void Start( const SimulatorOptions& options );

	public:
		void BeginNotifications( MPlatformDevice::EventType type ) const;
		void EndNotifications( MPlatformDevice::EventType type ) const;

		void Rotate( bool clockwise );
		virtual void Shake();

		// Foldable skins. Set the initial state before Initialize(); ToggleFold() swaps the screen and
		// raises "fold" and "resize", like opening or closing the device does on iOS and Android.
		bool IsFoldable() const { return fIsFoldable; }
		bool IsUnfolded() const { return fIsUnfolded; }
		void SetUnfolded( bool newValue ) { fIsUnfolded = newValue; }
		void ToggleFold();
		// What system.getInfo("foldState") reports: "open" or "closed" for a foldable skin, NULL otherwise.
		const char *FoldStateName() const;
		// Raises a "fold" event for the current state when the app listens for one.
		void DispatchFoldEvent();
		// What display.getReservedRegions() reports: the skin's regions for the current orientation, plus the
		// hinge of an unfolded foldable. Pixels of the screen as the app sees it.
		int GetReservedRegionsPixels( MPlatform::ReservedRegion *outRegions, int maxCount ) const;
		// The skin's regions turned for an orientation, for a screen whose portrait size is given in pixels.
		static int ReservedRegionsForOrientation(
			const SkinReservedRegions& regions, DeviceOrientation::Type orientation,
			Real portraitWidth, Real portraitHeight, MPlatform::ReservedRegion *outRegions, int maxCount );
		DeviceOrientation::Type GetOrientation() const { return (DeviceOrientation::Type)fOrientation; }
		virtual const char *GetOSName() const { return "simulator"; }

		virtual void DidRotate( bool clockwise, DeviceOrientation::Type start, DeviceOrientation::Type end ) = 0;

		// Platforms that support foldable skins swap in the screen for the new fold state and return true.
		virtual bool DidChangeFold( bool unfolded ) { return false; }

		// Optional callback for systems when the zoom/scale change finishes.
		// On Mac, it is used to save the scale factor to user preferences so the next launch can be reopened at the same level.
		virtual void DidChangeScale( float scalefactor );

        // call before passing point to TouchEvent, etc.
		void AdjustPoint( float& ptX, float& ptY, float viewWidth, float viewHeight, float zoomFactor );

	public:
		bool IsOrientationSupported( DeviceOrientation::Type orientation );
		// The orientation the app's content is laid out in: the device's when the app supports it,
		// otherwise the last one it supported (the content doesn't turn with the device then).
		DeviceOrientation::Type GetContentOrientation() const;

	protected:
		void SetOrientationSupported( DeviceOrientation::Type orientation );
		void SetIsFoldable( bool newValue ) { fIsFoldable = newValue; }
		// Records the skin's fold support and hinge for FoldStateName() and DispatchFoldEvent().
		void SetFoldableConfig( const Config& config );
		// Records the skin's reserved regions for GetReservedRegionsPixels(). Call again when the screen changes.
		void SetSkinReservedRegions( const Config& config ) { fSkinReservedRegions = config.reservedRegions; }

	private:
		// The hinge of an unfolded foldable in pixels of the app's screen. Returns false when there is none.
		bool GetHingeBounds( Real& x, Real& y, Real& width, Real& height, bool& isVertical ) const;

	protected:
		void SetIsTransparent( bool newValue ) { fIsTransparent = newValue; }
		bool GetIsTransparent() const { return fIsTransparent; }
	
	public:
		const PlatformPlayer* GetPlayer() const { return fPlayer; }
		PlatformPlayer* GetPlayer() { return fPlayer; }

	public:
		virtual void SetStatusBarMode( MPlatform::StatusBarMode newValue ) = 0;
		virtual MPlatform::StatusBarMode GetStatusBarMode() const = 0;

	public:
		virtual void WillSuspend();
		virtual void DidSuspend();
		virtual void WillResume();
		virtual void DidResume();
		void ToggleSuspendResume(bool sendApplicationEvents = true);

	private:
		void DidStart(); // Called first time DidResume() is invoked
		void WillExit(); // Called by the dtor

	private:
		MPlatform* fPlatform; // Platform must outlive Player
		PlatformPlayer* fPlayer;
		PlatformFinalizer fPlatformFinalizer;
		mutable U32 fProperties;
		S8 fOrientation;
		U8 fSupportedOrientations;
		DeviceOrientation::Type fLastSupportedOrientation;
		S32 fLastDeviceWidth;
		S32 fLastDeviceHeight;
		bool fIsTransparent;
		bool fIsFoldable;
		bool fIsUnfolded;
		bool fUnfoldedHingeIsVertical;
		bool fUnfoldedScreenIsWide;
		Real fUnfoldedHingeWidth;
		SkinReservedRegions fSkinReservedRegions;
};

// ----------------------------------------------------------------------------

} // namespace Rtt

// ----------------------------------------------------------------------------

#endif // _Rtt_PlatformSimulator_H__
