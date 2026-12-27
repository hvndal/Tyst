#if os(iOS)
import Observation
import StoreKit

public enum ProductID {
    public static let pro = "com.hvndal.tyst.pro"
    public static let tips = ["com.hvndal.tyst.tip.small", "com.hvndal.tyst.tip.medium", "com.hvndal.tyst.tip.large"]
}

/// StoreKit 2: one non-consumable unlock and three optional tips.
@MainActor @Observable
public final class ProStore {
    public enum PurchaseState: Sendable, Equatable { case idle, working, unlocked, pending, failed }

    public private(set) var isPro = false
    public private(set) var proProduct: Product?
    public private(set) var tips: [Product] = []
    public private(set) var state: PurchaseState = .idle
    /// Set when a purchase started from the App Store product page.
    public var promotedPurchaseRequested = false

    private var updates: Task<Void, Never>?
    private var intents: Task<Void, Never>?

    public init() {}

    public func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refresh()
                }
            }
        }
        intents = Task { [weak self] in
            for await intent in PurchaseIntent.intents {
                await self?.handle(intent.product)
            }
        }
        Task { await load() }
    }

    private func handle(_ product: Product) async {
        promotedPurchaseRequested = true
        await purchase(product)
    }

    public func load() async {
        let identifiers = [ProductID.pro] + ProductID.tips
        let products = (try? await Product.products(for: identifiers)) ?? []
        proProduct = products.first { $0.id == ProductID.pro }
        tips = products.filter { ProductID.tips.contains($0.id) }.sorted { $0.price < $1.price }
        await refresh()
    }

    public func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == ProductID.pro, transaction.revocationDate == nil {
                owned = true
            }
        }
        isPro = owned
        if owned { state = .unlocked } else if state == .unlocked { state = .idle }
    }

    public func purchase(_ product: Product) async {
        state = .working
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else { state = .failed; return }
                await transaction.finish()
                state = .idle
                await refresh()
            case .pending: state = .pending
            case .userCancelled: state = .idle
            @unknown default: state = .idle
            }
        } catch {
            state = .failed
        }
    }

    public func restore() async {
        state = .working
        try? await AppStore.sync()
        state = .idle
        await refresh()
    }
}
#endif
