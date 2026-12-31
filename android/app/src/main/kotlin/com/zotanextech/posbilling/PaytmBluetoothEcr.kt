package com.zotanextech.posbilling

import android.content.Context
import com.paytm.ecr.bluetooth.sdk.IPayments
import com.paytm.ecr.bluetooth.sdk.ResponseListener
import com.paytm.ecr.bluetooth.sdk.constants.ErrorType
import com.paytm.ecr.bluetooth.sdk.model.Request
import com.paytm.ecr.bluetooth.sdk.model.Response
import com.paytm.ecr.bluetooth.sdk.model.request.ConnectionCheckRequest
import com.paytm.ecr.bluetooth.sdk.model.request.SaleRequest
import com.paytm.ecr.bluetooth.sdk.model.request.StatusCheckRequest
import com.paytm.ecr.bluetooth.sdk.model.response.BaseResponse
import com.paytm.ecr.bluetooth.sdk.model.response.SaleResponse
import com.paytm.ecr.bluetooth.sdk.model.response.StatusCheckResponse
import com.paytm.ecr.bluetooth.sdk.PaytmPayments as BtPayments
import com.paytm.ecr.bluetooth.sdk.model.Config as BtConfig

/**
 * Paytm machine over Bluetooth (Paytm Bluetooth ECR SDK). Needs Paytm's "BT Connect" app on
 * this phone, connected to the machine (pair both in Android Bluetooth settings, then
 * BT Connect → Connect New Device). Docs:
 * https://www.paytmpayments.com/docs/pos-bluetooth-integration-overview
 *
 * Used through PaytmRemoteEcr.
 */
class PaytmBluetoothEcr(context: Context, private val mid: EcrMidStore) : EcrTransport {

    override val label = "Bluetooth"

    private val appContext = context.applicationContext

    private val payments: IPayments by lazy {
        BtPayments.with(appContext).apply {
            init(
                BtConfig.Builder()
                    // the SDK keeps asking the machine until the payment is final, so doSale
                    // answers with the final StatusCheckResponse
                    .setStatusCheckOnSaleRequestEnabled(true)
                    .setSaleRequestTimeoutSeconds(SALE_TIMEOUT_SECONDS)
                    .build(),
            )
        }
    }

    /** BT Connect must be installed on this phone – it holds the Bluetooth link. */
    fun isAppInstalled(): Boolean = try {
        payments.isClientAppAvailable
    } catch (e: Exception) {
        false
    }

    override fun check(done: (EcrError?) -> Unit) {
        val answer = Ecr.once(done)
        try {
            payments.doConnectionCheck(
                Request.of(ConnectionCheckRequest.Builder().build(), Ecr.newRequestId()),
                listener { r ->
                    answer(if (r.status == Response.Status.ERROR) EcrError("NOT_CONNECTED", notConnected(r.error)) else null)
                },
            )
        } catch (e: Exception) {
            answer(EcrError("NOT_CONNECTED", e.message ?: notConnected(null)))
        }
    }

    override fun sale(amountInPaise: Int, orderId: String, payMode: String, done: (Map<String, String>) -> Unit) {
        val answer = Ecr.once(done)
        try {
            val sale = SaleRequest.Builder()
                .setMerchantId(mid.value)
                .setOrderId(orderId)
                .setAmount(amountInPaise.toString())
                .setPaymentMode(payMode)
                .build()
            payments.doSale(Request.of(sale, Ecr.newRequestId()), listener { r -> answer(toMap(r, orderId)) })
        } catch (e: Exception) {
            answer(Ecr.fromError(orderId, false, e.message ?: "Payment could not be sent", "EXCEPTION"))
        }
    }

    override fun status(orderId: String, done: (Map<String, String>) -> Unit) {
        val answer = Ecr.once(done)
        try {
            val check = StatusCheckRequest.Builder()
                .setMerchantId(mid.value)
                .setOrderId(orderId)
                .build()
            payments.doStatusCheck(Request.of(check, Ecr.newRequestId()), listener { r -> answer(toMap(r, orderId)) })
        } catch (e: Exception) {
            answer(Ecr.fromError(orderId, true, e.message ?: "Couldn't check the payment status", "EXCEPTION"))
        }
    }

    private fun listener(block: (Response<out BaseResponse>) -> Unit) = ResponseListener { r -> block(r) }

    private fun toMap(r: Response<out BaseResponse>, orderId: String): Map<String, String> {
        if (r.status == Response.Status.ERROR) {
            val error = r.error
            val message = when (error) {
                ErrorType.DEVICE_NOT_CONNECTED, ErrorType.SDK_NOT_INITIALIZED -> notConnected(error)
                ErrorType.BLE_REQUEST_IN_PROGRESS -> "The Paytm machine is busy with another request"
                else -> error?.msg ?: "No answer from the Paytm machine"
            }
            val name = error?.name ?: ""
            return Ecr.fromError(orderId, name in Ecr.MAYBE_SENT, message, name)
        }
        return when (val b = r.data) {
            is StatusCheckResponse -> {
                mid.value = b.merchantId
                Ecr.fromStatus(
                    orderId,
                    EcrStatus(
                        b.statusCode, b.statusMessage, b.payMethod, b.txnId, b.rrn, b.authCode,
                        b.cardNo, b.cardScheme, b.amount, b.txnDate, b.tid, b.virtualPaymentAddress,
                    ),
                )
            }
            is SaleResponse -> {
                mid.value = b.merchantId
                Ecr.fromSaleNotStarted(orderId, b.statusCode, b.statusMessage)
            }
            else -> Ecr.unexpected(orderId)
        }
    }

    private fun notConnected(error: ErrorType?): String = when (error) {
        ErrorType.DEVICE_NOT_CONNECTED, ErrorType.TIMEOUT, null ->
            "Paytm machine is not connected over Bluetooth. Open the BT Connect app and connect the machine."
        else -> error.msg ?: "Paytm machine is not connected"
    }

    companion object {
        /** How long doSale waits for the customer to finish paying on the machine. */
        private const val SALE_TIMEOUT_SECONDS = 180
    }
}
