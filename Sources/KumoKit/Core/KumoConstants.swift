import Foundation

/// Identifiers shared by the app, the Network Extension and the XcodeGen project.
/// Change these together with `project.yml` if you release under your own team.
public enum KumoConstants {
    public static let appBundleIdentifier = "app.kumo.relay"
    public static let tunnelBundleIdentifier = "app.kumo.relay.PacketTunnel"
    public static let appGroupIdentifier = "group.app.kumo.relay"
    public static let commandPort: Int32 = 48_653
    public static let stateFileName = "kumo-state.json"
    public static let commandSecretFileName = "command-secret.txt"
    public static let commandSecretDefaultsKey = "kumo.command.secret"
    public static let engineVersion = SingBoxConfigBuilder.engineVersion
}
