package com.kvs.basics.basics_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles ongoing-notification Pause/Resume actions without opening a UI blocker.
 */
class AccessibilityActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_PAUSE_ONE_HOUR = "com.kvs.basics.action.PAUSE_ONE_HOUR"
        const val ACTION_RESUME = "com.kvs.basics.action.RESUME"
        const val ACTION_REFRESH_SERVICE = "com.kvs.basics.action.REFRESH_SERVICE"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            ACTION_PAUSE_ONE_HOUR -> {
                AccessibilityPrefsStore.pauseForOneHour(context)
                BasicsAccessibilityService.refreshIfRunning(context)
            }
            ACTION_RESUME -> {
                AccessibilityPrefsStore.resume(context)
                BasicsAccessibilityService.refreshIfRunning(context)
            }
            ACTION_REFRESH_SERVICE -> {
                BasicsAccessibilityService.refreshIfRunning(context)
            }
        }
    }
}
