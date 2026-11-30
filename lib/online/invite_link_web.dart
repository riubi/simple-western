import 'dart:js_interop';

@JS('swPeekJoinCode')
external JSString? _peek();

@JS('swTakeJoinCode')
external JSString? _take();

/// Talks to the inline script in web/index.html, which grabbed the code
/// from the address before Flutter's hash routing could rewrite it.
String? peekPendingJoinCode() => _peek()?.toDart;

String? takePendingJoinCode() => _take()?.toDart;
