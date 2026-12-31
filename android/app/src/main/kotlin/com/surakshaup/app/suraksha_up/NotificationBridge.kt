package com.surakshaup.app.suraksha_up

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Bridge between SurakshaNotificationListener (system service) and the
 * Dart side. Holds the EventChannel sink while the Flutter engine is
 * alive. If the engine is dead, events are dropped here and the
 * listener's native keyword fallback still raises the shield — the
 * user is never left unprotected because the UI was swiped away.
 *
 * Flutter requires EventChannel.EventSink calls on the main (UI) thread;
 * NotificationListenerService callbacks run on a binder thread, so
 * every delivery is posted to the main Looper.
 */
object NotificationBridge {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    var sink: EventChannel.EventSink? = null

    fun post(event: Map<String, Any?>) {
        if (sink == null) return
        mainHandler.post {
            sink?.success(event)
        }
    }
}
