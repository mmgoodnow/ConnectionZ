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
        let game = try await ConnectionsApi.fetchBy(date: date, session: session)
        XCTAssertEqual(game.print_date, date)
        XCTAssertEqual(game.processedStartingGroups.flatMap { $0 }.count, 16)
        XCTAssertEqual(PuzzleURLProtocol.requestedURL?.path, "/svc/connections/v2/\(date).json")
      }
    }

    func testHTTPFailureIsReportedWithoutUsingRetiredAPI() async throws {
      let session = session(status: 403, body: Data("Access denied".utf8))
      defer { session.invalidateAndCancel() }
      do {
        _ = try await ConnectionsApi.fetchBy(date: "2026-11-30", session: session)
        XCTFail("Expected HTTP error")
      } catch ConnectionsApi.FetchError.httpStatus(let status) {
        XCTAssertEqual(status, 403)
      }
    }

    func testRejectsWrongDateAndIncompletePuzzle() async throws {
      for body in [try puzzle(date: "2026-12-01"), Data(#"{"id":1393,"print_date":"2026-11-30"}"#.utf8)] {
        let session = session(body: body)
        defer { session.invalidateAndCancel() }
        do {
          _ = try await ConnectionsApi.fetchBy(date: "2026-11-30", session: session)
          XCTFail("Expected invalid puzzle error")
        } catch ConnectionsApi.FetchError.invalidPuzzle {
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
