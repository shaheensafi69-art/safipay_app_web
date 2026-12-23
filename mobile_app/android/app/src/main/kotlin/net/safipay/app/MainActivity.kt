package net.safipay.app

import android.net.Uri
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.credentials.CreatePublicKeyCredentialRequest
import androidx.credentials.CreatePublicKeyCredentialResponse
import androidx.credentials.CredentialManager
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetPublicKeyCredentialOption
import androidx.credentials.PublicKeyCredential
import androidx.credentials.exceptions.CreateCredentialCancellationException
import androidx.credentials.exceptions.CreateCredentialException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.lifecycle.lifecycleScope
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.launch
import java.io.File
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : FlutterFragmentActivity() {
    private val nfcChannelName = "net.safipay.app/nfc"
    private val ocrChannelName = "net.safipay.app/card_ocr"
    private val passkeyChannelName = "net.safipay.app/passkey"
    private var nfcAdapter: NfcAdapter? = null
    private var pendingResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val textRecognizer by lazy {
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nfcAdapter = NfcAdapter.getDefaultAdapter(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nfcChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAvailable" -> {
                        val available = nfcAdapter != null && nfcAdapter?.isEnabled == true
                        result.success(
                            mapOf(
                                "supported" to (nfcAdapter != null),
                                "enabled" to (nfcAdapter?.isEnabled == true),
                                "available" to available
                            )
                        )
                    }
                    "startCardScan" -> {
                        val adapter = nfcAdapter
                        if (adapter == null) {
                            result.error("UNAVAILABLE", "NFC hardware not available on this device.", null)
                            return@setMethodCallHandler
                        }
                        if (!adapter.isEnabled) {
                            result.error("DISABLED", "Please turn on NFC in your phone settings.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult?.error("CANCELLED", "Superseded by new scan", null)
                        pendingResult = result
                        val flags = NfcAdapter.FLAG_READER_NFC_A or
                            NfcAdapter.FLAG_READER_NFC_B or
                            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
                        val extras = Bundle().apply {
                            putInt(NfcAdapter.EXTRA_READER_PRESENCE_CHECK_DELAY, 300)
                        }
                        adapter.enableReaderMode(this, { tag -> handleTag(tag) }, flags, extras)
                    }
                    "stopCardScan" -> {
                        stopReader()
                        pendingResult?.error("CANCELLED", "Scan stopped.", null)
                        pendingResult = null
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ocrChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanCardImage" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing image path.", null)
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        if (!file.exists()) {
                            result.error("NOT_FOUND", "Image file not found.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val image = InputImage.fromFilePath(this, Uri.fromFile(file))
                            textRecognizer.process(image)
                                .addOnSuccessListener { visionText ->
                                    val parsed = parseCardOcrText(visionText.text)
                                    result.success(parsed)
                                }
                                .addOnFailureListener { e ->
                                    result.error("OCR_FAILED", e.message ?: "OCR failed", null)
                                }
                        } catch (e: Exception) {
                            result.error("OCR_ERROR", e.message ?: "Unable to process image", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, passkeyChannelName)
            .setMethodCallHandler { call, result ->
                val cm = CredentialManager.create(this)
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "createCredential" -> {
                        val requestJson = call.argument<String>("requestJson")
                        if (requestJson.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing passkey options JSON.", null)
                            return@setMethodCallHandler
                        }
                        lifecycleScope.launch {
                            try {
                                val req = CreatePublicKeyCredentialRequest(requestJson)
                                val resp = cm.createCredential(this@MainActivity, req)
                                    as CreatePublicKeyCredentialResponse
                                result.success(resp.registrationResponseJson)
                            } catch (_: CreateCredentialCancellationException) {
                                result.error("CANCELLED", "Passkey registration was cancelled.", null)
                            } catch (e: CreateCredentialException) {
                                result.error("CREATE_FAILED", e.message ?: "Passkey creation failed.", null)
                            } catch (e: Exception) {
                                result.error("PASSKEY_ERROR", e.message ?: "Passkey error.", null)
                            }
                        }
                    }
                    "getCredential" -> {
                        val requestJson = call.argument<String>("requestJson")
                        if (requestJson.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing passkey assertion JSON.", null)
                            return@setMethodCallHandler
                        }
                        lifecycleScope.launch {
                            try {
                                val option = GetPublicKeyCredentialOption(requestJson)
                                val req = GetCredentialRequest(listOf(option))
                                val resp = cm.getCredential(this@MainActivity, req)
                                val cred = resp.credential as PublicKeyCredential
                                result.success(cred.authenticationResponseJson)
                            } catch (_: GetCredentialCancellationException) {
                                result.error("CANCELLED", "Passkey sign-in was cancelled.", null)
                            } catch (e: GetCredentialException) {
                                result.error("GET_FAILED", e.message ?: "Passkey sign-in failed.", null)
                            } catch (e: Exception) {
                                result.error("PASSKEY_ERROR", e.message ?: "Passkey error.", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun parseCardOcrText(raw: String): Map<String, String> {
        val lines = raw.split('\n').map { it.trim() }.filter { it.isNotEmpty() }
        var detectedPan = ""
        var detectedExpiry = ""
        var detectedHolder = ""

        // 1) Look for Luhn-valid 13..19 digit card numbers per line or merged adjacent groups
        for (line in lines) {
            val cleaned = line
                .replace('O', '0')
                .replace('o', '0')
                .replace('l', '1')
                .replace('I', '1')
            val groups = Regex("\\d[\\d\\s\\-]{11,22}\\d").findAll(cleaned)
            for (m in groups) {
                val digits = m.value.filter { it.isDigit() }
                if (digits.length in 13..19 && passesLuhn(digits)) {
                    detectedPan = digits
                    break
                }
            }
            if (detectedPan.isNotEmpty()) break
        }
        // Fallback: merge all digits on lines that look like 4-digit card chunks
        if (detectedPan.isEmpty()) {
            val joined = lines.joinToString(" ")
                .replace('O', '0')
                .replace('o', '0')
                .replace('l', '1')
                .replace('I', '1')
            val fourGroups = Regex("(?:\\b\\d{4}\\b[\\s\\-]*){3,4}").findAll(joined)
            for (m in fourGroups) {
                val digits = m.value.filter { it.isDigit() }
                if (digits.length in 13..19 && passesLuhn(digits)) {
                    detectedPan = digits
                    break
                }
            }
        }

        // 2) Expiry date MM/YY or MM/YYYY
        val expRegex = Regex("\\b(0[1-9]|1[0-2])\\s*[/\\-]\\s*(\\d{2}|20\\d{2})\\b")
        for (line in lines) {
            val m = expRegex.find(line)
            if (m != null) {
                val mm = m.groupValues[1]
                val yyRaw = m.groupValues[2]
                val yy = if (yyRaw.length == 4) yyRaw.substring(2, 4) else yyRaw
                detectedExpiry = "$mm/$yy"
                break
            }
        }

        // 3) Cardholder name heuristic (uppercase alphabetic line with 2+ words, not bank/network words)
        val ignoreWords = setOf(
            "VISA", "MASTERCARD", "MAESTRO", "AMERICAN", "EXPRESS", "DISCOVER",
            "DEBIT", "CREDIT", "VALID", "THRU", "FROM", "EXPIRES", "CARD",
            "PLATINUM", "BUSINESS", "PREPAID", "WORLD", "BANK", "SAFIPAY"
        )
        for (line in lines) {
            val upper = line.uppercase(Locale.US)
            if (Regex("^[A-Z][A-Z\\s'.-]{4,32}$").matches(upper)) {
                val words = upper.split(Regex("\\s+")).filter { it.isNotEmpty() }
                if (words.size in 2..4 && words.none { ignoreWords.contains(it) }) {
                    detectedHolder = words.joinToString(" ")
                    break
                }
            }
        }

        return mapOf(
            "number" to detectedPan,
            "expiry" to detectedExpiry,
            "holder" to detectedHolder
        )
    }

    private fun passesLuhn(digits: String): Boolean {
        var sum = 0
        var alt = false
        for (i in digits.length - 1 downTo 0) {
            var n = digits[i] - '0'
            if (alt) {
                n *= 2
                if (n > 9) n -= 9
            }
            sum += n
            alt = !alt
        }
        return sum % 10 == 0
    }

    private fun stopReader() {
        try {
            nfcAdapter?.disableReaderMode(this)
        } catch (_: Exception) {
        }
    }

    private fun handleTag(tag: Tag) {
        val isoDep = IsoDep.get(tag)
        if (isoDep == null) {
            deliverError("UNSUPPORTED_CARD", "Hold a contactless Visa or Mastercard flat against the back.")
            return
        }
        try {
            isoDep.connect()
            isoDep.timeout = 4000

            // 1) Select PPSE (2PAY.SYS.DDF01)
            val ppse = "2PAY.SYS.DDF01".toByteArray(Charsets.US_ASCII)
            val selectPpse = byteArrayOf(0x00, 0xA4.toByte(), 0x04, 0x00, ppse.size.toByte()) + ppse + byteArrayOf(0x00)
            val ppseResp = transceiveWithLeRetry(isoDep, selectPpse)
            val aids = extractAllTagValues(ppseResp, 0x4F)

            val fallbackAids = listOf(
                hexToBytes("A0000000031010"),   // Visa Credit/Debit
                hexToBytes("A0000000032010"),   // Visa Electron
                hexToBytes("A0000000041010"),   // Mastercard
                hexToBytes("A0000000043060"),   // Maestro
                hexToBytes("A00000002501"),     // Amex
                hexToBytes("A0000001523010"),   // Discover
                hexToBytes("A000000333010101")  // UnionPay
            )
            val candidateAids = if (aids.isNotEmpty()) aids + fallbackAids else fallbackAids

            var foundNumber = ""
            var foundExpiry = ""
            var foundHolder = ""

            fun mergeParsed(parsed: Map<String, String>?) {
                if (parsed == null) return
                if (foundNumber.isEmpty() && !parsed["number"].isNullOrEmpty()) {
                    foundNumber = parsed["number"]!!
                }
                if (foundExpiry.isEmpty() && !parsed["expiry"].isNullOrEmpty()) {
                    foundExpiry = parsed["expiry"]!!
                }
                if (foundHolder.isEmpty() && !parsed["holder"].isNullOrEmpty()) {
                    foundHolder = parsed["holder"]!!
                }
            }

            for (aid in candidateAids) {
                val selectAid = byteArrayOf(0x00, 0xA4.toByte(), 0x04, 0x00, aid.size.toByte()) + aid + byteArrayOf(0x00)
                val fci = transceiveWithLeRetry(isoDep, selectAid)
                if (!isSuccessSw(fci)) continue

                mergeParsed(parseEmvBuffer(fci))
                if (foundNumber.isNotEmpty() && foundExpiry.isNotEmpty()) {
                    deliverSuccess(mapOf("number" to foundNumber, "expiry" to foundExpiry, "holder" to foundHolder))
                    isoDep.close()
                    return
                }

                // 2) Build GPO with PDOL (tag 9F38) from FCI if requested
                val pdolBytes = extractTagBytes(fci, 0x9F38)
                val pdolPayload = if (pdolBytes != null && pdolBytes.isNotEmpty()) {
                    buildPdolData(pdolBytes)
                } else {
                    ByteArray(0)
                }
                val gpoCmdData = byteArrayOf(0x83.toByte(), pdolPayload.size.toByte()) + pdolPayload
                val gpoApdu = byteArrayOf(
                    0x80.toByte(),
                    0xA8.toByte(),
                    0x00,
                    0x00,
                    gpoCmdData.size.toByte()
                ) + gpoCmdData + byteArrayOf(0x00)

                var gpoResp = transceiveWithLeRetry(isoDep, gpoApdu)
                if (!isSuccessSw(gpoResp) && pdolPayload.isNotEmpty()) {
                    // Retry with empty PDOL in case card rejects synthesized PDOL
                    val emptyGpo = byteArrayOf(0x80.toByte(), 0xA8.toByte(), 0x00, 0x00, 0x02, 0x83.toByte(), 0x00, 0x00)
                    gpoResp = transceiveWithLeRetry(isoDep, emptyGpo)
                }

                if (isSuccessSw(gpoResp)) {
                    mergeParsed(parseEmvBuffer(gpoResp))
                    if (foundNumber.isNotEmpty() && foundExpiry.isNotEmpty()) {
                        deliverSuccess(mapOf("number" to foundNumber, "expiry" to foundExpiry, "holder" to foundHolder))
                        isoDep.close()
                        return
                    }

                    // Extract AFL (tag 94 or inside format-1 tag 80 after 2-byte AIP)
                    val aflBytes = extractAflFromGpo(gpoResp)
                    if (aflBytes.isNotEmpty()) {
                        var idx = 0
                        while (idx + 3 < aflBytes.size) {
                            val sfi = (aflBytes[idx].toInt() and 0xFF) ushr 3
                            val firstRec = aflBytes[idx + 1].toInt() and 0xFF
                            val lastRec = aflBytes[idx + 2].toInt() and 0xFF
                            idx += 4
                            if (sfi in 1..30 && firstRec >= 1 && lastRec >= firstRec) {
                                val p2 = ((sfi shl 3) or 4).toByte()
                                for (rec in firstRec..lastRec.coerceAtMost(10)) {
                                    val readRec = byteArrayOf(0x00, 0xB2.toByte(), rec.toByte(), p2, 0x00)
                                    val recResp = transceiveWithLeRetry(isoDep, readRec)
                                    if (isSuccessSw(recResp)) {
                                        mergeParsed(parseEmvBuffer(recResp))
                                        if (foundNumber.isNotEmpty() && foundExpiry.isNotEmpty() && foundHolder.isNotEmpty()) {
                                            deliverSuccess(mapOf("number" to foundNumber, "expiry" to foundExpiry, "holder" to foundHolder))
                                            isoDep.close()
                                            return
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 3) Fallback SFI scan (SFI 1..6, records 1..5)
                if (foundNumber.isEmpty()) {
                    for (sfi in 1..6) {
                        val p2 = ((sfi shl 3) or 4).toByte()
                        for (rec in 1..5) {
                            val readRec = byteArrayOf(0x00, 0xB2.toByte(), rec.toByte(), p2, 0x00)
                            val recResp = transceiveWithLeRetry(isoDep, readRec)
                            if (isSuccessSw(recResp)) {
                                mergeParsed(parseEmvBuffer(recResp))
                                if (foundNumber.isNotEmpty() && foundExpiry.isNotEmpty()) {
                                    deliverSuccess(mapOf("number" to foundNumber, "expiry" to foundExpiry, "holder" to foundHolder))
                                    isoDep.close()
                                    return
                                }
                            }
                        }
                    }
                }

                if (foundNumber.isNotEmpty()) {
                    deliverSuccess(mapOf("number" to foundNumber, "expiry" to foundExpiry, "holder" to foundHolder))
                    isoDep.close()
                    return
                }
            }

            isoDep.close()
            deliverError("READ_FAILED", "Could not read contactless card data. Try typing or scanning your card.")
        } catch (_: Exception) {
            try {
                isoDep.close()
            } catch (_: Exception) {
            }
            deliverError("READ_ERROR", "Keep the card still against the back NFC antenna for 2 seconds.")
        }
    }

    private fun transceiveWithLeRetry(isoDep: IsoDep, apdu: ByteArray): ByteArray {
        val resp = isoDep.transceive(apdu)
        if (resp.size >= 2 && resp[resp.size - 2] == 0x6C.toByte()) {
            val corrected = apdu.copyOf()
            corrected[corrected.size - 1] = resp[resp.size - 1]
            return isoDep.transceive(corrected)
        }
        return resp
    }

    private fun buildPdolData(pdol: ByteArray): ByteArray {
        val out = mutableListOf<Byte>()
        val todayYyMmDd = SimpleDateFormat("yyMMdd", Locale.US).format(Date())
        val rand = ByteArray(4).also { SecureRandom().nextBytes(it) }
        var i = 0
        while (i < pdol.size) {
            val b = pdol[i].toInt() and 0xFF
            i++
            val tag = if ((b and 0x1F) == 0x1F && i < pdol.size) {
                val b2 = pdol[i].toInt() and 0xFF
                i++
                (b shl 8) or b2
            } else b
            if (i >= pdol.size) break
            val len = pdol[i].toInt() and 0xFF
            i++
            val chunk = when (tag) {
                0x9F66 -> hexToBytes("36000000") // Terminal Transaction Qualifiers (EMV + qVSDC)
                0x9F02 -> hexToBytes("000000000100") // Amount Authorized ($1.00)
                0x9F03 -> hexToBytes("000000000000") // Amount Other
                0x9F1A -> hexToBytes("0840") // Country USA (840)
                0x5F2A -> hexToBytes("0840") // Currency USD (840)
                0x95 -> ByteArray(5) // TVR
                0x9A -> hexToBytes(todayYyMmDd) // Transaction Date
                0x9C -> byteArrayOf(0x00) // Purchase
                0x9F37 -> rand // Unpredictable Number
                0x9F35 -> byteArrayOf(0x22) // Terminal Type
                else -> ByteArray(len)
            }
            for (k in 0 until len) {
                out.add(if (k < chunk.size) chunk[k] else 0x00)
            }
        }
        return out.toByteArray()
    }

    private fun extractAflFromGpo(gpoResp: ByteArray): ByteArray {
        val tag94 = extractTagBytes(gpoResp, 0x94)
        if (tag94 != null && tag94.isNotEmpty()) return tag94
        val tag80 = extractTagBytes(gpoResp, 0x80)
        if (tag80 != null && tag80.size > 2) {
            return tag80.copyOfRange(2, tag80.size)
        }
        return ByteArray(0)
    }

    private fun deliverSuccess(data: Map<String, String>) {
        mainHandler.post {
            stopReader()
            pendingResult?.success(data)
            pendingResult = null
        }
    }

    private fun deliverError(code: String, message: String) {
        mainHandler.post {
            stopReader()
            pendingResult?.error(code, message, null)
            pendingResult = null
        }
    }

    private fun isSuccessSw(resp: ByteArray): Boolean {
        return resp.size >= 2 && resp[resp.size - 2] == 0x90.toByte() && resp[resp.size - 1] == 0x00.toByte()
    }

    private fun parseEmvBuffer(buf: ByteArray): Map<String, String>? {
        val hex = bytesToHex(buf)
        var pan = ""
        var expiry = ""
        var holder = ""

        val holderBytes = extractTagBytes(buf, 0x5F20)
        if (holderBytes != null && holderBytes.isNotEmpty()) {
            val rawName = String(holderBytes, Charsets.US_ASCII)
                .replace('/', ' ')
                .replace(Regex("\\s+"), " ")
                .trim()
            if (rawName.length >= 2) holder = rawName
        }

        // Tag 57: Track 2 Equivalent Data (<PAN>D<YYMM>...)
        val track2 = extractTagHex(buf, 0x57)
        if (track2 != null && track2.contains('D')) {
            val parts = track2.split('D')
            val p = parts[0].filter { it.isDigit() }
            val expRaw = if (parts.size > 1 && parts[1].length >= 4) parts[1].substring(0, 4) else ""
            if (p.length in 13..19 && expRaw.length == 4) {
                pan = p
                val yy = expRaw.substring(0, 2)
                val mm = expRaw.substring(2, 4)
                expiry = "$mm/$yy"
            }
        }

        // Tag 5A: PAN + optional 5F24 Expiry (YYMMDD)
        if (pan.isEmpty()) {
            val pan5a = extractTagHex(buf, 0x5A)?.replace("F", "")?.filter { it.isDigit() }
            if (pan5a != null && pan5a.length in 13..19) {
                pan = pan5a
            }
        }
        if (expiry.isEmpty()) {
            val exp5f24 = extractTagHex(buf, 0x5F24)
            if (exp5f24 != null && exp5f24.length >= 4) {
                expiry = "${exp5f24.substring(2, 4)}/${exp5f24.substring(0, 2)}"
            } else {
                val idx5f24 = hex.indexOf("5F2403")
                if (idx5f24 >= 0 && hex.length >= idx5f24 + 12) {
                    val yymmdd = hex.substring(idx5f24 + 6, idx5f24 + 12)
                    expiry = "${yymmdd.substring(2, 4)}/${yymmdd.substring(0, 2)}"
                }
            }
        }

        if (pan.isEmpty() && expiry.isEmpty() && holder.isEmpty()) return null
        return mapOf("number" to pan, "expiry" to expiry, "holder" to holder)
    }

    private fun extractTagBytes(data: ByteArray, targetTag: Int): ByteArray? {
        var i = 0
        while (i < data.size - 2) {
            val b = data[i].toInt() and 0xFF
            i++
            if (b == 0x00 || b == 0xFF) continue
            val isConstructed = (b and 0x20) != 0
            val tag = if ((b and 0x1F) == 0x1F && i < data.size) {
                val b2 = data[i].toInt() and 0xFF
                i++
                (b shl 8) or b2
            } else b
            if (i >= data.size) break
            var len = data[i].toInt() and 0xFF
            i++
            if ((len and 0x80) != 0) {
                val numBytes = len and 0x7F
                len = 0
                for (j in 0 until numBytes) {
                    if (i < data.size) {
                        len = (len shl 8) or (data[i].toInt() and 0xFF)
                        i++
                    }
                }
            }
            if (i + len > data.size) break
            val valBytes = data.copyOfRange(i, i + len)
            if (tag == targetTag) return valBytes
            if (isConstructed) {
                extractTagBytes(valBytes, targetTag)?.let { return it }
            }
            i += len
        }
        return null
    }

    private fun extractTagHex(data: ByteArray, targetTag: Int): String? =
        extractTagBytes(data, targetTag)?.let { bytesToHex(it) }

    private fun extractAllTagValues(data: ByteArray, targetTag: Int): List<ByteArray> {
        val out = mutableListOf<ByteArray>()
        var i = 0
        while (i < data.size - 2) {
            val b = data[i].toInt() and 0xFF
            i++
            if (b == 0x00 || b == 0xFF) continue
            val isConstructed = (b and 0x20) != 0
            val tag = if ((b and 0x1F) == 0x1F && i < data.size) {
                val b2 = data[i].toInt() and 0xFF
                i++
                (b shl 8) or b2
            } else b
            if (i >= data.size) break
            var len = data[i].toInt() and 0xFF
            i++
            if ((len and 0x80) != 0) {
                val numBytes = len and 0x7F
                len = 0
                for (j in 0 until numBytes) {
                    if (i < data.size) {
                        len = (len shl 8) or (data[i].toInt() and 0xFF)
                        i++
                    }
                }
            }
            if (i + len > data.size) break
            val valBytes = data.copyOfRange(i, i + len)
            if (tag == targetTag) out.add(valBytes)
            if (isConstructed) out.addAll(extractAllTagValues(valBytes, targetTag))
            i += len
        }
        return out
    }

    private fun bytesToHex(bytes: ByteArray): String =
        bytes.joinToString("") { "%02X".format(it) }

    private fun hexToBytes(hex: String): ByteArray =
        ByteArray(hex.length / 2) { i ->
            hex.substring(i * 2, i * 2 + 2).toInt(16).toByte()
        }

    override fun onPause() {
        super.onPause()
        stopReader()
    }
}
