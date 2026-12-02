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
	@State private var preferredCompactColumn: NavigationSplitViewColumn = .sidebar
	@State private var isLoading = false
	@State private var downloadError: String?
	@State private var showRedownloadAlert = false
	@State private var forceRedownloadDate: String?
	@Environment(\.colorScheme) private var colorScheme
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
			let gameData = try await ConnectionsApi.fetchBy(date: date)
			try Task.checkCancellation()
			// Keep the saved puzzle until a replacement has downloaded successfully.
			if let existingGame = persistedGames.by(date: date) {
				guard forceRedownload else { return }
				modelContext.delete(existingGame)
			}
			modelContext.insert(Game(from: gameData, on: date))
			try modelContext.save()
		} catch is CancellationError {
			// Selecting another date cancels the previous detail's download.
		} catch {
			downloadError = error.localizedDescription
			print("Error loading puzzle \(date): \(error)")
		}
	}

	private func selectGame(_ date: String) {
		selectedDate = date
		preferredCompactColumn = .detail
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
	
	var body: some View {
		NavigationSplitView(preferredCompactColumn: $preferredCompactColumn) {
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
			}.navigationTitle("ConnectionZ")
				.refreshable {
					if let date = selectedDate {
						await downloadGame(on: date)
					}
				}
		} detail: {
			if selectedDate == "stats" {
				StatsView()
					.navigationTitle("Stats")
			} else
			if let game = persistedGames.by(date: selectedDate) {
				GameView(game: game)
					.id(game.date)
					.navigationTitle(game.name)
#if os(iOS)
					.navigationBarTitleDisplayMode(.inline)
#endif
					.toolbar {
						ToolbarItem(placement: .secondaryAction) {
							Button("Redownload Puzzle") {
								forceRedownloadDate = selectedDate
								showRedownloadAlert = true
							}
						}
					}
			} else if let date = selectedDate {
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
				// This task belongs to the visible detail, including in compact iPhone navigation.
				.task(id: date) {
					await downloadGame(on: date)
				}
			} else {
				Text("Select a game")
			}
		}
		.alert("Redownload Puzzle", isPresented: $showRedownloadAlert) {
			Button("Cancel", role: .cancel) {}
			Button("Redownload", role: .destructive) {
				if let date = forceRedownloadDate {
					selectedDate = date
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

