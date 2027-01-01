package com.surakshaup.app.suraksha_up

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.view.View
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

/**
 * Transparent, free-floating animated shield agent ("Suraksha Saathi").
 * No circular app-badge background — the character floats directly over apps.
 *
 * States:
 * - "green": calm breathing float/nod/bounce + blink
 * - "greeting": wakes up, raises both hands excitedly, happy eyes
 * - "listening": leans forward/down, raises hands forward, sound-wave arcs + equalizer
 * - "working": busy scanning motion, orbiting saffron/jade dots, spinning badge arc
 * - "speaking": animated mouth + gentle hand gesture
 * - "yellow" / "red": alert pulse ring + raised caution posture + '!'
 */
internal class ShieldMascot(context: Context) : View(context) {
    var signal = "green"
        set(value) {
            if (field == value) return
            field = value
            restartAnimation(windowVisibility)
            invalidate()
        }

    var voiceLevel = 0f
        set(value) {
            val clamped = value.coerceIn(0f, 1f)
            if (field == clamped) return
            field = clamped
            if (signal == "listening") invalidate()
        }

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private val crest = Path().apply {
        moveTo(60f, 23f)
        cubicTo(74f, 29f, 86f, 29f, 96f, 34f)
        cubicTo(99f, 71f, 83f, 93f, 60f, 103f)
        cubicTo(37f, 93f, 21f, 71f, 24f, 34f)
        cubicTo(34f, 29f, 46f, 29f, 60f, 23f)
        close()
    }
    private val innerRim = Path().apply {
        moveTo(60f, 27.5f)
        cubicTo(72f, 32.5f, 82f, 32.8f, 91f, 37f)
        cubicTo(93.5f, 69f, 79.5f, 88.5f, 60f, 97.5f)
        cubicTo(40.5f, 88.5f, 26.5f, 69f, 29f, 37f)
        cubicTo(38f, 32.8f, 48f, 32.5f, 60f, 27.5f)
        close()
    }

    private var phase = 0f
    private var move = "float"
    private var travel = .5f
    private var animator: ValueAnimator? = null

    private val idleLoop = object : Runnable {
        override fun run() {
            if (!isAttachedToWindow || windowVisibility != VISIBLE) return
            if (signal != "green") return
            if (!ValueAnimator.areAnimatorsEnabled()) return
            loadSettings()
            if (travel > 0f) {
                startAnimator(durationMs = (2400 / speed()).toLong(), repeat = false)
            }
            postDelayed(this, 6200L)
        }
    }

    private fun loadSettings() {
        val prefs = settings(context)
        move = prefs.getString("avatar_move", "float") ?: "float"
        travel = prefs.getFloat("avatar_travel", .5f).coerceIn(0f, 1f)
    }

    private fun speed(): Float =
        settings(context).getFloat("avatar_speed", 1f).coerceIn(.6f, 1.6f)

    private fun startAnimator(durationMs: Long, repeat: Boolean) {
        animator?.cancel()
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = durationMs.coerceAtLeast(350L)
            interpolator = LinearInterpolator()
            if (repeat) repeatCount = ValueAnimator.INFINITE
            addUpdateListener {
                phase = it.animatedValue as Float
                invalidate()
            }
            start()
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        restartAnimation(windowVisibility)
    }

    override fun onWindowVisibilityChanged(visibility: Int) {
        super.onWindowVisibilityChanged(visibility)
        restartAnimation(visibility)
    }

    override fun onDetachedFromWindow() {
        stopAll()
        super.onDetachedFromWindow()
    }

    private fun stopAll() {
        removeCallbacks(idleLoop)
        animator?.cancel()
        animator = null
        phase = 0f
    }

    private fun restartAnimation(visibility: Int) {
        stopAll()
        if (visibility != VISIBLE || !isAttachedToWindow) return
        if (!ValueAnimator.areAnimatorsEnabled()) return
        loadSettings()
        when (signal) {
            "listening" -> startAnimator(durationMs = 1100L, repeat = true)
            "working" -> startAnimator(durationMs = 900L, repeat = true)
            "speaking" -> startAnimator(durationMs = 460L, repeat = true)
            "greeting" -> startAnimator(durationMs = 850L, repeat = true)
            "red", "yellow" -> startAnimator(durationMs = 1350L, repeat = true)
            else -> postDelayed(idleLoop, 450L)
        }
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val isListening = signal == "listening"
        val isWorking = signal == "working"
        val isSpeaking = signal == "speaking"
        val isGreeting = signal == "greeting"
        val isRed = signal == "red"
        val isYellow = signal == "yellow"
        val isAlert = isRed || isYellow
        val rad = phase * 2f * PI.toFloat()
        val swing = sin(rad)
        val bob = sin(rad * 2f)

        val dy = when {
            isListening -> 3.5f + swing * 2.0f // leans down slightly while listening
            isWorking -> -2.0f + bob * 2.2f
            isGreeting -> -abs(swing) * 6.5f
            isSpeaking -> -abs(swing) * 3.0f
            isAlert -> bob * 1.4f
            move == "bounce" -> -abs(swing) * 7.5f * travel
            else -> swing * 4.2f * travel
        }
        val tilt = when {
            isListening -> -11f + swing * 3f
            isWorking -> swing * 4.5f
            isGreeting -> swing * 8f
            move == "nod" && !isAlert -> swing * 8f * travel
            else -> swing * 2.8f * travel
        }

        val ink = 0xff12382d.toInt()
        val bodyFill = when {
            isRed -> 0xffb3261e.toInt()
            isYellow -> 0xffc97d1d.toInt()
            else -> 0xff1f8a6b.toInt()
        }
        val bodyEdge = when {
            isRed -> 0xff8c1b15.toInt()
            isYellow -> 0xff9e5e10.toInt()
            else -> 0xff156850.toInt()
        }
        val faceFill = if (isAlert) 0xfffff2d6.toInt() else 0xffdff4e8.toInt()
        val saffron = 0xffe8832a.toInt()
        val gold = 0xffffc45c.toInt()
        val paper = 0xfffff8e7.toInt()
        val cheek = 0xfff49a7e.toInt()

        fun fill(color: Int) {
            paint.style = Paint.Style.FILL
            paint.color = color
        }

        fun line(width: Float, color: Int) {
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = width
            paint.strokeCap = Paint.Cap.ROUND
            paint.strokeJoin = Paint.Join.ROUND
            paint.color = color
        }

        fun withAlpha(color: Int, alpha: Float): Int {
            val a = (alpha.coerceIn(0f, 1f) * 255).toInt()
            return (color and 0x00ffffff) or (a shl 24)
        }

        canvas.save()
        canvas.scale(width / 120f, height / 120f)

        // Pulsing sound-wave or alert rings (drawn transparently without any solid disk).
        if (isListening || isAlert) {
            for (i in 0..1) {
                val wave = (phase + i * .5f) % 1f
                val r = 41f + wave * 17f
                val ringColor = when {
                    isRed -> 0xffb3261e.toInt()
                    isYellow -> 0xffc97d1d.toInt()
                    i == 0 -> saffron
                    else -> 0xff1f8a6b.toInt()
                }
                line(3.0f, withAlpha(ringColor, (1f - wave) * .72f))
                canvas.drawCircle(60f, 61f, r, paint)
            }
        }

        // Subtle grounded foot shadow so the floating agent reads over any background.
        fill(withAlpha(ink, .22f))
        val shadowW = (48f - dy * 1.1f).coerceIn(34f, 56f)
        rect.set(60f - shadowW / 2f, 105f, 60f + shadowW / 2f, 113f)
        canvas.drawOval(rect, paint)

        canvas.translate(60f, 62f + dy)
        canvas.rotate(tilt)
        canvas.translate(-60f, -62f)

        // Working mode: orbiting saffron/jade dots.
        if (isWorking) {
            for (i in 0..2) {
                val angle = rad + i * (2f * PI.toFloat() / 3f)
                val ox = 60f + cos(angle) * 44f
                val oy = 56f + sin(angle) * 40f
                fill(if (i == 0) saffron else 0xff1f8a6b.toInt())
                canvas.drawCircle(ox, oy, 3.4f, paint)
            }
        }

        // Side ear tufts.
        fill(bodyEdge)
        rect.set(24f, 24.5f, 36f, 39.5f)
        canvas.drawOval(rect, paint)
        rect.set(84f, 24.5f, 96f, 39.5f)
        canvas.drawOval(rect, paint)
        line(2.4f, ink)
        rect.set(24f, 24.5f, 36f, 39.5f)
        canvas.drawOval(rect, paint)
        rect.set(84f, 24.5f, 96f, 39.5f)
        canvas.drawOval(rect, paint)

        // Mitten hands: chubby rounded capsule arms + mittens!
        val leftX = when {
            isAlert -> 15f
            isGreeting -> 15f
            isWorking -> 23f
            isListening -> 16f
            else -> 18f
        }
        val leftY = when {
            isGreeting -> 41f + swing * 6f
            isListening -> 48f - swing * 3.5f - voiceLevel * 4f
            isWorking -> 62f + bob * 3.5f
            isAlert -> 50f
            else -> 70f - swing * 2f
        }
        val rightX = when {
            isAlert -> 105f
            isGreeting -> 105f
            isWorking -> 97f
            isListening -> 102f
            else -> 102f
        }
        val rightY = when {
            isGreeting -> 41f - swing * 6f
            isListening -> 48f + swing * 3.5f - voiceLevel * 4f
            isWorking -> 62f - bob * 3.5f
            isAlert -> 50f
            else -> 70f + swing * 2f
        }
        // Chubby outer sleeve + inner jade arm fill.
        line(9.5f, ink)
        canvas.drawLine(30f, 62f, leftX, leftY, paint)
        canvas.drawLine(90f, 62f, rightX, rightY, paint)
        line(5.2f, bodyFill)
        canvas.drawLine(30f, 62f, leftX, leftY, paint)
        canvas.drawLine(90f, 62f, rightX, rightY, paint)
        fill(paper)
        canvas.drawCircle(leftX, leftY, 6.8f, paint)
        canvas.drawCircle(rightX, rightY, 6.8f, paint)
        line(2.2f, ink)
        canvas.drawCircle(leftX, leftY, 6.8f, paint)
        canvas.drawCircle(rightX, rightY, 6.8f, paint)

        // Body + saffron collar band + soft top highlight.
        fill(bodyFill)
        canvas.drawPath(crest, paint)
        canvas.save()
        canvas.clipPath(crest)
        fill(withAlpha(bodyEdge, .38f))
        canvas.drawRect(20f, 74f, 102f, 108f, paint)
        fill(withAlpha(Color.WHITE, .16f))
        rect.set(28f, 26f, 92f, 46f)
        canvas.drawOval(rect, paint)
        fill(saffron)
        canvas.drawRect(22f, 23f, 98f, 33f, paint)
        canvas.restore()
        line(1.8f, withAlpha(paper, .55f))
        canvas.drawPath(innerRim, paint)
        line(3.6f, ink)
        canvas.drawPath(crest, paint)

        // Face window.
        fill(faceFill)
        rect.set(36f, 40f, 84f, 75f)
        canvas.drawRoundRect(rect, 18f, 18f, paint)
        line(1.8f, withAlpha(ink, .16f))
        canvas.drawRoundRect(rect, 18f, 18f, paint)

        // Rosy cheeks.
        fill(withAlpha(cheek, if (isAlert) .28f else .55f))
        rect.set(39.2f, 60f, 47.7f, 65f)
        canvas.drawOval(rect, paint)
        rect.set(72.2f, 60f, 80.7f, 65f)
        canvas.drawOval(rect, paint)

        // Eyebrows for alert / listening.
        if (isAlert) {
            line(2.4f, ink)
            canvas.drawLine(43f, 47.5f, 52f, 50.5f, paint)
            canvas.drawLine(68f, 50.5f, 77f, 47.5f, paint)
        } else if (isListening) {
            line(2.0f, withAlpha(ink, .85f))
            rect.set(44f, 45.5f, 53f, 50.5f)
            canvas.drawArc(rect, 200f, 140f, false, paint)
            rect.set(67f, 45.5f, 76f, 50.5f)
            canvas.drawArc(rect, 200f, 140f, false, paint)
        }

        // Expressive eyes with glossy catchlights.
        val blink = signal == "green" && phase in .85f..0.91f
        val happySquint = isGreeting && swing > .45f
        if (blink || happySquint) {
            line(2.4f, ink)
            if (happySquint) {
                rect.set(45f, 52f, 53f, 58.5f)
                canvas.drawArc(rect, 190f, 160f, false, paint)
                rect.set(67f, 52f, 75f, 58.5f)
                canvas.drawArc(rect, 190f, 160f, false, paint)
            } else {
                canvas.drawLine(45.5f, 55.5f, 52.5f, 55.5f, paint)
                canvas.drawLine(67.5f, 55.5f, 74.5f, 55.5f, paint)
            }
        } else {
            val eyeH = if (isListening) 9.5f else 8f
            val eyeW = if (isListening) 6.4f else 5.8f
            val gx = if (isListening) 1.3f else if (isWorking) swing * 1.5f else 0f
            fill(ink)
            rect.set(49f + gx - eyeW / 2, 55.2f - eyeH / 2, 49f + gx + eyeW / 2, 55.2f + eyeH / 2)
            canvas.drawOval(rect, paint)
            rect.set(71f + gx - eyeW / 2, 55.2f - eyeH / 2, 71f + gx + eyeW / 2, 55.2f + eyeH / 2)
            canvas.drawOval(rect, paint)
            fill(Color.WHITE)
            canvas.drawCircle(47.8f + gx, 53f, 1.6f, paint)
            canvas.drawCircle(69.8f + gx, 53f, 1.6f, paint)
            canvas.drawCircle(50.3f + gx, 57.1f, .75f, paint)
            canvas.drawCircle(72.3f + gx, 57.1f, .75f, paint)
        }

        // Mouth.
        when {
            isSpeaking -> {
                fill(ink)
                val h = 4.2f + 5.6f * abs(swing)
                rect.set(55.2f, 64.8f - h / 2f, 64.8f, 64.8f + h / 2f)
                canvas.drawOval(rect, paint)
            }
            isListening -> {
                line(2.2f, ink)
                rect.set(57.4f, 62.8f, 62.6f, 67.4f)
                canvas.drawOval(rect, paint)
            }
            isAlert -> {
                line(2.2f, ink)
                rect.set(55.5f, 64.5f, 64.5f, 69.5f)
                canvas.drawArc(rect, 205f, 130f, false, paint)
            }
            else -> {
                line(2.3f, ink)
                rect.set(54.5f, 57.5f, 65.5f, 69f)
                canvas.drawArc(rect, 18f, 144f, false, paint)
            }
        }

        // Belly medallion: equalizer when listening, spinning arc when working, '!' on alert, check when safe.
        fill(paper)
        canvas.drawCircle(60f, 84.5f, 9.2f, paint)
        line(1.9f, withAlpha(ink, .7f))
        canvas.drawCircle(60f, 84.5f, 9.2f, paint)
        when {
            isListening -> {
                line(2.4f, saffron)
                for (i in -1..1) {
                    val baseBar = 3.2f + 3.4f * ((sin(rad * 1.5f + i * 1.4f) + 1f) * .5f)
                    val bar = (baseBar + voiceLevel * 4.5f).coerceAtMost(10.5f)
                    val x = 60f + i * 4f
                    canvas.drawLine(x, 84.5f - bar / 2f, x, 84.5f + bar / 2f, paint)
                }
            }
            isWorking -> {
                line(2.4f, saffron)
                rect.set(55.2f, 79.7f, 64.8f, 89.3f)
                canvas.drawArc(rect, phase * 360f, 240f, false, paint)
            }
            isAlert -> {
                line(2.6f, bodyEdge)
                canvas.drawLine(60f, 79.8f, 60f, 85.2f, paint)
                fill(bodyEdge)
                canvas.drawCircle(60f, 88.6f, 1.5f, paint)
            }
            else -> {
                line(2.4f, 0xff1f8a6b.toInt())
                canvas.drawLine(55.5f, 84.5f, 58.8f, 87.8f, paint)
                canvas.drawLine(58.8f, 87.8f, 64.8f, 81.2f, paint)
            }
        }

        // Marigold crest jewel.
        val gemScale = if (isListening || isWorking) 1.15f + abs(swing) * .15f else 1f
        fill(gold)
        canvas.drawCircle(60f, 19.5f, 5.5f * gemScale, paint)
        line(2f, ink)
        canvas.drawCircle(60f, 19.5f, 5.5f * gemScale, paint)
        fill(withAlpha(Color.WHITE, .85f))
        canvas.drawCircle(58.2f, 17.8f, 1.5f, paint)

        canvas.restore()
    }

    companion object {
        private fun settings(context: Context) =
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE)

        fun saveMotion(context: Context, move: String, speed: Float, travel: Float) {
            if (move !in setOf("float", "nod", "bounce") || !speed.isFinite() || !travel.isFinite()) return
            settings(context).edit().putString("avatar_move", move)
                .putFloat("avatar_speed", speed.coerceIn(.6f, 1.6f))
                .putFloat("avatar_travel", travel.coerceIn(0f, 1f)).apply()
        }
    }
}
