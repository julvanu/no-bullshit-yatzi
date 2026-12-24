class_name EventBusService
extends Node
## App-wide signals. Use the `EventBus` autoload.
##
## Keep this list short: only events that many unrelated parts of the app care about.
## Prefer direct signals between nodes ("call down, signal up") for everything else.
## Games may add their own global signals here (for example `level_completed`).
##
## The signals are emitted by other scripts, so the "unused signal" check is silenced.

## The app went to the background (Android) or lost focus for good: persist state now.
@warning_ignore("unused_signal")
signal app_paused

## The app came back to the foreground.
@warning_ignore("unused_signal")
signal app_resumed

## The Android back button was pressed (Escape/ui_cancel is handled by the screens).
@warning_ignore("unused_signal")
signal back_requested
