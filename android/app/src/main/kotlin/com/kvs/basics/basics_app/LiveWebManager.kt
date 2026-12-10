package com.kvs.basics.basics_app

import android.content.Context
import android.os.Handler
import android.os.Looper
import org.json.JSONArray
import org.json.JSONObject
import org.xmlpull.v1.XmlPullParser
import org.xmlpull.v1.XmlPullParserFactory
import java.io.StringReader
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Keyless live public web data fetcher (Open-Meteo, Google News Top RSS, BBC RSS,
 * ESPNCricinfo RSS, Coinbase, CoinGecko, Frankfurter FX, Yahoo Finance, Wikipedia REST/Extract).
 * Never calls external LLM APIs; returns verified snippets + sources for
 * local display or grounded on-device LiteRT-LM synthesis.
 */
class LiveWebManager(private val context: Context) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newFixedThreadPool(2)

    data class LiveSource(
        val title: String,
        val publisher: String,
        val url: String,
        val publishedAt: String,
    ) {
        fun toMap(): Map<String, Any?> = mapOf(
            "title" to title,
            "publisher" to publisher,
            "url" to url,
            "publishedAt" to publishedAt,
        )
    }

    fun lookupAsync(query: String, callback: (Map<String, Any?>) -> Unit) {
        executor.execute {
            val result = try {
                lookupSync(query.trim())
            } catch (t: Throwable) {
                mapOf(
                    "success" to false,
                    "error" to (t.message ?: "Live web lookup failed."),
                )
            }
            mainHandler.post { callback(result) }
        }
    }

    private fun lookupSync(query: String): Map<String, Any?> {
        if (query.isBlank()) {
            return mapOf("success" to false, "error" to "Empty query.")
        }
        val lower = query.lowercase(Locale.US)
        val nowStr = SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).format(Date())

        return when {
            isWeatherQuery(lower) -> fetchWeather(query, nowStr)
            isCricketOrScoreQuery(lower) -> fetchCricketAndSports(query, lower, nowStr)
            isMarketOrCurrencyQuery(lower) -> fetchMarketsAndRates(query, lower, nowStr)
            isNewsQuery(lower) -> fetchNews(query, nowStr)
            else -> fetchGeneralWeb(query, nowStr)
        }
    }

    private fun isWeatherQuery(lower: String): Boolean =
        Regex("""\b(weather|forecast|temperature|rain|raining|humidity|aqi|climate)\b""").containsMatchIn(lower)

    private fun isCricketOrScoreQuery(lower: String): Boolean =
        Regex("""\b(cricket|ipl|t20|odi|test match|wickets?|runs|cricinfo|live score|scores?|football|premier league|champions league|nba|f1|match result)\b""").containsMatchIn(lower)

    private fun isMarketOrCurrencyQuery(lower: String): Boolean =
        Regex("""\b(stock|share price|stocks|nifty|sensex|nasdaq|dow jones|s&p|aapl|tsla|nvda|msft|googl|apple stock|tesla stock|nvidia stock|bitcoin|btc|ethereum|eth|solana|crypto|gold price|silver price|exchange rate|forex|usd|inr|eur|gbp|jpy)\b""").containsMatchIn(lower)

    private fun isNewsQuery(lower: String): Boolean =
        Regex("""\b(news|headlines?|breaking|current affairs|latest updates?|top stories|happened today)\b""").containsMatchIn(lower)

    private fun fetchWeather(query: String, nowStr: String): Map<String, Any?> {
        var city = extractWeatherCity(query)
        var usedSavedCity = false
        if (city == null) {
            city = readSavedCityFromVault()
            if (city != null) usedSavedCity = true
        }
        val targetCity = city ?: "New Delhi"
        val geoUrl = "https://geocoding-api.open-meteo.com/v1/search?name=${urlEncode(targetCity)}&count=1&language=en&format=json"
        val geoJson = JSONObject(httpGet(geoUrl))
        val results = geoJson.optJSONArray("results")
        if (results == null || results.length() == 0) {
            return fetchGeneralWeb(query, nowStr)
        }
        val place = results.getJSONObject(0)
        val lat = place.getDouble("latitude")
        val lon = place.getDouble("longitude")
        val resolvedName = listOfNotNull(
            place.optString("name").takeIf { it.isNotBlank() },
            place.optString("admin1").takeIf { it.isNotBlank() },
            place.optString("country").takeIf { it.isNotBlank() },
        ).joinToString(", ")

        val wxUrl = "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon" +
            "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m" +
            "&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code" +
            "&timezone=auto&forecast_days=2"
        val wx = JSONObject(httpGet(wxUrl))
        val cur = wx.getJSONObject("current")
        val temp = cur.optDouble("temperature_2m")
        val feels = cur.optDouble("apparent_temperature")
        val hum = cur.optInt("relative_humidity_2m")
        val wind = cur.optDouble("wind_speed_10m")
        val codeDesc = describeWmoCode(cur.optInt("weather_code"))
        val daily = wx.optJSONObject("daily")
        val tmax = daily?.optJSONArray("temperature_2m_max")?.optDouble(0)
        val tmin = daily?.optJSONArray("temperature_2m_min")?.optDouble(0)
        val rainProb = daily?.optJSONArray("precipitation_probability_max")?.optInt(0)
        val tomorrowMax = daily?.optJSONArray("temperature_2m_max")?.optDouble(1)
        val tomorrowMin = daily?.optJSONArray("temperature_2m_min")?.optDouble(1)
        val tomorrowCode = daily?.optJSONArray("weather_code")?.optInt(1)?.let { describeWmoCode(it) }

        val facts = mutableListOf<String>()
        val cityNote = if (city == null && !usedSavedCity) " (specify any city like 'weather in Mumbai')" else ""
        facts += "Current conditions in $resolvedName$cityNote: $codeDesc, ${fmt1(temp)}°C (feels like ${fmt1(feels)}°C), humidity $hum%, wind ${fmt1(wind)} km/h."
        if (tmax != null && tmin != null && !tmax.isNaN() && !tmin.isNaN()) {
            val rainText = if (rainProb != null && rainProb >= 0) ", rain chance $rainProb%" else ""
            facts += "Today's range: low ${fmt1(tmin)}°C to high ${fmt1(tmax)}°C$rainText."
        }
        if (tomorrowMax != null && tomorrowMin != null && !tomorrowMax.isNaN() && !tomorrowMin.isNaN()) {
            facts += "Tomorrow's forecast: ${tomorrowCode ?: "Forecast"}, ${fmt1(tomorrowMin)}°C to ${fmt1(tomorrowMax)}°C."
        }

        return mapOf(
            "success" to true,
            "category" to "Live weather forecast",
            "summaryFacts" to facts,
            "sources" to listOf(
                LiveSource(
                    title = "Open-Meteo Weather — $resolvedName",
                    publisher = "Open-Meteo",
                    url = "https://open-meteo.com/",
                    publishedAt = nowStr,
                ).toMap()
            ),
            "fetchedAt" to nowStr,
        )
    }

    private fun fetchCricketAndSports(query: String, lower: String, nowStr: String): Map<String, Any?> {
        val facts = mutableListOf<String>()
        val sources = mutableListOf<Map<String, Any?>>()

        if (lower.contains("cricket") || lower.contains("ipl") || lower.contains("score") || lower.contains("match")) {
            try {
                val cricXml = httpGet("https://static.cricinfo.com/rss/livescores.xml")
                val matches = parseRssItems(cricXml, maxItems = 6)
                for (m in matches) {
                    facts += "Live score feed: ${m.title}"
                    if (sources.size < 3) {
                        sources += LiveSource(
                            title = m.title,
                            publisher = "ESPNCricinfo Live Scores",
                            url = m.link.ifBlank { "https://www.espncricinfo.com/" },
                            publishedAt = m.pubDate.ifBlank { nowStr },
                        ).toMap()
                    }
                }
            } catch (_: Exception) {
            }
        }

        try {
            val newsXml = httpGet("https://news.google.com/rss/search?q=${urlEncode(query)}&hl=en-IN&gl=IN&ceid=IN:en")
            val headlines = parseRssItems(newsXml, maxItems = 4)
            for (h in headlines) {
                facts += "Headline: ${h.title}"
                sources += LiveSource(
                    title = h.title,
                    publisher = h.source.ifBlank { "Google News RSS" },
                    url = h.link,
                    publishedAt = h.pubDate.ifBlank { nowStr },
                ).toMap()
            }
        } catch (_: Exception) {
        }

        if (facts.isEmpty()) return fetchGeneralWeb(query, nowStr)
        return mapOf(
            "success" to true,
            "category" to "Live cricket & sports",
            "summaryFacts" to facts.take(6),
            "sources" to sources.take(5),
            "fetchedAt" to nowStr,
        )
    }

    private fun fetchMarketsAndRates(query: String, lower: String, nowStr: String): Map<String, Any?> {
        val facts = mutableListOf<String>()
        val sources = mutableListOf<Map<String, Any?>>()

        // 1. Live FX conversion ("100 USD to INR" / "USD to INR")
        val fxRegex = Regex("""(\d+(?:\.\d+)?)?\s*\b(usd|inr|eur|gbp|jpy|aud|cad|sgd|chf)\b\s+(?:to|in|into|vs)\s+\b(usd|inr|eur|gbp|jpy|aud|cad|sgd|chf)\b""", RegexOption.IGNORE_CASE)
        val fxMatch = fxRegex.find(lower)
        if (fxMatch != null) {
            val amt = fxMatch.groupValues[1].toDoubleOrNull() ?: 1.0
            val from = fxMatch.groupValues[2].uppercase(Locale.US)
            val to = fxMatch.groupValues[3].uppercase(Locale.US)
            try {
                val fxJson = JSONObject(httpGet("https://api.frankfurter.app/latest?amount=$amt&from=$from&to=$to"))
                val rates = fxJson.getJSONObject("rates")
                val converted = rates.getDouble(to)
                val dateStr = fxJson.optString("date", nowStr)
                facts += "${fmtAmount(amt)} $from = ${String.format(Locale.US, "%.2f", converted)} $to (ECB reference date: $dateStr)."
                sources += LiveSource(
                    title = "$from/$to Reference Exchange Rate",
                    publisher = "Frankfurter / ECB",
                    url = "https://www.frankfurter.app/",
                    publishedAt = dateStr,
                ).toMap()
            } catch (_: Exception) {
            }
        }

        // 2. Crypto prices (CoinGecko -> Coinbase fallback)
        val cryptoMap = mapOf(
            "bitcoin" to ("BTC" to "bitcoin"),
            "btc" to ("BTC" to "bitcoin"),
            "ethereum" to ("ETH" to "ethereum"),
            "eth" to ("ETH" to "ethereum"),
            "solana" to ("SOL" to "solana"),
            "dogecoin" to ("DOGE" to "dogecoin"),
        )
        for ((kw, pair) in cryptoMap) {
            if (Regex("""\b$kw\b""").containsMatchIn(lower)) {
                val (ticker, cgId) = pair
                try {
                    val cg = JSONObject(httpGet("https://api.coingecko.com/api/v3/simple/price?ids=$cgId&vs_currencies=usd,inr&include_24hr_change=true"))
                    val obj = cg.optJSONObject(cgId)
                    if (obj != null) {
                        val usd = obj.optDouble("usd")
                        val inr = obj.optDouble("inr")
                        val chg = obj.optDouble("usd_24h_change")
                        val chgSign = if (chg >= 0) "+" else ""
                        facts += "$ticker live price: USD ${fmtMoney(usd)} (INR ${fmtMoney(inr)}), 24h change $chgSign${String.format(Locale.US, "%.2f", chg)}%."
                        sources += LiveSource(
                            title = "$ticker Live Price",
                            publisher = "CoinGecko",
                            url = "https://www.coingecko.com/en/coins/$cgId",
                            publishedAt = nowStr,
                        ).toMap()
                    }
                } catch (_: Exception) {
                    try {
                        val cb = JSONObject(httpGet("https://api.coinbase.com/v2/prices/$ticker-USD/spot"))
                        val amt = cb.getJSONObject("data").getString("amount")
                        facts += "$ticker spot price: USD $amt."
                        sources += LiveSource(
                            title = "$ticker-USD Spot Price",
                            publisher = "Coinbase",
                            url = "https://www.coinbase.com/",
                            publishedAt = nowStr,
                        ).toMap()
                    } catch (_: Exception) {
                    }
                }
                break
            }
        }

        // 3. Equities / Indices / Commodities via Yahoo Finance
        if (facts.isEmpty() || Regex("""\b(stock|share|nifty|sensex|nasdaq|dow|s&p|apple|aapl|tesla|tsla|nvidia|nvda|google|googl|microsoft|msft|reliance|tcs|infosys|gold)\b""").containsMatchIn(lower)) {
            val symbol = resolveYahooSymbol(query, lower)
            if (symbol != null) {
                try {
                    val yJson = JSONObject(httpGet("https://query1.finance.yahoo.com/v8/finance/chart/${urlEncode(symbol)}?interval=1d&range=2d"))
                    val meta = yJson.getJSONObject("chart").getJSONArray("result").getJSONObject(0).getJSONObject("meta")
                    val price = meta.optDouble("regularMarketPrice")
                    val currency = meta.optString("currency", "")
                    val shortName = meta.optString("shortName").ifBlank { meta.optString("longName", symbol) }
                    if (!price.isNaN() && price > 0.0) {
                        val pctOpt = if (meta.has("regularMarketChangePercent")) {
                            meta.optDouble("regularMarketChangePercent")
                        } else {
                            val prev = meta.optDouble("previousClose").let {
                                if (it.isNaN() || it <= 0.0) meta.optDouble("chartPreviousClose") else it
                            }
                            if (!prev.isNaN() && prev > 0.0) ((price - prev) / prev) * 100.0 else Double.NaN
                        }
                        val deltaStr = if (!pctOpt.isNaN()) {
                            val sign = if (pctOpt >= 0) "+" else ""
                            " ($sign${String.format(Locale.US, "%.2f", pctOpt)}% today)"
                        } else ""
                        facts += "$shortName ($symbol): ${fmtMoney(price)} $currency$deltaStr."
                        sources += LiveSource(
                            title = "$shortName ($symbol) Quote",
                            publisher = "Yahoo Finance",
                            url = "https://finance.yahoo.com/quote/${urlEncode(symbol)}",
                            publishedAt = nowStr,
                        ).toMap()
                    }
                } catch (_: Exception) {
                }
            }
        }

        if (facts.isEmpty()) return fetchNews(query, nowStr)
        return mapOf(
            "success" to true,
            "category" to "Live markets & rates",
            "summaryFacts" to facts,
            "sources" to sources,
            "fetchedAt" to nowStr,
        )
    }

    private fun fetchNews(query: String, nowStr: String): Map<String, Any?> {
        val cleanedTopic = query
            .replace(Regex("""\b(what is|whats|what's|what are|tell me|give me|show me|latest|breaking|today's|today|news|headlines|headline|top stories|updates)\b""", RegexOption.IGNORE_CASE), " ")
            .replace(Regex("""[?.!]"""), " ")
            .replace(Regex("""\s+"""), " ")
            .trim()
        val items = mutableListOf<RssItem>()
        if (cleanedTopic.length < 3) {
            // Top breaking headlines feed (prevents Google News search matching generic "news headlines" clickbait!)
            try {
                items += parseRssItems(httpGet("https://news.google.com/rss?hl=en-IN&gl=IN&ceid=IN:en"), maxItems = 4)
            } catch (_: Exception) {
            }
            try {
                items += parseRssItems(httpGet("https://feeds.bbci.co.uk/news/world/rss.xml"), maxItems = 2)
            } catch (_: Exception) {
            }
        } else {
            try {
                val rssUrl = "https://news.google.com/rss/search?q=${urlEncode(cleanedTopic)}&hl=en-IN&gl=IN&ceid=IN:en"
                items += parseRssItems(httpGet(rssUrl), maxItems = 5)
            } catch (_: Exception) {
            }
            if (items.isEmpty()) {
                try {
                    items += parseRssItems(httpGet("https://feeds.bbci.co.uk/news/world/rss.xml"), maxItems = 5)
                } catch (_: Exception) {
                }
            }
        }
        if (items.isEmpty()) return fetchGeneralWeb(query, nowStr)

        return mapOf(
            "success" to true,
            "category" to "Live news headlines",
            "summaryFacts" to items.take(5).map { "${it.title}${if (it.pubDate.isNotBlank()) " (${it.pubDate})" else ""}" },
            "sources" to items.take(5).map {
                LiveSource(
                    title = it.title,
                    publisher = it.source.ifBlank { "News RSS" },
                    url = it.link,
                    publishedAt = it.pubDate.ifBlank { nowStr },
                ).toMap()
            },
            "fetchedAt" to nowStr,
        )
    }

    private fun fetchGeneralWeb(query: String, nowStr: String): Map<String, Any?> {
        val facts = mutableListOf<String>()
        val sources = mutableListOf<Map<String, Any?>>()

        val wikiSearchTerm = extractWikipediaSearchQuery(query)
        try {
            val wikiUrl = "https://en.wikipedia.org/w/api.php?action=query&list=search&srsearch=${urlEncode(wikiSearchTerm)}&format=json&srlimit=2"
            val wikiJson = JSONObject(httpGet(wikiUrl))
            val arr = wikiJson.optJSONObject("query")?.optJSONArray("search") ?: JSONArray()
            if (arr.length() > 0) {
                val topTitle = arr.getJSONObject(0).optString("title")
                if (topTitle.isNotBlank()) {
                    // Fetch lead REST summary + Wikipedia extract so biographical dates, capitals, and core facts appear cleanly!
                    try {
                        val summaryJson = JSONObject(
                            httpGet("https://en.wikipedia.org/api/rest_v1/page/summary/${urlEncodePathSegment(topTitle.replace(' ', '_'))}")
                        )
                        val desc = summaryJson.optString("description").trim()
                        val extract = summaryJson.optString("extract").trim()
                        val pageUrl = summaryJson.optJSONObject("content_urls")?.optJSONObject("desktop")?.optString("page")
                            ?: "https://en.wikipedia.org/wiki/${urlEncodePathSegment(topTitle.replace(' ', '_'))}"
                        if (desc.isNotBlank()) {
                            facts += "Wikipedia ($topTitle — $desc): ${extract.take(650)}"
                        } else if (extract.isNotBlank()) {
                            facts += "Wikipedia ($topTitle): ${extract.take(650)}"
                        }
                        sources += LiveSource(
                            title = topTitle,
                            publisher = "Wikipedia",
                            url = pageUrl,
                            publishedAt = nowStr,
                        ).toMap()
                    } catch (_: Exception) {
                        for (i in 0 until arr.length()) {
                            val obj = arr.getJSONObject(i)
                            val title = obj.optString("title")
                            val snippet = stripHtml(obj.optString("snippet"))
                            if (title.isNotBlank() && snippet.isNotBlank()) {
                                facts += "Wikipedia ($title): $snippet"
                                sources += LiveSource(
                                    title = title,
                                    publisher = "Wikipedia",
                                    url = "https://en.wikipedia.org/wiki/${urlEncodePathSegment(title.replace(' ', '_'))}",
                                    publishedAt = nowStr,
                                ).toMap()
                            }
                        }
                    }
                }
            }
        } catch (_: Exception) {
        }

        if (facts.isEmpty()) {
            try {
                val rssXml = httpGet("https://news.google.com/rss/search?q=${urlEncode(query)}&hl=en-IN&gl=IN&ceid=IN:en")
                val news = parseRssItems(rssXml, maxItems = 3)
                for (n in news) {
                    facts += "Recent report: ${n.title}"
                    sources += LiveSource(
                        title = n.title,
                        publisher = n.source.ifBlank { "Google News RSS" },
                        url = n.link,
                        publishedAt = n.pubDate.ifBlank { nowStr },
                    ).toMap()
                }
            } catch (_: Exception) {
            }
        }

        if (facts.isEmpty()) {
            return mapOf(
                "success" to false,
                "error" to "No live web results found or device is offline.",
            )
        }
        return mapOf(
            "success" to true,
            "category" to "Live public web",
            "summaryFacts" to facts.take(4),
            "sources" to sources.take(4),
            "fetchedAt" to nowStr,
        )
    }

    private fun extractWikipediaSearchQuery(query: String): String {
        val stripped = query
            .replace(Regex("""^(?:who\s+(?:was|is)|when\s+was|where\s+was|what\s+is\s+the\s+(?:capital|population|currency|area|height|length|atomic\s+number)\s+of|who\s+(?:invented|discovered|wrote|founded)|tell\s+me\s+about)\s+""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""\b(born|founded|invented|discovered)\b\s*\??$""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""[?!.]"""), " ")
            .replace(Regex("""\s+"""), " ")
            .trim()
        return stripped.ifBlank { query }
    }

    private fun resolveYahooSymbol(query: String, lower: String): String? {
        val known = mapOf(
            "nifty" to "^NSEI",
            "sensex" to "^BSESN",
            "nasdaq" to "^IXIC",
            "dow" to "^DJI",
            "s&p" to "^GSPC",
            "gold" to "GC=F",
            "silver" to "SI=F",
            "apple" to "AAPL",
            "aapl" to "AAPL",
            "tesla" to "TSLA",
            "tsla" to "TSLA",
            "nvidia" to "NVDA",
            "nvda" to "NVDA",
            "microsoft" to "MSFT",
            "msft" to "MSFT",
            "google" to "GOOGL",
            "googl" to "GOOGL",
            "reliance" to "RELIANCE.NS",
            "tcs" to "TCS.NS",
            "infosys" to "INFY.NS",
        )
        for ((k, sym) in known) {
            if (Regex("""\b${Regex.escape(k)}\b""").containsMatchIn(lower)) return sym
        }
        val cleanSearch = query
            .replace(Regex("""\b(what is|current|live|today's|today|stock|share|price|of|the)\b""", RegexOption.IGNORE_CASE), " ")
            .trim()
        if (cleanSearch.length < 2) return null
        return try {
            val json = JSONObject(httpGet("https://query2.finance.yahoo.com/v1/finance/search?q=${urlEncode(cleanSearch)}&quotesCount=1&newsCount=0"))
            json.optJSONArray("quotes")?.optJSONObject(0)?.optString("symbol")?.takeIf { it.isNotBlank() }
        } catch (_: Exception) {
            null
        }
    }

    private fun extractWeatherCity(query: String): String? {
        val explicit = Regex("""\b(?:in|for|at|of)\s+([A-Za-z][A-Za-z\s.-]{1,35})(?:\s+(?:today|tomorrow|now|tonight|weather|forecast))?\s*\??$""", RegexOption.IGNORE_CASE).find(query)
        val candidate = explicit?.groupValues?.get(1)
            ?.replace(Regex("""\b(today|tomorrow|now|tonight|this week|right now)\b""", RegexOption.IGNORE_CASE), "")
            ?.trim()
        if (!candidate.isNullOrBlank() && candidate.length >= 2) return candidate
        return null
    }

    private fun readSavedCityFromVault(): String? {
        val raw = try {
            VaultCryptoStore.loadEncryptedJson(appContext)
        } catch (_: Exception) {
            null
        } ?: return null
        return try {
            val arr = JSONObject(raw).optJSONArray("personalFacts") ?: return null
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                if (obj.optString("label").equals("City", ignoreCase = true)) {
                    val v = obj.optString("value").trim()
                    if (v.isNotBlank()) return v
                }
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    private data class RssItem(val title: String, val link: String, val pubDate: String, val source: String)

    private fun parseRssItems(xml: String, maxItems: Int): List<RssItem> {
        val factory = XmlPullParserFactory.newInstance()
        val parser = factory.newPullParser()
        parser.setInput(StringReader(xml))
        val list = mutableListOf<RssItem>()
        var inItem = false
        var title = ""
        var link = ""
        var pubDate = ""
        var source = ""
        var tag = ""

        var event = parser.eventType
        while (event != XmlPullParser.END_DOCUMENT && list.size < maxItems) {
            when (event) {
                XmlPullParser.START_TAG -> {
                    tag = parser.name.lowercase(Locale.US)
                    if (tag == "item" || tag == "entry") {
                        inItem = true
                        title = ""
                        link = ""
                        pubDate = ""
                        source = ""
                    } else if (inItem && tag == "link") {
                        val href = parser.getAttributeValue(null, "href")
                        if (!href.isNullOrBlank()) link = href
                    }
                }
                XmlPullParser.TEXT -> {
                    if (inItem) {
                        val txt = parser.text ?: ""
                        when (tag) {
                            "title" -> title += txt
                            "link" -> if (link.isBlank()) link += txt
                            "pubdate", "updated" -> pubDate += txt
                            "source" -> source += txt
                        }
                    }
                }
                XmlPullParser.END_TAG -> {
                    val endTag = parser.name.lowercase(Locale.US)
                    if (endTag == "item" || endTag == "entry") {
                        inItem = false
                        val cleanTitle = stripHtml(title)
                        if (cleanTitle.isNotBlank()) {
                            list += RssItem(
                                title = cleanTitle,
                                link = link.trim(),
                                pubDate = pubDate.trim().take(22),
                                source = stripHtml(source),
                            )
                        }
                    }
                    tag = ""
                }
            }
            event = parser.next()
        }
        return list
    }

    private fun describeWmoCode(code: Int): String = when (code) {
        0 -> "Clear sky"
        1, 2 -> "Partly cloudy"
        3 -> "Overcast"
        45, 48 -> "Foggy"
        51, 53, 55 -> "Drizzle"
        61, 63, 65 -> "Rain"
        66, 67 -> "Freezing rain"
        71, 73, 75, 77 -> "Snow"
        80, 81, 82 -> "Rain showers"
        85, 86 -> "Snow showers"
        95, 96, 99 -> "Thunderstorm"
        else -> "Variable sky"
    }

    private fun httpGet(urlStr: String): String {
        val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
            connectTimeout = 8_000
            readTimeout = 10_000
            instanceFollowRedirects = true
            requestMethod = "GET"
            setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 BASICs/1.0")
        }
        return try {
            val code = conn.responseCode
            if (code !in 200..299) {
                throw IllegalStateException("HTTP $code")
            }
            conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    private fun stripHtml(raw: String): String =
        raw.replace(Regex("<[^>]+>"), "")
            .replace("&quot;", "\"")
            .replace("&amp;", "&")
            .replace("&lt;", "<")
            .replace("&gt;", ">")
            .replace("&#39;", "'")
            .replace("&apos;", "'")
            .replace("&ndash;", "-")
            .replace("&mdash;", "—")
            .replace(Regex("\\s+"), " ")
            .trim()

    private fun urlEncode(v: String): String = URLEncoder.encode(v, "UTF-8")
    private fun urlEncodePathSegment(v: String): String =
        URLEncoder.encode(v, "UTF-8").replace("+", "%20")
    private fun fmt1(v: Double): String = String.format(Locale.US, "%.1f", v)
    private fun fmtAmount(v: Double): String = if (v == v.toLong().toDouble()) v.toLong().toString() else fmt1(v)
    private fun fmtMoney(v: Double): String =
        if (v >= 100.0) String.format(Locale.US, "%,.2f", v) else String.format(Locale.US, "%.4f", v)
}
