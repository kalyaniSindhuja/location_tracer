



package com.example.location_tracer

import android.content.Context
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel


class MainActivity : FlutterActivity() {


    private val CHANNEL = "battery_channel"


    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {

        super.configureFlutterEngine(flutterEngine)


        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->


            when(call.method) {


                "getBattery" -> {


                    val batteryManager =
                        getSystemService(
                            Context.BATTERY_SERVICE
                        ) as BatteryManager



                    val batteryLevel =
                        batteryManager.getIntProperty(
                            BatteryManager.BATTERY_PROPERTY_CAPACITY
                        )


                    result.success(batteryLevel)


                }


                else -> {

                    result.notImplemented()

                }


            }


        }


    }


}