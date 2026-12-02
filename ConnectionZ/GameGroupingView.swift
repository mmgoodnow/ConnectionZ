//
//  GameGroupingView.swift
//  ConnectionZ
//
//  Created by Michael Goodnow on 11/22/23.
//

import Foundation
import SwiftUI

struct GameGroupingView: View {
  var sectionName: String
  var dates: [String]
  var onSelect: (String) -> Void
  var onRedownload: (String) -> Void
  @State private var isExpanded: Bool
  
  init(sectionName: String, dates: [String], startCollapsed: Bool = false, onSelect: @escaping (String) -> Void, onRedownload: @escaping (String) -> Void) {
    self.onSelect = onSelect
    self.onRedownload = onRedownload
    self.sectionName = sectionName
    self.dates = dates
    self.isExpanded = !startCollapsed
  }
  
  var body: some View {
    if (!dates.isEmpty) {
      Section(sectionName, isExpanded: $isExpanded) {
        ForEach(dates, id: \.self) { dateStr in
          let date = Date(iso8601: dateStr)
          Button { onSelect(dateStr) } label: {
            Text("\(date.humanReadableDate()) (\(Game.puzzleNumber(for: date)))")
              .frame(maxWidth: .infinity, alignment: .leading)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .contextMenu {
            Button("Redownload Puzzle") { onRedownload(dateStr) }
          }
        }
      }
    }
  }
}
