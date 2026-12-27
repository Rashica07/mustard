package com.kiqa.mustard.core

import java.security.SecureRandom

/** The long code that opens a backup: 24 letters and digits, about 120 bits. No I, L, O or U, so it can be copied by hand. */
object RecoveryCode {
    private const val LETTERS = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
    fun make(random: () -> Int = SecureRandom().let { r -> { r.nextInt(256) } }): String = (0 until 24).map { LETTERS[random() and 31] }.joinToString("").chunked(4).joinToString("-")
    /** What a person typed, made exact. Null if it cannot be a code. */
    fun normalise(typed: String): String? {
        val s = typed.uppercase().replace('O', '0').replace('I', '1').replace('L', '1').filter { !it.isWhitespace() && it != '-' }
        return s.takeIf { it.length == 24 && it.all { c -> c in LETTERS } }
    }
}

object SearchWords {
    fun words(typed: String): List<String> = typed.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }
    /** The typed words as a search query: every word must appear, and the start of a word is enough. Null when there is nothing to look for. */
    fun query(typed: String): String? = words(typed).takeIf { it.isNotEmpty() }?.joinToString(" ") { "\"$it\"*" }
    /** The first line of a chat's title, short enough for a list. */
    fun title(message: String): String {
        val line = message.lines().firstOrNull { it.isNotEmpty() }?.trim() ?: ""
        if (line.codePointCount(0, line.length) <= 48) return line
        val cut = line.substring(0, line.offsetByCodePoints(0, 48))
        return (cut.lastIndexOf(' ').takeIf { it >= 0 }?.let { cut.substring(0, it) } ?: cut) + "…"
    }
}

/** A reply cut into the pieces the chat screen draws. */
object Markdown {
    private val heading = Regex("^#{1,6}\\s+(.*)$")
    private val bullet = Regex("^[-*+]\\s+(.*)$")
    private val numbered = Regex("^(\\d{1,3})[.)]\\s+(.*)$")

    fun blocks(text: String): List<Block> {
        val out = mutableListOf<Block>()
        val para = mutableListOf<String>()
        val list = mutableListOf<String>()
        var code: MutableList<String>? = null
        var language = ""
        fun flush() {
            if (para.isNotEmpty()) { out += Block("text", para.joinToString("\n")); para.clear() }
            if (list.isNotEmpty()) { out += Block("list", list.joinToString("\n")); list.clear() }
        }
        for (line in text.split("\n")) {
            val bare = line.trim()
            val open = code
            if (open != null) { if (bare.startsWith("```")) { out += Block("code", open.joinToString("\n"), language); code = null } else open += line }
            else if (bare.startsWith("```")) { flush(); code = mutableListOf(); language = bare.drop(3).trim() }
            else if (bare.isEmpty()) flush()
            else if (heading.matches(bare)) { flush(); out += Block("heading", heading.find(bare)!!.groupValues[1]) }
            else if (bullet.matches(bare)) { if (para.isNotEmpty()) flush(); list += bullet.find(bare)!!.groupValues[1] }
            else if (numbered.matches(bare)) { flush(); val g = numbered.find(bare)!!.groupValues; out += Block("number", g[2], g[1]) }
            else if (bare.startsWith(">")) { flush(); out += Block("quote", bare.dropWhile { it == '>' || it == ' ' }) }
            else { if (list.isNotEmpty()) flush(); para += line }
        }
        // A reply that is still arriving may have an open code block.
        code?.let { out += Block("code", it.joinToString("\n"), language) }
        flush()
        return out
    }
}

/** Splits one line of code into comments, values, keywords and the rest, for colouring. Good enough to read by, not a parser. */
object Highlight {
    @Suppress("EnumEntryName") enum class Kind { word, keyword, value, comment, mark }
    data class Piece(val text: String, val kind: Kind)

    private val keywords = ("and as async await break case catch class const continue def default defer do elif else enum except export false False final finally fn for from fun func function guard if impl import in init " +
        "interface let match mut new nil None not null object or package private pub public return self static struct super switch this throw throws true True try type use val var when where while with yield " +
        "SELECT FROM WHERE INSERT UPDATE DELETE CREATE TABLE JOIN ON AND OR NOT NULL INTO VALUES ORDER BY GROUP LIMIT").split(" ").toSet()

    private fun commentStarts(language: String) = when (language.lowercase()) {
        "py", "python", "rb", "ruby", "sh", "bash", "zsh", "shell", "yaml", "yml", "toml", "r" -> "#"
        "swift", "kotlin", "kt", "java", "js", "javascript", "ts", "typescript", "jsx", "tsx", "c", "cpp", "c++", "go", "rust", "rs", "cs", "csharp", "dart", "php", "scala" -> "//"
        "sql", "lua", "haskell" -> "--"
        else -> null
    }

    fun line(line: String, language: String): List<Piece> {
        val start = commentStarts(language)
        val out = mutableListOf<Piece>()
        val plain = StringBuilder()
        fun add(text: String, kind: Kind) { if (kind == Kind.mark && out.lastOrNull()?.kind == Kind.mark) out[out.lastIndex] = Piece(out.last().text + text, Kind.mark) else out += Piece(text, kind) }
        fun flush() {
            if (plain.isEmpty()) return
            val w = plain.toString(); plain.clear()
            add(w, if (w.first().isDigit()) Kind.value else if (w in keywords) Kind.keyword else Kind.word)
        }
        var i = 0
        while (i < line.length) {
            val c = line[i]
            if (start != null && line.startsWith(start, i)) { flush(); add(line.substring(i), Kind.comment); return out }
            if (c == '"' || c == '\'') {
                // An apostrophe inside a word, or a quote with no end on this line, is just a mark.
                var j = i + 1
                while (j < line.length && line[j] != c) j += if (line[j] == '\\') 2 else 1
                if (j < line.length) { flush(); add(line.substring(i, j + 1), Kind.value); i = j + 1; continue }
            }
            if (c.isLetterOrDigit() || c == '_' || (c == '.' && plain.firstOrNull()?.isDigit() == true)) plain.append(c) else { flush(); add(c.toString(), Kind.mark) }
            i++
        }
        flush()
        return out
    }
}
