//
//  GameData.swift
//  ConnectionZ
//
//  Created by Michael Goodnow on 11/22/23.
//

import Foundation

/// The NYT Connections v2 response. Saved games use the separate SwiftData `Game` model.
struct GameData: Decodable {
  struct Card: Decodable {
    let position: Int
    let content: String?
    let imageAltText: String?

    var text: String { imageAltText ?? content ?? "" }

    enum CodingKeys: String, CodingKey {
      case position, content
      case imageAltText = "image_alt_text"
    }
  }

  struct Category: Decodable {
    let title: String
    let cards: [Card]
  }

  let id: Int
  let printDate: String
  let categories: [Category]

  enum CodingKeys: String, CodingKey {
    case id, categories
    case printDate = "print_date"
  }

  var words: [String] {
    categories.flatMap(\.cards).sorted { $0.position < $1.position }.map(\.text)
  }

  var groups: [Group] {
    categories.enumerated().map { level, category in
      Group(name: category.title, level: level, words: Set(category.cards.map(\.text)))
    }
  }

  func isValid(for date: String) -> Bool {
    let cards = categories.flatMap(\.cards)
    return printDate == date
      && categories.count == 4
      && Set(categories.map(\.title)).count == 4
      && categories.allSatisfy { !$0.title.isEmpty && $0.cards.count == 4 }
      && cards.count == 16
      && Set(cards.map(\.position)) == Set(0..<16)
      && Set(cards.map(\.text)).count == 16
      && cards.allSatisfy { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  }
}

#if DEBUG
extension GameData {
  static let preview: GameData = {
    let words = ["COMPOSE", "DIVINE", "EXERCISE", "SEND", "FRESH AIR", "FORWARD", "SERIAL", "SKETCH",
                 "WTF", "PROP", "UP FIRST", "DIET", "BLACK", "RADIOLAB", "SLEEP", "REPLY ALL"]
    let categories: [(String, [String])] = [
      ("DOCTORS’ ORDERS", ["DIET", "EXERCISE", "FRESH AIR", "SLEEP"]),
      ("EMAIL ACTIONS", ["COMPOSE", "FORWARD", "REPLY ALL", "SEND"]),
      ("PODCASTS", ["RADIOLAB", "SERIAL", "UP FIRST", "WTF"]),
      ("___ COMEDY", ["BLACK", "DIVINE", "PROP", "SKETCH"])
    ]
    return GameData(id: 151, printDate: "2023-09-09", categories: categories.map { title, members in
      Category(title: title, cards: members.map { word in
        Card(position: words.firstIndex(of: word)!, content: word, imageAltText: nil)
      })
    })
  }()
}
#endif
