package com.kvs.basics.basics_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.content.ContextCompat

/**
 * Visible, honest persistent notification displayed while BASICs accessibility
 * suggestions are enabled in Android Settings. Never hides or suppresses status,
 * never shows user draft text, and always offers direct Pause & Turn-off paths.
 */
object AccessibilityNotificationHelper {
    private const val CHANNEL_ID = "basics_accessibility_status"
    const val NOTIFICATION_ID = 4102

    fun hasNotificationPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun showOrUpdate(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannel(manager)

        val isPaused = AccessibilityPrefsStore.isPausedNow(context)
        val remainingMins = AccessibilityPrefsStore.remainingPauseMinutes(context)
        val selectedCount = AccessibilityPrefsStore.getEnabledPackages(context).size

        val title = if (isPaused) {
            "BASICs suggestions paused"
        } else {
            "BASICs suggestions active"
        }

        val body = when {
            isPaused && remainingMins > 0 ->
                "Paused for ~$remainingMins min. Tap Resume or open Settings."
            isPaused ->
                "Paused until you turn it back on. Nothing is being read."
            selectedCount == 0 ->
                "Enabled in Android, waiting for you to select at least one AI app in BASICs."
            else ->
                "Watching $selectedCount selected AI app${if (selectedCount == 1) "" else "s"} locally on your phone."
        }

        val openSettingsIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(MainActivity.EXTRA_OPEN_ROUTE, MainActivity.ROUTE_ACCESSIBILITY_SETTINGS)
        }
        val contentPending = PendingIntent.getActivity(
            context,
            100,
            openSettingsIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val pauseOrResumeIntent = Intent(context, AccessibilityActionReceiver::class.java).apply {
            action = if (isPaused) {
                AccessibilityActionReceiver.ACTION_RESUME
            } else {
                AccessibilityActionReceiver.ACTION_PAUSE_ONE_HOUR
            }
        }
        val pauseOrResumePending = PendingIntent.getBroadcast(
            context,
            101,
            pauseOrResumeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val systemSettingsIntent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        val systemSettingsPending = PendingIntent.getActivity(
            context,
            102,
            systemSettingsIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder.setSmallIcon(R.drawable.ic_basics_stat)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(contentPending)
            .addAction(
                Notification.Action.Builder(
                    null,
                    if (isPaused) "Resume" else "Pause 1h",
                    pauseOrResumePending
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Turn off",
                    systemSettingsPending
                ).build()
            )

        if (!hasNotificationPermission(context)) return
        manager.notify(NOTIFICATION_ID, builder.build())
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(NOTIFICATION_ID)
    }

    private fun ensureChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "BASICs AI-app suggestions status",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Persistent indicator while optional AI-app suggestions are active."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }
}
