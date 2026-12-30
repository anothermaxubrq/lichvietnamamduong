import StoreKit
import SwiftUI
import WidgetKit

/// Mua và khôi phục các bộ thiết kế bán thêm. App Store giữ sổ mua; app chỉ chép lại bộ nào đã mua cho widget đọc.
@MainActor @Observable final class SkinStore {
    static let shared = SkinStore()

    enum Loading { case idle, busy, failed }

    private(set) var owned = BlocStore().ownedSkins
    private(set) var loading = Loading.idle
    private(set) var isBuying = false
    /// Lời báo sau khi mua hay khôi phục.
    var message: String?
    private var products: [String: Product] = [:]
    /// Lý do chưa có giá, để dò lỗi. Chỉ hiện ở bản dựng có cờ BAN_THU, truyền trên dòng lệnh như MO_SAN_SKIN.
    private(set) var problem = ""
    @ObservationIgnored private var updates: Task<Void, Never>?

    /// Nghe giao dịch từ ngoài app: mua trên máy khác, phụ huynh vừa duyệt, hoàn tiền.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            await self?.refresh()
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
    }

    func isUsable(_ design: Design) -> Bool { design.isUsable(owned: owned) }
    /// Giá do App Store trả về, đúng tiền tệ của người mua.
    func price(_ design: Design) -> String? { design.productID.flatMap { products[$0]?.displayPrice } }

    /// Hỏi giá những bộ chưa có giá, bộ đã có thì giữ. App Store trả lỗi hay trả thiếu thì tự hỏi lại vài lần rồi mới báo.
    func loadPrices() async {
        guard !missing.isEmpty, loading != .busy else { return }
        loading = .busy
        // Chạy riêng, để người xem rời màn hình giữa chừng thì lần hỏi này vẫn xong.
        await Task {
            for wait in [0, 1.5, 4] {
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                let asked = missing
                do {
                    let found = try await Product.products(for: asked)
                    for product in found { products[product.id] = product }
                    problem = "Đã hỏi \(asked.count) mã, App Store trả \(found.count) và không báo lỗi. Còn thiếu: \(missing.sorted().joined(separator: ", "))."
                } catch {
                    problem = "App Store báo lỗi: \(error)"
                }
                if missing.isEmpty { break }
            }
            #if BAN_THU
            if !missing.isEmpty { problem += " Vùng cửa hàng: \(await Storefront.current?.countryCode ?? "không rõ")." }
            #endif
            loading = missing.isEmpty ? .idle : .failed
        }.value
    }

    private var missing: Set<String> { Set(Design.extras.compactMap(\.productID)).subtracting(products.keys) }

    /// Trả về true nếu mua xong và dùng được ngay.
    func buy(_ design: Design) async -> Bool {
        guard let product = design.productID.flatMap({ products[$0] }), !isBuying else { return false }
        isBuying = true
        defer { isBuying = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refresh()
                return isUsable(design)
            case .success(.unverified): message = "App Store chưa xác nhận được giao dịch này. Bạn thử khôi phục giao dịch nhé."
            case .pending: message = "Đang chờ duyệt. Duyệt xong thì bộ này tự mở, bạn không cần mua lại."
            default: break
            }
        } catch {
            message = "Chưa mua được. Bạn kiểm tra mạng rồi thử lại nhé."
        }
        return false
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refresh()
            message = owned.isEmpty ? "Tài khoản Apple này chưa mua bộ nào." : "Đã khôi phục các bộ bạn từng mua."
        } catch StoreKitError.userCancelled {
        } catch { message = "Chưa khôi phục được. Bạn kiểm tra mạng rồi thử lại nhé." }
    }

    private func refresh() async {
        var found: Set<String> = []
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let t) = entitlement, t.revocationDate == nil else { continue }
            if let skin = Skin.all.first(where: { $0.spec.productID == t.productID }) { found.insert(skin.id) }
        }
        #if MO_SAN_SKIN
        // Bản cài thử: mở sẵn mọi bộ. Cờ này chỉ truyền trên dòng lệnh lúc dựng, không có trong dự án.
        found = Set(Skin.all.map(\.id))
        #endif
        guard found != owned else { return }
        owned = found
        let store = BlocStore()
        store.ownedSkins = found
        // Đã hoàn tiền thì về bộ đi kèm app.
        if let raw = store.defaults.string(forKey: Design.key), let design = Design(rawValue: raw), !isUsable(design) { store.design = .moc }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
