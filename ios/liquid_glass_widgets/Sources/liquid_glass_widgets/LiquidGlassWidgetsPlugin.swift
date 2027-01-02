import Flutter
import UIKit

/// Bridges iOS system state that Flutter does not yet forward to Dart:
///
/// 1. **Reserved regions & vertical bar edge (`liquid_glass_widgets/reserved_regions`):**
///    Reports `UIView.reservedRegions(kind:)` (`.occlusion` and `.division`)
///    and `UITraitCollection.verticalBarEdge` on iOS 27.1+ (iPhone Duo status
///    cluster, camera cutouts, and half-folded display hinge —
///    `flutter/flutter#193025`).
/// 2. **Reduce Transparency (`liquid_glass_widgets/accessibility`):**
///    Reports `UIAccessibility.isReduceTransparencyEnabled` and pushes live
///    updates on `UIAccessibility.reduceTransparencyStatusDidChangeNotification`
///    (`flutter/flutter#190318`).
public final class LiquidGlassWidgetsPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private let accessibilityChannel: FlutterMethodChannel
  private weak var registrar: FlutterPluginRegistrar?
  private var observer: OcclusionObserver?
  private var reduceTransparencyObserver: ReduceTransparencyObserver?

  private init(
    channel: FlutterMethodChannel,
    accessibilityChannel: FlutterMethodChannel,
    registrar: FlutterPluginRegistrar
  ) {
    self.channel = channel
    self.accessibilityChannel = accessibilityChannel
    self.registrar = registrar
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "liquid_glass_widgets/reserved_regions",
      binaryMessenger: registrar.messenger())
    let accessibilityChannel = FlutterMethodChannel(
      name: "liquid_glass_widgets/accessibility",
      binaryMessenger: registrar.messenger())
    let instance = LiquidGlassWidgetsPlugin(
      channel: channel,
      accessibilityChannel: accessibilityChannel,
      registrar: registrar)
    registrar.addMethodCallDelegate(instance, channel: channel)
    accessibilityChannel.setMethodCallHandler { [weak instance] call, result in
      instance?.handleAccessibility(call, result: result)
    }
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    channel.setMethodCallHandler(nil)
    accessibilityChannel.setMethodCallHandler(nil)
    observer?.removeFromSuperview()
    observer = nil
    reduceTransparencyObserver = nil
  }

  private func handleAccessibility(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    switch call.method {
    case "observe":
      result(observeReduceTransparency())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func observeReduceTransparency() -> Bool {
    if let existing = reduceTransparencyObserver {
      return existing.currentValue()
    }
    let observer = ReduceTransparencyObserver { [weak self] enabled in
      self?.accessibilityChannel.invokeMethod("didChange", arguments: enabled)
    }
    self.reduceTransparencyObserver = observer
    return observer.isEnabled
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "observe":
      result(observe())
    case "verticalBarEdge":
      result(observer?.edge)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Starts reporting the Flutter view's reserved regions, and returns them.
  private func observe() -> [[Double]] {
    guard let view = registrar?.viewController?.view else { return [] }
    if let observer, observer.superview === view { return observer.regions }
    observer?.removeFromSuperview()
    let observer = OcclusionObserver(
      onChange: { [weak self] regions in
        self?.channel.invokeMethod("didChange", arguments: regions)
      },
      onEdgeChange: { [weak self] edge in
        self?.channel.invokeMethod("didChangeVerticalBarEdge", arguments: edge)
      })
    view.addSubview(observer)
    self.observer = observer
    return observer.regions
  }
}

/// A hidden view that reports its superview's reserved regions, as
/// `[left, top, right, bottom, kind]` in points, and the vertical bar edge, as
/// `"leading"`, `"trailing"` or nil, whenever they change.
private final class OcclusionObserver: UIView {
  private let onChange: ([[Double]]) -> Void
  private let onEdgeChange: (String?) -> Void
  private(set) var regions: [[Double]] = []
  private(set) var edge: String?

  init(
    onChange: @escaping ([[Double]]) -> Void,
    onEdgeChange: @escaping (String?) -> Void
  ) {
    self.onChange = onChange
    self.onEdgeChange = onEdgeChange
    super.init(frame: .zero)
    // UIKit says nothing when the regions change; they are re-read on layout,
    // when the view joins a window, and whenever the app comes to the front,
    // since a Dynamic Island that appeared while the app was away moves no
    // layout of its own.
    NotificationCenter.default.addObserver(
      self, selector: #selector(refresh),
      name: UIApplication.didBecomeActiveNotification, object: nil)
    isHidden = true
    isUserInteractionEnabled = false
    autoresizingMask = [.flexibleWidth, .flexibleHeight]
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func didMoveToSuperview() {
    super.didMoveToSuperview()
    frame = superview?.bounds ?? .zero
    regions = read()
    edge = readEdge()
    #if canImport(UIKit, _version: 9127.0.85)
    if #available(iOS 27.1, *) {
      registerForTraitChanges(UITraitCollection.systemTraitsAffectingVerticalBarEdge) {
        (self: OcclusionObserver, _: UITraitCollection) in
        let edge = self.readEdge()
        guard edge != self.edge else { return }
        self.edge = edge
        self.onEdgeChange(edge)
      }
    }
    #endif
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    refresh()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    refresh()
  }

  @objc private func refresh() {
    let regions = read()
    guard regions != self.regions else { return }
    self.regions = regions
    onChange(regions)
  }

  private func readEdge() -> String? {
    #if canImport(UIKit, _version: 9127.0.85)
    if #available(iOS 27.1, *) {
      switch traitCollection.verticalBarEdge {
      case .leading: return "leading"
      case .trailing: return "trailing"
      default: return nil
      }
    }
    #endif
    return nil
  }

  private func read() -> [[Double]] {
    // The iOS 27.1 SDK's UIKit, the first with reserved regions; the package
    // still has to build against older SDKs.
    #if canImport(UIKit, _version: 9127.0.85)
    if #available(iOS 27.1, *), let superview {
      // `[left, top, right, bottom, kind]`: 0 for an occlusion region, 1 for
      // the division a half-folded display asks content to split around. The
      // division's margins reach to the fold, where native content measures
      // each side to, so it is sent without them, as Android sends a fold.
      func rects(_ kind: UIView.ReservedRegion.Kind, _ code: Double) -> [[Double]] {
        superview.reservedRegions(kind: kind).map { region in
          let frame = kind == .division ? region.frame.inset(by: region.margins) : region.frame
          return [frame.minX, frame.minY, frame.maxX, frame.maxY].map(Double.init) + [code]
        }
      }
      return rects(.occlusion, 0) + rects(.division, 1)
    }
    #endif
    return []
  }
}

/// Observes `UIAccessibility.isReduceTransparencyEnabled` and notifies Dart on
/// live system toggles or foreground transitions.
private final class ReduceTransparencyObserver: NSObject {
  private let onChange: (Bool) -> Void
  private(set) var isEnabled: Bool

  init(onChange: @escaping (Bool) -> Void) {
    self.onChange = onChange
    self.isEnabled = UIAccessibility.isReduceTransparencyEnabled
    super.init()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(refresh),
      name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      object: nil)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(refresh),
      name: UIApplication.didBecomeActiveNotification,
      object: nil)
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  func currentValue() -> Bool {
    isEnabled = UIAccessibility.isReduceTransparencyEnabled
    return isEnabled
  }

  @objc private func refresh() {
    let update = { [weak self] in
      guard let self else { return }
      let current = UIAccessibility.isReduceTransparencyEnabled
      guard current != self.isEnabled else { return }
      self.isEnabled = current
      self.onChange(current)
    }
    if Thread.isMainThread {
      update()
    } else {
      DispatchQueue.main.async(execute: update)
    }
  }
}
