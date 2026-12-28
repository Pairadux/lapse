abstract class Routes {
  static const home = '/';
  static const debug = '/debug';
  static const devSupabase = '/dev/supabase';
  static const settings = '/settings';
  static const stats = '/stats';
  static const deckNew = '/deck/new';
  static const deck = '/deck/:deckId';
  static const deckEdit = '/deck/:deckId/edit';
  static const cardNew = '/deck/:deckId/card/new';
  static const card = '/deck/:deckId/card/:cardId';
  static const study = '/deck/:deckId/study';
  static const studyAll = '/study';
  static const cardBrowser = '/cards';
  static const importCards = '/import';

  /// The query parameter behind [cardPath]'s `studying`.
  static const studyingParam = 'studying';

  static String deckPath(String deckId) => '/deck/$deckId';
  static String deckEditPath(String deckId) => '/deck/$deckId/edit';
  static String cardNewPath(String deckId) => '/deck/$deckId/card/new';

  /// The card editor. While [studying], it doesn't confirm a save.
  static String cardPath(
    String deckId,
    String cardId, {
    bool studying = false,
  }) => '/deck/$deckId/card/$cardId${studying ? '?$studyingParam=true' : ''}';
  static String studyPath(String deckId) => '/deck/$deckId/study';
}
