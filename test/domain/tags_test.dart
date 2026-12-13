import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/tags.dart';

void main() {
  test('tags are tidied and kept unique', () {
    expect(normalizeTag('  #  du   lịch '), 'du lịch');
    expect(normalizeTag(' # '), isNull);
    expect(normalizeTag('a' * 40)!.length, maxTagLength);
    var tags = addTag(const [], 'Đà Lạt');
    tags = addTag(tags, 'da lat');
    tags = addTag(tags, 'Travel');
    expect(tags, ['Đà Lạt', 'Travel']);
    final full = [for (var i = 0; i < maxTags; i++) 't$i'];
    expect(addTag(full, 'more'), same(full));
  });

  test('search matches every word in the name or tags, without accents', () {
    expect(matchesQuery('Chuyến đi Đà Lạt', const [], 'da lat'), isTrue);
    expect(matchesQuery('Sinh nhật', const ['Gia đình'], 'gia sinh'), isTrue);
    expect(matchesQuery('Sinh nhật', const ['Gia đình'], 'cuoi'), isFalse);
    expect(matchesQuery('Anything', const [], '  '), isTrue);
  });
}
