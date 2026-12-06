import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_reader/flutter_reader.dart';

final _typeConfigs = <String, ItemTypeConfig>{
  'item': const ItemTypeConfig(
    typeName: 'item',
    defaultHeight: 50.0,
    defaultConfidence: 0.5,
  ),
};

List<ReaderItem> _buildItems(int count) {
  return List.generate(
    count,
    (i) => ReaderItem(id: 'item_$i', typeKey: 'item', data: 'Item $i'),
  );
}

void main() {
  group('ReaderView', () {
    testWidgets('renders items from controller', (tester) async {
      final controller = ReaderController(
        items: _buildItems(20),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller,
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      // First items should be visible
      expect(find.text('item_0'), findsOneWidget);
      expect(find.text('item_1'), findsOneWidget);

      controller.dispose();
    });

    testWidgets('wraps items in MeasuredItem', (tester) async {
      final controller = ReaderController(
        items: _buildItems(10),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller,
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      // MeasuredItem should be in the tree
      expect(find.byType(MeasuredItem), findsWidgets);

      controller.dispose();
    });

    testWidgets('respects padding parameter', (tester) async {
      final controller = ReaderController(
        items: _buildItems(10),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller,
            padding: const EdgeInsets.all(16),
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      // Should render without error
      expect(find.text('item_0'), findsOneWidget);

      controller.dispose();
    });

    testWidgets('swaps controller on widget update', (tester) async {
      final controller1 = ReaderController(
        items: _buildItems(5),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );
      final controller2 = ReaderController(
        items: _buildItems(3),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller1,
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      expect(find.text('item_4'), findsOneWidget);

      // Swap to controller2 (fewer items)
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller2,
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      expect(find.text('item_4'), findsNothing);

      controller1.dispose();
      controller2.dispose();
    });

    testWidgets('scrolling works', (tester) async {
      final controller = ReaderController(
        items: _buildItems(100),
        typeConfigs: _typeConfigs,
        initialWidth: 390,
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderView(
            controller: controller,
            itemBuilder: (_, index, item) => SizedBox(
              height: 50,
              child: Text(item.id),
            ),
          ),
        ),
      );

      // item_0 should be visible initially
      expect(find.text('item_0'), findsOneWidget);

      // Fling to scroll down
      await tester.fling(find.byType(ReaderView), const Offset(0, -500), 1000);
      await tester.pumpAndSettle();

      // item_0 should no longer be visible
      expect(find.text('item_0'), findsNothing);

      controller.dispose();
    });
  });

  group('MeasuredItem', () {
    testWidgets('reports measured height after layout', (tester) async {
      double? reportedHeight;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: MeasuredItem(
              itemIndex: 0,
              onMeasured: (h) => reportedHeight = h,
              child: const SizedBox(height: 75, width: 100),
            ),
          ),
        ),
      );

      // Height is reported in a post-frame callback
      await tester.pump();

      expect(reportedHeight, 75.0);
    });

    testWidgets('reports new height when child size changes', (tester) async {
      final heights = <double>[];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: MeasuredItem(
              itemIndex: 0,
              onMeasured: (h) => heights.add(h),
              child: const SizedBox(height: 50, width: 100),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: MeasuredItem(
              itemIndex: 0,
              onMeasured: (h) => heights.add(h),
              child: const SizedBox(height: 80, width: 100),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(heights, contains(50.0));
      expect(heights, contains(80.0));
    });

    testWidgets('reports again at the same height when its index or target '
        'changes, and only then', (tester) async {
      final reports = <String>[];
      final firstTarget = Object();
      final secondTarget = Object();

      Future<void> pumpItem(int index, Object target) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: MeasuredItem(
                itemIndex: index,
                reportTarget: target,
                onMeasured: (h) => reports.add('$index:$h'),
                child: const SizedBox(height: 60, width: 100),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await pumpItem(0, firstTarget);
      await pumpItem(0, firstTarget); // nothing changed: no report
      await pumpItem(1, firstTarget); // another item
      await pumpItem(1, secondTarget); // another controller

      expect(reports, ['0:60.0', '1:60.0', '1:60.0']);
    });
  });

  group('ReaderView measurements', () {
    // Every item renders 200 tall, far from the 80 estimate.
    final config = {
      'msg': const ItemTypeConfig(
        typeName: 'msg',
        defaultHeight: 80,
        defaultConfidence: 0.3,
      ),
    };
    List<ReaderItem> items(int count, {int from = 0}) => [
          for (var i = from; i < from + count; i++)
            ReaderItem(id: 'm$i', typeKey: 'msg', data: i),
        ];
    ReaderController controllerFor(List<ReaderItem> items) => ReaderController(
          items: items,
          typeConfigs: config,
          initialWidth: 400,
        );
    Widget chat(ReaderController controller) => Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            height: 600,
            width: 400,
            child: ReaderView(
              controller: controller,
              reverse: true,
              cacheExtent: 0,
              itemBuilder: (_, __, ___) => const SizedBox(height: 200),
            ),
          ),
        );

    testWidgets('a swapped-in controller learns the heights already on '
        'screen', (tester) async {
      final first = controllerFor(items(20));
      await tester.pumpWidget(chat(first));
      await tester.pump();
      expect(first.engine.registry.heightAt(19), 200);

      // The same list in a new controller, as a chat does after a rebuild.
      final second = controllerFor(items(20));
      await tester.pumpWidget(chat(second));
      await tester.pump();

      // The newest three fill the 600-tall viewport from the bottom.
      expect(
        [for (var i = 17; i < 20; i++) second.engine.registry.heightAt(i)],
        [200, 200, 200],
      );
      // Items never laid out keep their estimate: nothing is misfiled.
      expect(second.engine.registry.heightAt(0), 80);

      first.dispose();
      second.dispose();
    });

    testWidgets('an appended item is measured even when it is as tall as '
        'the one it replaces on screen', (tester) async {
      final controller = controllerFor(items(10));
      await tester.pumpWidget(chat(controller));
      await tester.pump();

      // In reverse mode the bottom slot now shows the new item, at the
      // same 200 height as the item it showed before.
      controller.appendItems(items(1, from: 10));
      // ReaderView doesn't listen to its controller: the owner rebuilds it
      // after changing the items, as the chat page does.
      await tester.pumpWidget(chat(controller));
      await tester.pump();

      expect(controller.engine.registry.heightAt(10), 200);

      controller.dispose();
    });
  });
}
