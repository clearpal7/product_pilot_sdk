import '../model/product_pilot_event.dart';

// SDK-005: EventQueue per LLD §6.8
//
// In-memory FIFO queue. When `maxQueueSize` is reached, oldest events are
// dropped first. When `batchSize` is reached, `onBatchReady` is invoked so
// the orchestrator can trigger a flush.
class EventQueue {
  final int batchSize;
  final int maxQueueSize;
  final void Function()? onBatchReady;
  final void Function(String message)? onDrop;

  final List<ProductPilotEvent> _queue = <ProductPilotEvent>[];

  EventQueue({
    required this.batchSize,
    required this.maxQueueSize,
    this.onBatchReady,
    this.onDrop,
  });

  int get length => _queue.length;
  bool get isEmpty => _queue.isEmpty;
  bool get isNotEmpty => _queue.isNotEmpty;

  /// Adds an event. If queue is full, the oldest event is dropped first.
  /// If the resulting length crosses `batchSize`, `onBatchReady` fires once.
  void enqueue(ProductPilotEvent event) {
    if (_queue.length >= maxQueueSize) {
      final dropped = _queue.removeAt(0);
      onDrop?.call("EventQueue full ($maxQueueSize); dropped ${dropped.eventName}");
    }
    final wasBelowBatch = _queue.length < batchSize;
    _queue.add(event);
    if (wasBelowBatch && _queue.length >= batchSize) {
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
