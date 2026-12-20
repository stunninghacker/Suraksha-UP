package com.surakshaup.app.suraksha_up

import io.flutter.plugin.common.EventChannel

/**
 * Bridge between SurakshaNotificationListener (system service) and the
 * Dart side. Holds the EventChannel sink while the Flutter engine is
 * alive. If the engine is dead, events are dropped here and the
 * listener's native keyword fallback still raises the shield — the
 * user is never left unprotected because the UI was swiped away.
 */
object NotificationBridge {
    @Volatile
    var sink: EventChannel.EventSink? = null

    fun post(event: Map<String, Any?>) {
        sink?.success(event)
    }
}
