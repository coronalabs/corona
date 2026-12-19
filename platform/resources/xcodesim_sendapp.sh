#!/bin/bash
#----------------------------------------------------------------------------
#
# This file is part of the Corona game engine.
# For overview and more information on licensing please refer to README.md 
# Home page: https://github.com/coronalabs/corona
# Contact: support@coronalabs.com
#
#----------------------------------------------------------------------------

# Install and launch an app on the selected Xcode iOS/tvOS simulator.

DEBUG_BUILD_PROCESS=$(defaults read com.coronalabs.Corona_Simulator debugBuildProcess 2>/dev/null)

# Both build controllers expect errors to start with "ERROR:" on stderr.
fail()
{
	echo "ERROR: $*" >&2
	exit 1
}

run()
{
	local output
	if [ "${DEBUG_BUILD_PROCESS:-0}" -gt 1 ]; then
		echo "$*"
	fi
	output=$("$@" 2>&1) || fail "$*: $output"
	if [ -n "$output" ]; then
		echo "$output"
	fi
}

APP="$1"
UDID="$2"

if [ -z "$UDID" ] || [ ! -r "$APP/Info.plist" ]; then
	fail "Usage: $(basename "$0") application.app xcode-sim-udid"
fi

BUNDLE_ID=$(plutil -extract CFBundleIdentifier raw -o - "$APP/Info.plist" 2>/dev/null) ||
	fail "Cannot read CFBundleIdentifier from $APP/Info.plist"
DEVELOPER=$(xcode-select -p 2>/dev/null) || fail "No active Xcode installation"
DEVICE_HUB="${DEVELOPER%/*}/Applications/DeviceHub.app"
SIMULATOR="$DEVELOPER/Applications/Simulator.app"

# Xcode 27 replaced Simulator.app with Device Hub, which selects devices by URL.
if [ -d "$DEVICE_HUB" ]; then
	OPEN_ARGS=(-a "$DEVICE_HUB" "devices://device/open?id=$UDID")
elif [ -d "$SIMULATOR" ]; then
	OPEN_ARGS=(-a "$SIMULATOR" --args -CurrentDeviceUDID "$UDID")
else
	fail "Cannot find Device Hub or Simulator in the selected Xcode ($DEVELOPER)"
fi

# Boot before opening the window: Device Hub can miss a device that is
# still starting up. -b also handles an already booted simulator.
run xcrun simctl bootstatus "$UDID" -b >/dev/null
run open "${OPEN_ARGS[@]}"

# Keep the existing clean install behavior. The app may not be installed yet.
xcrun simctl uninstall "$UDID" "$BUNDLE_ID" >/dev/null 2>&1
run xcrun simctl install "$UDID" "$APP"

SYSLOG="$HOME/Library/Logs/CoreSimulator/$UDID/system.log"
if [ -w "$SYSLOG" ]; then
	: > "$SYSLOG"
fi
run xcrun simctl launch "$UDID" "$BUNDLE_ID"
