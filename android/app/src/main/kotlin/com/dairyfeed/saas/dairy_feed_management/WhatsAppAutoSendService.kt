package com.dairyfeed.saas.dairy_feed_management

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * One-shot AccessibilityService that presses WhatsApp's Send button ONLY when
 * DairyBook explicitly arms a send right before launching a pre-filled chat,
 * then immediately disarms and returns the user back to DairyBook.
 */
class WhatsAppAutoSendService : AccessibilityService() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var clickScheduled = false

    companion object {
        @Volatile
        private var armedUntilElapsedMs: Long = 0L

        @Volatile
        private var targetPackage: String? = null

        fun armPendingSend(pkg: String?, ttlMs: Long = 15_000L) {
            targetPackage = pkg
            armedUntilElapsedMs = SystemClock.elapsedRealtime() + ttlMs
        }

        fun clearPendingSend() {
            armedUntilElapsedMs = 0L
            targetPackage = null
        }

        private fun isArmedFor(pkg: String): Boolean {
            if (SystemClock.elapsedRealtime() > armedUntilElapsedMs) {
                return false
            }
            val expected = targetPackage
            return expected == null || expected == pkg
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg != "com.whatsapp" && pkg != "com.whatsapp.w4b") return
        if (!isArmedFor(pkg) || clickScheduled) return

        val root = rootInActiveWindow ?: return
        val sendNode = findSendButton(root, pkg) ?: return

        // Disarm immediately BEFORE clicking so we never double-send.
        clearPendingSend()
        clickScheduled = true
        val clicked = clickNodeOrParent(sendNode)

        if (clicked) {
            mainHandler.postDelayed({
                returnToDairyBook()
                clickScheduled = false
            }, 650L)
        } else {
            clickScheduled = false
        }
    }

    private fun findSendButton(root: AccessibilityNodeInfo, pkg: String): AccessibilityNodeInfo? {
        // Primary: WhatsApp's standard send button view ID.
        val byId = root.findAccessibilityNodeInfosByViewId("$pkg:id/send")
        for (node in byId) {
            if (node.isVisibleToUser && node.isEnabled) {
                return node
            }
        }
        // Fallback: contentDescription / text matching English or Marathi "Send".
        val labels = listOf("Send", "पाठवा")
        for (label in labels) {
            val byText = root.findAccessibilityNodeInfosByText(label)
            for (node in byText) {
                val desc = node.contentDescription?.toString()?.trim() ?: ""
                val txt = node.text?.toString()?.trim() ?: ""
                if (node.isVisibleToUser &&
                    node.isEnabled &&
                    (desc.equals(label, ignoreCase = true) || txt.equals(label, ignoreCase = true))
                ) {
                    return node
                }
            }
        }
        return null
    }

    private fun clickNodeOrParent(node: AccessibilityNodeInfo): Boolean {
        var current: AccessibilityNodeInfo? = node
        var depth = 0
        while (current != null && depth < 4) {
            if (current.isClickable) {
                return current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            current = current.parent
            depth++
        }
        return node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
    }

    private fun returnToDairyBook() {
        try {
            val launch = Intent(this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            startActivity(launch)
        } catch (_: Throwable) {
            performGlobalAction(GLOBAL_ACTION_BACK)
        }
    }

    override fun onInterrupt() {
        clearPendingSend()
        clickScheduled = false
    }
}
