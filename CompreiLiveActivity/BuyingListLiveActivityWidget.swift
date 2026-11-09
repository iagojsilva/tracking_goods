import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct CompreiLiveActivityBundle: WidgetBundle {
    var body: some Widget { BuyingListActivityWidget() }
}

struct BuyingListActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BuyingListActivityAttributes.self) { context in
            BuyingListActivityView(attributes: context.attributes, state: context.state)
                .padding(12)
                .activityBackgroundTint(Color(uiColor: .secondarySystemBackground))
                .activitySystemActionForegroundColor(.primary)
                .widgetURL(BuyingListActivityAttributes.url(for: context.attributes.listID))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    BuyingListActivityView(attributes: context.attributes, state: context.state)
                }
            } compactLeading: {
                Image(systemName: "basket.fill").foregroundStyle(.blue)
            } compactTrailing: {
                Text("\(context.state.boughtCount)/\(context.state.totalCount)")
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "basket.fill")
            }
            .widgetURL(BuyingListActivityAttributes.url(for: context.attributes.listID))
        }
    }
}

private struct BuyingListActivityView: View {
    let attributes: BuyingListActivityAttributes
    let state: BuyingListActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(state.name, systemImage: "basket.fill")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text("\(state.boughtCount)/\(state.totalCount)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if let error = state.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red).lineLimit(2)
            }
            if state.items.isEmpty {
                Text("Sua lista está vazia. Adicione o que precisa comprar.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(state.items) { item in
                HStack(spacing: 8) {
                    Button(intent: SetBuyingItemBoughtIntent(
                        listID: attributes.listID, itemID: item.id, bought: !item.isBought
                    )) {
                        Image(systemName: item.isBought ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .tint(.blue)
                    .accessibilityLabel(item.isBought ? "Marcar \(item.name) como não comprado" : "Marcar \(item.name) como comprado")
                    Text(item.name)
                        .font(.subheadline)
                        .strikethrough(item.isBought)
                        .foregroundStyle(item.isBought ? .secondary : .primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Button(intent: RemoveBuyingItemIntent(listID: attributes.listID, itemID: item.id)) {
                        Image(systemName: "trash")
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .tint(.red)
                    .accessibilityLabel("Remover \(item.name)")
                }
            }
            Divider()
            HStack {
                Link(destination: BuyingListActivityAttributes.url(for: attributes.listID, addItem: true)) {
                    Label("Adicionar item", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                if state.pageCount > 1 {
                    Button(intent: BuyingListActivityPageIntent(listID: attributes.listID, page: state.page - 1)) {
                        Image(systemName: "chevron.left").frame(width: 28, height: 28)
                    }
                    .disabled(state.page == 0)
                    .accessibilityLabel("Itens anteriores")
                    Text("\(state.page + 1)/\(state.pageCount)")
                        .font(.caption.monospacedDigit())
                    Button(intent: BuyingListActivityPageIntent(listID: attributes.listID, page: state.page + 1)) {
                        Image(systemName: "chevron.right").frame(width: 28, height: 28)
                    }
                    .disabled(state.page + 1 >= state.pageCount)
                    .accessibilityLabel("Próximos itens")
                }
            }
            .buttonStyle(.plain)
        }
    }
}
