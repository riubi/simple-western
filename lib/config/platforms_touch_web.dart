import 'dart:js_interop';

@JS('swCoarsePointer')
external JSBoolean _coarsePointer();

/// Talks to the inline script in web/index.html. A coarse first pointer
/// means a touch screen: phones, tablets and touch laptops.
bool hasCoarsePointer() => _coarsePointer().toDart;
