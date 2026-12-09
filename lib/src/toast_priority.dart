/// The priority of a toast.
///
/// The priority says how the toast comes into the layer of toasts. A toast
/// with the normal priority waits for its turn when the stack of the layer is
/// full, and a toast with the high priority comes at once even then: it takes
/// the place of the oldest toast of the stack, and that toast waits in the
/// queue.
///
/// The priority of libadwaita says the same, but for a layer that shows one
/// toast at a time: a toast with the high priority is shown at once and puts
/// the toast that was on the screen into the queue.
enum ToastPriority {
  /// The toast waits in the queue when the stack of the layer is full.
  normal,

  /// The toast comes at once and takes the place of the oldest toast of the
  /// stack.
  high,
}
