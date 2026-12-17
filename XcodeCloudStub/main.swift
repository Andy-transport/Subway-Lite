import UIKit

// Placeholder product for Xcode Cloud only.
//
// The real Subway Lite app is assembled by ../build.sh (bare swiftc,
// hand-assembled bundle, Live Activity / WidgetIntents / Watch nested
// bundles). XcodeCloudStub/build-real-app.sh runs as a build phase,
// executes that unchanged pipeline, and replaces this placeholder
// .app in the build products directory with the real .app before
// Xcode archives it. This file exists solely so Xcode has a normal
// archivable iOS app target/scheme to discover; it is never shipped
// if the replacement phase succeeds (the phase fails the build
// otherwise).
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIViewController()
        window?.makeKeyAndVisible()
        return true
    }
}

UIApplicationMain(
    CommandLine.argc,
    CommandLine.unsafeArgv,
    nil,
    NSStringFromClass(AppDelegate.self)
)
