# SQLite amalgamation

This directory vendors the official SQLite 3.53.3 amalgamation. Android's
Gradle/CMake build compiles it into `libsqlite3.so`; desktop platforms continue
to use their system SQLite through the Dart `sqlite3` build hook. Android builds
and runtime database access therefore don't depend on downloading a prebuilt
binary or loading a private Android system library.

- Source: https://www.sqlite.org/download.html
- Archive: `sqlite-amalgamation-3530300.zip`
- Archive SHA3-256: `d45c688a8cb23f68611a894a756a12d7eb6ab6e9e2468ca70adbeab3808b5ab9`
- SQLite is in the public domain: https://www.sqlite.org/copyright.html
