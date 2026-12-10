package com.kvs.basics.basics_app

/**
 * Strictly RAM-only handoff when the user taps "Answer with BASICs" on a
 * suggestion overlay. Never writes to disk, SharedPreferences, logs, or Intent
 * history snapshots, and clears immediately when consumed or dismissed.
 */
object PendingDraftHandoff {
    private val lock = Any()
    private var pendingDraft: String? = null

    fun setDraft(draft: String) {
        synchronized(lock) {
            pendingDraft = draft
        }
    }

    fun consumeDraft(): String? {
        synchronized(lock) {
            val copy = pendingDraft
            pendingDraft = null
            return copy
        }
    }

    fun clear() {
        synchronized(lock) {
            pendingDraft = null
        }
    }
}
