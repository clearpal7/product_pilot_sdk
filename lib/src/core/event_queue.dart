import '../model/product_pilot_event.dart';

// SDK-005 + SDK-6: EventQueue per LLD §6.8 / §6.1 / §24.3
//
// In-memory FIFO queue. When `maxQueueSize` is reached, oldest events are
// dropped first. When `batchSize` is reached, `onBatchReady` is invoked so
// the orchestrator can trigger a flush. An additional `hardCap`
// (`batchMaxEvents` from config) also triggers `onBatchReady` to guarantee
// a flush as soon as we hit 100 events even if the periodic flush threshold
// is configured higher.
class EventQueue {
  final int batchSize;
  final int maxQueueSize;

  /// Hard cap that forces an immediate flush (LLD §6.1: batchMaxEvents=100).
  /// Null means no extra cap beyond `batchSize`.
  final int? hardCap;

  final void Function()? onBatchReady;
  final void Function(String message)? onDrop;

  final List<ProductPilotEvent> _queue = <ProductPilotEvent>[];

  EventQueue({
    required this.batchSize,
    required this.maxQueueSize,
    this.hardCap,
    this.onBatchReady,
    this.onDrop,
  });

  int get length => _queue.length;
  bool get isEmpty => _queue.isEmpty;
  bool get isNotEmpty => _queue.isNotEmpty;

  /// Adds an event. If queue is full, the oldest event is dropped first.
  /// If the resulting length crosses `batchSize` (or `hardCap`),
  /// `onBatchReady` fires.
  void enqueue(ProductPilotEvent event) {
    if (_queue.length >= maxQueueSize) {
      final dropped = _queue.removeAt(0);
      onDrop?.call("EventQueue full ($maxQueueSize); dropped ${dropped.eventName}");
    }
    final wasBelowBatch = _queue.length < batchSize;
    final wasBelowHardCap = hardCap == null || _queue.length < hardCap!;
    _queue.add(event);
    if (wasBelowBatch && _queue.length >= batchSize) {
      onBatchReady?.call();
    } else if (hardCap != null && wasBelowHardCap && _queue.length >= hardCap!) {
      // Hard-cap crossing — ensure a flush even if periodic batchSize was
      // already triggered earlier in this batch.
      onBatchReady?.call();
    }
  }

  /// Removes and returns up to `n` events from the head of the queue.
  List<ProductPilotEvent> drain(int n) {
    if (n <= 0 || _queue.isEmpty) return const <ProductPilotEvent>[];
    final take = n > _queue.length ? _queue.length : n;
    final result = _queue.sublist(0, take);
    _queue.removeRange(0, take);
    return result;
  }

  /// Puts events back at the head of the queue (used after send failure).
  void prepend(List<ProductPilotEvent> events) {
    if (events.isEmpty) return;
    _queue.insertAll(0, events);
    // Honour maxQueueSize from the front when restoring.
    while (_queue.length > maxQueueSize) {
      _queue.removeLast();
    }
  }

  /// Snapshot of pending events (does not drain).
  List<ProductPilotEvent> snapshot() => List<ProductPilotEvent>.unmodifiable(_queue);

  void clear() => _queue.clear();
}
