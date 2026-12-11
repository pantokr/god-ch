import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:god_ch/data/shared_stream.dart';

void main() {
  test('한 번만 들을 수 있는 원본도 여러 번 듣고, 새로 듣는 쪽은 최근 값을 바로 받는다', () async {
    var opened = 0;
    final source = StreamController<int>();
    final r = Replay(() {
      opened++;
      return source.stream;
    });
    final first = <int>[];
    final sub1 = r.stream.listen(first.add);
    source.add(1);
    await Future<void>.delayed(Duration.zero);
    // 화면이 다시 만들어진 것처럼 먼저 듣던 쪽이 끊고 새로 듣는다.
    await sub1.cancel();
    final second = <int>[];
    r.stream.listen(second.add);
    await Future<void>.delayed(Duration.zero);
    source.add(2);
    await Future<void>.delayed(Duration.zero);
    expect(first, [1]);
    expect(second, [1, 2]);
    expect(opened, 1);
    r.close();
    await source.close();
  });
}
