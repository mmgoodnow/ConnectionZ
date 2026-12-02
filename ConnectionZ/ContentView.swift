//
//  ContentView.swift
//  DraggableConnections
//
//  Created by Michael Goodnow on 11/9/23.
//

import SwiftUI
import SwiftData

extension Array where Element: Game {
	func by(date dateMaybe: String?) -> Game? {
		guard let date = dateMaybe else {
			return nil
		}
		return first { $0.date == date }
	}
}

struct ContentView: View {
	@State private var navigationPath: [String] = []
#if os(iOS)
	@Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif
	@State private var isLoading = false
	@State private var downloadError: String?
	@State private var showRedownloadAlert = false
	@State private var forceRedownloadDate: String?
	@SceneStorage("ContentView.selectedDate") private var selectedDate: String?
	@Environment(\.modelContext) private var modelContext
	@Query(sort: \Game.date) private var persistedGames: [Game]
	
	@MainActor
	private func downloadGame(on date: String, forceRedownload: Bool = false) async {
		guard date != "stats" else { return }
		guard forceRedownload || persistedGames.by(date: date) == nil else { return }
		isLoading = true
		downloadError = nil
		defer { isLoading = false }

		do {
			print("Fetching puzzle \(date)")
			let gameData = try await ConnectionsAPI.fetch(for: date)
			try Task.checkCancellation()
			// Keep the saved puzzle until a replacement has downloaded successfully.
			if let existingGame = persistedGames.by(date: date) {
				guard forceRedownload else { return }
				modelContext.delete(existingGame)
			}
			modelContext.insert(Game(from: gameData))
			try modelContext.save()
		} catch where Task.isCancelled {
			// Selecting another date cancels the previous detail's download.
		} catch {
			downloadError = error.localizedDescription
			print("Error loading puzzle \(date): \(error)")
		}
	}

	private func selectGame(_ date: String) {
		selectedDate = date
		if usesNavigationStack { navigationPath = [date] }
	}

	private func confirmRedownload(_ date: String) {
		forceRedownloadDate = date
		showRedownloadAlert = true
	}

	private func gameButton(_ title: String, date: String) -> some View {
		Button { selectGame(date) } label: {
			Text(title)
				.frame(maxWidth: .infinity, alignment: .leading)
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.contextMenu {
			if date != "stats" {
				Button("Redownload Puzzle") { confirmRedownload(date) }
			}
		}
	}

	var streakRepairDates: [Date] {
		guard let firstCompletedGame = persistedGames.first(where: \.isComplete) else {
			return []
		}
		
		let firstDate = Date(iso8601: firstCompletedGame.date)
		var dates = [Date]()
		for date in DateSequence(startDate: Date().snapToDay()) {
			if (date <= firstDate) {
				break;
			}
			if let persistedGame = persistedGames.by(date: date.iso8601()) {
				if (persistedGame.isComplete) {
					continue;
				}
			}
			dates.append(date)
		}
		return dates.reversed()
	}
	
	private var usesNavigationStack: Bool {
#if os(iOS)
		horizontalSizeClass == .compact
#else
		false
#endif
	}

	private var sidebar: some View {
		List {
			Section(header: Text("Current")) {
				gameButton("Today's Game", date: Date().iso8601())
				gameButton("Yesterday's Game", date: Date().add(days: -1).iso8601())
			}
			GameGroupingView(sectionName: "In Progress", dates: persistedGames.filter(\.isInProgress).map(\.date), onSelect: selectGame, onRedownload: confirmRedownload)
			GameGroupingView(sectionName: "Streak Repair", dates: streakRepairDates.map { $0.iso8601() }, onSelect: selectGame, onRedownload: confirmRedownload)
			GameGroupingView(sectionName: "Completed", dates: persistedGames.filter(\.isComplete).map(\.date).reversed(), startCollapsed: true, onSelect: selectGame, onRedownload: confirmRedownload)
			GameGroupingView(
				sectionName: "Archive",
				dates: Array(DateSequence(startDate: Date().snapToDay())).map { $0.iso8601() },
				startCollapsed: true,
				onSelect: selectGame,
				onRedownload: confirmRedownload
			)
			Section(header: Text("Stats")) {
				gameButton("View Stats", date: "stats")
			}
		}
		.listStyle(.sidebar)
		.navigationTitle("ConnectionZ")
			.refreshable {
				if let date = selectedDate {
					await downloadGame(on: date)
				}
			}
	}

	private func detail(for date: String?) -> some View {
		SwiftUI.Group {
			if date == "stats" {
				StatsView()
			} else if let game = persistedGames.by(date: date) {
				GameView(game: game)
					.id(game.date)
			} else if let date {
				VStack(spacing: 16) {
					if isLoading {
						ProgressView("Loading puzzle…")
					} else if let downloadError {
						Text("Couldn’t load puzzle")
							.font(.headline)
						Text(downloadError)
							.multilineTextAlignment(.center)
						Button("Retry") {
							Task { await downloadGame(on: date) }
						}
					}
				}
				.padding()
				.task(id: date) {
					await downloadGame(on: date)
				}
			} else {
				Text("Select a game")
			}
		}
		.navigationTitle(detailTitle(for: date))
#if os(iOS)
		.navigationBarTitleDisplayMode(date == "stats" ? .automatic : .inline)
#endif
		.toolbar {
			if let date, date != "stats" {
				ToolbarItem(placement: .secondaryAction) {
					Button("Redownload Puzzle") { confirmRedownload(date) }
						.disabled(isLoading || persistedGames.by(date: date) == nil)
				}
			}
		}
	}

	private func detailTitle(for date: String?) -> String {
		guard let date else { return "ConnectionZ" }
		if date == "stats" { return "Stats" }
		return "Puzzle #\(Game.puzzleNumber(for: Date(iso8601: date)))"
	}

	var body: some View {
		SwiftUI.Group {
			if usesNavigationStack {
				NavigationStack(path: $navigationPath) {
					sidebar
						.navigationDestination(for: String.self) { date in
							detail(for: date)
						}
				}
			} else {
				NavigationSplitView {
					sidebar
				} detail: {
					detail(for: selectedDate)
				}
			}
		}
		.alert("Redownload Puzzle", isPresented: $showRedownloadAlert) {
			Button("Cancel", role: .cancel) {}
			Button("Redownload", role: .destructive) {
				if let date = forceRedownloadDate {
					selectGame(date)
					Task {
						await downloadGame(on: date, forceRedownload: true)
					}
				}
			}
		} message: {
			Text("This will delete and redownload the puzzle. This is useful for puzzles like April 1st, 2025 that had a special format.")
		}
	}
}

