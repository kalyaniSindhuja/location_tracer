import 'package:flutter/services.dart';


class BatteryService {


static const MethodChannel channel =
MethodChannel("battery_channel");



static Future<int> getBatteryPercentage() async {


try {


final int battery =
await channel.invokeMethod(
"getBattery"
);


return battery;


}
catch(e){

return 0;

}


}


}