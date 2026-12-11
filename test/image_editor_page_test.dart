import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:god_ch/core/theme.dart';
import 'package:god_ch/core/widgets/image_editor.dart';
import 'package:image/image.dart' as img;

void main() {
  testWidgets('편집 화면: 회전 · 반전 · 크기를 골라 완료하면 결과를 돌려준다', (tester) async {
    final src = img.Image(width: 300, height: 200);
    final bytes = Uint8List.fromList(img.encodePng(src));
    EditedImage? result;
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await editImage(
                  context,
                  fileName: 'photo.png',
                  bytes: bytes,
                );
                closed = true;
              },
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pump(const Duration(milliseconds: 500));
    // 이미지 읽기는 실제 비동기 작업이다.
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(find.text('이미지 편집'), findsOneWidget);
    expect(find.text('크기 · 결과 300 × 200px'), findsOneWidget);

    await tester.tap(find.text('오른쪽 회전'));
    await tester.pump();
    expect(find.text('크기 · 결과 200 × 300px'), findsOneWidget);

    await tester.tap(find.text('좌우 반전'));
    await tester.tap(find.text('최대 800px'));
    await tester.tap(find.text('1:1'));
    await tester.pump();
    expect(find.text('크기 · 결과 200 × 200px'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('완료'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result, isNotNull);
    final out = img.decodeImage(result!.bytes)!;
    expect((out.width, out.height), (200, 200));
    expect(result!.fileName, 'photo.jpg');
  });

  testWidgets('편집 화면을 닫으면 null', (tester) async {
    final bytes = Uint8List.fromList(
      img.encodePng(img.Image(width: 10, height: 10)),
    );
    EditedImage? result = EditedImage('x', _empty);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await editImage(
              context,
              fileName: 'a.png',
              bytes: bytes,
              aspectRatio: 1,
              circle: true,
              resizable: false,
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    // 비율이 정해져 있으면 비율 고르기, 크기 고르기가 없다.
    expect(find.text('자유'), findsNothing);
    expect(find.textContaining('크기 · 결과'), findsNothing);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}

final _empty = Uint8List(0);
