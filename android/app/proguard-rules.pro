# Paytm Bluetooth ECR SDK (Config.isPaytmOnlineConnect) – its request / response models are
# read and written with Gson, so their names and fields must survive shrinking.
-keep interface com.paytm.ecr.bluetooth.sdk.** { *; }
-keep class com.paytm.ecr.bluetooth.sdk.** { *; }
-keepattributes Signature, *Annotation*
