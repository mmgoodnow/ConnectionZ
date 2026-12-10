//
//  ConnectionZTests.swift
//  ConnectionZTests
//
//  Created by Michael Goodnow on 3/16/24.
//

import XCTest
@testable import ConnectionZ

final class ConnectionZTests: XCTestCase {
    func testDates() throws {
      let x = Game.puzzleNumber(for: Date(iso8601: "2024-03-10"))
      let y = Game.puzzleNumber(for: Date(iso8601: "2024-03-11"))
      XCTAssertEqual(x, 273)
      XCTAssertEqual(y, 274)
    }

    func testSidebarSectionsKeepStreakRepairInDateOrder() {
      let sections = SidebarSections(games: [
        SidebarGame(date: "2026-12-05", isComplete: true, isInProgress: false),
        SidebarGame(date: "2026-12-06", isComplete: false, isInProgress: true),
        SidebarGame(date: "2026-12-07", isComplete: true, isInProgress: false),
        SidebarGame(date: "2026-12-08", isComplete: false, isInProgress: false)
      ], today: Date(iso8601: "2026-12-09"))
      XCTAssertEqual(sections.inProgress, ["2026-12-06"])
      XCTAssertEqual(sections.completed, ["2026-12-07", "2026-12-05"])
      XCTAssertEqual(sections.streakRepair, ["2026-12-06", "2026-12-08", "2026-12-09"])
      XCTAssertEqual(sections.archive.first, "2026-12-09")
      XCTAssertEqual(sections.archive.last, "2023-06-12")
    }

    func testSidebarHasNoStreakRepairBeforeFirstCompletion() {
      let sections = SidebarSections(games: [
        SidebarGame(date: "2026-12-08", isComplete: false, isInProgress: true)
      ], today: Date(iso8601: "2026-12-09"))
      XCTAssertTrue(sections.streakRepair.isEmpty)
      XCTAssertEqual(sections.inProgress, ["2026-12-08"])
    }

    private func session(status: Int = 200, body: Data) -> URLSession {
      PuzzleURLProtocol.status = status
      PuzzleURLProtocol.body = body
      let configuration = URLSessionConfiguration.ephemeral
      configuration.protocolClasses = [PuzzleURLProtocol.self]
      return URLSession(configuration: configuration)
    }

    private func puzzle(date: String) throws -> Data {
      let categories: [[String: Any]] = (0..<4).map { group in
        ["title": "Group \(group)", "cards": (0..<4).map { card in
          ["position": group * 4 + card, "content": "Word \(group * 4 + card)"] as [String: Any]
        }]
      }
      return try JSONSerialization.data(withJSONObject: [
        "id": 1393, "print_date": date, "categories": categories
      ])
    }

    func testDownloadsSelectedDatesFromV2() async throws {
      for date in ["2026-12-01", "2026-11-30", "2024-03-10"] {
        let session = session(body: try puzzle(date: date))
        defer { session.invalidateAndCancel() }
        let game = try await ConnectionsAPI.fetch(for: date, session: session)
        XCTAssertEqual(game.printDate, date)
        XCTAssertEqual(game.words.count, 16)
        XCTAssertEqual(PuzzleURLProtocol.requestedURL?.path, "/svc/connections/v2/\(date).json")
      }
    }

    func testHTTPFailureIsReportedWithoutUsingRetiredAPI() async throws {
      let session = session(status: 403, body: Data("Access denied".utf8))
      defer { session.invalidateAndCancel() }
      do {
        _ = try await ConnectionsAPI.fetch(for: "2026-11-30", session: session)
        XCTFail("Expected HTTP error")
      } catch ConnectionsAPI.FetchError.httpStatus(let status) {
        XCTAssertEqual(status, 403)
      }
    }

    func testPreservesCardOrderDifficultyAndImageText() async throws {
      var object = try XCTUnwrap(JSONSerialization.jsonObject(with: puzzle(date: "2026-11-30")) as? [String: Any])
      var categories = try XCTUnwrap(object["categories"] as? [[String: Any]])
      for index in categories.indices {
        var cards = try XCTUnwrap(categories[index]["cards"] as? [[String: Any]])
        // Category order is difficulty; card positions independently determine the board.
        for cardIndex in cards.indices {
          let position = try XCTUnwrap(cards[cardIndex]["position"] as? Int)
          cards[cardIndex]["position"] = 15 - position
        }
        if index == 0 {
          cards[0]["image_alt_text"] = "IMAGE TILE"
          cards[0]["content"] = nil
        }
        categories[index]["cards"] = cards
      }
      object["categories"] = categories
      let session = session(body: try JSONSerialization.data(withJSONObject: object))
      defer { session.invalidateAndCancel() }
      let puzzle = try await ConnectionsAPI.fetch(for: "2026-11-30", session: session)
      XCTAssertEqual(puzzle.words.first, "Word 15")
      XCTAssertEqual(puzzle.words.last, "IMAGE TILE")
      XCTAssertEqual(puzzle.groups.map(\.level), [0, 1, 2, 3])
      XCTAssertTrue(puzzle.groups[0].words.contains("IMAGE TILE"))
      let game = Game(from: puzzle)
      XCTAssertEqual(game.date, puzzle.printDate)
      XCTAssertEqual(game.words, puzzle.words)
    }

    func testRejectsDuplicatePositionsAndMissingText() async throws {
      for invalidCard in [
        ["position": 1, "content": "Word 0"] as [String: Any],
        ["position": 0] as [String: Any],
        ["position": 0, "content": "  "] as [String: Any]
      ] {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: puzzle(date: "2026-11-30")) as? [String: Any])
        var categories = try XCTUnwrap(object["categories"] as? [[String: Any]])
        var cards = try XCTUnwrap(categories[0]["cards"] as? [[String: Any]])
        cards[0] = invalidCard
        categories[0]["cards"] = cards
        object["categories"] = categories
        let session = session(body: try JSONSerialization.data(withJSONObject: object))
        defer { session.invalidateAndCancel() }
        do {
          _ = try await ConnectionsAPI.fetch(for: "2026-11-30", session: session)
          XCTFail("Expected invalid puzzle error")
        } catch ConnectionsAPI.FetchError.invalidPuzzle {}
      }
    }

    func testRejectsWrongDateAndIncompletePuzzle() async throws {
      for body in [try puzzle(date: "2026-12-01"), Data(#"{"id":1393,"print_date":"2026-11-30"}"#.utf8), Data("Not JSON".utf8)] {
        let session = session(body: body)
        defer { session.invalidateAndCancel() }
        do {
          _ = try await ConnectionsAPI.fetch(for: "2026-11-30", session: session)
          XCTFail("Expected invalid puzzle error")
        } catch ConnectionsAPI.FetchError.invalidPuzzle {
          // A response must not be saved under the wrong date or create an empty game.
        }
      }
    }
}

private final class PuzzleURLProtocol: URLProtocol {
  static var status = 200
  static var body = Data()
  static var requestedURL: URL?

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    Self.requestedURL = request.url
    let response = HTTPURLResponse(url: request.url!, statusCode: Self.status,
                                   httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Self.body)
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}
