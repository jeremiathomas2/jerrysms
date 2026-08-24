package com.jeresms

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.provider.ContactsContract
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicInteger

class SmsPlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var context: Context
    private var smsReceiver: BroadcastReceiver? = null

    companion object {
        private const val SMS_SENT = "com.jeresms.SMS_SENT"
        private const val SMS_DELIVERED = "com.jeresms.SMS_DELIVERED"
        private val pendingRequestCode = AtomicInteger(1)
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        context = flutterPluginBinding.applicationContext
        methodChannel = MethodChannel(flutterPluginBinding.binaryMessenger, "com.jeresms/sms")
        methodChannel.setMethodCallHandler(this)

        eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "com.jeresms/sms_received")
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                registerSmsReceiver(events)
            }

            override fun onCancel(arguments: Any?) {
                unregisterSmsReceiver()
            }
        })
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getSimCards" -> getSimCards(result)
            "getContacts" -> getContacts(result)
            "sendSMS" -> {
                val phoneNumber = call.argument<String>("phoneNumber")
                val message = call.argument<String>("message")
                sendSMS(phoneNumber, message, result)
            }
            else -> result.notImplemented()
        }
    }

    /// Returns a list of maps (NOT a JSON string): [{slot, displayName,
    /// carrierName, number, isActive}]. Requires READ_PHONE_STATE to be granted;
    /// falls back to a single TelephonyManager-derived entry otherwise.
    private fun getSimCards(result: Result) {
        try {
            val sims = ArrayList<HashMap<String, Any>>()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1 &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.READ_PHONE_STATE) ==
                PackageManager.PERMISSION_GRANTED
            ) {
                val subscriptionManager =
                    context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as android.telephony.SubscriptionManager
                val subscriptions = subscriptionManager.activeSubscriptionInfoList ?: emptyList()
                for (subscription in subscriptions) {
                    sims.add(
                        hashMapOf(
                            "slot" to subscription.simSlotIndex,
                            "displayName" to (subscription.displayName?.toString() ?: ""),
                            "carrierName" to (subscription.carrierName?.toString() ?: ""),
                            "number" to (subscription.number ?: ""),
                            "isActive" to true
                        )
                    )
                }
            }

            if (sims.isEmpty()) {
                val telephonyManager =
                    context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
                sims.add(
                    hashMapOf(
                        "slot" to 0,
                        "displayName" to "SIM 1",
                        "carrierName" to (telephonyManager.simOperatorName ?: ""),
                        "number" to "",
                        "isActive" to true
                    )
                )
            }

            result.success(sims)
        } catch (e: Exception) {
            result.error("SIM_ERROR", e.message, null)
        }
    }

    /// Reads the device address book via ContactsContract. Requires
    /// READ_CONTACTS to be granted; returns [{name, phoneNumber}] entries,
    /// one per stored number.
    private fun getContacts(result: Result) {
        try {
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CONTACTS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                result.success(ArrayList<HashMap<String, String>>())
                return
            }
            val contacts = ArrayList<HashMap<String, String>>()
            val cursor = context.contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                arrayOf(
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER
                ),
                null, null,
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME + " COLLATE NOCASE ASC"
            )
            cursor?.use { c ->
                val nameIdx =
                    c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                val numIdx =
                    c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.NUMBER)
                while (c.moveToNext()) {
                    val name = c.getString(nameIdx)?.trim() ?: continue
                    val number = c.getString(numIdx)?.trim() ?: continue
                    if (name.isEmpty() || number.isEmpty()) continue
                    contacts.add(hashMapOf("name" to name, "phoneNumber" to number))
                }
            }
            result.success(contacts)
        } catch (e: Exception) {
            result.error("CONTACTS_ERROR", e.message, null)
        }
    }

    /// Sends a text message and resolves only once the platform SENT broadcast
    /// arrives — success maps to result.success(true), any failure code maps to
    /// result.error so the Dart side can mark the message failed.
    private fun sendSMS(phoneNumber: String?, message: String?, result: Result) {
        try {
            if (phoneNumber == null || message == null) {
                result.error("INVALID_ARGUMENTS", "Phone number and message are required", null)
                return
            }

            val smsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }

            val requestCode = pendingRequestCode.getAndIncrement()
            val sentIntent = PendingIntent.getBroadcast(
                context, requestCode, Intent(SMS_SENT),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT
            )
            val deliveredIntent = PendingIntent.getBroadcast(
                context, requestCode, Intent(SMS_DELIVERED),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT
            )

            var settled = false
            val sentReceiver = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context?, intent: Intent?) {
                    if (settled) return
                    settled = true
                    when (resultCode) {
                        Activity.RESULT_OK -> result.success(true)
                        else -> result.error("SMS_ERROR", "Send failed with result code $resultCode", null)
                    }
                    try {
                        ctx?.unregisterReceiver(this)
                    } catch (_: Exception) {
                    }
                }
            }
            context.registerReceiver(sentReceiver, IntentFilter(SMS_SENT))

            smsManager.sendTextMessage(phoneNumber, null, message, sentIntent, deliveredIntent)
        } catch (e: Exception) {
            result.error("SMS_ERROR", e.message, null)
        }
    }

    private fun registerSmsReceiver(events: EventChannel.EventSink?) {
        smsReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == "android.provider.Telephony.SMS_RECEIVED") {
                    val bundle = intent.extras
                    if (bundle != null) {
                        val pdus = bundle.get("pdus") as? Array<ByteArray> ?: return
                        for (pdu in pdus) {
                            val smsMessage = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                android.telephony.SmsMessage.createFromPdu(pdu, "3gpp")
                            } else {
                                @Suppress("DEPRECATION")
                                android.telephony.SmsMessage.createFromPdu(pdu)
                            }

                            val message = JSONObject()
                            message.put("phoneNumber", smsMessage.originatingAddress)
                            message.put("message", smsMessage.messageBody)
                            message.put("timestamp", smsMessage.timestampMillis)

                            events?.success(message.toString())
                        }
                    }
                }
            }
        }

        val intentFilter = IntentFilter("android.provider.Telephony.SMS_RECEIVED")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(smsReceiver, intentFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(smsReceiver, intentFilter)
        }
    }

    private fun unregisterSmsReceiver() {
        smsReceiver?.let {
            try {
                context.unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        smsReceiver = null
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        unregisterSmsReceiver()
    }
}
