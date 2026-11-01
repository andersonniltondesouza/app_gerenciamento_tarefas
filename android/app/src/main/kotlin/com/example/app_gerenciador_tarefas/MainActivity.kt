package com.example.app_gerenciador_tarefas

import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "agenda/sistema")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ignorandoOtimizacaoBateria" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "pedirIgnorarOtimizacaoBateria" -> {
                        pedirIgnorarOtimizacaoBateria()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Em aparelhos Samsung, apps com bateria "Otimizada" podem ser colocados
    // para dormir e ter os alarmes atrasados ou descartados.
    @SuppressLint("BatteryLife")
    private fun pedirIgnorarOtimizacaoBateria() {
        val pedido = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:$packageName"))
        try {
            startActivity(pedido)
        } catch (e: Exception) {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }
}
