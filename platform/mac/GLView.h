//////////////////////////////////////////////////////////////////////////////
//
// This file is part of the Corona game engine.
// For overview and more information on licensing please refer to README.md 
// Home page: https://github.com/coronalabs/corona
// Contact: support@coronalabs.com
//
//////////////////////////////////////////////////////////////////////////////

#import <AppKit/AppKit.h>
#import "GLViewDelegate.h"

//#import <AppKit/NSView.h>

#include "Rtt_DeviceOrientation.h"

namespace Rtt
{
	class ApplePlatform;
	class Runtime;
} 

@class NSImage;
@class SPILDTopLayerView;

@interface GLView : NSOpenGLView
{
	Rtt::Runtime* fRuntime;
	NSPoint fStartPosition;
	float fFirstClickTime;
	NSTimeInterval fTapDelay;

	id< GLViewDelegate > fDelegate;
	U8 fNumTaps;
	Rtt::DeviceOrientation::Type fOrientation;

	NSRect nativeFrameRect; // currently only settable via initWithFrame:
	CGFloat zoomLevel; // only for bookkeeping purposes
	SPILDTopLayerView* suspendedOverlay;
    BOOL isReady;
    BOOL swapped;
    BOOL isSimulatorView;
	BOOL shouldInvalidate;
    NSMutableArray *fCursorRects;
	NSTrackingRectTag trackingRectTag;
	int numCursorHides;
#if Rtt_AUTHORING_SIMULATOR
	float lastTouchPressure;
	NSPoint lastPressurePoint;
#endif
	// Fingers on a touchscreen Mac or Sidecar display (see GLViewTouchRecognizer)
	NSMutableDictionary *fDirectTouches; // NSTouch identity -> GLViewDirectTouch
	id fPrimaryDirectTouch; // the finger that drives single-touch events; weak (fDirectTouches owns it)
	NSTimeInterval fLastDirectTouchTime; // systemUptime of the last finger event
	BOOL fMouseTouchSuppressed; // the current mouse sequence came from a finger already sent as a touch
	BOOL fMouseTouchDown; // a mouse-driven touch has begun and not yet ended
	NSTimeInterval fLastDirectTapTime; // systemUptime when the last finger tap began
	NSPoint fLastDirectTapPoint; // where it began, in the view
}

@property (nonatomic, readwrite, getter=runtime, setter=setRuntime:) Rtt::Runtime *fRuntime;
@property (nonatomic, readwrite, getter=tapDelay, setter=setTapDelay:) NSTimeInterval fTapDelay;
@property (nonatomic, assign) CGFloat zoomLevel;
@property (nonatomic, assign) CGFloat scaleFactor;
@property (nonatomic, assign) BOOL isReady;
@property (nonatomic, assign) BOOL swapped;
@property (nonatomic, assign) BOOL isSimulatorView;
@property (nonatomic, assign) BOOL sendAllMouseEvents;
@property (nonatomic, assign) BOOL inFullScreenTransition;
@property (nonatomic, assign) BOOL isResizable;
@property (nonatomic, assign) BOOL allowOverlay;
@property (nonatomic, assign) BOOL cursorHidden;
@property (nonatomic, assign) NSPoint initialLocation;
// Point size of the simulated screen for scale = "adaptive"; 0 keeps the size the surface was created with.
@property (nonatomic, assign) NSInteger adaptiveWidth;
@property (nonatomic, assign) NSInteger adaptiveHeight;

+ (NSOpenGLPixelFormat*) basicPixelFormat;

- (void)setDelegate:(id< GLViewDelegate >)delegate;

// This method will force the Corona OpenGL renderer to redraw everything.
- (void) invalidate;
- (void) restoreWindowProperties;

- (Rtt::DeviceOrientation::Type)orientation;
- (void)setOrientation:(Rtt::DeviceOrientation::Type)newValue;
- (void)adjustPoint:(NSPoint*)p;
- (NSPoint)pointForEvent:(NSEvent*)event;

- (CGFloat) viewportWidth;
- (CGFloat) viewportHeight;

- (CGFloat)deviceWidth;
- (CGFloat)deviceHeight;
// Changes the simulated screen's pixel size (upright), e.g. when a foldable device folds.
- (void)setDeviceSize:(NSSize)size;


//- (CGFloat)uprightWidth;
//- (CGFloat)uprightHeight;

- (void) suspendNativeDisplayObjects:(bool) showOverlay;
- (void) resumeNativeDisplayObjects;

- (void) setCursor:(const char *) cursorName forRect:(NSRect) bounds;
- (void) hideCursor;
- (void) showCursor;
@end
