cmake_minimum_required(VERSION 3.22.1)

project(novel_reader_sqlite LANGUAGES C)

add_library(
    sqlite3
    SHARED
    ../../../../../third_party/sqlite/sqlite3.c
)

target_compile_definitions(
    sqlite3
    PRIVATE
    SQLITE_THREADSAFE=1
    SQLITE_ENABLE_DBSTAT_VTAB
    SQLITE_ENABLE_FTS5
    SQLITE_ENABLE_RTREE
    SQLITE_ENABLE_MATH_FUNCTIONS
    SQLITE_DQS=0
    SQLITE_TEMP_STORE=2
)

target_compile_options(sqlite3 PRIVATE -O2)
target_link_libraries(sqlite3 PRIVATE log m)
