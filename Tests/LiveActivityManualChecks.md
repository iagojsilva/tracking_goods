# Shopping Live Activity device checks

Build and run the `comprei` scheme on an iPhone with Live Activities enabled. The scheme embeds the `CompreiLiveActivity` widget extension. Interactive intents run in the app process and use the existing SwiftData store; the extension renders the activity snapshot without opening the database.

1. Open an unfinished buying list and go to the Home Screen or lock the phone. Verify its name, purchased/total count, and items appear on the Lock Screen and Dynamic Island. Going to the background from the inventory or list index must not start a new activity.
2. Mark an item as bought in the activity. Reopen the app and check the same item is marked. Complete the list later and verify the inventory product uses the purchase timestamp, rather than completion time.
3. Mark the same item as not bought. Verify its saved purchase timestamp clears. Purchasing every item must not automatically complete the list.
4. Remove an item in the activity. Reopen the app and verify it is gone. Removing the final item should display the empty-list message while keeping the list open.
5. Use a list with more than two items. Verify unbought items come first and bought items appear at the end. Purchase the visible items and verify remaining unbought items automatically replace them. Page forward/backward, remove the last item on the last page, and verify the page moves back when necessary. Unmark a bought item and verify it returns to the unbought group.
6. Tap **Adicionar item**. Verify the app opens that exact list and focuses **Adicionar item**, including when another list or the inventory was previously open. Add an item, background the app, and verify the activity updates.
7. Rename the list, import a receipt, or add to the active list with Siri. Verify the activity refreshes. Switching to another list and backgrounding should replace the previous activity.
8. Complete or delete the list in the app. Verify its activity ends. Stale activity actions must not edit a completed/deleted list or an item belonging to another list.
9. Briefly open Control Center or a permission prompt and return to the app without backgrounding. A newly prepared activity should be dismissed again.
10. Disable Live Activities in Settings. Backgrounding from a buying list must leave the app usable without creating an activity.

Adding a new item opens the app because Live Activities support buttons and toggles, rather than editable text fields. Marking and removing items run without foregrounding the app (the device may require authentication).
