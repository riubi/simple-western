import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/online/invite_link.dart';

void main() {
  test('extractCode takes a bare code as it is', () {
    expect(InviteLink.extractCode('AbC123_-x'), 'AbC123_-x');
    expect(InviteLink.extractCode('  AbC123_-x  '), 'AbC123_-x');
  });

  test('extractCode pulls the code out of an invite link', () {
    expect(InviteLink.extractCode('https://western.clu.by/#join=AbC123_-x'),
        'AbC123_-x');
    expect(InviteLink.extractCode('http://127.0.0.1:8080/#join=AbC123_-x'),
        'AbC123_-x');
  });

  test('extractCode keeps a code with its base64 padding', () {
    expect(
        InviteLink.extractCode('https://western.clu.by/#join=AbC=='), 'AbC==');
  });

  test('extractCode ignores links without a join marker', () {
    expect(InviteLink.extractCode('https://western.clu.by/'),
        'https://western.clu.by/');
  });
}
