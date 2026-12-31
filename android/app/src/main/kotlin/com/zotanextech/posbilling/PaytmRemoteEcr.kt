package com.zotanextech.posbilling

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Paytm machine connected to this phone over Bluetooth (through Paytm's BT Connect app, see
 * PaytmBluetoothEcr) – used only when Config.isPaytmOnlineConnect is true and
 * Config.isForPaytmDevice is false (see lib/helper/paytm_edc.dart).
 *
 *  channel "paytm_remote_ecr"
 *   • available                                                → true if BT Connect is installed
 *   • check                                                    → { transport: "Bluetooth" }
 *   • sale    { amountInPaise: Int, orderId, payMode: "CARD"|"QR"|"ALL" } → { responseData: Map }
 *   • status  { orderId }                                      → { responseData: Map }
 *
 * responseData uses the same keys the on-machine flow returns (status, payMode, txnId,
 * statusMessage …), so PaytmEdc._parse in Dart reads both the same way.
 * status is SUCCESS / FAILED / CANCELLED / NO_TXN / PENDING.
 *
 * Errors (PlatformException code): NO_MACHINE, NOT_CONNECTED, BUSY, INVALID_REQUEST.
 */
class PaytmRemoteEcr(context: Context) {

    private val mids = EcrMidStore(context)
    private val bluetooth = PaytmBluetoothEcr(context, mids)
    private var busy = false

    /** Which way each order was sent – its status is asked the same way. */
    private val sentVia = LinkedHashMap<String, EcrTransport>()

    private fun pick(): EcrTransport? = if (bluetooth.isAppInstalled()) bluetooth else null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(bluetooth.isAppInstalled())

                "check" -> {
                    val transport = pickOrFail(result) ?: return@setMethodCallHandler
                    if (!begin(result)) return@setMethodCallHandler
                    transport.check { error ->
                        busy = false
                        if (error != null) {
                            result.error(error.code, error.message, null)
                        } else {
                            result.success(mapOf("transport" to transport.label))
                        }
                    }
                }

                "sale" -> {
                    val amount = call.argument<Int>("amountInPaise") ?: 0
                    val orderId = call.argument<String>("orderId") ?: ""
                    val payMode = call.argument<String>("payMode")?.uppercase() ?: "ALL"
                    if (amount <= 0 || !Ecr.validId(orderId) || payMode !in PAY_MODES) {
                        result.error("INVALID_REQUEST", "Invalid amount, order id or payment mode", null)
                        return@setMethodCallHandler
                    }
                    val transport = pickOrFail(result) ?: return@setMethodCallHandler
                    if (!begin(result)) return@setMethodCallHandler
                    remember(orderId, transport)
                    transport.sale(amount, orderId, payMode) { data ->
                        busy = false
                        result.success(mapOf("responseData" to data))
                    }
                }

                "status" -> {
                    val orderId = call.argument<String>("orderId") ?: ""
                    if (!Ecr.validId(orderId)) {
                        result.error("INVALID_REQUEST", "Invalid order id", null)
                        return@setMethodCallHandler
                    }
                    val transport = sentVia[orderId] ?: pickOrFail(result) ?: return@setMethodCallHandler
                    if (!begin(result)) return@setMethodCallHandler
                    transport.status(orderId) { data ->
                        busy = false
                        result.success(mapOf("responseData" to data))
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun pickOrFail(result: MethodChannel.Result): EcrTransport? {
        val transport = pick()
        if (transport == null) {
            result.error(
                "NO_MACHINE",
                "Paytm BT Connect app is not installed on this phone. Install it and connect the Paytm machine.",
                null,
            )
        }
        return transport
    }

    /** One request at a time – the machine handles one transaction at a time anyway. */
    private fun begin(result: MethodChannel.Result): Boolean {
        if (busy) {
            result.error("BUSY", "Another request to the Paytm machine is in progress", null)
            return false
        }
        busy = true
        return true
    }

    private fun remember(orderId: String, transport: EcrTransport) {
        sentVia[orderId] = transport
        while (sentVia.size > 50) sentVia.remove(sentVia.keys.first())
    }

    companion object {
        const val CHANNEL = "paytm_remote_ecr"
        private val PAY_MODES = setOf("CARD", "QR", "ALL")
    }
}

// ------------------------------------------------------------------------------------------

/** A way to reach the Paytm machine from this phone. Every callback runs once, on the main thread. */
interface EcrTransport {
    val label: String
    fun check(done: (EcrError?) -> Unit)
    fun sale(amountInPaise: Int, orderId: String, payMode: String, done: (Map<String, String>) -> Unit)
    fun status(orderId: String, done: (Map<String, String>) -> Unit)
}

class EcrError(val code: String, val message: String)

/** The fields of a payment answer from the SDK. */
class EcrStatus(
    val statusCode: String?,
    val statusMessage: String?,
    val payMethod: String?,
    val txnId: String?,
    val rrn: String?,
    val authCode: String?,
    val cardNo: String?,
    val cardScheme: String?,
    val amount: String?,
    val txnDate: String?,
    val tid: String?,
    val vpa: String?,
)

/**
 * The machine's merchant id (MID). The machine knows its own MID, so a sale is sent without
 * one; every answer carries it, it is remembered on this phone and sent with later requests
 * (Paytm lists it as required for a status check).
 */
class EcrMidStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences("paytm_ecr", Context.MODE_PRIVATE)

    var value: String?
        get() = prefs.getString("merchant_id", null)?.takeIf { it.isNotBlank() }
        set(v) {
            if (!v.isNullOrBlank() && v != value) prefs.edit().putString("merchant_id", v).apply()
        }
}

object Ecr {
    private val main = Handler(Looper.getMainLooper())

    /** Wraps a callback so it runs once, on the main thread (the SDKs may answer on their own thread). */
    fun <T> once(block: (T) -> Unit): (T) -> Unit {
        val done = AtomicBoolean(false)
        return { value -> if (done.compareAndSet(false, true)) main.post { block(value) } }
    }

    fun post(block: () -> Unit) {
        main.post(block)
    }

    fun postDelayed(delayMs: Long, block: Runnable) {
        main.postDelayed(block, delayMs)
    }

    fun cancel(block: Runnable) {
        main.removeCallbacks(block)
    }

    fun validId(id: String) = id.isNotEmpty() && id.length <= 50 && id.all { it.isLetterOrDigit() }

    fun newRequestId() = System.nanoTime().toString()

    /** A final status-check answer → the map Dart reads. */
    fun fromStatus(orderId: String, s: EcrStatus): Map<String, String> = mapOf(
        "orderId" to orderId,
        "status" to when (s.statusCode) {
            "101" -> "SUCCESS" // PROCESS_TRANSACTION_SUCCESS
            "105" -> "CANCELLED" // PROCESS_TRANSACTION_CANCELLED
            "107" -> "FAILED" // PROCESS_TRANSACTION_FAILED
            "907" -> "NO_TXN" // TRANSACTION_DOESNT_EXIST
            else -> "PENDING" // 103 in progress, 109 pending …
        },
        "statusCode" to s.statusCode.orEmpty(),
        "statusMessage" to s.statusMessage.orEmpty(),
        "payMode" to s.payMethod.orEmpty(), // CREDIT_CARD, DEBIT_CARD, UPI …
        "txnId" to s.txnId.orEmpty(),
        "rrn" to s.rrn.orEmpty(),
        "authCode" to s.authCode.orEmpty(),
        "cardNo" to s.cardNo.orEmpty(),
        "cardScheme" to s.cardScheme.orEmpty(),
        "amount" to s.amount.orEmpty(),
        "txnDate" to s.txnDate.orEmpty(),
        "tid" to s.tid.orEmpty(),
        "vpa" to s.vpa.orEmpty(),
    )

    /**
     * A SaleResponse only comes back when the machine did NOT start the payment (duplicate
     * order id, no internet on the machine, terminal busy, bad params).
     */
    fun fromSaleNotStarted(orderId: String, statusCode: String?, statusMessage: String?): Map<String, String> = mapOf(
        "orderId" to orderId,
        "status" to if (statusCode == "001") "PENDING" else "FAILED",
        "statusCode" to statusCode.orEmpty(),
        "statusMessage" to statusMessage.orEmpty(),
    )

    /**
     * An SDK error. [mayHaveReachedMachine]: the request may have got to the machine, so the
     * payment could still go through – reported as PENDING so the cashier checks the status.
     */
    fun fromError(orderId: String, mayHaveReachedMachine: Boolean, message: String, errorType: String): Map<String, String> = mapOf(
        "orderId" to orderId,
        "status" to if (mayHaveReachedMachine) "PENDING" else "FAILED",
        "statusMessage" to message,
        "errorType" to errorType,
    )

    fun unexpected(orderId: String): Map<String, String> = mapOf(
        "orderId" to orderId,
        "status" to "PENDING",
        "statusMessage" to "Unexpected answer from the Paytm machine",
    )

    /** SDK error names after which the request may have reached the machine. */
    val MAYBE_SENT = setOf(
        "TIMEOUT", "GENERIC_ERROR", "INVALID_CHECKSUM_IN_RESPONSE",
        "BLE_IO_ERROR", "BLE_REQUEST_ABORTED",
    )
}
