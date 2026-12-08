import AVFoundation
import ContactsUI
import CoreMotion
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SafeDriveNative") {
      SafeDriveNative.register(with: registrar)
    }
  }
}

/// iOS side of the SafeDrive platform channel.
///
/// iOS does NOT allow apps to send SMS or place calls without user action,
/// nor to keep the camera running in the background. Those methods report
/// "unavailable" and the Dart layer falls back to user-confirmed flows
/// (message composer / dialer). Untested on device: requires macOS + Xcode.
final class SafeDriveNative: NSObject, FlutterPlugin, FlutterStreamHandler, CNContactPickerDelegate {
  private var pendingPick: FlutterResult?
  private var player: AVAudioPlayer?
  private var vibrateTimer: Timer?
  private let motion = CMMotionActivityManager()
  private var sink: FlutterEventSink?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = SafeDriveNative()
    let channel = FlutterMethodChannel(name: "qa.safedrive/native", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: channel)
    let events = FlutterEventChannel(name: "qa.safedrive/activity", binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "capabilities":
      result(["hasTelephony": false, "canSendSms": false, "canCall": false])
    case "sendSms", "placeCall":
      result("unavailable")
    case "startAlarm":
      startAlarm(
        critical: args["critical"] as? Bool ?? false,
        volume: Float(args["volume"] as? Double ?? 0.9),
        stage: args["stage"] as? Int ?? 0,
        vibrate: args["vibrate"] as? Bool ?? true,
        sound: args["sound"] as? Bool ?? true)
      result(nil)
    case "stopAlarm":
      stopAlarm()
      result(nil)
    case "startForegroundService":
      result(false)  // no equivalent on iOS
    case "stopForegroundService", "setSessionActive":
      result(nil)
    case "setKeepScreenOn":
      UIApplication.shared.isIdleTimerDisabled = args["on"] as? Bool ?? false
      result(nil)
    case "deviceStatus":
      UIDevice.current.isBatteryMonitoringEnabled = true
      let level = UIDevice.current.batteryLevel
      let state = UIDevice.current.batteryState
      let thermal: Int
      switch ProcessInfo.processInfo.thermalState {
      case .nominal: thermal = 0
      case .fair: thermal = 1
      case .serious: thermal = 3
      case .critical: thermal = 4
      @unknown default: thermal = 0
      }
      result([
        "battery": level < 0 ? nil : Int(level * 100),
        "charging": state == .charging || state == .full,
        "thermal": thermal,
        "powerSave": ProcessInfo.processInfo.isLowPowerModeEnabled,
      ] as [String: Any?])
    case "setActivityRecognition":
      let enabled = args["enabled"] as? Bool ?? false
      if enabled {
        guard CMMotionActivityManager.isActivityAvailable() else { result(false); return }
        motion.startActivityUpdates(to: .main) { [weak self] a in
          guard let a = a else { return }
          let type: String
          if a.automotive { type = "vehicle" }
          else if a.cycling { type = "bicycle" }
          else if a.walking || a.running { type = "foot" }
          else if a.stationary { type = "still" }
          else { type = "unknown" }
          let conf: Int
          switch a.confidence {
          case .high: conf = 90
          case .medium: conf = 60
          default: conf = 30
          }
          self?.sink?(["type": type, "confidence": conf, "time": Int(Date().timeIntervalSince1970 * 1000)])
        }
      } else {
        motion.stopActivityUpdates()
      }
      result(true)
    case "consumeLaunchAction":
      result(nil)
    case "shareText":
      let text = String((args["text"] as? String ?? "").prefix(100_000))
      let vc = UIActivityViewController(activityItems: [text], applicationActivities: nil)
      UIApplication.shared.connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
        .first?.present(vc, animated: true)
      result(nil)
    case "pickContact":
      // System picker: no Contacts permission; only the chosen number is returned.
      guard pendingPick == nil,
            let root = UIApplication.shared.connectedScenes
              .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first
      else {
        result(["status": "unavailable"])
        return
      }
      pendingPick = result
      let picker = CNContactPickerViewController()
      picker.delegate = self
      picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
      picker.predicateForSelectionOfProperty = NSPredicate(format: "key == 'phoneNumbers'")
      root.present(picker, animated: true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
    let number = (contactProperty.value as? CNPhoneNumber)?.stringValue ?? ""
    let c = contactProperty.contact
    let name = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
    pendingPick?(["status": "ok", "name": String(name.prefix(60)), "phone": String(number.prefix(32))])
    pendingPick = nil
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    pendingPick?(["status": "cancelled"])
    pendingPick = nil
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  // MARK: - Alarm (generated tones, no audio assets)

  private func startAlarm(critical: Bool, volume: Float, stage: Int, vibrate: Bool, sound: Bool) {
    stopAlarm()
    if sound {
      try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
      try? AVAudioSession.sharedInstance().setActive(true)
      let wav = critical ? Self.siren(stage: stage) : Self.chime()
      player = try? AVAudioPlayer(data: wav)
      player?.numberOfLoops = -1
      player?.volume = max(0.05, min(1, volume))
      player?.play()
    }
    if vibrate {
      AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      vibrateTimer = Timer.scheduledTimer(withTimeInterval: critical ? 0.8 : 2.5, repeats: true) { _ in
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      }
    }
  }

  private func stopAlarm() {
    player?.stop()
    player = nil
    vibrateTimer?.invalidate()
    vibrateTimer = nil
  }

  private static let rate = 22050

  private static func tone(_ out: inout [Int16], from: Int, len: Int, freq: Double, amp: Double) {
    for i in 0..<len where from + i < out.count {
      let env = min(1.0, min(Double(i) / 220.0, Double(len - i) / 220.0))
      out[from + i] = Int16(sin(2 * Double.pi * freq * Double(i) / Double(rate)) * amp * env * 32767)
    }
  }

  private static func chime() -> Data {
    var out = [Int16](repeating: 0, count: Int(Double(rate) * 2.5))
    let n = Int(Double(rate) * 0.28)
    tone(&out, from: 0, len: n, freq: 784, amp: 0.55)
    tone(&out, from: n + 600, len: n, freq: 1046.5, amp: 0.55)
    return wav(out)
  }

  private static func siren(stage: Int) -> Data {
    let period = Int(Double(rate) * (0.5 - Double(min(stage, 3)) * 0.08))
    var out = [Int16](repeating: 0, count: period * 2)
    tone(&out, from: 0, len: period, freq: 960, amp: 0.95)
    tone(&out, from: period, len: period, freq: 1420, amp: 0.95)
    return wav(out)
  }

  private static func wav(_ pcm: [Int16]) -> Data {
    var d = Data()
    func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
    func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
    let bytes = UInt32(pcm.count * 2)
    d.append("RIFF".data(using: .ascii)!); u32(36 + bytes)
    d.append("WAVEfmt ".data(using: .ascii)!); u32(16); u16(1); u16(1)
    u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
    d.append("data".data(using: .ascii)!); u32(bytes)
    pcm.withUnsafeBufferPointer { d.append(Data(buffer: $0)) }
    return d
  }
}
