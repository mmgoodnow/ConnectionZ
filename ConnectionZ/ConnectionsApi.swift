//
//  ConnectionsApi.swift
//  DraggableConnections
//
//  Created by Michael Goodnow on 11/10/23.
//

import Foundation

struct ConnectionsApi {
  enum FetchError: LocalizedError {
    case httpStatus(Int)
    case invalidPuzzle

    var errorDescription: String? {
      switch self {
      case .httpStatus(let status):
        return "The puzzle server returned HTTP \(status). Please try again."
      case .invalidPuzzle:
        return "The server returned an incomplete or mismatched puzzle. Please try again."
      }
    }
  }

  static func fetchBy(date: String, session: URLSession = .shared) async throws -> GameData {
    let url = URL(string: "https://www.nytimes.com/svc/connections/v2/\(date).json")!
    let (data, response) = try await session.data(from: url)
    guard let response = response as? HTTPURLResponse else {
      throw FetchError.invalidPuzzle
    }
    guard (200..<300).contains(response.statusCode) else {
      throw FetchError.httpStatus(response.statusCode)
    }
    let puzzle = try JSONDecoder().decode(GameData.self, from: data)
    let groups = puzzle.processedGroups
    let words = puzzle.processedStartingGroups.flatMap { $0 }
    guard puzzle.print_date == date,
          groups.count == 4,
          groups.values.allSatisfy({ $0.members.count == 4 }),
          words.count == 16, Set(words).count == 16,
          Set(words) == Set(groups.values.flatMap(\.members)) else {
      throw FetchError.invalidPuzzle
    }
    return puzzle
  }

  // We need to add this method since it was referenced in BackgroundImporter
  static func fetchBy(id: Int) async -> GameData? {
    // If we have a specific ID, we can try to fetch today's puzzle
    let dateFormatter = DateFormatter()
    dateFormatter.dateFormat = "yyyy-MM-dd"
    let today = dateFormatter.string(from: Date())
    return try? await fetchBy(date: today)
  }
}
