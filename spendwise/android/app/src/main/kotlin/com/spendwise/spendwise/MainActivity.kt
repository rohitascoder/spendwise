package com.spendwise.spendwise

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.spendwise.sms_reader/messages"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSmsMessages" -> {
                    val limit = call.argument<Int>("limit") ?: 100
                    val offset = call.argument<Int>("offset") ?: 0
                    val messages = getSmsMessages(limit, offset)
                    result.success(messages)
                }
                "getBankSmsMessages" -> {
                    val limit = call.argument<Int>("limit") ?: 100
                    val offset = call.argument<Int>("offset") ?: 0
                    val messages = getBankSmsMessages(limit, offset)
                    result.success(messages)
                }
                "getRecentBankSms" -> {
                    // Get messages from last X days
                    val days = call.argument<Int>("days") ?: 30
                    val messages = getRecentBankSms(days)
                    result.success(messages)
                }
                "isDefaultSmsApp" -> {
                    val isDefault = isDefaultSmsApp()
                    result.success(isDefault)
                }
                "requestDefaultSmsApp" -> {
                    // Open SMS app settings
                    try {
                        val intent = Intent(Telephony.Sms.Intents.ACTION_CHANGE_DEFAULT)
                        intent.putExtra(Telephony.Sms.Intents.EXTRA_PACKAGE_NAME, packageName)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "hasSmsPermission" -> {
                    val hasPermission = hasSmsPermission()
                    result.success(hasPermission)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun isDefaultSmsApp(): Boolean {
        return try {
            val defaultSmsApp = Telephony.Sms.getDefaultSmsPackage(this)
            defaultSmsApp == packageName
        } catch (e: Exception) {
            false
        }
    }

    private fun hasSmsPermission(): Boolean {
        return try {
            val contentResolver: ContentResolver = contentResolver
            val cursor: Cursor? = contentResolver.query(
                Uri.parse("content://sms/inbox"),
                null,
                null,
                null,
                null
            )
            cursor?.close()
            true
        } catch (e: SecurityException) {
            false
        } catch (e: Exception) {
            false
        }
    }

    private fun getSmsMessages(limit: Int, offset: Int): List<Map<String, Any?>> {
        val messages = mutableListOf<Map<String, Any?>>()
        
        try {
            val contentResolver: ContentResolver = contentResolver
            
            val uri: Uri = Uri.parse("content://sms/inbox")
            val projection = arrayOf(
                "_id",
                "address",
                "body",
                "date",
                "date_sent",
                "read",
                "type"
            )
            
            val selection = "read = 0"
            val sortOrder = "date DESC LIMIT $limit OFFSET $offset"
            
            val cursor: Cursor? = contentResolver.query(
                uri,
                projection,
                selection,
                null,
                sortOrder
            )

            cursor?.use {
                val idIndex = it.getColumnIndex("_id")
                val addressIndex = it.getColumnIndex("address")
                val bodyIndex = it.getColumnIndex("body")
                val dateIndex = it.getColumnIndex("date")
                val dateSentIndex = it.getColumnIndex("date_sent")
                val readIndex = it.getColumnIndex("read")
                val typeIndex = it.getColumnIndex("type")

                while (it.moveToNext()) {
                    val message = mutableMapOf<String, Any?>()
                    
                    if (idIndex >= 0) message["id"] = it.getLong(idIndex)
                    if (addressIndex >= 0) message["address"] = it.getString(addressIndex)
                    if (bodyIndex >= 0) message["body"] = it.getString(bodyIndex)
                    if (dateIndex >= 0) message["date"] = it.getLong(dateIndex)
                    if (dateSentIndex >= 0) message["date_sent"] = it.getLong(dateSentIndex)
                    if (readIndex >= 0) message["read"] = it.getInt(readIndex)
                    if (typeIndex >= 0) message["type"] = it.getInt(typeIndex)
                    
                    messages.add(message)
                }
            }
        } catch (e: SecurityException) {
            e.printStackTrace()
        } catch (e: Exception) {
            e.printStackTrace()
        }
        
        return messages
    }

    private fun getRecentBankSms(days: Int): List<Map<String, Any?>> {
        val cutoffTime = System.currentTimeMillis() - (days * 24 * 60 * 60 * 1000L)
        
        val bankKeywords = listOf(
            "HDFC", "SBI", "ICICI", "Axis", "Kotak", "YES Bank", "PNB", 
            "BOB", "Canara", "Union Bank", "Bank of India", "IDBI",
            "GPAY", "GOOGLEPAY", "PHONEPE", "PAYTM", "BHIM", "AMAZONPAY",
            "debited", "credited", "withdrawn", "spent", "paid",
            "Rs.", "INR", "₹", "A/c", "account"
        )
        
        val messages = mutableListOf<Map<String, Any?>>()
        
        try {
            val contentResolver: ContentResolver = contentResolver
            
            val uri: Uri = Uri.parse("content://sms/inbox")
            val projection = arrayOf(
                "_id",
                "address",
                "body",
                "date",
                "date_sent",
                "read",
                "type"
            )
            
            val selection = "date > ?"
            val selectionArgs = arrayOf(cutoffTime.toString())
            val sortOrder = "date DESC"
            
            val cursor: Cursor? = contentResolver.query(
                uri,
                projection,
                selection,
                selectionArgs,
                sortOrder
            )

            cursor?.use {
                val idIndex = it.getColumnIndex("_id")
                val addressIndex = it.getColumnIndex("address")
                val bodyIndex = it.getColumnIndex("body")
                val dateIndex = it.getColumnIndex("date")
                val dateSentIndex = it.getColumnIndex("date_sent")
                val readIndex = it.getColumnIndex("read")
                val typeIndex = it.getColumnIndex("type")

                while (it.moveToNext()) {
                    val body = if (bodyIndex >= 0) it.getString(bodyIndex) ?: "" else ""
                    val address = if (addressIndex >= 0) it.getString(addressIndex) ?: "" else ""
                    
                    // Check if it's a bank/transaction SMS
                    val matchesKeyword = bankKeywords.any { keyword ->
                        address.contains(keyword, ignoreCase = true) || 
                        body.contains(keyword, ignoreCase = true)
                    }
                    
                    if (matchesKeyword && body.length > 20) {
                        val message = mutableMapOf<String, Any?>()
                        
                        if (idIndex >= 0) message["id"] = it.getLong(idIndex)
                        if (addressIndex >= 0) message["address"] = address
                        if (bodyIndex >= 0) message["body"] = body
                        if (dateIndex >= 0) message["date"] = it.getLong(dateIndex)
                        if (dateSentIndex >= 0) message["date_sent"] = it.getLong(dateSentIndex)
                        if (readIndex >= 0) message["read"] = it.getInt(readIndex)
                        if (typeIndex >= 0) message["type"] = it.getInt(typeIndex)
                        
                        messages.add(message)
                    }
                }
            }
        } catch (e: SecurityException) {
            e.printStackTrace()
        } catch (e: Exception) {
            e.printStackTrace()
        }
        
        return messages
    }

    private fun getBankSmsMessages(limit: Int, offset: Int): List<Map<String, Any?>> {
        val allMessages = getSmsMessages(limit * 3, offset)
        val filteredMessages = mutableListOf<Map<String, Any?>>()
        
        for (message in allMessages) {
            val address = message["address"] as? String ?: ""
            val body = message["body"] as? String ?: ""
            
            // Check if sender or body contains bank/UPI keywords
            val matchesKeyword = listOf(
                "HDFC", "SBI", "ICICI", "Axis", "Kotak", "YES Bank", "PNB", 
                "BOB", "Canara", "Union Bank", "Bank of India", "IDBI",
                "GPAY", "GOOGLEPAY", "PHONEPE", "PAYTM", "BHIM", "AMAZONPAY"
            ).any { keyword ->
                address.contains(keyword, ignoreCase = true) || 
                body.contains(keyword, ignoreCase = true)
            }
            
            // Also check for transaction-related keywords in the body
            val hasTransactionKeywords = listOf(
                "debited", "credited", "credited to", "debited from",
                "withdrawn", "withdrawal", "spent", "paid",
                "Rs.", "INR", "₹", "A/c", "Ac", "account",
                "UPI", "VPA", "NEFT", "IMPS", "RTGS"
            ).any { body.contains(it, ignoreCase = true) }
            
            if (matchesKeyword && hasTransactionKeywords) {
                filteredMessages.add(message)
            }
            
            if (filteredMessages.size >= limit) break
        }
        
        return filteredMessages
    }
}
