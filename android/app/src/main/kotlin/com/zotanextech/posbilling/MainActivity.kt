package com.zotanextech.posbilling

import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import com.paytm.pos.app_invoke_sdk.PaytmPayments
import com.paytm.printgenerator.Alignment
import com.paytm.printgenerator.FontSize
import com.paytm.printgenerator.page.Page
import com.paytm.printgenerator.page.TextElement
import com.paytm.printgenerator.printer.PrintStatusCallBack
import com.paytm.printgenerator.printer.PrintStatusEnum
import com.paytm.printgenerator.printer.Printer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Paytm all-in-one (EDC) machine bridge – only called by the app when Config.isForPaytmDevice
 * is true (see lib/helper/paytm_edc.dart).
 *
 *  channel "paytm_edc"
 *   • sale    { amountInPaise: Int, orderId: String, payMode?: String } → { requestId, responseData: Map }
 *   • status  { orderId: String }                     → { requestId, responseData: Map }
 *   • printReceipt { lines: [ { left, right?, bold?, size?, align? } ] } → true
 *
 * Errors come back as PlatformException(code, message).
 */
class MainActivity : FlutterActivity(), PaytmPayments.IPaytmResult {

    private val channelName = "paytm_edc"
    private val mainHandler = Handler(Looper.getMainLooper())

    // One Paytm request at a time (the SDK itself refuses a second one).
    private var pendingResult: MethodChannel.Result? = null
    private var pendingRequestId: Int = -1

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // "app_security" → setSecure { secure: Boolean }: FLAG_SECURE on/off (no screenshots,
        // screen recording or recent-apps preview) – used by SecureScreen in Dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app_security")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    if (call.argument<Boolean>("secure") == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // Paytm machine connected to this phone over Bluetooth – Config.isPaytmOnlineConnect
        PaytmRemoteEcr(applicationContext).register(flutterEngine.dartExecutor.binaryMessenger)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sale" -> {
                        val amount = call.argument<Int>("amountInPaise") ?: 0
                        val orderId = call.argument<String>("orderId") ?: ""
                        if (amount <= 0 || !validOrderId(orderId)) {
                            result.error("INVALID_REQUEST", "Invalid amount or order id", null)
                            return@setMethodCallHandler
                        }
                        if (!begin(result)) return@setMethodCallHandler
                        // Optional: limits the Paytm payment screen to one option (Card / UPI)
                        val payMode = call.argument<String>("payMode")
                        pendingRequestId = if (payMode.isNullOrEmpty()) {
                            PaytmPayments.doPayment(
                                activity = this,
                                paytmResult = this,
                                amountInPaise = amount,
                                orderId = orderId,
                            )
                        } else {
                            PaytmPayments.doPayment(
                                activity = this,
                                paytmResult = this,
                                amountInPaise = amount,
                                orderId = orderId,
                                payMode = payMode,
                            )
                        }
                    }

                    "status" -> {
                        val orderId = call.argument<String>("orderId") ?: ""
                        if (!validOrderId(orderId)) {
                            result.error("INVALID_REQUEST", "Invalid order id", null)
                            return@setMethodCallHandler
                        }
                        if (!begin(result)) return@setMethodCallHandler
                        pendingRequestId = PaytmPayments.checkStatus(
                            activity = this,
                            paytmResult = this,
                            orderId = orderId,
                        )
                    }

                    "printReceipt" -> printReceipt(call.argument<List<Map<String, Any?>>>("lines"), result)

                    else -> result.notImplemented()
                }
            }
    }

    /** Claims the single pending slot; answers BUSY when a Paytm request is already running. */
    private fun begin(result: MethodChannel.Result): Boolean {
        if (pendingResult != null) {
            result.error("BUSY", "Another Paytm request is still running", null)
            return false
        }
        pendingResult = result
        return true
    }

    /** Hands the answer back once (the SDK may call back on any thread). */
    private fun finish(block: (MethodChannel.Result) -> Unit) {
        mainHandler.post {
            val r = pendingResult ?: return@post
            pendingResult = null
            pendingRequestId = -1
            block(r)
        }
    }

    // Paytm only accepts letters and digits in an order id.
    private fun validOrderId(orderId: String) =
        orderId.isNotEmpty() && orderId.length <= 50 && orderId.matches(Regex("[a-zA-Z0-9]+"))

    override fun onResult(requestId: Int, responseData: Map<String, String>) {
        finish { it.success(mapOf("requestId" to requestId.toString(), "responseData" to responseData)) }
    }

    override fun onError(requestId: Int, errorMsg: String) {
        finish { it.error("PAYTM_ERROR", errorMsg, requestId.toString()) }
    }

    /** Prints the receipt lines on the machine's built-in printer. */
    private fun printReceipt(lines: List<Map<String, Any?>>?, result: MethodChannel.Result) {
        if (lines.isNullOrEmpty()) {
            result.error("INVALID_REQUEST", "Nothing to print", null)
            return
        }
        var answered = false
        fun answer(block: () -> Unit) = mainHandler.post {
            if (!answered) {
                answered = true
                block()
            }
        }
        try {
            val page = Page()
            for (l in lines) {
                val left = l["left"]?.toString() ?: ""
                val right = l["right"]?.toString()
                val bold = l["bold"] == true
                val size = when (l["size"]?.toString()) {
                    "big" -> FontSize.FONT_BIG
                    "small" -> FontSize.FONT_SMALL
                    else -> FontSize.FONT_NORMAL
                }
                val align = when (l["align"]?.toString()) {
                    "center" -> Alignment.CENTER
                    "right" -> Alignment.RIGHT
                    else -> Alignment.LEFT
                }
                val line = page.addLine()
                if (right.isNullOrEmpty()) {
                    line.addElement(TextElement(bold, false, size, left, null, align, 0, 1))
                } else {
                    line.addElement(TextElement(bold, false, size, left, null, Alignment.LEFT, 0, 1))
                        .addElement(TextElement(bold, false, size, right, null, Alignment.RIGHT, 0, 1))
                }
            }
            val printId = System.currentTimeMillis().toString()
            with(Printer.Companion) {
                print(page, printId, this@MainActivity, object : PrintStatusCallBack {
                    override fun onSuccess(id: String) {
                        answer { result.success(true) }
                    }

                    override fun onPrintStarted(id: String) {}

                    override fun onFailure(id: String, status: PrintStatusEnum) {
                        answer { result.error("PRINT_${status.code}", status.message, null) }
                    }
                })
            }
        } catch (e: Exception) {
            answer { result.error("PRINT_FAILED", e.message ?: "Printing failed", null) }
        }
    }
}
