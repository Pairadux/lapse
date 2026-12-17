enum SyncStatus {
  synced('synced'),
  pending('pending'),
  conflict('conflict'),

  /// The server refused the row for a data reason (see `sync_rejections`).
  /// It isn't re-sent until it's edited, which makes it pending again.
  rejected('rejected');

  final String value;
  const SyncStatus(this.value);
}
