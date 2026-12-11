package qa.safedrive.safedrive_ai

/**
 * Splits an SMS body into parts without asking the telephony stack.
 *
 * Why: on some phones SmsManager.divideMessage() throws a SecurityException
 * for long (multi-part) texts, because Android checks the SIM's EMS support
 * through a call that needs READ_PHONE_STATE. Short texts never take that
 * path, so a short test SMS works while the long Arabic emergency message
 * with a map link fails. Splitting ourselves avoids adding a permission.
 *
 * Limits are the standard multi-part sizes (with the concatenation header):
 * 153 GSM-7 characters, or 67 UTF-16 units for anything else (e.g. Arabic).
 * A surrogate pair (emoji) is never cut in half.
 */
object SmsParts {
    private const val GSM_SINGLE = 160
    private const val GSM_MULTI = 153
    private const val UCS2_SINGLE = 70
    private const val UCS2_MULTI = 67

    // GSM 03.38 basic character set (no escape/extension characters).
    private const val GSM_BASIC =
        "@£\$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !\"#¤%&'()*+,-./0123456789:;<=>?" +
            "¡ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§¿abcdefghijklmnopqrstuvwxyzäöñüà"

    fun isGsm7(text: String): Boolean = text.all { GSM_BASIC.indexOf(it) >= 0 }

    fun split(text: String): ArrayList<String> {
        val gsm = isGsm7(text)
        val single = if (gsm) GSM_SINGLE else UCS2_SINGLE
        if (text.length <= single) return arrayListOf(text)
        val limit = if (gsm) GSM_MULTI else UCS2_MULTI
        val parts = ArrayList<String>()
        var i = 0
        while (i < text.length) {
            var end = minOf(i + limit, text.length)
            if (end < text.length && Character.isHighSurrogate(text[end - 1])) end -= 1
            parts.add(text.substring(i, end))
            i = end
        }
        return parts
    }
}
