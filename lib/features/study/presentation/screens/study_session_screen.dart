import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/page_transitions.dart' show isDesktop;
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/providers/hide_furigana_provider.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/application/new_card_allowance.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';
import 'package:lapse/features/study/application/study_session_service.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:lapse/features/study/domain/study_session.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:lapse/features/study/presentation/widgets/card_stack.dart';
import 'package:lapse/features/study/presentation/widgets/flip_card.dart';
import 'package:lapse/features/study/presentation/widgets/session_progress_bar.dart';
import 'package:lapse/features/study/presentation/widgets/swipeable_card.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/core/utils/count_label.dart';

/// Snapshot of FSRS-relevant card fields for debug comparison.
class _CardSnapshot {
  final double stability;
  final double difficulty;
  final DateTime dueDate;
  final CardState cardState;
  final int? step;
  final int reps;
  final int lapses;
  final int scheduledDays;
  final int elapsedDays;
  final DateTime? lastReview;

  _CardSnapshot.fromCard(Flashcard c)
    : stability = c.stability,
      difficulty = c.difficulty,
      dueDate = c.dueDate,
      cardState = c.cardState,
      step = c.step,
      reps = c.reps,
      lapses = c.lapses,
      scheduledDays = c.scheduledDays,
      elapsedDays = c.elapsedDays,
      lastReview = c.lastReview;
}

class _ReviewLogEntry {
  final String cardFront;
  final Rating rating;
  final _CardSnapshot before;
  final _CardSnapshot after;
  final DateTime timestamp;

  _ReviewLogEntry({
    required this.cardFront,
    required this.rating,
    required this.before,
    required this.after,
  }) : timestamp = DateTime.now();
}

/// The most recent rating, kept so it can be undone.
///
/// Every rating is written to the database at once, because the app can be
/// closed at any moment. Undo writes the card back as it was and deletes the
/// review, which isn't uploaded while it can still be undone.
class _LastRating {
  final StudySessionResult result;
  final StudySession previousSession;
  final Rating rating;
  final bool graduated;

  const _LastRating({
    required this.result,
    required this.previousSession,
    required this.rating,
    required this.graduated,
  });

  _LastRating withPreviousSession(StudySession session) => _LastRating(
    result: result,
    previousSession: session,
    rating: rating,
    graduated: graduated,
  );
}

class StudySessionScreen extends ConsumerStatefulWidget {
  final String deckName;
  final List<String> deckIds;

  /// How many new cards to study after the due ones. Defaults to what's left
  /// of today's limit.
  final int? newCards;

  /// Whether cards are rated by swiping, as on phones, instead of with buttons
  /// and keys. Defaults to what the platform uses.
  final bool? touchLayout;

  const StudySessionScreen({
    super.key,
    required this.deckName,
    required this.deckIds,
    this.newCards,
    this.touchLayout,
  });

  @override
  ConsumerState<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends ConsumerState<StudySessionScreen>
    with SingleTickerProviderStateMixin {
  // Captured in initState: `ref` is unusable in dispose().
  late final CardRepository _cardRepo;
  late final ReviewRepository _reviewRepo;
  late final NewCardAllowance _newCardAllowance;
  final _studySessionService = StudySessionService();
  late StudySession _session;
  late final SyncServiceNotifier _syncNotifier;
  late final AppLifecycleListener _lifecycleListener;

  // Fix: FocusNode leak, stores it as a state variable
  late final FocusNode _focusNode;

  // Desktop dismiss animation — slides card off-screen left on rate.
  late final AnimationController _dismissController;

  // How far the rated card has gone (0.0–1.0): by swiping on phones, by
  // [_dismissController] on desktop. A notifier, so that the card itself isn't
  // rebuilt on every frame: fitting its text takes several layouts.
  final _dismissProgress = ValueNotifier<double>(0);

  bool _isProcessing = false;

  /// Set once an exit starts, so a double tap on Done or End can't pop twice.
  bool _isExiting = false;

  /// Null when there is nothing to undo (start of session or after undo).
  _LastRating? _lastRating;

  List<Flashcard> _cards = [];
  bool _isLoading = true;
  int _initialCardCount = 0;

  int _currentIndex = 0;
  bool _showingAnswer = false;

  /// Whether the current card has been turned over. From then on it can be
  /// rated, whichever side is up.
  bool _answerSeen = false;

  /// Whether questions come without their furigana, as chosen in Settings.
  bool _hideFurigana = HideFuriganaNotifier.defaultValue;

  /// Whether the current question shows its furigana anyway: after a peek, or
  /// once the answer, which has it too, was seen.
  bool _furiganaShown = false;
  final Map<Rating, int> _ratingCounts = {
    Rating.again: 0,
    Rating.hard: 0,
    Rating.good: 0,
    Rating.easy: 0,
  };
  final Set<String> _graduatedCardIds = {};

  // Debug panel state
  bool _showDebugPanel = false;
  final List<_ReviewLogEntry> _reviewLog = [];

  bool get _isTouch => widget.touchLayout ?? !isDesktop;
  Flashcard get _currentCard => _cards[_currentIndex];
  bool get _isSessionComplete =>
      _cards.isEmpty || _currentIndex >= _cards.length;

  /// How many different cards were rated. There's no session to ask if loading
  /// the cards failed.
  int get _seenCount =>
      _cards.isEmpty ? 0 : _initialCardCount - _session.unseen;

  @override
  void initState() {
    super.initState();
    _syncNotifier = ref.read(syncServiceProvider.notifier);
    _cardRepo = ref.read(cardRepositoryProvider);
    _reviewRepo = ref.read(reviewRepositoryProvider);
    _newCardAllowance = ref.read(newCardAllowanceProvider);
    _lifecycleListener = AppLifecycleListener(onHide: _uploadRatings);
    _focusNode = FocusNode();
    _dismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(() => _dismissProgress.value = _dismissController.value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncNotifier.pause();
    });
    _loadCards();
  }

  /// Invalidates deck providers so list/detail screens show updated counts.
  /// Must be called while ref is still valid (before pop), not in dispose.
  void _invalidateDeckProviders() {
    ref.invalidate(deckListProvider);
    for (final deckId in widget.deckIds) {
      ref.invalidate(deckDetailProvider(deckId));
    }
  }

  @override
  void dispose() {
    // Must not touch `ref`: Riverpod throws during dispose, which would skip
    // resume() and leave sync paused.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncNotifier.resume();
    });
    _lifecycleListener.dispose();
    _focusNode.dispose();
    _dismissController.dispose();
    _dismissProgress.dispose();
    super.dispose();
  }

  Future<void> _loadCards() async {
    try {
      final hideFurigana = await ref.read(hideFuriganaProvider.future);
      final newCards = widget.newCards ?? await _newCardAllowance.leftToday();
      final allCards = await _cardRepo.getDueCards(
        widget.deckIds,
        newCards: newCards,
      );

      if (mounted) {
        setState(() {
          _session = _studySessionService.startSession(
            widget.deckIds.first,
            allCards,
          );
          _cards = _session.cards;
          _initialCardCount = _cards.length;
          _hideFurigana = hideFurigana;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppSnackBar.show(context, 'Failed to load cards: $e');
      }
    }
  }

  /// Turns the card over, unless it's on its way out after a rating.
  void _flipCard() {
    if (_isProcessing || _dismissController.isAnimating) return;
    setState(() {
      if (_showingAnswer) _furiganaShown = true;
      _showingAnswer = !_showingAnswer;
      _answerSeen = true;
    });
  }

  /// Whether there's hidden furigana to look at before turning the card over.
  bool get _canPeek =>
      _hideFurigana &&
      !_answerSeen &&
      linesWithFurigana(_currentCard.front) != null;

  /// Shows the question's furigana, or hides it again.
  void _peek() => setState(() => _furiganaShown = !_furiganaShown);

  /// Puts the question up for a card that comes next, or comes back.
  void _startOnQuestion() {
    _showingAnswer = false;
    _answerSeen = false;
    _furiganaShown = false;
  }

  /// Desktop only: animate card off-screen left, then perform the rating.
  Future<void> _dismissAndRate(Rating rating) async {
    if (_isProcessing) return;
    HapticFeedback.mediumImpact();
    _dismissController.reset();
    await _dismissController.forward();
    // _rateCard resets _dismissProgress together with swapping to the next
    // card. No trailing reset(): the next _dismissAndRate starts with one.
    await _rateCard(rating);
  }

  /// Writes a rating's card update and review to the database. Sync is paused
  /// while studying, so this only queues a sync for when the session ends.
  Future<void> _save(StudySessionResult result) async {
    await _cardRepo.updateSchedule(result.updatedCard);
    await _reviewRepo.addReview(result.review);
    _syncNotifier.schedulePush();
  }

  /// Sends the session's ratings to the server without waiting for the screen
  /// to close, so other devices don't show these cards as due.
  void _uploadRatings() {
    unawaited(
      _syncNotifier.pushNow(holdReviewId: _lastRating?.result.review.reviewId),
    );
  }

  /// Single exit path for the close button and system back (including the
  /// Android back gesture). Asks for confirmation while cards remain.
  Future<void> _requestExit() async {
    if (_isExiting) return;
    if (!_isSessionComplete && !await _confirmEndSession()) return;
    _finishAndPop();
  }

  /// Refreshes deck counts and reminders, then leaves the screen. Used by
  /// every exit path, including Done.
  void _finishAndPop() {
    if (_isExiting || !mounted) return;
    _isExiting = true;
    _invalidateDeckProviders();
    unawaited(ref.read(dueReminderSchedulerProvider).rescheduleAll());
    context.pop();
  }

  /// Undoes the most recent rating, in the database and on screen.
  /// Only one level of undo — button is disabled when [_lastRating] is null.
  Future<void> _undo() async {
    final last = _lastRating;
    if (last == null || _isProcessing) return;
    _isProcessing = true;
    HapticFeedback.lightImpact();
    try {
      await _reviewRepo.delete(last.result.review.reviewId);
      await _cardRepo.updateSchedule(last.previousSession.currentCard!);
      _syncNotifier.schedulePush();
    } catch (e) {
      if (mounted) AppSnackBar.show(context, 'Failed to undo: $e');
      return;
    } finally {
      _isProcessing = false;
    }
    if (!mounted) return;
    setState(() {
      _lastRating = null;
      _session = last.previousSession;
      _cards = last.previousSession.cards;
      _currentIndex--;
      _ratingCounts[last.rating] = _ratingCounts[last.rating]! - 1;
      if (last.graduated) {
        _graduatedCardIds.remove(last.result.updatedCard.cardId);
      }
      if (_reviewLog.isNotEmpty) _reviewLog.removeLast();
      _startOnQuestion();
      _dismissProgress.value = 0;
    });
  }

  /// Opens the current card in the editor, then goes on with the session where
  /// it was, or with the next card if this one was deleted.
  Future<void> _editCard() async {
    if (_isProcessing) return;
    final card = _currentCard;
    await context.push(
      Routes.cardPath(card.deckId, card.cardId, studying: true),
      extra: card,
    );
    if (!mounted) return;

    final Flashcard? stored;
    try {
      stored = await _cardRepo.getById(card.cardId);
    } catch (e) {
      if (mounted) AppSnackBar.show(context, 'Failed to reload the card: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      if (stored != null) {
        _session = _studySessionService.applyEdit(_session, stored);
        final last = _lastRating;
        _lastRating = last?.withPreviousSession(
          _studySessionService.applyEdit(last.previousSession, stored),
        );
      } else {
        _session = _studySessionService.removeCard(_session, card.cardId);
        // Undoing could bring the deleted card back.
        _lastRating = null;
        _initialCardCount--;
        _startOnQuestion();
      }
      _cards = _session.cards;
    });
    if (_isSessionComplete) _uploadRatings();
  }

  /// Rates the current card and goes on to the next one. Returns false if that
  /// didn't happen, so a card that has left the screen can come back.
  Future<bool> _rateCard(Rating rating) async {
    if (_isProcessing) return false;
    _isProcessing = true;
    try {
      final before = _CardSnapshot.fromCard(_currentCard);
      final result = _studySessionService.rateCard(
        _session,
        _currentCard,
        rating,
      );
      await _save(result);
      if (!mounted) return true;

      final after = _CardSnapshot.fromCard(result.updatedCard);
      final graduated = result.updatedCard.cardState == CardState.review;
      final previousSession = _session;

      setState(() {
        _lastRating = _LastRating(
          result: result,
          previousSession: previousSession,
          rating: rating,
          graduated: graduated,
        );
        // Reset dismiss offset atomically with card change so the old
        // card never reappears at center between animation and swap.
        _dismissProgress.value = 0;
        _session = result.session;
        _cards = result.session.cards;
        _ratingCounts[rating] = _ratingCounts[rating]! + 1;
        if (graduated) {
          _graduatedCardIds.add(result.updatedCard.cardId);
        }
        _reviewLog.add(
          _ReviewLogEntry(
            cardFront: _currentCard.front,
            rating: rating,
            before: before,
            after: after,
          ),
        );
        _currentIndex++;
        _startOnQuestion();
      });
      if (_isSessionComplete) _uploadRatings();
      return true;
    } catch (e) {
      if (mounted) {
        // The card had already slid away.
        _dismissProgress.value = 0;
        AppSnackBar.show(context, 'Failed to save review: $e');
      }
      return false;
    } finally {
      _isProcessing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // canPop: false routes system back through _requestExit and disables the
    // iOS edge swipe, which would otherwise collide with swipe-right-to-rate.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _requestExit,
        ),
        title: Text(widget.deckName),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit card',
            onPressed: _isSessionComplete ? null : _editCard,
          ),
          // Disabled after use — only one level of undo is supported.
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'Undo last rating',
            onPressed: _lastRating != null ? _undo : null,
          ),
          if (kDebugMode)
            IconButton(
              icon: Icon(
                _showDebugPanel ? Icons.bug_report : Icons.bug_report_outlined,
              ),
              color: _showDebugPanel ? AppColors.warning : null,
              onPressed: () =>
                  setState(() => _showDebugPanel = !_showDebugPanel),
            ),
        ],
      ),
      body: _isLoading
          ? const AppLoadingIndicator()
          : Column(
              children: [
                SessionProgressBar(
                  total: _initialCardCount,
                  seen: _seenCount,
                  finished: _graduatedCardIds.length,
                ),
                if (_showDebugPanel) _buildDebugPanel(),
                Expanded(
                  child: _isSessionComplete
                      ? SafeArea(top: false, child: _buildSessionComplete())
                      : _buildStudyCard(),
                ),
              ],
            ),
    );
  }

  Widget _buildDebugPanel() {
    // Show upcoming card state if session is still active
    Widget? currentCardInfo;
    if (!_isSessionComplete) {
      final c = _currentCard;
      currentCardInfo = _buildDebugSection('Next Card', AppColors.primary, {
        'front': c.front.length > 40
            ? '${c.front.substring(0, 40)}...'
            : c.front,
        'state': c.cardState.name,
        'step': '${c.step ?? '-'}',
        'stability': c.stability.toStringAsFixed(4),
        'difficulty': c.difficulty.toStringAsFixed(4),
        'reps': '${c.reps}',
        'lapses': '${c.lapses}',
        'due': _formatDate(c.dueDate),
        'lastReview': c.lastReview != null
            ? _formatDate(c.lastReview!)
            : 'never',
      });
    }

    return Container(
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A20),
        border: Border(
          bottom: BorderSide(color: AppColors.outline, width: 0.5),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        children: [
          ?currentCardInfo,
          if (_reviewLog.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(
                top: Spacing.sm,
                bottom: Spacing.xs,
              ),
              child: Text(
                'Review Log (${_reviewLog.length})',
                style: const TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            // Show most recent first
            for (final entry in _reviewLog.reversed) _buildReviewEntry(entry),
          ],
          if (_reviewLog.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Spacing.md),
              child: Text(
                'No reviews yet — rate a card to see FSRS changes.',
                style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReviewEntry(_ReviewLogEntry entry) {
    final ratingColor = switch (entry.rating) {
      Rating.again => AppColors.ratingAgain,
      Rating.hard => AppColors.ratingHard,
      Rating.good => AppColors.ratingGood,
      Rating.easy => AppColors.ratingEasy,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.xs),
      padding: const EdgeInsets.all(Spacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.outlineVariant, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: ratingColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  entry.rating.name.toUpperCase(),
                  style: TextStyle(
                    color: ratingColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  entry.cardFront.length > 30
                      ? '${entry.cardFront.substring(0, 30)}...'
                      : entry.cardFront,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          _buildDiffTable(entry.before, entry.after),
        ],
      ),
    );
  }

  Widget _buildDiffTable(_CardSnapshot before, _CardSnapshot after) {
    final rows = <_DiffRow>[
      _DiffRow('state', before.cardState.name, after.cardState.name),
      _DiffRow('step', '${before.step ?? '-'}', '${after.step ?? '-'}'),
      _DiffRow(
        'stability',
        before.stability.toStringAsFixed(4),
        after.stability.toStringAsFixed(4),
      ),
      _DiffRow(
        'difficulty',
        before.difficulty.toStringAsFixed(4),
        after.difficulty.toStringAsFixed(4),
      ),
      _DiffRow('reps', '${before.reps}', '${after.reps}'),
      _DiffRow('lapses', '${before.lapses}', '${after.lapses}'),
      _DiffRow('due', _formatDate(before.dueDate), _formatDate(after.dueDate)),
      _DiffRow(
        'scheduledDays',
        '${before.scheduledDays}',
        '${after.scheduledDays}',
      ),
      _DiffRow('elapsedDays', '${before.elapsedDays}', '${after.elapsedDays}'),
    ];

    return DefaultTextStyle(
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 11,
        color: AppColors.textSecondary,
      ),
      child: Table(
        columnWidths: const {
          0: FixedColumnWidth(90),
          1: FlexColumnWidth(),
          2: FixedColumnWidth(20),
          3: FlexColumnWidth(),
        },
        children: [
          for (final row in rows)
            TableRow(
              children: [
                Text(
                  row.label,
                  style: const TextStyle(color: AppColors.textTertiary),
                ),
                Text(row.before),
                const Text(
                  ' → ',
                  style: TextStyle(color: AppColors.textTertiary),
                ),
                Text(
                  row.after,
                  style: TextStyle(
                    color: row.before != row.after
                        ? AppColors.success
                        : AppColors.textSecondary,
                    fontWeight: row.before != row.after
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDebugSection(
    String title,
    Color color,
    Map<String, String> fields,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.xs),
      padding: const EdgeInsets.all(Spacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          DefaultTextStyle(
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
            child: Column(
              children: [
                for (final e in fields.entries)
                  Row(
                    children: [
                      SizedBox(
                        width: 90,
                        child: Text(
                          e.key,
                          style: const TextStyle(color: AppColors.textTertiary),
                        ),
                      ),
                      Expanded(child: Text(e.value)),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  KeyEventResult _handleKeyPress(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.space) {
      _flipCard();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyF && _canPeek) {
      _peek();
      return KeyEventResult.handled;
    }
    if (_answerSeen) {
      if (event.logicalKey == LogicalKeyboardKey.digit1) {
        _dismissAndRate(Rating.again);
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.digit2) {
        _dismissAndRate(Rating.hard);
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.digit3) {
        _dismissAndRate(Rating.good);
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.digit4) {
        _dismissAndRate(Rating.easy);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Widget _buildStudyCard() {
    // Fix: Requests focus after build finishes, unless a dialog or the card
    // editor is on top and needs it. Rebuilds once that closes.
    if (ModalRoute.isCurrentOf(context) ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_focusNode.canRequestFocus) _focusNode.requestFocus();
      });
    }

    // A card seen again gets a new index, and one that takes the place of a
    // deleted card a new ID, so neither turns over from the old answer.
    final cardKey = (_currentIndex, _currentCard.cardId);

    final textSize = _isTouch ? CardTextSize.phone : CardTextSize.desktop;
    final question = _currentCard.front;

    Widget flipCard = FlipCard(
      key: ValueKey(cardKey),
      isFlipped: _showingAnswer,
      onFlip: _flipCard,
      onHold: _canPeek ? _peek : null,
      front: Stack(
        children: [
          Positioned.fill(
            child: CardSide(
              text: _hideFurigana && !_furiganaShown
                  ? withoutFurigana(question)
                  : question,
              textSize: textSize,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: Spacing.lg,
            child: Text(
              'Tap to reveal',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
      back: CardSide(
        text: _currentCard.back,
        textSize: textSize,
        reading: _hideFurigana ? linesWithFurigana(question) : null,
      ),
    );

    // On touch platforms, wrap with swipe gesture.
    // Key ensures a fresh SwipeableCard state per card — the old one stays
    // off-screen until _rateCard's setState swaps _currentIndex.
    if (_isTouch) {
      flipCard = SwipeableCard(
        key: ValueKey(('swipe', cardKey)),
        enabled: _answerSeen,
        onRate: _rateCard,
        onDismissProgress: (progress) => _dismissProgress.value = progress,
        child: flipCard,
      );
    }

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (_, event) => _handleKeyPress(event),
      child: GradientBox(
        gradient: AppGradients.study,
        // Inside the gradient, which goes on behind the phone's bottom bar.
        child: SafeArea(
          top: false,
          child: _isTouch
              ? Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: _buildCardStack(flipCard),
                )
              : _buildDesktopCard(flipCard),
        ),
      ),
    );
  }

  /// A card of a comfortable size in the middle of the window, with the rating
  /// buttons right below it.
  Widget _buildDesktopCard(Widget flipCard) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 520),
                  child: _buildCardStack(flipCard),
                ),
              ),
              const SizedBox(height: Spacing.xxl),
              _buildRatingButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardStack(Widget flipCard) {
    return ValueListenableBuilder(
      valueListenable: _dismissProgress,
      builder: (context, progress, topCard) => CardStack(
        remainingCards: _cards.length - _currentIndex,
        dismissProgress: progress,
        // A swiped card moves itself.
        topCard: _isTouch ? topCard! : _slideAway(topCard!, progress),
      ),
      child: MouseRegion(cursor: SystemMouseCursors.click, child: flipCard),
    );
  }

  /// Moves [card] off to the left, fading it out.
  Widget _slideAway(Widget card, double progress) => FractionalTranslation(
    translation: Offset(-Curves.easeIn.transform(progress), 0),
    child: Opacity(opacity: 1 - progress, child: card),
  );

  Widget _buildRatingButtons() {
    final baseOpacity = _answerSeen ? 1.0 : 0.3;
    return ValueListenableBuilder(
      valueListenable: _dismissProgress,
      builder: (context, progress, buttons) => Opacity(
        // Fade from full → dimmed as dismiss animation plays.
        opacity: baseOpacity - (progress * (baseOpacity - 0.3)),
        child: IgnorePointer(
          ignoring: !_answerSeen || progress > 0,
          child: buttons,
        ),
      ),
      child: Row(
        children: [
          _RatingButton(
            label: 'Again',
            shortcut: '1',
            color: AppColors.ratingAgain,
            onPressed: () => _dismissAndRate(Rating.again),
          ),
          const SizedBox(width: Spacing.sm),
          _RatingButton(
            label: 'Hard',
            shortcut: '2',
            color: AppColors.ratingHard,
            onPressed: () => _dismissAndRate(Rating.hard),
          ),
          const SizedBox(width: Spacing.sm),
          _RatingButton(
            label: 'Good',
            shortcut: '3',
            color: AppColors.ratingGood,
            onPressed: () => _dismissAndRate(Rating.good),
          ),
          const SizedBox(width: Spacing.sm),
          _RatingButton(
            label: 'Easy',
            shortcut: '4',
            color: AppColors.ratingEasy,
            onPressed: () => _dismissAndRate(Rating.easy),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionComplete() {
    final totalReviewed = _ratingCounts.values.reduce((a, b) => a + b);

    final summary = Padding(
      padding: const EdgeInsets.all(Spacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.celebration_outlined, size: 64, color: AppColors.primary),
          const SizedBox(height: Spacing.lg),
          Text(
            'Session Complete!',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            'You reviewed ${countLabel(totalReviewed, 'card')}',
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Spacing.xxl),
          _buildStatsGrid(),
          const SizedBox(height: Spacing.xxl),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _finishAndPop,
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
    if (_isTouch) return summary;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: summary,
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _StatItem(
          label: 'Again',
          count: _ratingCounts[Rating.again]!,
          color: AppColors.ratingAgain,
        ),
        _StatItem(
          label: 'Hard',
          count: _ratingCounts[Rating.hard]!,
          color: AppColors.ratingHard,
        ),
        _StatItem(
          label: 'Good',
          count: _ratingCounts[Rating.good]!,
          color: AppColors.ratingGood,
        ),
        _StatItem(
          label: 'Easy',
          count: _ratingCounts[Rating.easy]!,
          color: AppColors.ratingEasy,
        ),
      ],
    );
  }

  Future<bool> _confirmEndSession() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End session?'),
        content: const Text(
          'Already-reviewed cards are saved. You can resume later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End'),
          ),
        ],
      ),
    );
    return shouldExit == true;
  }
}

class _RatingButton extends StatelessWidget {
  final String label;

  /// The key that does the same.
  final String shortcut;
  final Color color;
  final VoidCallback onPressed;

  const _RatingButton({
    required this.label,
    required this.shortcut,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SizedBox(
        height: 56,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: color,
            padding: EdgeInsets.zero,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text(label),
                const SizedBox(width: Spacing.sm),
                Text(
                  shortcut,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiffRow {
  final String label;
  final String before;
  final String after;
  const _DiffRow(this.label, this.before, this.after);
}

class _StatItem extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatItem({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$count',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
