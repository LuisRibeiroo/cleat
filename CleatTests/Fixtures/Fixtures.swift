/// Tool output as captured from Xcode 27.2 and the Android SDK, with identifiers made up.
enum Fixtures {
    static let simctl = """
    {
      "devicetypes": [],
      "runtimes": [
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-0", "name": "iOS 27.0", "version": "27.0", "isAvailable": true},
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4", "name": "iOS 27.2", "version": "27.2", "isAvailable": true,
         "supportedDeviceTypes": [{"identifier": "type.duo", "name": "iPhone Duo"}]}
      ],
      "devices": {
        "com.apple.CoreSimulator.SimRuntime.iOS-27-0": [
          {"udid": "AAAA", "name": "iPhone 17", "state": "Shutdown", "isAvailable": true},
          {"udid": "GONE", "name": "Old", "state": "Shutdown", "isAvailable": false}
        ],
        "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4": [
          {"udid": "BBBB", "name": "iPhone Duo", "state": "Booted", "isAvailable": true}
        ],
        "com.apple.CoreSimulator.SimRuntime.watchOS-12-0": [
          {"udid": "WWWW", "name": "Watch", "state": "Shutdown", "isAvailable": true}
        ]
      }
    }
    """

    static let devicectl = """
    {"result": {"devices": [
      {"identifier": "CORE-1", "properties": {
        "connection": {"state": "disconnected", "transportType": "localNetwork"},
        "hardware": {"reality": "physical", "platform": "iOS", "udid": "0000-PHONE", "marketingName": "iPhone 11"},
        "software": {"osVersionNumber": {"stringValue": "27.2.1"}},
        "state": {"name": "My iPhone"}}},
      {"identifier": "CORE-2",
        "connectionProperties": {"tunnelState": "unavailable", "transportType": "wired"},
        "deviceProperties": {"name": "Old iPad", "osVersionNumber": "26.1"},
        "hardwareProperties": {"reality": "physical", "platform": "iOS", "udid": "0000-PAD"}},
      {"identifier": "CORE-3", "properties": {
        "hardware": {"reality": "simulated", "platform": "iOS", "udid": "SIM"}}}
    ]}}
    """

    static let adbDevices = """
    * daemon not running; starting now at tcp:5037
    * daemon started successfully
    List of devices attached
    R5CT00000AA            device usb:1-1 product:beyond model:Galaxy_S23 device:dm1q transport_id:1
    192.168.1.20:37099     device product:beyond model:Galaxy_S23 device:dm1q transport_id:2
    emulator-5554          device product:sdk_gphone model:sdk_gphone64_arm64 transport_id:3
    ZZZ999                 unauthorized usb:1-2 transport_id:4

    """

    static let avdList = "INFO    | Storing crashdata in: /tmp\nPixel_10_Pro\nTablet_API_36\n"
    static let avdName = "Pixel_10_Pro\r\nOK\r\n"
}
