import CloudKit
import CoreData
import UIKit

/// How the vault on this phone is shared.
enum ShareState: Equatable {
    /// Only on this phone so far.
    case notShared
    /// This phone set it up and invited the partner. `joined` is whether the
    /// partner has accepted yet.
    case owner(joined: Bool)
    /// The partner's vault, opened from their invite.
    case participant
}

/// Inviting the partner and joining their vault over iCloud.
protocol VaultSharing: AnyObject {
    func shareState() -> ShareState
    /// The share to show in Apple's sharing sheet: the existing one, or a new
    /// one made from the vault.
    func prepareShare() async throws -> (CKShare, CKContainer)
    /// Opens an invite tapped in Messages or Mail.
    func accept(_ metadata: CKShare.Metadata) async throws
    /// The sharing sheet changed the share (added someone, changed access).
    func shareDidChange(_ share: CKShare)
    /// The sharing sheet stopped sharing (owner) or left the vault (partner).
    func shareDidStop(_ share: CKShare)
}

extension CoreDataPersistence: VaultSharing {
    private var cloud: NSPersistentCloudKitContainer? { container as? NSPersistentCloudKitContainer }

    private func share(for vault: NSManagedObject) -> CKShare? {
        guard let cloud, !vault.objectID.isTemporaryID else { return nil }
        return (try? cloud.fetchShares(matching: [vault.objectID]))?[vault.objectID]
    }

    func shareState() -> ShareState {
        guard let vault = activeVault() else { return .notShared }
        if let sharedStore, vault.objectID.persistentStore == sharedStore { return .participant }
        guard let share = share(for: vault) else { return .notShared }
        let joined = share.participants.contains { $0.role != .owner && $0.acceptanceStatus == .accepted }
        return .owner(joined: joined)
    }

    func prepareShare() async throws -> (CKShare, CKContainer) {
        guard let cloud else { throw CKError(.notAuthenticated) }
        // Without an account, CloudKit waits indefinitely instead of failing.
        let ckContainer = CKContainer(identifier: Self.cloudKitContainerID)
        guard try await ckContainer.accountStatus() == .available else { throw CKError(.notAuthenticated) }
        let vault = activeVault() ?? makeVault()
        if context.hasChanges { try context.save() }
        if let existing = share(for: vault) { return (existing, ckContainer) }

        let (_, share, shareContainer) = try await cloud.share([vault], to: nil)
        share[CKShare.SystemFieldKey.title] = "Our Vault" as CKRecordValue
        share[CKShare.SystemFieldKey.shareType] = "com.bilalmemon.vault" as CKRecordValue
        return (share, shareContainer)
    }

    func accept(_ metadata: CKShare.Metadata) async throws {
        guard let cloud, let sharedStore else { throw CKError(.notAuthenticated) }
        guard try await CKContainer(identifier: Self.cloudKitContainerID).accountStatus() == .available else {
            throw CKError(.notAuthenticated)
        }
        _ = try await cloud.acceptShareInvitations(from: [metadata], into: sharedStore)
    }

    func shareDidChange(_ share: CKShare) {
        guard let cloud else { return }
        let store = shareState() == .participant ? sharedStore ?? privateStore : privateStore
        cloud.persistUpdatedShare(share, in: store) { _, _ in }
    }

    func shareDidStop(_ share: CKShare) {
        // The partner left: drop the copy of the owner's vault from this phone.
        // (When the owner stops sharing, their vault simply stays theirs.)
        guard let cloud, let sharedStore, shareState() == .participant else { return }
        cloud.purgeObjectsAndRecordsInZone(with: share.recordID.zoneID, in: sharedStore) { _, _ in }
    }
}

// MARK: - Apple's sharing sheet

/// Presents `UICloudSharingController` over whatever is on screen. It is a
/// UIKit sheet with no SwiftUI equivalent for an existing CKShare.
@MainActor
enum SharingSheet {
    private static var delegate: Delegate?

    static func present(share: CKShare, container: CKContainer, sharing: VaultSharing,
                        onChange: @escaping () -> Void) {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        let delegate = Delegate(sharing: sharing, onChange: onChange)
        Self.delegate = delegate
        controller.delegate = delegate
        topViewController()?.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    private final class Delegate: NSObject, UICloudSharingControllerDelegate {
        let sharing: VaultSharing
        let onChange: () -> Void

        init(sharing: VaultSharing, onChange: @escaping () -> Void) {
            self.sharing = sharing
            self.onChange = onChange
        }

        func itemTitle(for csc: UICloudSharingController) -> String? { "Our Vault" }

        func itemThumbnailData(for csc: UICloudSharingController) -> Data? {
            UIImage(named: "AppIcon")?.pngData()
        }

        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            onChange()
        }

        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
            if let share = csc.share { sharing.shareDidChange(share) }
            onChange()
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            if let share = csc.share { sharing.shareDidStop(share) }
            onChange()
        }
    }
}

// MARK: - Accepting an invite

/// Invites tapped in Messages or Mail arrive at the scene delegate, which may
/// be before the store exists (a cold launch). They wait here until the app
/// is ready for them.
@MainActor
final class ShareInbox {
    static let shared = ShareInbox()
    private var pending: [CKShare.Metadata] = []
    private var handler: ((CKShare.Metadata) -> Void)?

    func receive(_ metadata: CKShare.Metadata) {
        if let handler { handler(metadata) } else { pending.append(metadata) }
    }

    func setHandler(_ handler: @escaping (CKShare.Metadata) -> Void) {
        self.handler = handler
        let waiting = pending
        pending = []
        waiting.forEach(handler)
    }
}

/// Gives SwiftUI's window scene a delegate, the only place iOS delivers an
/// accepted CloudKit invite.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// Launched by tapping an invite.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let metadata = options.cloudKitShareMetadata else { return }
        MainActor.assumeIsolated { ShareInbox.shared.receive(metadata) }
    }

    /// Invite tapped while the app was already running.
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        MainActor.assumeIsolated { ShareInbox.shared.receive(metadata) }
    }
}
