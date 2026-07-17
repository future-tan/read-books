import 'package:go_router/go_router.dart';

import '../pages/bookshelf_page.dart';
import '../pages/book_detail_page.dart';
import '../pages/reader_page.dart';
import '../pages/settings_page.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const BookshelfPage()),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsPage(),
    ),
    GoRoute(
      path: '/book/:bookId',
      builder: (context, state) =>
          BookDetailPage(bookId: state.pathParameters['bookId']!),
    ),
    GoRoute(
      path: '/reader/:bookId',
      builder: (context, state) =>
          ReaderPage(bookId: state.pathParameters['bookId']!),
    ),
  ],
);
