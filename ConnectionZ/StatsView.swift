//
//  StatsView.swift
//  ConnectionZ
//
//  Created by Michael Goodnow on 1/27/25.
//

import Foundation
import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
	@Query(sort: \Game.date) private var persistedGames: [Game]
	@State private var showPercentages = false

	var completedGames: [Game] {
		persistedGames.filter(\.isComplete)
	}
	
	var totalCompleted: Int {
		completedGames.count
	}
	
	var perfectScoreCount: Int {
		completedGames.filter(\.isPerfectScore).count
	}
	
	var purplesFirstCount: Int {
		completedGames.filter(\.gotPurplesFirst).count
	}
	
	var binnedData: [(
		index: Int,
		range: ChartBinRange<Int>,
		frequency: Int
	)] {
		let completedGames = self.completedGames.filter { $0.guesses.count <= 10 }
		let counts = completedGames.map(\.guesses.count)
		let bins = NumberBins(
			data: counts,
			desiredCount: 7
		)
		
		let groups: [Int: [Int]] = Dictionary(
			grouping: counts,
			by: { bins.index(for: $0) }
		)
		
		let preparedData = groups.map { key, values in
			return (
				index: key,
				range: bins[key],
				frequency: values.count
			)
		}
		
		return preparedData
	}
	
	private func percentage(_ part: Int, of total: Int) -> String {
		guard total > 0 else { return "0" }
		return String(format: "%.0f", (Double(part) / Double(total)) * 100)
	}
	
	var body: some View {
		List {
			Section {
				HStack {
					Text("Games Downloaded")
					Spacer()
					Text("\(persistedGames.count)")
				}
				HStack {
					Text("Games Completed")
					Spacer()
					Text("\(totalCompleted)")
				}
				HStack {
					Text("Perfect Score")
					Spacer()
					Text(showPercentages ? "\(percentage(perfectScoreCount, of: totalCompleted))%" : "\(perfectScoreCount)")
						.contentTransition(.numericText())
				}
				HStack {
					Text("Purples First")
					Spacer()
					Text(showPercentages ? "\(percentage(purplesFirstCount, of: totalCompleted))%" : "\(purplesFirstCount)")
						.contentTransition(.numericText())
				}
			}
			.onTapGesture {
				showPercentages.toggle()
			}
			
			Section("Completion Histogram") {
				Chart(self.binnedData, id: \.index) { element in
					BarMark(
						x: .value(
							"Guesses",
							element.range
						),
						y: .value(
							"Frequency",
							element.frequency
						)
					)
				}
				.chartXScale(domain: 4...11)
				.padding(.vertical)
			}
		}
	}
	
}



#if DEBUG
#Preview {
	let config = ModelConfiguration(isStoredInMemoryOnly: true)
	let container = try! ModelContainer(for: Game.self, configurations: config)
	
	let game = Game(from: .preview)
	_ = game.guess(words: Set(["RADIOLAB", "UP FIRST", "WTF", "FORWARD"]))
	_ = game.guess(words: Set(["RADIOLAB", "UP FIRST", "WTF", "REPLY ALL"]))
	_ = game.guess(words: Set(["RADIOLAB", "UP FIRST", "WTF", "SERIAL"]))
	_ = game.guess(words: Set(["FORWARD", "COMPOSE", "REPLY ALL", "SEND"]))
	_ = game.guess(words: Set(["FORWARD", "COMPOSE", "REPLY ALL", "SEND"]))
	_ = game.guess(words: Set(["DIVINE", "PROP", "BLACK", "SKETCH"]))
	_ = game.guess(words: Set(["EXERCISE", "FRESH AIR", "DIET", "SLEEP"]))
	container.mainContext.insert(game)
	return StatsView()
		.modelContainer(container)
}
#endif
