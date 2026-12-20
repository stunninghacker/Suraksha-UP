package com.surakshaup.app.suraksha_up

import android.content.Context

internal object ShieldLanguage {
    private fun prefs(context: Context) =
        context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE)

    fun code(context: Context) = prefs(context).getString("language", "hi") ?: "hi"

    fun set(context: Context, code: String) {
        if (code in setOf("hi", "en", "hi-Latn")) {
            prefs(context).edit().putString("language", code).apply()
        }
    }

    fun voiceLocale(context: Context) = if (code(context) == "en") "en-IN" else "hi-IN"

    fun text(context: Context, english: String, hindi: String, hinglish: String) =
        when (code(context)) {
            "en" -> english
            "hi-Latn" -> hinglish
            else -> hindi
        }
}
