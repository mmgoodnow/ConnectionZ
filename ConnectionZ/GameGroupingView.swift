//
//  GameGroupingView.swift
//  ConnectionZ
//
//  Created by Michael Goodnow on 11/22/23.
//

import Foundation
import SwiftUI
import SwiftData

/// Only section membership matters to the sidebar, not word order or individual guesses.
struct SidebarGame: Equatable {
  let date: String
  let isComplete: Bool
  let isInProgress: Bool
}

struct SidebarSections {
  let inProgress: [String]
  let completed: [String]
  let streakRepair: [String]
  let archive: [String]

  init(games: [SidebarGame], today: Date) {
    archive = Array(DateSequence(startDate: today)).map { $0.iso8601() }
    inProgress = games.filter(\.isInProgress).map(\.date).sorted()
    completed = games.filter(\.isComplete).map(\.date).sorted(by: >)
    let completedDates = Set(completed)
    if let firstCompleted = completed.last {
      streakRepair = archive.reversed().filter { $0 > firstCompleted && !completedDates.contains($0) }
    } else {
      streakRepair = []
    }
  }
}

struct GameSidebar: View {
  @Query(sort: \Game.date) private var games: [Game]
  let onSelect: (String) -> Void
  let onRedownload: (String) -> Void

  var body: some View {
    GameSidebarContent(
      games: games.map { SidebarGame(date: $0.date, isComplete: $0.isComplete, isInProgress: $0.isInProgress) },
      today: Date().snapToDay(), onSelect: onSelect, onRedownload: onRedownload
    )
    .equatable()
  }
}

private struct GameSidebarContent: View, Equatable {
  let games: [SidebarGame]
  let today: Date
  let onSelect: (String) -> Void
  let onRedownload: (String) -> Void

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.games == rhs.games && lhs.today == rhs.today
  }

  private func gameButton(_ title: String, date: String) -> some View {
    Button { onSelect(date) } label: {
      Text(title)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .contextMenu {
      if date != "stats" {
        Button("Redownload Puzzle") { onRedownload(date) }
      }
    }
  }

  var body: some View {
    let sections = SidebarSections(games: games, today: today)
    List {
      Section("Current") {
        gameButton("Today's Game", date: today.iso8601())
        gameButton("Yesterday's Game", date: today.add(days: -1).iso8601())
      }
      GameGroupingView(sectionName: "In Progress", dates: sections.inProgress,
                       onSelect: onSelect, onRedownload: onRedownload)
      GameGroupingView(sectionName: "Streak Repair", dates: sections.streakRepair,
                       onSelect: onSelect, onRedownload: onRedownload)
      GameGroupingView(sectionName: "Completed", dates: sections.completed, startCollapsed: true,
                       onSelect: onSelect, onRedownload: onRedownload)
      GameGroupingView(sectionName: "Archive", dates: sections.archive, startCollapsed: true,
                       onSelect: onSelect, onRedownload: onRedownload)
      Section("Stats") {
        gameButton("View Stats", date: "stats")
      }
    }
    .listStyle(.sidebar)
  }
}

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
