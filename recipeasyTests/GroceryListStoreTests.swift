//
//  GroceryListStoreTests.swift
//  recipeasyTests
//

import Foundation
import Testing
@testable import recipeasy

struct GroceryListStoreTests {
    @Test func removedItemsStayGoneAfterReload() throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("grocery-list-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let snapshot = GroceryListSnapshot(
            selectedRecipeIDs: [],
            items: [
                GroceryListItem(name: "olive oil", amount: 3, unit: "tbsp"),
                GroceryListItem(name: "garlic", amount: 5, unit: "cloves")
            ]
        )
        try JSONEncoder().encode(snapshot).write(to: fileURL)

        let store = GroceryListStore(fileURL: fileURL)
        store.removeItem(store.items[0])

        #expect(store.items.map(\.name) == ["garlic"])

        let reloaded = GroceryListStore(fileURL: fileURL)
        #expect(reloaded.items.map(\.name) == ["garlic"])
        #expect(reloaded.snapshot.removedMergeKeys == [GroceryListMerger.mergeKey(name: "olive oil", unit: "tbsp")])
    }

    @Test func loadsOlderSnapshotsWithoutRemovedKeys() throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("grocery-list-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let json = """
        {"selectedRecipeIDs":[],"items":[{"id":"00000000-0000-0000-0000-000000000001","name":"rice","amount":1,"unit":"cup","notes":[],"recipeNames":[],"isChecked":false}]}
        """
        try json.data(using: .utf8)?.write(to: fileURL)

        let store = GroceryListStore(fileURL: fileURL)
        #expect(store.items.map(\.name) == ["rice"])
        #expect(store.snapshot.removedMergeKeys.isEmpty)
    }
}
