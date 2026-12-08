package com.hayseat.hayseat_shared

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Transporte Android del S40: Bluetooth clásico SPP/RFCOMM, igual que la app
 * oficial Haylou Sound (UUID 0000FD3D). Solo usa audífonos ya emparejados en
 * Ajustes, así que no escanea ni necesita ubicación: en Android 12+ basta con
 * BLUETOOTH_CONNECT ("Dispositivos cercanos").
 */
class HaySeatSharedPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private val SPP_S40: UUID = UUID.fromString("0000FD3D-0000-1000-8000-00805F9B34FB")
        private val SPP_GENERIC: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
        private const val PERMISSION_REQUEST = 4040
    }

    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private var activity: ActivityPluginBinding? = null
    private var pendingPermission: MethodChannel.Result? = null
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val writer = Executors.newSingleThreadExecutor()

    @Volatile private var socket: BluetoothSocket? = null
    @Volatile private var address: String? = null

    private val adapter: BluetoothAdapter?
        get() = (context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager?)?.adapter

    // Avisa cuando los audífonos se conectan o desconectan del teléfono, para
    // reconectar y reaplicar el EQ guardado sin que el usuario haga nada.
    private val aclReceiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, intent: Intent) {
            val dev: BluetoothDevice? = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
            } else {
                @Suppress("DEPRECATION") intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
            }
            val addr = dev?.address ?: return
            when (intent.action) {
                BluetoothDevice.ACTION_ACL_CONNECTED -> emit(mapOf("event" to "acl", "id" to addr))
                BluetoothDevice.ACTION_ACL_DISCONNECTED -> if (addr == address) closeSocket()
            }
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, "hayseat/spp")
        methods.setMethodCallHandler(this)
        events = EventChannel(binding.binaryMessenger, "hayseat/spp/events")
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, s: EventChannel.EventSink?) { sink = s }
            override fun onCancel(arguments: Any?) { sink = null }
        })
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_ACL_CONNECTED)
            addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            context.registerReceiver(aclReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            context.registerReceiver(aclReceiver, filter)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        try { context.unregisterReceiver(aclReceiver) } catch (_: Exception) {}
        closeSocket()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addRequestPermissionsResultListener(this)
    }
    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)
    override fun onDetachedFromActivity() {
        activity?.removeRequestPermissionsResultListener(this)
        activity = null
    }

    private fun hasPermission(): Boolean =
        Build.VERSION.SDK_INT < 31 ||
            context.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, results: IntArray): Boolean {
        if (code != PERMISSION_REQUEST) return false
        val ok = results.isNotEmpty() && results.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermission?.success(ok)
        pendingPermission = null
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ensurePermission" -> ensurePermission(result)
            "bonded" -> bonded(result)
            "connect" -> connect(call.argument<String>("id")!!, result)
            "write" -> write(call.arguments as ByteArray, result)
            "disconnect" -> { closeSocket(); result.success(null) }
            else -> result.notImplemented()
        }
    }

    private fun ensurePermission(result: MethodChannel.Result) {
        if (hasPermission()) return result.success(true)
        val act: Activity = activity?.activity ?: return result.success(false)
        if (pendingPermission != null) return result.success(false)
        pendingPermission = result
        act.requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), PERMISSION_REQUEST)
    }

    /** Audífonos emparejados en Ajustes; primero los que parecen Haylou. */
    @SuppressLint("MissingPermission")
    private fun bonded(result: MethodChannel.Result) {
        if (!hasPermission()) return result.error("permission", "Falta el permiso de Bluetooth", null)
        val all = adapter?.bondedDevices?.toList() ?: emptyList()
        fun looksHaylou(d: BluetoothDevice): Boolean {
            val n = (d.name ?: "").lowercase()
            return "haylou" in n || "s40" in n
        }
        val sorted = all.sortedByDescending { looksHaylou(it) }
        result.success(sorted.map {
            mapOf("id" to it.address, "name" to (it.name ?: it.address), "haylou" to looksHaylou(it))
        })
    }

    @SuppressLint("MissingPermission")
    private fun connect(id: String, result: MethodChannel.Result) {
        if (!hasPermission()) return result.error("permission", "Falta el permiso de Bluetooth", null)
        val a = adapter ?: return result.error("bluetooth", "Este teléfono no tiene Bluetooth", null)
        if (!a.isEnabled) return result.error("bluetooth", "El Bluetooth está apagado", null)
        io.execute {
            closeSocket(silent = true)
            val device = try { a.getRemoteDevice(id) } catch (e: IllegalArgumentException) { null }
            if (device == null) {
                main.post { result.error("connect", "Dirección no válida", null) }
                return@execute
            }
            var last: Exception? = null
            val attempts: List<() -> BluetoothSocket> = listOf(
                { device.createRfcommSocketToServiceRecord(SPP_S40) },
                { device.createInsecureRfcommSocketToServiceRecord(SPP_S40) },
                { device.createRfcommSocketToServiceRecord(SPP_GENERIC) },
            )
            for (make in attempts) {
                try {
                    val s = make()
                    s.connect()
                    socket = s
                    address = id
                    startReader(s)
                    main.post {
                        emit(mapOf("event" to "connected", "id" to id))
                        result.success(true)
                    }
                    return@execute
                } catch (e: Exception) {
                    last = e
                }
            }
            main.post { result.error("connect", "No se pudo abrir el canal SPP: ${last?.message}", null) }
        }
    }

    /** Reenvía las respuestas a Dart (p. ej. la batería); si el canal se cierra, avisa. */
    private fun startReader(s: BluetoothSocket) {
        Thread {
            val buf = ByteArray(256)
            try {
                val input = s.inputStream
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    if (n == 0) continue
                    val chunk = buf.copyOf(n)
                    main.post { emit(mapOf("event" to "data", "bytes" to chunk)) }
                }
            } catch (_: IOException) {
            }
            if (socket === s) closeSocket()
        }.apply { isDaemon = true; start() }
    }

    private fun write(bytes: ByteArray, result: MethodChannel.Result) {
        val s = socket ?: return result.error("write", "No conectado", null)
        writer.execute {
            try {
                s.outputStream.write(bytes)
                s.outputStream.flush()
                main.post { result.success(null) }
            } catch (e: IOException) {
                closeSocket()
                main.post { result.error("write", e.message, null) }
            }
        }
    }

    private fun closeSocket(silent: Boolean = false) {
        val s = socket ?: return
        socket = null
        try { s.close() } catch (_: IOException) {}
        if (!silent) main.post { emit(mapOf("event" to "disconnected", "id" to address)) }
    }

    private fun emit(e: Map<String, Any?>) {
        if (Looper.myLooper() == Looper.getMainLooper()) sink?.success(e) else main.post { sink?.success(e) }
    }
}
