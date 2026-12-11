package com.neurex.neurodesk

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Context
import android.graphics.Path
import android.os.Build
import android.os.Bundle
import android.util.DisplayMetrics
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

class NeuroAccessibilityService : AccessibilityService() {

    companion object {
        @Volatile
        var instance: NeuroAccessibilityService? = null
            private set

        fun isEnabled(): Boolean = instance != null
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Passive listener; gestures are dispatched on demand during an authorized session.
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }

    private fun getScreenDimensions(): Pair<Int, Int> {
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = wm.currentWindowMetrics.bounds
            Pair(bounds.width(), bounds.height())
        } else {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            wm.defaultDisplay.getRealMetrics(metrics)
            Pair(metrics.widthPixels, metrics.heightPixels)
        }
    }

    private fun toPx(normX: Double, normY: Double): Pair<Float, Float> {
        val (w, h) = getScreenDimensions()
        val x = (normX.coerceIn(0.0, 1.0) * w).toFloat().coerceIn(1f, (w - 1).coerceAtLeast(1).toFloat())
        val y = (normY.coerceIn(0.0, 1.0) * h).toFloat().coerceIn(1f, (h - 1).coerceAtLeast(1).toFloat())
        return Pair(x, y)
    }

    fun performTap(normX: Double, normY: Double): Boolean {
        val (x, y) = toPx(normX, normY)
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0L, 60L)
        return dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    fun performDoubleTap(normX: Double, normY: Double): Boolean {
        val (x, y) = toPx(normX, normY)
        val p1 = Path().apply { moveTo(x, y) }
        val p2 = Path().apply { moveTo(x, y) }
        val s1 = GestureDescription.StrokeDescription(p1, 0L, 50L)
        val s2 = GestureDescription.StrokeDescription(p2, 110L, 50L)
        return dispatchGesture(
            GestureDescription.Builder().addStroke(s1).addStroke(s2).build(),
            null,
            null
        )
    }

    fun performLongPress(normX: Double, normY: Double): Boolean {
        val (x, y) = toPx(normX, normY)
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0L, 680L)
        return dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    fun performSwipe(
        startNormX: Double,
        startNormY: Double,
        endNormX: Double,
        endNormY: Double,
        durationMs: Long = 280L
    ): Boolean {
        val (sx, sy) = toPx(startNormX, startNormY)
        val (ex, ey) = toPx(endNormX, endNormY)
        val path = Path().apply {
            moveTo(sx, sy)
            lineTo(ex, ey)
        }
        val safeDuration = durationMs.coerceIn(80L, 2000L)
        val stroke = GestureDescription.StrokeDescription(path, 0L, safeDuration)
        return dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    fun performGlobal(actionName: String): Boolean {
        val actionId = when (actionName.uppercase()) {
            "BACK" -> GLOBAL_ACTION_BACK
            "HOME" -> GLOBAL_ACTION_HOME
            "RECENTS" -> GLOBAL_ACTION_RECENTS
            "NOTIFICATIONS" -> GLOBAL_ACTION_NOTIFICATIONS
            "QUICK_SETTINGS" -> GLOBAL_ACTION_QUICK_SETTINGS
            "LOCK_SCREEN" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                GLOBAL_ACTION_LOCK_SCREEN
            } else {
                return false
            }
            "POWER_DIALOG" -> GLOBAL_ACTION_POWER_DIALOG
            else -> return false
        }
        return performGlobalAction(actionId)
    }

    fun inputText(text: String): Boolean {
        val root = rootInActiveWindow ?: return false
        val focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) ?: findEditableNode(root) ?: return false
        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        }
        return focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
    }

    private fun findEditableNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        if (node.isEditable && node.isFocusable) return node
        for (i in 0 until node.childCount) {
            val found = findEditableNode(node.getChild(i))
            if (found != null) return found
        }
        return null
    }
}
