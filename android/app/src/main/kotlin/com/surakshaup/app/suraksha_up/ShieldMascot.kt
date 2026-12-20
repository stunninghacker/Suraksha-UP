package com.surakshaup.app.suraksha_up

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.view.View

internal class ShieldMascot(context: Context) : View(context) {
    var signal = "green"
        set(value) { field = value; invalidate() }

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val crest = Path().apply {
        moveTo(32f, 10f)
        cubicTo(39f, 15f, 46f, 16f, 50f, 17f)
        lineTo(50f, 29f)
        cubicTo(50f, 39f, 43f, 47f, 32f, 53f)
        cubicTo(21f, 47f, 14f, 39f, 14f, 29f)
        lineTo(14f, 17f)
        cubicTo(19f, 16f, 25f, 15f, 32f, 10f)
        close()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        canvas.save()
        canvas.scale(width / 64f, height / 64f)
        paint.color = Color.WHITE
        canvas.drawCircle(32f, 32f, 30f, paint)
        paint.color = when (signal) {
            "red" -> 0xfffbe4de.toInt()
            "yellow" -> 0xffffefc6.toInt()
            else -> 0xffd9f0e6.toInt()
        }
        canvas.drawCircle(32f, 32f, 27f, paint)
        paint.color = when (signal) {
            "red" -> 0xff9e2f23.toInt()
            "yellow" -> 0xff785012.toInt()
            else -> 0xff145b43.toInt()
        }
        canvas.drawPath(crest, paint)
        paint.color = 0xfffff8dd.toInt()
        if (signal == "green") {
            canvas.drawCircle(25f, 28f, 2f, paint)
            canvas.drawCircle(39f, 28f, 2f, paint)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 2.1f
            paint.strokeCap = Paint.Cap.ROUND
            canvas.drawArc(27f, 29f, 37f, 38f, 20f, 140f, false, paint)
            paint.style = Paint.Style.FILL
        } else {
            canvas.drawRoundRect(30f, 21f, 34f, 34f, 2f, 2f, paint)
            canvas.drawCircle(32f, 39f, 2.2f, paint)
        }
        canvas.restore()
    }
}
