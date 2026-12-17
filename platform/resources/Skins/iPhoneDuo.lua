------------------------------------------------------------------------------
--
-- This file is part of the Corona game engine.
-- For overview and more information on licensing please refer to README.md
-- Home page: https://github.com/coronalabs/corona
-- Contact: support@coronalabs.com
--
------------------------------------------------------------------------------

simulator =
{
	-- Folded: the outer display. Hardware > Unfold (Mac Simulator) switches to the inner display below.
	device = "ios-phone",
	screenOriginX = 96,
	screenOriginY = 84,
	screenWidth = 1398,
	screenHeight = 2034,
	-- Safe areas are UIKit's safeAreaInsets, measured on the iOS 27.1 iPhone Duo simulator, in pixels.
	safeScreenInsetTop = 0,
	safeScreenInsetLeft = 0,
	safeScreenInsetBottom = 34 * 3,
	safeScreenInsetRight = 84 * 3,
	-- landscapeRight. Turned sideways, iOS hides the status bar and keeps the inset on the camera's side.
	safeLandscapeScreenInsetTop = 0,
	safeLandscapeScreenInsetLeft = 84 * 3,
	safeLandscapeScreenInsetBottom = 34 * 3,
	safeLandscapeScreenInsetRight = 0,
	-- landscapeLeft isn't landscapeRight mirrored: the camera stays on the right.
	safeLandscapeLeftScreenInsetTop = 0,
	safeLandscapeLeftScreenInsetLeft = 0,
	safeLandscapeLeftScreenInsetBottom = 34 * 3,
	safeLandscapeLeftScreenInsetRight = 84 * 3,
	-- display.getReservedRegions(): UIKit's occlusion regions on the same simulator, in pixels. The camera,
	-- and the housing around it (84x82pt; 84x170pt in portrait while the status bar shows).
	reservedRegions =
	{
		{ x = 1199, y = 88, width = 111, height = 111 },
		{ x = 1146, y = 0, width = 252, height = 246 },
	},
	-- landscapeRight; landscapeLeft is these turned around
	landscapeReservedRegions =
	{
		{ x = 88, y = 88, width = 111, height = 111 },
		{ x = 0, y = 0, width = 252, height = 246 },
	},
	iosPointWidth = 466,
	iosPointHeight = 678,
	deviceImage = "iPhoneDuo.png",
	displayManufacturer = "Apple",
	displayName = "iPhone",
	screenDressing = "iPhoneDuoScreenDressing.png",
	-- The time, battery and signal sit in a column beside the camera; iOS reports a 2pt status bar.
	statusBarHeight = 2 * 3,
	-- Matches iOS: default and light modes draw white status bar text, dark modes draw black text.
	statusBarDefault = "iPhoneDuoStatusBarWhite.png",
	statusBarTranslucent = "iPhoneDuoStatusBarWhite.png",
	statusBarBlack = "iPhoneDuoStatusBarBlack.png",
	statusBarLightTransparent = "iPhoneDuoStatusBarWhite.png",
	statusBarDarkTransparent = "iPhoneDuoStatusBarBlack.png",
	windowTitleBarName = "iPhone Duo",
	defaultFontSize = 17 * 3,		-- Converts default font point size to pixels.
	unfolded =
	{
		screenOriginX = 84,
		screenOriginY = 84,
		screenWidth = 2853,
		screenHeight = 2007,
		hingeOrientation = "vertical", -- the fold runs top to bottom in the art; "fold" events report it turned with the app
		hingeWidth = 40 * 3, -- iOS 27.1 reports the fold as a 40pt band down the middle of the screen
		-- The wide inner screen's art is drawn as its landscapeLeft. Safe areas are UIKit's safeAreaInsets on
		-- the iOS 27.1 iPhone Duo simulator, in every orientation: iOS keeps the status column in the top-right
		-- corner and the home indicator at the bottom however the device is turned. The column's inset is only
		-- there while the status bar shows: on the top edge in portrait (82pt), on the right in landscape (84pt).
		-- portrait, and portrait upside down
		safeScreenInsetStatusBar = 82 * 3,
		safeScreenInsetTop = 0,
		safeScreenInsetLeft = 0,
		safeScreenInsetBottom = 34 * 3,
		safeScreenInsetRight = 0,
		-- landscapeRight
		safeLandscapeScreenInsetStatusBar = 84 * 3,
		safeLandscapeScreenInsetStatusBarEdge = "right",
		safeLandscapeScreenInsetTop = 0,
		safeLandscapeScreenInsetLeft = 0,
		safeLandscapeScreenInsetBottom = 34 * 3,
		safeLandscapeScreenInsetRight = 0,
		-- landscapeLeft: the same. Given so the folded screen's landscapeLeft insets don't carry over.
		safeLandscapeLeftScreenInsetTop = 0,
		safeLandscapeLeftScreenInsetLeft = 0,
		safeLandscapeLeftScreenInsetBottom = 34 * 3,
		safeLandscapeLeftScreenInsetRight = 0,
		-- display.getReservedRegions(): UIKit's regions on the iOS 27.1 simulator. The status column stays in the
		-- top-right corner whichever way the device is turned; the camera (inactive: iOS doesn't keep content
		-- clear of it) turns with the device. The Simulator adds the fold (inactive while the device lies flat).
		reservedRegions =
		{
			{ x = 21 * 3, y = 647, width = 37 * 3, height = 58 * 3, isActive = false },
			{ x = 2007 - 134 * 3, y = 0, width = 134 * 3, height = 82 * 3 },
		},
		portraitUpsideDownReservedRegions =
		{
			{ x = 2007 - 21 * 3 - 37 * 3, y = 2853 - 647 - 58 * 3, width = 37 * 3, height = 58 * 3, isActive = false },
			{ x = 2007 - 134 * 3, y = 0, width = 134 * 3, height = 82 * 3 },
		},
		landscapeReservedRegions =
		{
			{ x = 2853 - 647 - 58 * 3, y = 21 * 3, width = 58 * 3, height = 37 * 3, isActive = false },
			{ x = 2853 - 84 * 3, y = 0, width = 84 * 3, height = 120 * 3 },
		},
		landscapeLeftReservedRegions =
		{
			{ x = 647, y = 2007 - 21 * 3 - 37 * 3, width = 58 * 3, height = 37 * 3, isActive = false },
			{ x = 2853 - 84 * 3, y = 0, width = 84 * 3, height = 120 * 3 },
		},
		iosPointWidth = 951,
		iosPointHeight = 669,
		deviceImage = "iPhoneDuoUnfolded.png",
		screenDressing = "iPhoneDuoUnfoldedScreenDressing.png",
		statusBarDefault = "iPhoneDuoUnfoldedStatusBarWhite.png",
		statusBarTranslucent = "iPhoneDuoUnfoldedStatusBarWhite.png",
		statusBarBlack = "iPhoneDuoUnfoldedStatusBarBlack.png",
		statusBarLightTransparent = "iPhoneDuoUnfoldedStatusBarWhite.png",
		statusBarDarkTransparent = "iPhoneDuoUnfoldedStatusBarBlack.png",
	},
}
