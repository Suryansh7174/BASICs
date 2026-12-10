package com.kvs.basics.basics_app

import android.content.Context
import com.google.ai.edge.litertlm.OpenApiTool
import com.google.ai.edge.litertlm.ToolProvider
import com.google.ai.edge.litertlm.tool
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.abs
import kotlin.math.pow
import kotlin.math.sqrt

/**
 * Local deterministic OpenApiTools exposed to LiteRT-LM conversations so the
 * small on-device language model can execute exact arithmetic, unit conversion,
 * local date/time, and encrypted personal-fact lookups instead of hallucinating.
 */
class LocalToolRegistry(
    private val context: Context,
    private val onToolExecuted: (String) -> Unit,
) {
    fun buildToolProviders(): List<ToolProvider> = listOf(
        tool(MathAndUnitsTool()),
        tool(LocalDateTimeTool()),
        tool(SavedVaultLookupTool()),
    )

    private inner class MathAndUnitsTool : OpenApiTool {
        override fun getToolDescriptionJsonString(): String = """
            {
              "name": "evaluate_math_or_units",
              "description": "Compute exact arithmetic expressions (+, -, *, /, ^, %, sqrt) or convert explicit units (km, m, cm, mm, mi, ft, kg, g, mg, lb, L, mL, c, f, k, h, min, s, gb, mb, kb).",
              "parameters": {
                "type": "object",
                "properties": {
                  "expression": {
                    "type": "string",
                    "description": "Arithmetic expression or conversion like '25 * 4' or '15 km to m'."
                  }
                },
                "required": ["expression"]
              }
            }
        """.trimIndent()

        override fun execute(paramsJsonString: String): String {
            onToolExecuted("evaluate_math_or_units")
            val expr = try {
                JSONObject(paramsJsonString).optString("expression", "").trim()
            } catch (_: Exception) {
                paramsJsonString.trim()
            }
            if (expr.isEmpty()) {
                return JSONObject().put("error", "Empty expression").toString()
            }
            val unitAnswer = tryUnitConversion(expr)
            if (unitAnswer != null) {
                return JSONObject().put("result", unitAnswer).toString()
            }
            val mathVal = tryEvalArithmetic(expr)
            return if (mathVal != null && !mathVal.isNaN() && !mathVal.isInfinite()) {
                JSONObject().put("result", formatNumber(mathVal)).toString()
            } else {
                JSONObject().put("error", "Unsupported expression").toString()
            }
        }
    }

    private inner class LocalDateTimeTool : OpenApiTool {
        override fun getToolDescriptionJsonString(): String = """
            {
              "name": "get_local_datetime",
              "description": "Returns today's local calendar date, weekday, local time, and timezone from the phone clock.",
              "parameters": {
                "type": "object",
                "properties": {}
              }
            }
        """.trimIndent()

        override fun execute(paramsJsonString: String): String {
            onToolExecuted("get_local_datetime")
            val now = Date()
            val dateFmt = SimpleDateFormat("EEEE, d MMMM yyyy", Locale.US)
            val timeFmt = SimpleDateFormat("h:mm a", Locale.US)
            val tz = TimeZone.getDefault().id
            return JSONObject()
                .put("date", dateFmt.format(now))
                .put("time", timeFmt.format(now))
                .put("timezone", tz)
                .toString()
        }
    }

    private inner class SavedVaultLookupTool : OpenApiTool {
        override fun getToolDescriptionJsonString(): String = """
            {
              "name": "lookup_saved_personal_fact",
              "description": "Look up personal facts explicitly saved by the user on this device (such as name, birthday, city, allergies, or emergency contact).",
              "parameters": {
                "type": "object",
                "properties": {
                  "query": {
                    "type": "string",
                    "description": "Label or keyword such as 'name', 'city', or 'birthday'."
                  }
                },
                "required": ["query"]
              }
            }
        """.trimIndent()

        override fun execute(paramsJsonString: String): String {
            onToolExecuted("lookup_saved_personal_fact")
            val q = try {
                JSONObject(paramsJsonString).optString("query", "").lowercase().trim()
            } catch (_: Exception) {
                ""
            }
            val rawJson = try {
                VaultCryptoStore.loadEncryptedJson(context)
            } catch (_: Exception) {
                null
            }
            if (rawJson.isNullOrBlank()) {
                return JSONObject().put("found", false).toString()
            }
            return try {
                val root = JSONObject(rawJson)
                val facts: JSONArray = root.optJSONArray("personalFacts") ?: JSONArray()
                val matches = JSONArray()
                for (i in 0 until facts.length()) {
                    val item = facts.optJSONObject(i) ?: continue
                    val label = item.optString("label", "")
                    val value = item.optString("value", "")
                    if (label.isNotBlank() && value.isNotBlank() &&
                        (q.isEmpty() || label.lowercase().contains(q) || q.contains(label.lowercase()))
                    ) {
                        matches.put(JSONObject().put("label", label).put("value", value))
                    }
                }
                JSONObject()
                    .put("found", matches.length() > 0)
                    .put("matches", matches)
                    .toString()
            } catch (_: Exception) {
                JSONObject().put("found", false).toString()
            }
        }
    }

    private fun tryUnitConversion(input: String): String? {
        val m = Regex(
            """^\s*(?:convert\s+)?(-?\d+(?:\.\d+)?)\s*([a-zA-Z]+)\s+(?:to|in|into)\s+([a-zA-Z]+)\s*$""",
            RegexOption.IGNORE_CASE
        ).find(input) ?: return null
        val value = m.groupValues[1].toDoubleOrNull() ?: return null
        val from = normalizeUnit(m.groupValues[2].lowercase()) ?: return null
        val to = normalizeUnit(m.groupValues[3].lowercase()) ?: return null

        // Temperature special cases
        if (from == "c" && to == "f") return "${formatNumber(value * 9.0 / 5.0 + 32.0)} F"
        if (from == "f" && to == "c") return "${formatNumber((value - 32.0) * 5.0 / 9.0)} C"
        if (from == "c" && to == "k") return "${formatNumber(value + 273.15)} K"
        if (from == "k" && to == "c") return "${formatNumber(value - 273.15)} C"

        val lengthMeters = mapOf("mm" to 0.001, "cm" to 0.01, "m" to 1.0, "km" to 1000.0, "ft" to 0.3048, "mi" to 1609.344)
        val massGrams = mapOf("mg" to 0.001, "g" to 1.0, "kg" to 1000.0, "lb" to 453.59237)
        val volumeMl = mapOf("ml" to 1.0, "l" to 1000.0)
        val timeSecs = mapOf("s" to 1.0, "min" to 60.0, "h" to 3600.0)
        val dataBytes = mapOf("kb" to 1024.0, "mb" to 1024.0 * 1024.0, "gb" to 1024.0 * 1024.0 * 1024.0)

        for (table in listOf(lengthMeters, massGrams, volumeMl, timeSecs, dataBytes)) {
            val fFactor = table[from]
            val tFactor = table[to]
            if (fFactor != null && tFactor != null) {
                return "${formatNumber(value * fFactor / tFactor)} $to"
            }
        }
        return null
    }

    private fun normalizeUnit(u: String): String? = when (u) {
        "km", "kilometer", "kilometers", "kilometre", "kilometres" -> "km"
        "m", "meter", "meters", "metre", "metres" -> "m"
        "cm", "centimeter", "centimeters" -> "cm"
        "mm", "millimeter", "millimeters" -> "mm"
        "mi", "mile", "miles" -> "mi"
        "ft", "foot", "feet" -> "ft"
        "kg", "kilogram", "kilograms" -> "kg"
        "g", "gram", "grams" -> "g"
        "mg", "milligram", "milligrams" -> "mg"
        "lb", "lbs", "pound", "pounds" -> "lb"
        "l", "liter", "liters", "litre", "litres" -> "l"
        "ml", "milliliter", "milliliters", "millilitre", "millilitres" -> "ml"
        "c", "celsius" -> "c"
        "f", "fahrenheit" -> "f"
        "k", "kelvin" -> "k"
        "h", "hr", "hrs", "hour", "hours" -> "h"
        "min", "mins", "minute", "minutes" -> "min"
        "s", "sec", "secs", "second", "seconds" -> "s"
        "kb" -> "kb"
        "mb" -> "mb"
        "gb" -> "gb"
        else -> null
    }

    private fun tryEvalArithmetic(raw: String): Double? {
        val clean = raw
            .replace("×", "*")
            .replace("÷", "/")
            .replace(",", "")
            .replace(Regex("""\bmultiplied\s+by\b""", RegexOption.IGNORE_CASE), "*")
            .replace(Regex("""\btimes\b""", RegexOption.IGNORE_CASE), "*")
            .replace(Regex("""\bdivided\s+by\b""", RegexOption.IGNORE_CASE), "/")
            .replace(Regex("""\bplus\b""", RegexOption.IGNORE_CASE), "+")
            .replace(Regex("""\bminus\b""", RegexOption.IGNORE_CASE), "-")
            .trim()
        val pctOf = Regex("""^(-?\d+(?:\.\d+)?)%\s+of\s+(-?\d+(?:\.\d+)?)$""", RegexOption.IGNORE_CASE).find(clean)
        if (pctOf != null) {
            val pct = pctOf.groupValues[1].toDoubleOrNull() ?: return null
            val base = pctOf.groupValues[2].toDoubleOrNull() ?: return null
            return (pct / 100.0) * base
        }
        val parser = object {
            var pos = -1
            var ch = 0

            fun nextChar() {
                pos++
                ch = if (pos < clean.length) clean[pos].code else -1
            }

            fun eat(charToEat: Int): Boolean {
                while (ch == ' '.code) nextChar()
                if (ch == charToEat) {
                    nextChar()
                    return true
                }
                return false
            }

            fun parse(): Double {
                nextChar()
                val x = parseExpression()
                if (pos < clean.length) throw IllegalArgumentException("Unexpected char")
                return x
            }

            fun parseExpression(): Double {
                var x = parseTerm()
                while (true) {
                    when {
                        eat('+'.code) -> x += parseTerm()
                        eat('-'.code) -> x -= parseTerm()
                        else -> return x
                    }
                }
            }

            fun parseTerm(): Double {
                var x = parseFactor()
                while (true) {
                    when {
                        eat('*'.code) -> x *= parseFactor()
                        eat('/'.code) -> x /= parseFactor()
                        eat('%'.code) -> x %= parseFactor()
                        else -> return x
                    }
                }
            }

            fun parseFactor(): Double {
                if (eat('+'.code)) return parseFactor()
                if (eat('-'.code)) return -parseFactor()

                var x: Double
                val startPos = pos
                when {
                    eat('('.code) -> {
                        x = parseExpression()
                        if (!eat(')'.code)) throw IllegalArgumentException("Unmatched (")
                    }
                    (ch in '0'.code..'9'.code) || ch == '.'.code -> {
                        while ((ch in '0'.code..'9'.code) || ch == '.'.code) nextChar()
                        x = clean.substring(startPos, pos).toDouble()
                    }
                    ch in 'a'.code..'z'.code || ch in 'A'.code..'Z'.code -> {
                        while (ch in 'a'.code..'z'.code || ch in 'A'.code..'Z'.code) nextChar()
                        val func = clean.substring(startPos, pos).lowercase()
                        x = parseFactor()
                        x = when (func) {
                            "sqrt" -> sqrt(x)
                            "abs" -> abs(x)
                            else -> throw IllegalArgumentException("Unknown fn")
                        }
                    }
                    else -> throw IllegalArgumentException("Unexpected char")
                }

                if (eat('^'.code)) x = x.pow(parseFactor())
                return x
            }
        }
        return try {
            parser.parse()
        } catch (_: Exception) {
            null
        }
    }

    private fun formatNumber(n: Double): String {
        val rounded = kotlin.math.round(n)
        return if (abs(n - rounded) < 1e-9) {
            rounded.toLong().toString()
        } else {
            String.format(Locale.US, "%.6f", n).trimEnd('0').trimEnd('.')
        }
    }
}
