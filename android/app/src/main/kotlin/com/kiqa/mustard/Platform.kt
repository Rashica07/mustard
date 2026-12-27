package com.kiqa.mustard

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import com.kiqa.mustard.core.data.Opener
import com.kiqa.mustard.core.data.StoreError
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import net.zetetic.database.sqlcipher.driver.SQLCipherDriver

/** The encrypted SQLite, the same version the Mac uses. */
val sqlCipher: Opener by lazy {
    System.loadLibrary("sqlcipher")
    val open: Opener = { path, passphrase -> SQLCipherDriver(passphrase.toByteArray(), null, null).open(path) }
    open
}

/** Small secrets, encrypted with a key that never leaves the phone's keystore. They are not part of any backup. */
class Secrets(context: Context, private val name: String) {
    private val store = context.getSharedPreferences(name, Context.MODE_PRIVATE)
    private val alias = "mustard.$name"

    private fun key(): SecretKey {
        val keys = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (keys.getKey(alias, null) as SecretKey?)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            generateKey()
        }
    }

    operator fun get(what: String): String? {
        val bytes = store.getString(what, null)?.let { Base64.decode(it, Base64.NO_WRAP) } ?: return null
        return runCatching {
            val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12)) }
            String(c.doFinal(bytes, 12, bytes.size - 12))
        }.getOrNull()
    }

    operator fun set(what: String, value: String?) {
        if (value == null) { store.edit().remove(what).commit(); return }
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        check(store.edit().putString(what, Base64.encodeToString(c.iv + c.doFinal(value.toByteArray()), Base64.NO_WRAP)).commit()) { "not saved" }
    }

    /** A new key is only made when there is no database yet: a database without its key is left alone. */
    fun databaseKey(creating: Boolean): String = this["database-key"] ?: run {
        if (!creating) throw StoreError(StoreError.Kind.KeyMissing)
        ByteArray(32).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }.also { set("database-key", it) }
    }
}
