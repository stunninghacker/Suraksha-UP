package com.surakshaup.app.suraksha_up

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.view.View
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

/** Original shield puppet. A short idle cycle sleeps between movements. */
internal class ShieldMascot(context: Context) : View(context) {
    var signal = "green"
        set(value) { field = value; invalidate() }

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val crest = Path().apply {
        moveTo(60f, 22f)
        cubicTo(72f, 28f, 83f, 28f, 94f, 32f)
        cubicTo(97f, 69f, 81f, 90f, 60f, 100f)
        cubicTo(37f, 89f, 23f, 67f, 26f, 32f)
        cubicTo(37f, 28f, 48f, 28f, 60f, 22f)
        close()
    }
    private var phase = 0f
    private var move = "float"
    private var travel = .5f
    private var animator: ValueAnimator? = null
    private val idle = object : Runnable {
        override fun run() {
            if (!isAttachedToWindow || windowVisibility != VISIBLE) return
            if (ValueAnimator.areAnimatorsEnabled() && signal == "green") {
                val settings = settings(context)
                move = settings.getString("avatar_move", "float") ?: "float"
                travel = settings.getFloat("avatar_travel", .5f)
                val speed = settings.getFloat("avatar_speed", 1f).coerceIn(.6f, 1.6f)
                if (travel > 0f) {
                    animator?.cancel()
                    animator = ValueAnimator.ofFloat(0f, 1f).apply {
                        duration = (2000 / speed).toLong()
                        addUpdateListener {
                            phase = it.animatedValue as Float
                            invalidate()
                        }
                        start()
                    }
                }
            }
            postDelayed(this, 8500L)
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        restartIdle(windowVisibility)
    }

    override fun onWindowVisibilityChanged(visibility: Int) {
        super.onWindowVisibilityChanged(visibility)
        restartIdle(visibility)
    }

    private fun restartIdle(visibility: Int) {
        removeCallbacks(idle)
        if (visibility == VISIBLE && isAttachedToWindow) postDelayed(idle, 500L)
        else {
            animator?.cancel()
            animator = null
            phase = 0f
        }
    }

    override fun onDetachedFromWindow() {
        removeCallbacks(idle)
        animator?.cancel()
        animator = null
        super.onDetachedFromWindow()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val tilt = if (signal == "green") sin(phase * 2f * PI).toFloat() * travel else 0f
        val dy = if (move == "bounce") -abs(tilt) * 8f else tilt * 4f
        val ink = 0xff123d35.toInt()
        val fill = when (signal) {
            "red" -> 0xff9f3a2d.toInt()
            "yellow" -> 0xff8a5a1a.toInt()
            else -> 0xff26987a.toInt()
        }
        fun color(value: Int) { paint.style = Paint.Style.FILL; paint.color = value }
        fun line(width: Float) {
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = width
            paint.strokeCap = Paint.Cap.ROUND
            paint.color = ink
        }

        canvas.save()
        canvas.scale(width / 120f, height / 120f)
        color(Color.WHITE)
        canvas.drawCircle(60f, 60f, 57f, paint)
        color(0xffdbf0e5.toInt())
        canvas.drawCircle(60f, 60f, 51f, paint)
        canvas.translate(0f, dy)
        if (move == "nod") canvas.rotate(tilt * 8f, 60f, 61f)
        line(6f)
        canvas.drawLine(31f, 63f, 18f, 70f, paint)
        canvas.drawLine(89f, 63f, 101f, 70f, paint)
        color(0xfffff6d9.toInt())
        canvas.drawCircle(17f, 71f, 5f, paint)
        canvas.drawCircle(103f, 71f, 5f, paint)
        color(fill)
        canvas.drawPath(crest, paint)
        line(4f)
        canvas.drawPath(crest, paint)
        color(if (signal == "green") 0xffa8e4c6.toInt() else 0xffffeed3.toInt())
        canvas.drawRoundRect(36f, 40f, 84f, 74f, 16f, 16f, paint)
        if (signal == "green" && phase in .83f .. .89f) {
            line(2f)
            canvas.drawLine(46f, 55f, 52f, 55f, paint)
            canvas.drawLine(68f, 55f, 74f, 55f, paint)
        } else {
            color(ink)
            canvas.drawOval(46.5f, 51.5f, 51.5f, 58.5f, paint)
            canvas.drawOval(68.5f, 51.5f, 73.5f, 58.5f, paint)
        }
        line(2.5f)
        if (signal == "green") canvas.drawArc(55f, 56f, 65f, 69f, 20f, 140f, false, paint)
        else canvas.drawLine(56f, 65f, 64f, 65f, paint)
        color(0xfffff6d9.toInt())
        canvas.drawCircle(60f, 82f, 8f, paint)
        line(2.2f)
        canvas.drawLine(56f, 82f, 59f, 85f, paint)
        canvas.drawLine(59f, 85f, 64f, 79f, paint)
        color(0xffffbf62.toInt())
        canvas.drawCircle(60f, 20f, 4.5f, paint)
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
