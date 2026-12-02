//
//  ConnectionsAPI.swift
//  DraggableConnections
//
//  Created by Michael Goodnow on 11/10/23.
//

import Foundation

enum ConnectionsAPI {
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

  static func fetch(for date: String, session: URLSession = .shared) async throws -> GameData {
    let url = URL(string: "https://www.nytimes.com/svc/connections/v2")!
      .appendingPathComponent(date)
      .appendingPathExtension("json")
    let (data, response) = try await session.data(from: url)
    guard let response = response as? HTTPURLResponse else {
      throw FetchError.invalidPuzzle
    }
    guard (200..<300).contains(response.statusCode) else {
      throw FetchError.httpStatus(response.statusCode)
    }
    let puzzle: GameData
    do {
      puzzle = try JSONDecoder().decode(GameData.self, from: data)
    } catch {
      throw FetchError.invalidPuzzle
    }
    guard puzzle.isValid(for: date) else {
      throw FetchError.invalidPuzzle
    }
    return puzzle
  }
}
