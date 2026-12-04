package com.emplakey.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Resumo em áudio (spec 27): abre as configurações de voz para instalar o português.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.emplakey.app/voz")
            .setMethodCallHandler { call, result ->
                if (call.method != "abrirConfiguracoes") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val intencoes = listOf(
                    Intent("com.android.settings.TTS_SETTINGS"),
                    Intent(Settings.ACTION_SETTINGS),
                )
                for (intencao in intencoes) {
                    try {
                        startActivity(intencao.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                        return@setMethodCallHandler
                    } catch (_: ActivityNotFoundException) {
                    }
                }
                result.error("SEM_CONFIGURACOES", "Nenhuma tela de configurações encontrada", null)
            }
    }
}
