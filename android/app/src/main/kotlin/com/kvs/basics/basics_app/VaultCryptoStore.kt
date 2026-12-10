package com.kvs.basics.basics_app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Shared AES-256-GCM encrypted store backed by AndroidKeyStore so both
 * MainActivity and the AccessibilityService background evaluator read saved
 * personal facts from a single encrypted source without duplicating crypto code.
 */
object VaultCryptoStore {
    const val STORAGE_CHANNEL = "com.kvs.basics/storage"
    private const val KEY_ALIAS = "basics_vault_aes256"
    private const val ENCRYPTED_FILE_NAME = "basics_vault.enc"
    private const val LEGACY_PLAINTEXT_FILE_NAME = "basics_state_v1.json"

    fun registerChannel(messenger: BinaryMessenger, context: Context) {
        val appContext = context.applicationContext
        MethodChannel(messenger, STORAGE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "loadEncryptedState" -> {
                    try {
                        result.success(loadEncryptedJson(appContext))
                    } catch (e: Exception) {
                        result.error("STORAGE_READ_ERROR", e.message, null)
                    }
                }
                "saveEncryptedState" -> {
                    val json = call.argument<String>("json")
                    if (json == null) {
                        result.error("INVALID_ARG", "Missing json payload", null)
                    } else {
                        try {
                            saveEncryptedJson(appContext, json)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("STORAGE_WRITE_ERROR", e.message, null)
                        }
                    }
                }
                "deleteAllLocalData" -> {
                    try {
                        deleteAllVaultData(appContext)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("STORAGE_DELETE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getOrCreateKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = ks.getKey(KEY_ALIAS, null)
        if (existing is SecretKey) return existing

        val generator =
            KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }

    fun saveEncryptedJson(context: Context, json: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
        val iv = cipher.iv
        val ciphertext = cipher.doFinal(json.toByteArray(StandardCharsets.UTF_8))

        val outBytes = ByteArray(1 + iv.size + ciphertext.size)
        outBytes[0] = iv.size.toByte()
        System.arraycopy(iv, 0, outBytes, 1, iv.size)
        System.arraycopy(ciphertext, 0, outBytes, 1 + iv.size, ciphertext.size)

        val target = File(context.filesDir, ENCRYPTED_FILE_NAME)
        target.writeBytes(outBytes)

        val legacy = File(context.filesDir, LEGACY_PLAINTEXT_FILE_NAME)
        if (legacy.exists()) {
            legacy.delete()
        }
    }

    fun loadEncryptedJson(context: Context): String? {
        val target = File(context.filesDir, ENCRYPTED_FILE_NAME)
        if (!target.exists()) return null
        val raw = target.readBytes()
        if (raw.size < 14) return null
        val ivLen = raw[0].toInt() and 0xFF
        if (raw.size <= 1 + ivLen) return null
        val iv = raw.copyOfRange(1, 1 + ivLen)
        val ciphertext = raw.copyOfRange(1 + ivLen, raw.size)

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateKey(), GCMParameterSpec(128, iv))
        val plain = cipher.doFinal(ciphertext)
        return String(plain, StandardCharsets.UTF_8)
    }

    fun deleteAllVaultData(context: Context) {
        val encFile = File(context.filesDir, ENCRYPTED_FILE_NAME)
        if (encFile.exists()) encFile.delete()

        val legacyFile = File(context.filesDir, LEGACY_PLAINTEXT_FILE_NAME)
        if (legacyFile.exists()) legacyFile.delete()

        AccessibilityPrefsStore.clearAll(context)
        BasicsAccessibilityService.refreshIfRunning(context)
        ChipsetModelCatalog.deleteAllModelsAndPrefs(context)

        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (ks.containsAlias(KEY_ALIAS)) {
            ks.deleteEntry(KEY_ALIAS)
        }
    }
}
