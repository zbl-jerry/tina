// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// An incoming LocalSend request in the open island. The offer card carries the
/// same details, selection, folder and trust choices as the floating prompt.
struct NotchLocalSendOfferView: View {
    let offer: LocalSendOffer
    let onDismiss: () -> Void
    @ObservedObject private var l10n = L10n.shared

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.mint)
                    .accessibilityHidden(true)
                Text(text(.title))
                    .font(.system(size: 13, weight: .semibold))
                Text(text(.receiveRequest))
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                Spacer(minLength: 8)
                NotchIconButton(symbol: "chevron.up", title: text(.close), action: onDismiss)
            }
            LocalSendOfferCard(offer: offer)
                .id(offer.id)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(text(.title)) · \(text(.receiveRequest))")
        .environment(\.locale, l10n.language.formattingLocale())
    }
}
