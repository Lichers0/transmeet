import GRDB

struct AppMigrations {
    static func register(_ migrator: inout DatabaseMigrator) {
        migrator.registerMigration("v1") { db in
            try db.create(table: "meetings") { t in
                t.primaryKey("id", .text)
                t.column("title", .text).notNull()
                t.column("startedAt", .datetime).notNull()
                t.column("endedAt", .datetime)
                t.column("status", .text).notNull().defaults(to: "recording")
                t.column("audioPath", .text)
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(table: "transcriptSegments") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("text", .text).notNull()
                t.column("startTime", .double).notNull()
                t.column("endTime", .double).notNull()
                t.column("speaker", .text)
                t.column("channel", .integer).notNull()
                t.column("confidence", .double).notNull()
                t.column("isFinal", .boolean).notNull()
            }

            try db.create(table: "notes") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("content", .text).notNull().defaults(to: "")
                t.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "summaries") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("title", .text).notNull()
                t.column("summary", .text).notNull()
                t.column("keyPoints", .text).notNull()
                t.column("actionItems", .text).notNull()
                t.column("decisions", .text).notNull()
                t.column("provider", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(table: "chatMessages") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("role", .text).notNull()
                t.column("content", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
        }
    }
}
