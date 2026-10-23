#if DEBUG
import Foundation

// The demo world's nameplate catalog: the bundled rows with their scenes.
extension MockBackend {
    func nameplateCatalog() async throws -> [NameplateCatalogRow] {
        NameplateStore.bundledRows().map { row in
            var row = row
            row.art = NameplateLibrary.loadBundledScene(row.id)
            return row
        }
    }
}
#endif
