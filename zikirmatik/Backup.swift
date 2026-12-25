import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Bütün veriyi tek dosyada taşır; hesap ya da internet gerekmez.
struct Backup: Codable {
    struct Record: Codable {
        var name: String, arabic: String, count: Int, date: Date, isManual: Bool
        /// Sürüm 1 yedeklerinde yok.
        var dhikrKey: String?, dayKey: Int?
    }
    struct Custom: Codable {
        var id: UUID, name: String, arabic: String, meaning: String, target: Int, createdAt: Date
    }
    struct Day: Codable {
        var key: Int, count: Int
    }
    struct Goal: Codable {
        var dhikrKey: String, name: String, amount: Int, done: Int, startKey: Int, endKey: Int
        /// Sürüm 1 yedeklerinde yok.
        var createdAt: Date?
    }
    struct DhikrCount: Codable {
        var day: Int, dhikrKey: String, count: Int
    }

    enum Failure: Error { case newerVersion }

    static let currentVersion = 2

    var version = Backup.currentVersion
    var createdAt = Date.now
    var records: [Record]
    var customs: [Custom]
    var days: [Day]
    var goals: [Goal]
    /// Sürüm 1 yedeklerinde yok.
    var dhikrDays: [DhikrCount]?
    /// Sayaçlar ve ayarlar.
    var preferences: Data

    // MARK: Oluşturma

    init(from context: ModelContext, defaults: UserDefaults = .standard) throws {
        records = try context.fetch(FetchDescriptor<DhikrRecord>()).map {
            Record(name: $0.name, arabic: $0.arabic, count: $0.count, date: $0.date, isManual: $0.isManual, dhikrKey: $0.dhikrKey, dayKey: $0.dayKey)
        }
        customs = try context.fetch(FetchDescriptor<CustomDhikr>()).map {
            Custom(id: $0.id, name: $0.name, arabic: $0.arabic, meaning: $0.meaning, target: $0.target, createdAt: $0.createdAt)
        }
        days = try context.fetch(FetchDescriptor<DailyStat>()).map { Day(key: $0.dayKey, count: $0.count) }
        goals = try context.fetch(FetchDescriptor<LongGoal>()).map {
            Goal(dhikrKey: $0.dhikrKey, name: $0.name, amount: $0.amount, done: $0.done, startKey: $0.startKey, endKey: $0.endKey, createdAt: $0.createdAt)
        }
        dhikrDays = try context.fetch(FetchDescriptor<DhikrDay>()).map { DhikrCount(day: $0.dayKey, dhikrKey: $0.dhikrKey, count: $0.count) }
        var values: [String: Any] = [:]
        for key in AppData.counterKeys + SettingsKey.all {
            values[key] = defaults.object(forKey: key)
        }
        preferences = try PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0)
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    // MARK: Geri yükleme

    static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(Backup.self, from: data)
        guard backup.version <= currentVersion else { throw Failure.newerVersion }
        return backup
    }

    /// Cihazdaki her şeyin yerine yedektekini koyar. Kayıt başarısız olursa eski veri kalır.
    func restore(in context: ModelContext, defaults: UserDefaults = .standard) throws {
        let values = try PropertyListSerialization.propertyList(from: preferences, format: nil) as? [String: Any] ?? [:]
        do {
            try AppData.deleteModels(in: context)
            for item in records {
                context.insert(DhikrRecord(
                    name: item.name, arabic: item.arabic, count: item.count, date: item.date,
                    isManual: item.isManual, dhikrKey: item.dhikrKey ?? "", dayKey: item.dayKey ?? 0
                ))
            }
            for item in customs {
                let custom = CustomDhikr(name: item.name, arabic: item.arabic, meaning: item.meaning, target: item.target)
                custom.id = item.id
                custom.createdAt = item.createdAt
                context.insert(custom)
            }
            for item in days { context.insert(DailyStat(dayKey: item.key, count: max(item.count, 0))) }
            for item in goals {
                context.insert(LongGoal(
                    dhikrKey: item.dhikrKey, name: item.name, amount: item.amount, done: item.done,
                    startKey: item.startKey, endKey: item.endKey, createdAt: item.createdAt ?? .distantPast
                ))
            }
            for item in dhikrDays ?? [] {
                context.insert(DhikrDay(dayKey: item.day, dhikrKey: item.dhikrKey, count: max(item.count, 0)))
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        AppData.resetCounters(defaults)
        for key in AppData.counterKeys + SettingsKey.all {
            guard let value = values[key] else { continue }
            if let number = value as? Int, number < 0 { continue }
            defaults.set(value, forKey: key)
        }
    }
}

struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
